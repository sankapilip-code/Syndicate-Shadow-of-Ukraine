extends Node
# Звуки генеруються кодом, тому аудіофайли не потрібні

const RATE = 22050
static var enabled = true

var sounds = {}
var players = []
var last_time = {}
var next_player = 0

func _ready():
	add_to_group("sfx")
	process_mode = Node.PROCESS_MODE_ALWAYS
	# назва: тривалість, частота на старті, частота в кінці, частка шуму, гучність
	sounds["shot"] = make(0.14, 190.0, 60.0, 0.8, 0.45)
	sounds["shotgun"] = make(0.3, 120.0, 40.0, 0.85, 0.65)
	sounds["enemy_shot"] = make(0.11, 150.0, 60.0, 0.8, 0.2)
	sounds["hit"] = make(0.07, 420.0, 180.0, 0.35, 0.35)
	sounds["kill"] = make(0.25, 260.0, 60.0, 0.3, 0.45)
	sounds["hurt"] = make(0.18, 160.0, 90.0, 0.2, 0.5)
	sounds["coin"] = make(0.14, 900.0, 1500.0, 0.0, 0.3)
	sounds["reload"] = make(0.09, 600.0, 250.0, 0.5, 0.25)
	sounds["boom"] = make(0.6, 110.0, 30.0, 0.7, 0.7)
	sounds["win"] = make(0.7, 400.0, 1000.0, 0.0, 0.35)
	sounds["death"] = make(0.9, 300.0, 50.0, 0.1, 0.45)
	for i in range(12):
		var p = AudioStreamPlayer.new()
		add_child(p)
		players.append(p)

func make(length: float, f_from: float, f_to: float, noise: float, volume: float) -> AudioStreamWAV:
	var count = int(RATE * length)
	var data = PackedByteArray()
	data.resize(count * 2)
	var phase = 0.0
	for i in range(count):
		var t = float(i) / count
		phase += TAU * lerpf(f_from, f_to, t) / RATE
		var value = lerpf(sin(phase), randf_range(-1.0, 1.0), noise)
		var fade = pow(1.0 - t, 2.0) * minf(1.0, i / 60.0)
		data.encode_s16(i * 2, int(clampf(value * fade * volume, -1.0, 1.0) * 32000.0))
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav

func play(id: String):
	if not enabled or not sounds.has(id): return
	var now = Time.get_ticks_msec()
	if now - int(last_time.get(id, -1000)) < 40: return
	last_time[id] = now
	var p = players[next_player]
	next_player = (next_player + 1) % players.size()
	p.stream = sounds[id]
	p.pitch_scale = randf_range(0.93, 1.07)
	p.play()
