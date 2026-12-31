extends Node
# Звуки генеруються кодом, тому аудіофайли не потрібні.
# Кожен звук складається з шарів: удар, "тіло", хвіст, механіка.

const RATE = 22050
const HEAR_RANGE = 1100.0 # далі ворожих пострілів майже не чути

static var sounds = {}
var players = []
var last_time = {}
var next_player = 0

func _ready():
	add_to_group("sfx")
	process_mode = Node.PROCESS_MODE_ALWAYS
	if sounds.is_empty(): build_all()
	for i in range(20):
		var p = AudioStreamPlayer.new()
		add_child(p)
		players.append(p)

# Шар: [початок, тривалість, частота від, частота до, частка шуму, приглушення 0..1, гучність, швидкість згасання]
static func build_all():
	# Пістолет: короткий сухий ляск
	sounds["shot_pistol"] = mix([[0.0, 0.05, 900, 300, 0.9, 0.0, 0.5, 2.5], [0.0, 0.16, 230, 80, 0.45, 0.45, 0.6, 2.2]])
	# УЗІ: легкий, високий, дуже короткий
	sounds["shot_uzi"] = mix([[0.0, 0.035, 1500, 600, 0.85, 0.0, 0.42, 2.0], [0.0, 0.08, 320, 150, 0.5, 0.3, 0.42, 2.5], [0.045, 0.02, 2600, 1900, 0.4, 0.0, 0.12, 1.5]])
	# Дробовик: важкий бас, довгий хвіст і перезаряджання помпи
	sounds["shot_shotgun"] = mix([[0.0, 0.07, 500, 120, 0.95, 0.1, 0.6, 2.0], [0.0, 0.42, 105, 34, 0.45, 0.75, 0.9, 2.4], [0.36, 0.06, 700, 420, 0.7, 0.2, 0.22, 1.5], [0.5, 0.07, 520, 820, 0.7, 0.2, 0.24, 1.5]])
	# АК-47: гучний удар з металевим призвуком
	sounds["shot_ak47"] = mix([[0.0, 0.05, 700, 180, 0.95, 0.0, 0.6, 1.8], [0.0, 0.22, 150, 50, 0.5, 0.6, 0.75, 2.3], [0.02, 0.09, 1180, 1050, 0.1, 0.0, 0.13, 2.5]])
	sounds["empty"] = mix([[0.0, 0.025, 2100, 1500, 0.5, 0.0, 0.3, 1.5]])

	sounds["swing_knife"] = mix([[0.0, 0.12, 2600, 900, 0.8, 0.25, 0.24, 1.2]])
	sounds["swing_bat"] = mix([[0.0, 0.24, 500, 160, 0.85, 0.75, 0.5, 1.0]])
	sounds["swing_knuckles"] = mix([[0.0, 0.1, 700, 240, 0.8, 0.6, 0.35, 1.2]])
	sounds["hit_knife"] = mix([[0.0, 0.05, 3000, 1400, 0.4, 0.0, 0.25, 2.0], [0.02, 0.12, 300, 120, 0.7, 0.5, 0.45, 2.0]])
	sounds["hit_bat"] = mix([[0.0, 0.05, 780, 620, 0.15, 0.0, 0.5, 2.2], [0.0, 0.2, 140, 55, 0.35, 0.6, 0.8, 2.2]])
	sounds["hit_knuckles"] = mix([[0.0, 0.14, 210, 70, 0.5, 0.5, 0.75, 2.4]])

	sounds["reload_pistol"] = mix([[0.0, 0.04, 1300, 700, 0.5, 0.0, 0.25, 1.5], [0.28, 0.05, 800, 1300, 0.5, 0.0, 0.3, 1.5]])
	sounds["reload_uzi"] = mix([[0.0, 0.04, 1700, 900, 0.5, 0.0, 0.22, 1.5], [0.2, 0.04, 1000, 1700, 0.5, 0.0, 0.26, 1.5], [0.38, 0.05, 1500, 700, 0.6, 0.0, 0.24, 1.5]])
	sounds["reload_shotgun"] = mix([[0.0, 0.05, 480, 300, 0.6, 0.3, 0.4, 1.5], [0.24, 0.05, 480, 300, 0.6, 0.3, 0.4, 1.5], [0.48, 0.05, 480, 300, 0.6, 0.3, 0.4, 1.5], [0.72, 0.1, 650, 900, 0.7, 0.2, 0.35, 1.3]])
	sounds["reload_ak47"] = mix([[0.0, 0.06, 700, 380, 0.6, 0.1, 0.35, 1.5], [0.32, 0.06, 420, 760, 0.6, 0.1, 0.38, 1.5], [0.55, 0.04, 1200, 700, 0.6, 0.0, 0.32, 1.5], [0.64, 0.05, 800, 1250, 0.6, 0.0, 0.35, 1.5]])

	sounds["hit"] = mix([[0.0, 0.08, 420, 180, 0.35, 0.2, 0.35, 2.0]])
	sounds["kill"] = mix([[0.0, 0.25, 260, 60, 0.3, 0.3, 0.45, 2.0]])
	sounds["hurt"] = mix([[0.0, 0.18, 160, 90, 0.2, 0.2, 0.5, 2.0]])
	sounds["block"] = mix([[0.0, 0.16, 1500, 1350, 0.15, 0.0, 0.3, 2.5]])
	sounds["step"] = mix([[0.0, 0.05, 150, 80, 0.7, 0.8, 0.22, 2.0]])
	sounds["door"] = mix([[0.0, 0.06, 420, 160, 0.8, 0.3, 0.5, 2.0], [0.0, 0.26, 110, 50, 0.4, 0.6, 0.7, 2.0]])
	sounds["bell"] = mix([[0.0, 0.4, 2300, 2300, 0.0, 0.0, 0.16, 2.0], [0.14, 0.45, 2300, 2300, 0.0, 0.0, 0.16, 2.0]])
	sounds["beep"] = mix([[0.0, 0.05, 1900, 1900, 0.0, 0.0, 0.2, 1.0]])
	sounds["crash"] = mix([[0.0, 0.09, 700, 180, 0.95, 0.1, 0.65, 1.6], [0.0, 0.32, 130, 45, 0.5, 0.6, 0.9, 2.0], [0.05, 0.3, 2400, 1500, 0.55, 0.0, 0.16, 2.2]])
	sounds["nitro"] = mix([[0.0, 0.7, 300, 1300, 0.85, 0.45, 0.55, 1.1]])
	sounds["jump"] = mix([[0.0, 0.3, 240, 620, 0.15, 0.2, 0.35, 1.4]])
	sounds["land"] = mix([[0.0, 0.16, 120, 50, 0.6, 0.6, 0.7, 2.0]])
	sounds["slide"] = mix([[0.0, 0.5, 1500, 1050, 0.45, 0.2, 0.28, 1.0]])
	sounds["ding"] = mix([[0.0, 0.18, 1320, 1320, 0.0, 0.0, 0.22, 2.0], [0.07, 0.22, 1760, 1760, 0.0, 0.0, 0.22, 2.0]])
	sounds["click"] = mix([[0.0, 0.03, 1100, 700, 0.3, 0.1, 0.22, 1.8]])
	sounds["clink"] = mix([[0.0, 0.07, 1900, 1500, 0.2, 0.0, 0.22, 2.5], [0.0, 0.05, 260, 160, 0.6, 0.5, 0.35, 2.0]])
	sounds["coin"] = mix([[0.0, 0.14, 900, 1500, 0.0, 0.0, 0.3, 2.0]])
	sounds["boom"] = mix([[0.0, 0.1, 400, 90, 0.95, 0.1, 0.6, 1.5], [0.0, 0.75, 90, 26, 0.5, 0.75, 1.0, 2.0]])
	sounds["win"] = mix([[0.0, 0.2, 523, 523, 0.0, 0.0, 0.25, 1.2], [0.15, 0.2, 659, 659, 0.0, 0.0, 0.25, 1.2], [0.3, 0.45, 784, 784, 0.0, 0.0, 0.28, 1.5]])
	sounds["death"] = mix([[0.0, 0.9, 300, 50, 0.1, 0.1, 0.45, 2.0]])

static func mix(layers: Array) -> AudioStreamWAV:
	var total = 0.0
	for l in layers: total = maxf(total, l[0] + l[1])
	var out = PackedFloat32Array()
	out.resize(int(RATE * total) + 1)
	for l in layers:
		var start = int(RATE * l[0])
		var count = int(RATE * l[1])
		var phase = 0.0
		var low = 0.0
		var smooth: float = 1.0 - l[5] * 0.92
		for i in range(count):
			var t = float(i) / count
			phase += TAU * lerpf(l[2], l[3], t) / RATE
			var raw = lerpf(sin(phase), randf_range(-1.0, 1.0), l[4])
			low += (raw - low) * smooth
			out[start + i] += low * pow(1.0 - t, l[7]) * minf(1.0, i / 20.0) * l[6]
	var data = PackedByteArray()
	data.resize(out.size() * 2)
	for i in range(out.size()):
		data.encode_s16(i * 2, int(clampf(out[i], -1.0, 1.0) * 32000.0))
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav

func play(id: String, loudness: float = 1.0, source: String = ""):
	if not sounds.has(id): return
	var now = Time.get_ticks_msec()
	var key = id + source
	if now - int(last_time.get(key, -1000)) < 40: return
	last_time[key] = now
	var p = players[next_player]
	next_player = (next_player + 1) % players.size()
	p.stream = sounds[id]
	p.volume_db = linear_to_db(loudness)
	p.pitch_scale = randf_range(0.94, 1.06)
	p.play()

# Звук ворога: чим далі від гравця, тим тихіше
func play_at(id: String, pos: Vector2):
	var hero = get_tree().get_first_node_in_group("player")
	if not hero: return
	var near = 1.0 - clampf(hero.global_position.distance_to(pos) / HEAR_RANGE, 0.0, 0.95)
	play(id, near * near * 0.6, "_enemy")
