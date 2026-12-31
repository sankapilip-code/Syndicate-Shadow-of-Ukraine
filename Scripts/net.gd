extends Node
# Основа онлайну: кімната до 4 гравців, список учасників, спільний старт і обмін станом героїв.
# Вороги поки що в кожного свої: їх синхронізацію треба додати окремо (див. docs/online.md).
# Усе, що приходить з мережі, перевіряється перед використанням.

signal changed # склад кімнати або стан з'єднання змінився

const PORT = 24565
const MAX_PLAYERS = 4
const VERSION = 1 # різні версії гри не з'єднуються
const NICK_LENGTH = 14
const LOOK_LIMITS = {"skin_idx": 3, "hair_idx": 4, "pants_idx": 4, "hoodie_idx": 5, "hat_idx": 3, "glasses_idx": 3, "chain_idx": 3, "mustache_idx": 3}
const WEAPONS = ["knuckles", "bat", "knife", "pistol", "uzi", "shotgun", "ak47", "sniper", "mg", "launcher", "molotov"]

var active = false      # кімната відкрита або ми в чужій
var connecting = false
var error = ""          # ключ тексту з loc.gd
var players = {}        # id -> {"nick", "look"}
var states = {}         # id -> останній стан героя на рівні
var level = 1
var endless = false

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): stop("on_fail"))
	multiplayer.server_disconnected.connect(func(): stop("on_lost"))
	multiplayer.peer_disconnected.connect(_on_peer_left)

func is_host() -> bool:
	return active and multiplayer.is_server()

# --- Кімната ---
func host() -> bool:
	stop()
	var peer = ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_PLAYERS - 1) != OK:
		stop("on_fail")
		return false
	multiplayer.multiplayer_peer = peer
	active = true
	players[1] = my_profile()
	changed.emit()
	return true

func join(ip: String) -> bool:
	stop()
	ip = ip.strip_edges()
	if not ip.is_valid_ip_address():
		stop("on_bad_ip")
		return false
	var peer = ENetMultiplayerPeer.new()
	if peer.create_client(ip, PORT) != OK:
		stop("on_fail")
		return false
	multiplayer.multiplayer_peer = peer
	connecting = true
	changed.emit()
	return true

func stop(why: String = ""):
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	active = false
	connecting = false
	players = {}
	states = {}
	error = why
	changed.emit()

func _on_connected():
	connecting = false
	active = true
	hello.rpc_id(1, VERSION, my_profile())
	changed.emit()

func _on_peer_left(id: int):
	states.erase(id)
	if players.erase(id) and is_host(): send_roster()
	changed.emit()

func my_profile() -> Dictionary:
	var g = get_node("/root/Global")
	return clean_profile({"nick": g.settings["nick"], "look": g.menu_data})

# Чужі дані обрізаємо до відомих ключів і допустимих меж
static func clean_profile(data) -> Dictionary:
	var src = data if typeof(data) == TYPE_DICTIONARY else {}
	var nick = src.get("nick", "")
	nick = nick.strip_edges().strip_escapes().left(NICK_LENGTH) if typeof(nick) == TYPE_STRING else ""
	var from = src.get("look", {})
	var look = {}
	for key in LOOK_LIMITS:
		var v = from.get(key, 1 if key in ["hoodie_idx", "pants_idx"] else 0) if typeof(from) == TYPE_DICTIONARY else 0
		look[key] = clampi(v, 0, LOOK_LIMITS[key] - 1) if typeof(v) == TYPE_INT else 0
	return {"nick": nick if nick != "" else "Player", "look": look}

static func clean_state(s) -> Dictionary:
	if typeof(s) != TYPE_ARRAY or s.size() != 6: return {}
	if typeof(s[0]) != TYPE_VECTOR2 or typeof(s[1]) != TYPE_FLOAT or typeof(s[2]) != TYPE_VECTOR2 or typeof(s[3]) != TYPE_STRING or typeof(s[4]) != TYPE_INT or typeof(s[5]) != TYPE_BOOL: return {}
	if not s[0].is_finite() or not is_finite(s[1]) or not s[2].is_finite() or not s[3] in WEAPONS: return {}
	return {"pos": s[0].limit_length(20000.0), "aim": wrapf(s[1], -PI, PI), "vel": s[2].limit_length(1000.0), "gun": s[3], "hp": clampi(s[4], 0, 100), "shot": s[5], "at": Time.get_ticks_msec()}

@rpc("any_peer", "reliable")
func hello(version: int, profile: Dictionary):
	if not is_host(): return
	var id = multiplayer.get_remote_sender_id()
	if version != VERSION:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	players[id] = clean_profile(profile)
	send_roster()
	changed.emit()

func send_roster():
	roster.rpc(players)

@rpc("authority", "reliable")
func roster(list: Dictionary):
	players = {}
	for id in list:
		if typeof(id) == TYPE_INT and players.size() < MAX_PLAYERS: players[id] = clean_profile(list[id])
	changed.emit()

# --- Гра ---
func start_level(lvl: int, waves: bool):
	if is_host(): begin.rpc(lvl, waves)

@rpc("authority", "call_local", "reliable")
func begin(lvl: int, waves: bool):
	level = clampi(lvl, 1, 15)
	endless = waves
	states = {}
	var g = get_node("/root/Global")
	g.endless = waves
	g.endless_map = level
	get_tree().paused = false
	get_tree().change_scene_to_file("res://Scenes/world.tscn")

func send_state(pos: Vector2, aim: float, vel: Vector2, gun: String, hp: int, shot: bool):
	if active and players.size() > 1: state.rpc([pos, aim, vel, gun, hp, shot])

@rpc("any_peer", "unreliable_ordered")
func state(data: Array):
	var id = multiplayer.get_remote_sender_id()
	if not players.has(id): return
	var s = clean_state(data)
	if not s.is_empty(): states[id] = s

# Адреса цього комп'ютера в домашній мережі, щоб сказати її другу
static func my_address() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("26."): return ip
	return "127.0.0.1"
