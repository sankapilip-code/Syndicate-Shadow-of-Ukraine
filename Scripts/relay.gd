extends RefCounted
# Гра через сервер-посередник (server/Relay.java). Працює в окремому потоці, щоб пакети не чекали кадру.
# Господар: реєструє кімнату, отримує короткий код і для кожного друга відкриває окремий шлях
# до своєї ж гри на 127.0.0.1. Друг: питає за кодом, після чого його гра йде з того самого порту.

const ASK = 40 # довжина запиту, як у Relay.java
const SILENCE = 8000 # мс без жодної відповіді: сервер недоступний

var address = ""
var port = 0
var ip = ""
var game_port = 0
var code = ""
var hosting = false
var thread: Thread = null
var lock = Mutex.new()
var quit = false
# Читає гра, пише потік: "wait", "ok", "none" (немає такої кімнати), "full", "dead" (сервер мовчить)
var state = "wait"
var room = ""
var local = 0 # порт, з якого друг далі грає

func _init(where: String):
	address = where.get_slice(":", 0)
	port = int(where.get_slice(":", 1))

func open_room(for_port: int):
	hosting = true
	game_port = for_port
	start()

func enter(with_code: String):
	code = with_code
	start()

func start():
	thread = Thread.new()
	thread.start(work)

func read(what: String):
	lock.lock()
	var v = get(what)
	lock.unlock()
	return v

func write(what: String, v):
	lock.lock()
	set(what, v)
	lock.unlock()

func stop():
	if thread == null: return
	write("quit", true)
	thread.wait_to_finish()
	thread = null

# Один сокет до сервера. Сервер спершу дає cookie, і кожен запит повертає його назад
class Line:
	var udp = PacketPeerUDP.new()
	var cookie = PackedByteArray()
	var ask = ""
	var data = PackedByteArray()
	var next = 0
	func _init(to_ip: String, to_port: int, what: String, with: PackedByteArray):
		cookie.resize(8)
		ask = what
		data = with
		udp.bind(0)
		udp.set_dest_address(to_ip, to_port)
	func poke(now: int, every: int):
		if now < next: return
		next = now + every
		udp.put_packet(packet(ask, cookie, data))
	static func packet(kind: String, cookie: PackedByteArray, data: PackedByteArray) -> PackedByteArray:
		var b = ("SHR1" + kind).to_ascii_buffer()
		b.append_array(cookie)
		b.append_array(data)
		b.resize(ASK)
		return b

	# Літера відповіді або порожньо, якщо це дані гри
	static func kind_of(p: PackedByteArray) -> String:
		return char(p[4]) if p.size() >= 5 and p[0] == 83 and p[1] == 72 and p[2] == 82 and p[3] == 49 else ""
	# Чи це відповідь самого сервера. Новий cookie одразу повертаємо
	func greet(p: PackedByteArray) -> String:
		var kind = kind_of(p)
		if kind != "C" or p.size() != 13: return kind
		cookie = p.slice(5, 13)
		next = 0
		return ""

class Path:
	var up: Line = null
	var down = PacketPeerUDP.new() # до своєї гри
	var ready = false
	var born = 0

func work():
	ip = address if address.is_valid_ip_address() else IP.resolve_hostname(address, IP.TYPE_IPV4)
	if ip == "": write("state", "dead")
	elif hosting: serve()
	else: knock()

func knock():
	var line = Line.new(ip, port, "J", code.to_ascii_buffer())
	var t0 = Time.get_ticks_msec()
	while not read("quit"):
		var now = Time.get_ticks_msec()
		line.poke(now, 300)
		while line.udp.get_available_packet_count() > 0:
			var p = line.udp.get_packet()
			if line.udp.get_packet_ip() != ip: continue
			var end = {"K": "ok", "N": "none", "F": "full"}.get(line.greet(p), "")
			if end == "": continue
			write("local", line.udp.get_local_port())
			line.udp.close()
			write("state", end)
			return
		if now - t0 > SILENCE:
			line.udp.close()
			write("state", "dead")
			return
		OS.delay_msec(10)
	line.udp.close()

func serve():
	var key = Crypto.new().generate_random_bytes(8)
	var line = Line.new(ip, port, "H", key)
	var paths = {} # номер друга -> Path
	var heard = Time.get_ticks_msec()
	while not read("quit"):
		var now = Time.get_ticks_msec()
		line.poke(now, 4000 if read("state") == "ok" else 300)
		while line.udp.get_available_packet_count() > 0:
			var p = line.udp.get_packet()
			if line.udp.get_packet_ip() != ip: continue
			var kind = line.greet(p)
			heard = now
			if kind == "R" and p.size() == 10:
				write("room", p.slice(5, 10).get_string_from_ascii())
				write("state", "ok")
			elif kind == "F": write("state", "full")
			elif kind == "G" and p.size() == 9 and paths.size() < 8:
				var id = p.slice(5, 9)
				if paths.has(id): continue
				var w = Path.new()
				w.up = Line.new(ip, port, "T", key + id)
				w.down.bind(0, "127.0.0.1")
				w.down.set_dest_address("127.0.0.1", game_port)
				w.born = now
				paths[id] = w
			elif kind == "X" and p.size() == 9: drop(paths, p.slice(5, 9))
		if now - heard > (SILENCE if read("state") != "ok" else 20000): write("state", "dead") # далі стукаємо: сервер може ожити
		for id in paths.keys():
			if not carry(paths[id], now): drop(paths, id)
		OS.delay_usec(1000 if not paths.is_empty() else 10000)
	line.ask = "Q"
	line.next = 0
	line.poke(0, 0)
	for id in paths.keys(): drop(paths, id)
	line.udp.close()

# Пересилає все, що накопичилось, в обидва боки
func carry(w: Path, now: int) -> bool:
	if not w.ready:
		w.up.poke(now, 200)
		if now - w.born > 10000: return false
	while w.up.udp.get_available_packet_count() > 0:
		var p = w.up.udp.get_packet()
		if w.up.udp.get_packet_ip() != ip: continue
		if Line.kind_of(p) == "": w.down.put_packet(p)
		else:
			var kind = w.up.greet(p)
			if kind == "K": w.ready = true
			elif kind == "X": return false
	while w.down.get_available_packet_count() > 0:
		var p = w.down.get_packet()
		if w.ready: w.up.udp.put_packet(p)
	return true

func drop(paths: Dictionary, id: PackedByteArray):
	if not paths.has(id): return
	paths[id].up.udp.close()
	paths[id].down.close()
	paths.erase(id)
