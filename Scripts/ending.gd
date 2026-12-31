extends Node2D
# Фінал після перемоги над Главою: коротка сцена, потім екран кінцівки.
# Гра в цей час на паузі, рухається тільки ця сцена.

const RED = Color(1.0, 0.25, 0.35)
const GREEN = Color(0.2, 0.95, 0.45)

# ПРИПУЩЕННЯ щодо сюжету: з гри відомо тільки, як гинуть Глава і Давід.
# Усе, що сталося після бою (епілоги), придумано для першої версії.
const EPILOGUE = {
	"good": "Давід помстився за свою сім'ю, а Макс врятував йому життя.\nОрганізації більше немає. Давід і Макс разом їдуть зі Звягеля, щоб почати все спочатку.",
	"sad": "Давід помстився за свою сім'ю, але сам не вижив. Поруч не було нікого, хто міг би допомогти.\nОрганізації більше немає, і Звягель нарешті вільний."
}

var world = null
var boss: Node2D = null
var player: Node2D = null
var side = 1.0 # з якого боку від Давіда стоїть Глава
var knife_owner: Node2D = null
var knife_dir = 1.0
var skip = false
var layer: CanvasLayer = null
var bars = []
var caption: Label = null

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 70

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER]:
		skip = true

func _process(_delta):
	queue_redraw()

func _draw():
	if not is_instance_valid(knife_owner): return
	var hand = knife_owner.global_position + Vector2(knife_dir * 10.0, 0)
	draw_line(hand, hand + Vector2(knife_dir * 8.0, 0), Color(0.75, 0.15, 0.15), 6.0)
	draw_colored_polygon(PackedVector2Array([hand + Vector2(knife_dir * 8.0, -3), hand + Vector2(knife_dir * 26.0, 0), hand + Vector2(knife_dir * 8.0, 3)]), Color(0.88, 0.94, 1.0))

# Показує репліку і чекає, поки її прочитають (пробіл пропускає)
func say(txt: String, sec: float):
	caption.text = txt
	skip = false
	var left = sec
	while left > 0.0 and not skip:
		await get_tree().process_frame
		left -= get_process_delta_time()

func play(world_node, boss_node: Node2D, with_max: bool):
	world = world_node
	boss = boss_node
	player = world.get_node("Player")
	get_tree().call_group("fx", "set_process_mode", Node.PROCESS_MODE_ALWAYS)
	build_overlay()

	side = -1.0 if boss.global_position.x < player.global_position.x else 1.0
	var grab_pos = player.global_position + Vector2(side * 40.0, 0)
	# Зброя випадає з рук (прогрес уже збережено, тож магазинна зброя не губиться)
	player.current_weapon = "knuckles"
	player.hero_visual.queue_redraw()
	var tw = create_tween()
	tw.tween_property(boss, "global_position", grab_pos, 0.5)
	tw.tween_property(player.hero_visual, "position", Vector2(0, -10), 0.3)
	await say("Глава хапає Давіда за горло...", 3.0)
	if tw.is_running(): tw.custom_step(10.0)

	if with_max:
		await max_strikes(grab_pos)
	else:
		await david_strikes()
	show_end_card("good" if with_max else "sad")

func max_strikes(grab_pos: Vector2):
	var mx = world.max_companion
	knife_owner = mx
	knife_dir = -side
	var tw = create_tween()
	tw.tween_property(mx, "global_position", grab_pos + Vector2(side * 75.0, 0), 1.0)
	tw.tween_property(mx, "global_position", grab_pos + Vector2(side * 34.0, 0), 0.8)
	await say("Але ззаду тихо підкрадається Макс...", 3.0)
	if tw.is_running(): tw.custom_step(10.0)
	hit_boss()
	create_tween().tween_property(player.hero_visual, "position", Vector2.ZERO, 0.2)
	create_tween().tween_property(mx, "global_position", grab_pos + Vector2(side * 85.0, 0), 0.3)
	await say("Макс б'є Главу ножем. Главу вбито, Давід живий!", 3.5)

func david_strikes():
	knife_owner = player
	knife_dir = side
	await say("Давід дотягується до ножа...", 2.5)
	hit_boss()
	await say("Він встигає вбити Главу, але вже не може дихати...", 3.0)
	knife_owner = null
	get_tree().call_group("sfx", "play", "death")
	lay_down(player.hero_visual, -side)
	await say("Давід падає поруч із ним.", 3.0)

func hit_boss():
	boss.hp = 0
	boss.enemy_visual.queue_redraw()
	get_tree().call_group("sfx", "play", "kill")
	get_tree().call_group("fx", "burst", boss.global_position, Color(0.6, 0.03, 0.08), 18)
	get_tree().call_group("fx", "shake", 8.0)
	lay_down(boss.enemy_visual, side)

func lay_down(visual: Node2D, dir: float):
	var tw = create_tween().set_parallel()
	tw.tween_property(visual, "rotation", dir * PI * 0.5, 0.4)
	tw.tween_property(visual, "position", Vector2(dir * 14.0, 14.0), 0.4)

# Чорні смуги, як у кіно, і репліка знизу
func build_overlay():
	layer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	for top in [true, false]:
		var bar = ColorRect.new()
		bar.color = Color(0, 0, 0, 0.92)
		bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top: bar.offset_bottom = 80
		else: bar.offset_top = -110
		layer.add_child(bar)
		bars.append(bar)
	caption = Label.new()
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_size_override("font_size", 24)
	bars[1].add_child(caption)
	var hint = Label.new()
	hint.text = "ПРОБІЛ - далі"
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
	hint.add_theme_font_size_override("font_size", 13)
	hint.modulate.a = 0.6
	bars[1].add_child(hint)

func show_end_card(id: String):
	for bar in bars: bar.visible = false
	var good = id == "good"
	var col = GREEN if good else RED
	if good: get_tree().call_group("sfx", "play", "win")
	var dim = ColorRect.new()
	dim.color = Color(0.0, 0.04, 0.02, 0.75) if good else Color(0.08, 0.0, 0.03, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var card = world.make_neon_card(col)
	card.offset_top = -270
	card.offset_bottom = 270
	layer.add_child(card)
	var vbox = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)
	add_text(vbox, "КІНЕЦЬ ГРИ", 18, Color(1.0, 0.8, 0.3))
	add_text(vbox, "ХОРОША КІНЦІВКА" if good else "СУМНА КІНЦІВКА", 36, col)
	add_text(vbox, EPILOGUE[id], 17, Color.WHITE)
	var g = get_node("/root/Global")
	var guards_left = get_tree().get_nodes_in_group("enemies").size() - 1
	add_text(vbox, "Знищено ворогів: %d   |   Гроші: $%d\nВідкрито кінцівок: %d/2" % [world.total_enemies - guards_left, g.money, g.endings.size()], 16, Color(0.75, 0.75, 0.85))
	add_button(vbox, "У ГОЛОВНЕ МЕНЮ", col, func(): get_tree().change_scene_to_file("res://Scenes/menu.tscn"))
	add_button(vbox, "ПЕРЕГРАТИ ФІНАЛ", Color(0.25, 0.85, 1.0), func(): get_tree().reload_current_scene())
	add_button(vbox, "ЗМІНИТИ ВИБІР ПРО МАКСА (РІВЕНЬ 5)", Color(1.0, 0.8, 0.15), func():
		g.current_level = 5
		g.save_game()
		get_tree().reload_current_scene())

func add_text(vbox: VBoxContainer, txt: String, px: int, col: Color):
	var l = Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	vbox.add_child(l)

func add_button(vbox: VBoxContainer, txt: String, col: Color, action: Callable):
	var b = world.make_neon_button(txt, col)
	b.pressed.connect(func():
		get_tree().paused = false
		action.call())
	vbox.add_child(b)
