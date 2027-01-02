extends Node
# Онлайн: кімната до 4 гравців, список учасників, спільний старт і обмін станом героїв.
# Що відбувається на рівні, розподіляє crew.gd: тут лише пересилання.
# Усе, що приходить з мережі, перевіряється перед використанням.

signal changed # склад кімнати або стан з'єднання змінився

const PORT = 24565
const MAX_PLAYERS = 4
const VERSION = 10 # різні версії гри не з'єднуються
const NICK_LENGTH = 14
const LOOK_LIMITS = {"skin_idx": 3, "hair_idx": 6, "pants_idx": 6, "hoodie_idx": 15, "legs_idx": 3, "hat_idx": 8, "glasses_idx": 6, "chain_idx": 5, "mustache_idx": 3, "pet": 5}
const WEAPONS = ["knuckles", "bat", "knife", "pistol", "uzi", "shotgun", "ak47", "sniper", "mg", "launcher", "molotov"]

var active = false      # кімната відкрита або ми в чужій
var connecting = false
var error = ""          # ключ тексту з loc.gd
var players = {}        # id -> {"nick", "look"}
var states = {}         # id -> останній стан героя на рівні
var level = 1
var endless = false
var mode = "" # "", "bosses" або "guns" у нескінченному
var room_mode = "story" # що господар вибрав у кімнаті: це бачать усі
var ready_ids = {} # id гостей, які натиснули «Готовий»
const ROOM_MODES = ["story", "waves", "bosses", "guns", "night", "defend"]
var playing = false     # господар уже на рівні: хто зайде пізніше, одразу потрапить туди ж


# Вхід за кодом, без VPN і без налаштувань роутера (подробиці в docs/online.md)
const CODE_ABC = "0123456789ABCDEFGHJKMNPQRSTVWXYZ" # без схожих літер I, L, O, U
const CODE_WAIT = 600000 # мс, скільки друзі мають на обмін кодами
const ANY_PORT = 1      # у коді замість порту: провайдер щоразу дає новий, наперед його не знаємо
const KNOCKS = 6000     # скільки портів господар перебере для такого друга
var stun_list = [["stun.l.google.com", 19302], ["stun.cloudflare.com", 3478], ["stun1.l.google.com", 19302]]
# "", "wait", "ok", "silent" - сервер не відповів (фаєрвол), "fail" - роутер міняє порт для кожного
var code_state = ""
var my_code = ""
var allow_local = false # лише для перевірок на одному комп'ютері
var targets = []        # господар: [адреса друга, порт, доки пробувати, скільки портів ще перебрати, чи вже зайшов]
var friend_ips = {}     # id -> [адреса, порт], з яких зайшов друг
var knock_ports = [1024, 65535]
var horde = []          # гість із непередбачуваним портом: багато сокетів, кожен зі своїм портом назовні
var horde_size = 256
var horde_next = 0      # чия черга слати
var horde_look = 0      # чию пошту дивимось
var tries = 0
var typed = ""          # код друга, який уже вводили: до закриття гри, без запису на диск
var heard = 0           # коли востаннє щось прийшло від господаря на рівні
var goal = {}           # гість: куди заходимо
var stun_addr = []      # кому нагадуємо про себе, щоб роутер не закрив шлях
var knock_timer = 0.0
var quota = 0.0         # скільки портів можна перебрати зараз: до 300 на секунду
var keep_timer = 0.0
var retry_timer = 0.0
var attempt = 0         # скасовує застарілі запити

# Сервер-посередник "адреса:порт". Порожньо: його немає, граємо напряму за довгими кодами
const Relay = preload("res://Scripts/relay.gd")
var relay_at = ""
var relay = null
var room_code = "" # короткий код кімнати, який дав сервер

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Інший сервер можна вказати, не збираючи гру заново: файл server.txt поруч із грою
	var own = OS.get_executable_path().get_base_dir().path_join("server.txt")
	if FileAccess.file_exists(own): relay_at = FileAccess.get_file_as_string(own).strip_edges()
	if relay_at.count(":") != 1 or not relay_at.get_slice(":", 1).is_valid_int(): relay_at = ""
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): if goal.is_empty(): stop("on_fail")) # за кодом пробуємо далі
	multiplayer.server_disconnected.connect(_on_host_lost)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.peer_connected.connect(func(id): aim_knocks(id, false))

func crew():
	return get_tree().get_first_node_in_group("crew")

# Господар зник: гра без нього далі не піде
func _on_host_lost():
	var in_game = on_level()
	# Розрив зв'язку ENet помічає лише після кількох секунд тиші. Без тиші господар вийшов сам
	var silence = Time.get_ticks_msec() - heard
	printerr("host lost, in game: ", in_game, ", silence ms: ", silence)
	# Господар розірвав зв'язок, ще не показавши список гравців: у нього інша версія гри
	var stranger = active and players.is_empty()
	stop("on_version" if stranger else "on_gone" if in_game and silence < 3000 else "on_lost")
	if in_game: to_menu()

# На рівні або саме вантажимо його
func on_level() -> bool:
	return crew() != null or get_node("/root/Global").cover != null

func to_menu():
	get_node("/root/Global").close_cover()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://Scenes/menu.tscn")

func is_host() -> bool:
	return active and multiplayer.is_server()

# --- Кімната ---
func host() -> bool:
	stop()
	var peer = ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_PLAYERS) != OK:
		stop("on_fail")
		return false
	multiplayer.multiplayer_peer = peer
	active = true
	players[1] = my_profile()
	if relay_at != "":
		relay = Relay.new(relay_at)
		relay.open_room(PORT)
	changed.emit()
	return true

func join(ip: String) -> bool:
	stop()
	ip = ip.strip_edges()
	typed = ip if is_code(ip) or is_short(ip) else ""
	if relay_at != "" and is_short(ip):
		relay = Relay.new(relay_at)
		relay.enter(short_code(ip))
		connecting = true
		changed.emit()
		return true
	if is_code(ip): return join_code(ip)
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
	room_mode = "story"
	ready_ids = {}
	attempt += 1
	if relay: relay.stop()
	relay = null
	room_code = ""
	horde = []
	code_state = ""
	my_code = ""
	targets = []
	goal = {}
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
	goal = {}
	connecting = false
	active = true
	hello.rpc_id(1, VERSION, my_profile())
	changed.emit()

func _on_peer_left(id: int):
	states.erase(id)
	aim_knocks(id, true)
	if crew(): crew().peer_left(id)
	ready_ids.erase(id)
	if players.erase(id) and is_host():
		send_roster()
		ready_are.rpc(ready_ids)
	changed.emit()

func my_profile() -> Dictionary:
	var g = get_node("/root/Global")
	var look: Dictionary = g.menu_data.duplicate()
	if look.get("pet_armor", false) and int(look.get("pet", 0)) > 0: look["pet"] = int(look["pet"]) + 2
	return clean_profile({"nick": g.settings["nick"], "look": look})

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
		error = "on_version" # господар теж має знати, чому друг не зайшов
		changed.emit()
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	# Одне місце в з'єднанні запасне: зайвий гість дістає повний список без себе і знає, що кімната повна
	if not players.has(id) and players.size() >= MAX_PLAYERS:
		roster.rpc_id(id, players)
		get_tree().create_timer(1.0).timeout.connect(_drop.bind(id, attempt))
		return
	error = ""
	players[id] = clean_profile(profile)
	send_roster()
	room_mode_is.rpc_id(id, room_mode)
	# Поки в господаря екран результату, заходити нікуди: друг чекає наступного рівня в кімнаті
	if playing and not (crew() and crew().is_over()): begin.rpc_id(id, level, endless, mode)
	changed.emit()

func _drop(id: int, when: int):
	if when == attempt and id in multiplayer.get_peers(): multiplayer.multiplayer_peer.disconnect_peer(id)

# Гість вийшов у меню, а господар ще грає: вітаємось ще раз, і він пустить назад на рівень
func come_back():
	if active and not is_host(): hello.rpc_id(1, VERSION, my_profile())

func send_roster():
	roster.rpc(players)

@rpc("authority", "reliable")
func roster(list: Dictionary):
	if list.size() >= MAX_PLAYERS and not list.has(multiplayer.get_unique_id()):
		stop.call_deferred("on_room_full")
		return
	players = {}
	for id in list:
		if typeof(id) == TYPE_INT and players.size() < MAX_PLAYERS: players[id] = clean_profile(list[id])
	changed.emit()

# --- Гра ---
func choose_mode(id: String):
	if not is_host() or not id in ROOM_MODES: return
	room_mode = id
	if players.size() > 1: room_mode_is.rpc(id)
	changed.emit()

func set_ready(on: bool):
	if active and not is_host(): ready_me.rpc_id(1, on)

@rpc("any_peer", "reliable")
func ready_me(on: bool):
	var id = multiplayer.get_remote_sender_id()
	if not is_host() or not players.has(id): return
	# Поки триває бій, «Готовий» означає лише «впустіть»: інакше позначка лишиться на наступний
	if playing and not (crew() and crew().is_over()): return
	if on: ready_ids[id] = true
	else: ready_ids.erase(id)
	ready_are.rpc(ready_ids)
	changed.emit()

@rpc("authority", "reliable")
func ready_are(list: Dictionary):
	ready_ids = list
	changed.emit()

@rpc("authority", "reliable")
func room_mode_is(id: String):
	if not id in ROOM_MODES: return
	room_mode = id
	changed.emit()

func start_level(lvl: int, waves: bool, arena: String = ""):
	if not is_host(): return
	playing = true
	begin.rpc(lvl, waves, arena)

# Господар повернувся в меню: решта теж
func leave_level():
	if not is_host() or not playing: return
	playing = false
	back.rpc()

@rpc("authority", "reliable")
func back():
	if on_level(): to_menu()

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
	heard = Time.get_ticks_msec()
	if crew(): crew().on_snap(data)

@rpc("authority", "call_local", "reliable")
func begin(lvl: int, waves: bool, arena: String):
	level = clampi(lvl, 1, 20)
	ready_ids = {} # після бою готовність натискають знову
	endless = waves
	mode = arena if waves and arena in ["bosses", "guns", "night", "defend"] else ""
	states = {}
	var g = get_node("/root/Global")
	g.endless = waves
	g.mode = mode
	g.endless_map = level
	get_tree().paused = false
	g.open_level()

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
	var list = my_addresses()
	return list[0] if not list.is_empty() else "127.0.0.1"

# --- Вхід через сервер ---
static func short_code(text: String) -> String:
	return text.strip_edges().to_upper().replace("O", "0").replace("I", "1").replace("L", "1")

static func is_short(text: String) -> bool:
	return RegEx.create_from_string("^[0-9A-HJKMNP-TV-Z]{5}$").search(short_code(text)) != null

func watch_relay():
	var now = relay.read("state")
	if relay.hosting:
		var code = relay.read("room") if now == "ok" else ""
		if code == room_code: return
		room_code = code
		changed.emit()
	elif connecting and goal.is_empty() and now != "wait":
		if now != "ok": return stop({"none": "on_no_room", "full": "on_full"}.get(now, "on_no_server"))
		# Сервер уже знає цей порт, тож гра продовжує з нього
		goal = {"ip": relay.ip, "port": relay.port, "local": relay.read("local"), "until": Time.get_ticks_msec() + 15000, "blind": false}
		knock_door()

func _exit_tree():
	if relay: relay.stop()

# --- Вхід за кодом ---
# Кожен дізнається в публічного STUN-сервера, який порт дав йому роутер, і ховає адресу в код.
# Потім обидва водночас шлють пакети один одному: кожен роутер бачить, що його власник почав
# розмову першим, і пропускає відповідь.
static func make_code(ip: String, port: int, lan: String) -> String:
	var b = PackedByteArray()
	for part in ip.split("."): b.append(int(part))
	b.append(port >> 8)
	b.append(port & 255)
	for part in lan.split("."): b.append(int(part))
	b.append(code_sum(b))
	var out = ""
	var bits = 0
	var have = 0
	for v in b:
		bits = (bits << 8) | v
		have += 8
		while have >= 5:
			have -= 5
			out += CODE_ABC[(bits >> have) & 31]
			bits &= (1 << have) - 1
	out += CODE_ABC[(bits << (5 - have)) & 31]
	return "SH-%s-%s-%s" % [out.substr(0, 6), out.substr(6, 6), out.substr(12, 6)]

static func code_sum(b: PackedByteArray) -> int:
	var sum = 77
	for v in b: sum = (sum * 31 + v) & 255
	return sum

static func find_code(text: String) -> RegExMatch:
	return RegEx.create_from_string("SH[- ]*([0-9A-Z]{6})[- ]*([0-9A-Z]{6})[- ]*([0-9A-Z]{6})(?![0-9A-Z])").search(text.to_upper())

static func is_code(text: String) -> bool:
	return find_code(text) != null

# Код може бути й посеред повідомлення. Порожньо, якщо в ньому помилка
static func read_code(text: String) -> Dictionary:
	var m = find_code(text)
	if m == null: return {}
	var b = PackedByteArray()
	var bits = 0
	var have = 0
	for ch in (m.get_string(1) + m.get_string(2) + m.get_string(3)).replace("O", "0").replace("I", "1").replace("L", "1"):
		var v = CODE_ABC.find(ch)
		if v < 0: return {}
		bits = (bits << 5) | v
		have += 5
		if have >= 8:
			have -= 8
			b.append((bits >> have) & 255)
			bits &= (1 << have) - 1
	if b.size() != 11 or b[10] != code_sum(b.slice(0, 10)): return {}
	return {"ip": "%d.%d.%d.%d" % [b[0], b[1], b[2], b[3]], "port": b[4] * 256 + b[5], "lan": "%d.%d.%d.%d" % [b[6], b[7], b[8], b[9]]}

# Стукаємо лише на справжні адреси в інтернеті
func good_target(c: Dictionary) -> bool:
	return not c.is_empty() and (c["port"] >= 1024 or c["port"] == ANY_PORT) and (is_public(c["ip"]) or allow_local)

func home_address() -> String:
	for ip in my_addresses(): if ip.begins_with("192.168.") or ip.begins_with("10."): return ip
	return "0.0.0.0"

static func stun_request(id: PackedByteArray) -> PackedByteArray:
	return PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42]) + id

# Відповідь STUN: наша адреса й порт, якими їх видно з інтернету
static func stun_answer(p: PackedByteArray, id: PackedByteArray) -> Array:
	if p.size() < 20 or p[0] != 1 or p[1] != 1 or p.slice(8, 20) != id: return []
	var i = 20
	while i + 4 <= p.size():
		var kind = p[i] * 256 + p[i + 1]
		var length = p[i + 2] * 256 + p[i + 3]
		if kind == 0x20 and length == 8 and i + 12 <= p.size() and p[i + 5] == 1:
			return ["%d.%d.%d.%d" % [p[i + 8] ^ 0x21, p[i + 9] ^ 0x12, p[i + 10] ^ 0xA4, p[i + 11] ^ 0x42], (p[i + 6] * 256 + p[i + 7]) ^ 0x2112]
		i += 4 + length + (4 - length % 4) % 4
	return []

# Питаємо два різні сервери з того самого порту, яким потім піде гра.
# Різні відповіді означають, що роутер дає кожному новий порт: тоді код не допоможе
func ask_stun(port: int) -> Array:
	var udp = PacketPeerUDP.new()
	if udp.bind(port) != OK: return []
	var asks = []
	for s in stun_list: asks.append([IP.resolve_hostname_queue_item(s[0], IP.TYPE_IPV4), s[1], Crypto.new().generate_random_bytes(12), ""])
	var got = {}
	var t0 = Time.get_ticks_msec()
	var next = 0
	while got.size() < 2 and Time.get_ticks_msec() - t0 < 3500:
		if Time.get_ticks_msec() >= next:
			next = Time.get_ticks_msec() + 350
			for a in asks:
				if a[3] == "" and IP.get_resolve_item_status(a[0]) == IP.RESOLVER_STATUS_DONE: a[3] = IP.get_resolve_item_address(a[0])
				if a[3] != "" and not got.has(a[3] + ":" + str(a[1])):
					udp.set_dest_address(a[3], a[1])
					udp.put_packet(stun_request(a[2]))
		while udp.get_available_packet_count() > 0:
			var p = udp.get_packet()
			for a in asks:
				var r = stun_answer(p, a[2])
				if not r.is_empty(): got[a[3] + ":" + str(a[1])] = r
		await get_tree().process_frame
	udp.close()
	for a in asks: IP.erase_resolve_item(a[0])
	if got.is_empty(): return []
	var all = got.values()
	stun_addr = [got.keys()[0].get_slice(":", 0), int(got.keys()[0].get_slice(":", 1))]
	return all[0] if all[0] == all[-1] else [all[0][0], ANY_PORT]

# Господар: дістати код для друга. Поки кімната порожня, порт можна на мить звільнити
func open_code():
	if not is_host() or players.size() > 1 or code_state in ["wait", "ok"]: return
	attempt += 1
	var mine = attempt
	code_state = "wait"
	changed.emit()
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	var r = await ask_stun(PORT)
	if mine != attempt: return
	var peer = ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_PLAYERS) != OK:
		stop("on_fail")
		return
	multiplayer.multiplayer_peer = peer
	if r.is_empty(): code_state = "silent"
	elif r[1] == ANY_PORT: code_state = "fail" # господарем має бути друг
	else:
		code_state = "ok"
		my_code = make_code(r[0], r[1], home_address())
	changed.emit()

# Господар вставив код друга: пробиваємо шлях йому назустріч
func add_friend(text: String) -> bool:
	var c = read_code(text)
	if not is_host() or code_state != "ok" or not good_target(c): return false
	targets = targets.filter(func(t): return t[0] != c["ip"] or t[1] != c["port"]).slice(-5)
	targets.append([c["ip"], c["port"], 0, KNOCKS, false])
	renew(targets[-1])
	knock_timer = 0.0
	return true

# Перебір портів триває 2 хвилини з перервами, щоб не забити роутер
func renew(t: Array):
	t[2] = Time.get_ticks_msec() + (120000 if t[1] == ANY_PORT else CODE_WAIT)
	t[3] = KNOCKS
	t[4] = false

# Друг зайшов: далі перебирати порти не треба, це лише забиває роутер. Вилетів: пробиваємо шлях знову
func aim_knocks(id: int, on: bool):
	if not is_host(): return
	if not on:
		var from = multiplayer.multiplayer_peer.get_peer(id)
		friend_ips[id] = [from.get_remote_address(), from.get_remote_port()]
	var who: Array = friend_ips.get(id, ["", 0])
	mark_target(who[0], who[1], on)

# Двоє друзів можуть сидіти за однією адресою (один дім), тому звіряємо й порт
func mark_target(ip: String, port: int, on: bool):
	for t in targets:
		if t[0] != ip or (t[1] != port and t[1] != ANY_PORT) or t[4] == (not on): continue
		if on: renew(t)
		else: t[4] = true
		return

func join_code(text: String) -> bool:
	var c = read_code(text)
	if not good_target(c) or c["port"] == ANY_PORT:
		stop("on_bad_code")
		return false
	connecting = true
	code_state = "wait"
	changed.emit()
	find_way(c)
	return true

func find_way(c: Dictionary):
	var mine = attempt
	var port = 24600 + randi() % 1000
	var r = await ask_stun(port)
	if mine != attempt: return
	if r.is_empty():
		stop("on_silent")
		return
	my_code = make_code(r[0], r[1], home_address())
	code_state = "ok"
	goal = {"ip": c["ip"], "port": c["port"], "local": port, "until": Time.get_ticks_msec() + CODE_WAIT, "blind": r[1] == ANY_PORT}
	# Обоє за одним роутером: йдемо напряму домашньою мережею
	if c["ip"] == r[0] and not allow_local and c["lan"] != "0.0.0.0" and not is_public(c["lan"]):
		goal["ip"] = c["lan"]
		goal["port"] = PORT
		goal["blind"] = false
	if goal["blind"]: raise_horde()
	else: knock_door()
	changed.emit()

# Порт назовні вгадати не можна, тож відкриваємо одразу 256 і чекаємо, поки господар,
# перебираючи порти, влучить в один із них. За парадоксом днів народження досить кількох сотень спроб
func raise_horde():
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	horde = []
	tries = 0
	retry_timer = 0.0
	horde_next = 0
	add_to_horde()

func add_to_horde():
	var udp = PacketPeerUDP.new()
	if udp.bind(0) != OK: return
	udp.set_dest_address(goal["ip"], goal["port"])
	udp.put_packet(PackedByteArray([255, 255, 0, 0]))
	horde.append(udp)

func watch_horde(delta: float):
	# Усі 256 за один кадр забирали половину fps, тому працюємо частинами
	for i in 4: if horde.size() < horde_size: add_to_horde()
	retry_timer += horde.size() * delta / 2.5 # кожен сокет нагадує про себе раз на 2,5 секунди
	while retry_timer >= 1.0:
		retry_timer -= 1.0
		horde_next = (horde_next + 1) % horde.size()
		horde[horde_next].put_packet(PackedByteArray([255, 255, 0, 0]))
	for i in mini(24, horde.size()):
		horde_look = (horde_look + 1) % horde.size()
		var udp = horde[horde_look]
		while udp.get_available_packet_count() > 0:
			udp.get_packet()
			if udp.get_packet_ip() != goal["ip"] or udp.get_packet_port() != goal["port"]: continue
			goal["local"] = udp.get_local_port() # цей шлях відкритий: далі ним іде гра
			for other in horde: other.close()
			horde = []
			knock_door()
			return

# Нова спроба кожні 5 секунд, поки господар не вставить наш код
func knock_door():
	retry_timer = 5.0
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer: multiplayer.multiplayer_peer.close()
	var peer = ENetMultiplayerPeer.new()
	if peer.create_client(goal["ip"], goal["port"], 0, 0, 0, goal["local"]) == OK: multiplayer.multiplayer_peer = peer

func _process(delta):
	if relay: watch_relay()
	if not goal.is_empty() and connecting:
		retry_timer -= delta
		if Time.get_ticks_msec() > goal["until"]: stop("on_fail")
		elif not horde.is_empty(): watch_horde(delta)
		elif retry_timer <= 0.0:
			tries += 1
			if goal["blind"] and tries > 1: raise_horde()
			else: knock_door()
		return
	if code_state != "ok" or not is_host(): return
	var socket = multiplayer.multiplayer_peer.host
	if socket == null: return
	knock_timer -= delta
	var tick = knock_timer <= 0.0
	if tick: knock_timer = 0.1
	quota = minf(quota + 300.0 * delta, 30.0)
	# Антивірус може перевіряти кожен пакет на нову адресу по кілька мілісекунд.
	# Тому за кадр шлемо лише стільки, скільки вкладається в 2 мс, але хоча б один
	var t0 = Time.get_ticks_usec()
	for t in targets:
		if Time.get_ticks_msec() > t[2] or t[4]: continue
		if t[1] != ANY_PORT:
			if tick: socket.socket_send(t[0], t[1], PackedByteArray([255, 255, 0, 0]))
		elif t[3] > 0:
			while quota >= 1.0 and t[3] > 0:
				socket.socket_send(t[0], randi_range(knock_ports[0], knock_ports[1]), PackedByteArray([255, 255, 0, 0]))
				quota -= 1.0
				t[3] -= 1
				if Time.get_ticks_usec() - t0 > 2000: break
		elif tick: t[3] = t[3] - 30 if t[3] > -3000 else KNOCKS # 10 секунд відпочинку й новий захід
	keep_timer -= delta
	if keep_timer <= 0.0:
		keep_timer = 12.0
		socket.socket_send(stun_addr[0], stun_addr[1], stun_request(Crypto.new().generate_random_bytes(12)))


# Провайдер може ховати багато людей за однією адресою: тоді зайти ззовні не вийде
static func is_public(ip: String) -> bool:
	if not ip.is_valid_ip_address() or ":" in ip: return false
	var a = ip.split(".")
	var x = int(a[0])
	var y = int(a[1])
	return not (x in [0, 10, 127] or x >= 224 or (x == 192 and y == 168) or (x == 172 and y >= 16 and y < 32) or (x == 100 and y >= 64 and y < 128) or (x == 169 and y == 254))
