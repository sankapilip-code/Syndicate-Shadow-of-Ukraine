extends CanvasLayer
# Між хвилями гравець обирає один із трьох бонусів. Діють до кінця забігу

const Loc = preload("res://Scripts/loc.gd")
const LIST = ["dmg", "hp", "speed", "reload", "vamp", "armor", "nades", "reflect", "ricochet", "pierce", "burn", "wind", "hunter", "wallbang"]
const MAX = {"reflect": 3, "ricochet": 1, "pierce": 2, "burn": 3, "wind": 1, "hunter": 3, "wallbang": 1, "hp": 2} # решта без межі
const COLORS = {"dmg": Color(1.0, 0.4, 0.35), "hp": Color(0.4, 0.95, 0.5), "speed": Color(0.4, 0.85, 1.0), "reload": Color(1.0, 0.8, 0.3), "vamp": Color(0.9, 0.35, 0.6), "armor": Color(0.65, 0.7, 0.85), "nades": Color(0.7, 0.9, 0.35), "reflect": Color(0.45, 0.9, 1.0), "ricochet": Color(0.95, 0.65, 1.0), "pierce": Color(0.85, 0.9, 0.95), "burn": Color(1.0, 0.55, 0.1), "wind": Color(0.6, 1.0, 0.9), "hunter": Color(1.0, 0.25, 0.25), "wallbang": Color(0.8, 0.75, 0.6)}
const GUARD = 0.7 # щоб не обрати випадково пальцем, яким щойно стріляв

var world = null
var solo = true
var cards: Array[Button] = []
var ids = []
var age = 0.0
var done = false

func _ready():
	layer = 8
	add_to_group("perks")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var me = world.get_node_or_null("Player")
	var pool = LIST.filter(func(id): return not me or me.perks.get(id, 0) < MAX.get(id, 999))
	pool.shuffle()
	ids = pool.slice(0, 3)
	var box = Control.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var title = Label.new()
	title.text = Loc.t("perk_title")
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	title.offset_left = -400; title.offset_right = 400; title.offset_top = -160; title.offset_bottom = -110
	box.add_child(title)
	for i in range(3):
		var b = Button.new()
		b.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		b.offset_left = -390 + i * 270; b.offset_right = b.offset_left + 240
		b.offset_top = -90; b.offset_bottom = 90
		b.focus_mode = Control.FOCUS_NONE
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.05, 0.1, 0.95)
		sb.border_color = COLORS[ids[i]]
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(14)
		for state in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(state, sb)
		for part in [["perk_" + ids[i], 22, COLORS[ids[i]], 30], ["perkd_" + ids[i], 16, Color.WHITE, 85]]:
			var l = Label.new()
			l.text = Loc.t(part[0])
			l.add_theme_font_size_override("font_size", part[1])
			l.add_theme_color_override("font_color", part[2])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.position = Vector2(10, part[3])
			l.size = Vector2(220, 40)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(l)
		b.pressed.connect(pick.bind(i))
		box.add_child(b)
		cards.append(b)
	if solo: get_tree().paused = true

func pick(i: int):
	if done or age < GUARD: return
	done = true
	var p = world.get_node_or_null("Player")
	if p: p.add_perk(ids[i])
	get_tree().call_group("sfx", "play", "ding")
	if solo: get_tree().paused = false
	queue_free()

func _input(event):
	# Поки відкрита пауза (у кімнаті гра не стоїть), дотики належать їй
	if world.paused_menu(): return
	if event is InputEventScreenTouch and event.pressed:
		for i in range(cards.size()):
			if cards[i].get_global_rect().has_point(event.position): pick(i)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var i = [KEY_1, KEY_2, KEY_3].find(event.keycode)
		if i >= 0:
			pick(i)
			get_viewport().set_input_as_handled()

func _process(delta):
	age += delta
	# У кімнаті гра не чекає: з новою хвилею вікно саме бере перший бонус
	if not solo and not done and world.waves and (world.waves.fighting or world.level_finished):
		age = GUARD
		pick(0)
