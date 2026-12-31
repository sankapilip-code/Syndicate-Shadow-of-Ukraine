extends Node
# Онлайн: кімната до 4 гравців, список учасників, спільний старт і обмін станом героїв.
# Що відбувається на рівні, розподіляє crew.gd: тут лише пересилання.
# Усе, що приходить з мережі, перевіряється перед використанням.

signal changed # склад кімнати або стан з'єднання змінився

const PORT = 24565
const MAX_PLAYERS = 4
const VERSION = 2 # різні версії гри не з'єднуються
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
var playing = false     # господар уже на рівні: хто зайде пізніше, одразу потрапить туди ж
var wan_state = ""      # "", "wait", "ok", "fail": чи відкрито порт на роутері
var wan_ip = ""
var wan_thread: Thread = null

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): stop("on_fail"))
	multiplayer.server_disconnected.connect(_on_host_lost)
	multiplayer.peer_disconnected.connect(_on_peer_left)

func crew():
	return get_tree().get_first_node_in_group("crew")

# Господар зник: гра без нього далі не піде
func _on_host_lost():
	var in_game = crew() != null
	stop("on_lost")
	if in_game: to_menu()

func to_menu():
	get_tree().paused = false
	get_tree().change_scene_to_file("res://Scenes/menu.tscn")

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
	if wan_state == "ok": close_port()
	wan_state = ""
	playing = false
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
	if crew(): crew().peer_left(id)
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
	if playing: begin.rpc_id(id, level, endless)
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
	if not is_host(): return
	playing = true
	begin.rpc(lvl, waves)

# Господар повернувся в меню: решта теж
func leave_level():
	if not is_host() or not playing: return
	playing = false
	back.rpc()

@rpc("authority", "reliable")
func back():
	if crew(): to_menu()

func send_event(kind: String, data: Array, to: int, sure: bool):
	if not active or (to == 0 and players.size() < 2) or (to != 0 and not players.has(to)): return
	if to == my_id(): return
	var way = event if sure else quick
	if to == 0: way.rpc(kind, data)
	else: way.rpc_id(to, kind, data)

func my_id() -> int:
	return multiplayer.get_unique_id()

@rpc("any_peer", "reliable")
func event(kind: String, data: Array):
	if crew(): crew().on_event(multiplayer.get_remote_sender_id(), kind, data)

@rpc("any_peer", "unreliable")
func quick(kind: String, data: Array):
	if crew(): crew().on_event(multiplayer.get_remote_sender_id(), kind, data)

func send_snap(data: PackedFloat32Array, to: Array):
	for id in to: if players.has(id): snap.rpc_id(id, data)

@rpc("authority", "unreliable")
func snap(data: PackedFloat32Array):
	if crew(): crew().on_snap(data)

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

# Адреси цього комп'ютера: домашня мережа, Radmin VPN (26.) або Hamachi (25.)
static func my_addresses() -> Array:
	var out = []
	for ip in IP.get_local_addresses():
		if (ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("26.") or ip.begins_with("25.")) and not out.has(ip): out.append(ip)
	out.sort_custom(func(a, b): return a.begins_with("2") and not b.begins_with("2")) # віртуальна мережа першою
	return out.slice(0, 2)

# Яку адресу дати другові
func my_address() -> String:
	if wan_state == "ok": return wan_ip
	var list = my_addresses()
	return list[0] if not list.is_empty() else "127.0.0.1"

# --- Гра через інтернет без VPN: просимо роутер пропустити порт гри. Лише за натиском кнопки ---
func open_port():
	if not is_host() or wan_state in ["wait", "ok"]: return
	wan_state = "wait"
	changed.emit()
	if wan_thread: wan_thread.wait_to_finish()
	wan_thread = Thread.new()
	wan_thread.start(ask_router)

func ask_router():
	var up = UPNP.new()
	var ip = ""
	if up.discover(2000, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and up.get_gateway() and up.get_gateway().is_valid_gateway():
		ip = up.query_external_address()
		if is_public(ip):
			# На 4 години, щоб порт не лишився відкритим назавжди. Не всі роутери вміють строк
			var got = up.add_port_mapping(PORT, PORT, "Syndicate", "UDP", 14400)
			if got != UPNP.UPNP_RESULT_SUCCESS: got = up.add_port_mapping(PORT, PORT, "Syndicate", "UDP", 0)
			if got != UPNP.UPNP_RESULT_SUCCESS: ip = ""
		else: ip = ""
	router_said.call_deferred(ip)

func router_said(ip: String):
	if not is_host(): # кімнату вже закрили
		if ip != "": close_port()
		return
	wan_ip = ip
	wan_state = "ok" if ip != "" else "fail"
	changed.emit()

func close_port():
	if wan_thread: wan_thread.wait_to_finish()
	wan_thread = Thread.new()
	wan_thread.start(func():
		var up = UPNP.new()
		if up.discover(2000, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and up.get_gateway(): up.delete_port_mapping(PORT, "UDP"))

func _exit_tree():
	if wan_state == "ok": close_port()
	if wan_thread: wan_thread.wait_to_finish()

# Провайдер може ховати багато людей за однією адресою: тоді зайти ззовні не вийде
static func is_public(ip: String) -> bool:
	if not ip.is_valid_ip_address() or ":" in ip: return false
	var a = ip.split(".")
	var x = int(a[0])
	var y = int(a[1])
	return not (x in [0, 10, 127] or x >= 224 or (x == 192 and y == 168) or (x == 172 and y >= 16 and y < 32) or (x == 100 and y >= 64 and y < 128) or (x == 169 and y == 254))
