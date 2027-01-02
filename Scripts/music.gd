extends Node
# Музика меню, зібрана кодом, як і звуки. Взимку «Щедрик» Миколи Леонтовича (народна мелодія,
# у суспільному надбанні), в інші пори спокійний нічний мотив

const RATE = 11025
const Season = preload("res://Scripts/season.gd")

static var cache = {} # пора року -> готовий запис, щоб не збирати щоразу заново

var player: AudioStreamPlayer = null
var level = -1
var building = false

func _ready():
	player = AudioStreamPlayer.new()
	add_child(player)
	apply.call_deferred()

# Гучність музики з налаштувань, 0 - вимкнено
func apply():
	if building: return
	var g = get_node_or_null("/root/Global")
	var want: int = g.settings.get("music", 5) if g else 0
	if want == level: return
	level = want
	if level <= 0:
		player.stop()
		return
	player.volume_db = linear_to_db(level * 0.055)
	if not player.stream:
		var season = "winter" if Season.current() == "winter" else "other"
		if not cache.has(season):
			building = true # по такту за кадр, щоб телефон не завмирав на старті
			var tree = get_tree()
			var made: AudioStreamWAV = await shchedryk(tree) if season == "winter" else await night(tree)
			cache[season] = made
			building = false
			if not is_inside_tree(): return
		player.stream = cache[season]
	if not player.playing: player.play()

func _process(_delta):
	apply()

static func hz(midi: int) -> float:
	return 440.0 * pow(2.0, (midi - 69) / 12.0)

# Нота-дзвіночок: основний тон і два обертони, згасає. Хвіст загортається на початок,
# тому зациклення не клацає
static func bell(out: PackedFloat32Array, at: float, dur: float, midi: int, loud: float, decay: float = 5.0):
	var start = int(at * RATE)
	var count = int(dur * RATE)
	var step = TAU * hz(midi) / RATE
	var fall = exp(-decay / RATE)
	var amp = loud
	var size = out.size()
	for i in range(count):
		var s = sin(step * i) + 0.35 * sin(step * 2.0 * i) + 0.12 * sin(step * 3.0 * i)
		var edge = minf(1.0, minf(i / 30.0, (count - i) / 200.0))
		out[(start + i) % size] += s * amp * edge
		amp *= fall

static func wav(out: PackedFloat32Array) -> AudioStreamWAV:
	var data = PackedByteArray()
	data.resize(out.size() * 2)
	for i in range(out.size()): data.encode_s16(i * 2, int(clampf(out[i], -1.0, 1.0) * 30000.0))
	var s = AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = out.size()
	return s

static func shchedryk(tree: SceneTree = null) -> AudioStreamWAV:
	var beat = 0.36
	var bar = beat * 3.0
	var out = PackedFloat32Array()
	out.resize(int(bar * 16.0 * RATE))
	var low = [43, 43, 43, 43, 43, 41, 39, 38, 43, 43, 41, 41, 39, 39, 38, 38]
	for b in range(16):
		if tree: await tree.process_frame
		var t = b * bar
		var up = 12 if b >= 12 else 0 # наприкінці мотив звучить октавою вище
		# чотиринотний мотив: сі-бемоль, ля, сі-бемоль, соль
		bell(out, t, beat * 1.6, 70 + up, 0.2)
		bell(out, t + beat, beat * 0.9, 69 + up, 0.16)
		bell(out, t + beat * 1.5, beat * 0.9, 70 + up, 0.18)
		bell(out, t + beat * 2.0, beat * 1.6, 67 + up, 0.18)
		bell(out, t, bar, low[b], 0.2, 2.2)
		if b >= 4: # другий голос спускається
			bell(out, t, bar * 1.1, [67, 65, 63, 62][b % 4], 0.1, 2.0)
		if b >= 8: bell(out, t + beat * 2.0, beat, [79, 77, 75, 74][b % 4], 0.05, 6.0)
	return wav(out)

static func night(tree: SceneTree = null) -> AudioStreamWAV:
	var beat = 0.5
	var out = PackedFloat32Array()
	out.resize(int(beat * 32.0 * RATE))
	var chords = [[45, 60, 64, 69], [41, 57, 60, 65], [48, 55, 60, 64], [43, 59, 62, 67]]
	for b in range(8):
		if tree: await tree.process_frame
		var c: Array = chords[b % 4]
		var t = b * beat * 4.0
		bell(out, t, beat * 4.0, c[0], 0.22, 1.4)
		for i in range(8):
			bell(out, t + i * beat * 0.5, beat * 1.4, c[1 + [0, 1, 2, 1, 2, 1, 0, 1][i]], 0.09, 4.0)
		if b >= 4: bell(out, t + beat, beat * 2.5, c[3] + 12, 0.07, 2.0)
	return wav(out)
