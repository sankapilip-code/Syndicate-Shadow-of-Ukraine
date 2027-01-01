extends CanvasLayer
# Пауза на Esc

const Loc = preload("res://Scripts/loc.gd")
const Hero = preload("res://Scripts/hero_draw.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const Pet = preload("res://Scripts/pet.gd")
const SettingsPanel = preload("res://Scripts/settings_panel.gd")

var root: Control = null
var center: CenterContainer = null

func _ready():
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = ColorRect.new()
	root.color = Color(0.02, 0.02, 0.07, 0.86)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)
	center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	show_page(false)

# Дві сторінки: пауза з героєм і підсумками забігу або налаштування
func show_page(is_settings: bool):
	for child in root.get_children():
		if child != center: child.queue_free()
	for child in center.get_children(): child.queue_free()
	if is_settings:
		var vbox = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 12)
		center.add_child(vbox)
		var title = Label.new()
		title.text = Loc.t("tab_settings")
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 36)
		vbox.add_child(title)
		var panel = SettingsPanel.new()
		panel.lang_changed.connect(func():
			get_parent().relocalize()
			show_page(true))
		vbox.add_child(panel)
		add_item(vbox, Loc.t("back"), func(): show_page(false))
		return
	var art = Control.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(draw_art.bind(art))
	root.add_child(art)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.position = Vector2(66, 176)
	root.add_child(box)
	add_item(box, Loc.t("resume"), toggle, true)
	var crew = get_parent().get("crew") # у поїздці команди нема
	if not crew or crew.is_host(): add_item(box, Loc.t("restart"), func():
		if crew:
			var w = get_parent().waves
			crew.net.start_level(get_parent().current_level, w != null, w.mode if w else "")
			return
		get_tree().paused = false
		if get_parent().has_method("finish"): get_tree().reload_current_scene() # поїздка чи гонка спочатку
		else: get_node("/root/Global").open_level())
	add_item(box, Loc.t("tab_settings"), func(): show_page(true))
	add_item(box, Loc.t("to_menu"), func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://Scenes/menu.tscn"))
	var help = Label.new()
	help.text = Loc.t("help")
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 14)
	help.modulate.a = 0.75
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	help.offset_left = 470; help.offset_right = -24; help.offset_top = -86; help.offset_bottom = -12
	root.add_child(help)

# Ліва панель із назвою, праворуч Давід із напарником і цифри забігу
func draw_art(art: Control):
	var w = get_parent()
	var p = w.get_node_or_null("Player")
	var size = art.size
	var font = ThemeDB.fallback_font
	art.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(470, 0), Vector2(420, size.y), Vector2(0, size.y)]), Color(0.04, 0.04, 0.08, 0.96))
	art.draw_line(Vector2(470, 0), Vector2(420, size.y), Color(0.88, 0.13, 0.2), 4.0)
	art.draw_line(Vector2(481, 0), Vector2(431, size.y), Color(1.0, 0.71, 0.2, 0.7), 1.5)
	art.draw_string_outline(font, Vector2(66, 108), Loc.t("pause"), HORIZONTAL_ALIGNMENT_LEFT, 360, 56, 10, Color(0.88, 0.13, 0.2, 0.55))
	art.draw_string(font, Vector2(66, 108), Loc.t("pause"), HORIZONTAL_ALIGNMENT_LEFT, 360, 56, Color(1.0, 0.95, 0.88))
	art.draw_rect(Rect2(68, 122, 90, 5), Color(1.0, 0.71, 0.2))
	art.draw_string(font, Vector2(68, 154), w.level_title() if w.has_method("level_title") else "", HORIZONTAL_ALIGNMENT_LEFT, 350, 17, Color(1.0, 0.8, 0.35))
	if p == null: return
	var mid = 470.0 + (size.x - 470.0) * 0.5
	# Світло під героєм
	for i in range(5): art.draw_circle(Vector2(mid - 30, 250), 170.0 - i * 28.0, Color(0.45, 0.65, 1.0, 0.035))
	art.draw_set_transform(Vector2(mid - 30, 372), 0.0, Vector2(1.0, 0.28))
	art.draw_circle(Vector2.ZERO, 120, Color(0, 0, 0, 0.55))
	art.draw_arc(Vector2.ZERO, 120, 0, TAU, 48, Color(1.0, 0.71, 0.2, 0.8), 5.0)
	var g = get_node("/root/Global")
	var look = Hero.make_look(g.menu_data)
	look["armor"] = p.has_armor
	art.draw_set_transform(Vector2(mid - 30, 252), 0.0, Vector2(4.4, 4.4))
	Hero.body(art, look, look["body"], Vector3.ZERO, 0.0, 1.0)
	var sleeve: Color = Hero.sleeve(look)
	art.draw_set_transform(Vector2(mid - 46, 262), 0.22, Vector2(4.1, 4.1))
	Gun.weapon(art, p.current_weapon)
	Gun.hands(art, p.current_weapon, sleeve, look["skin"])
	art.draw_set_transform(Vector2.ZERO)
	var dog := int(g.menu_data.get("pet", 0))
	if dog > 0 and dog < Pet.KINDS.size():
		art.draw_set_transform(Vector2(mid + 130, 330), 0.0, Vector2(3.0, 3.0))
		Pet.draw(art, dog + 2 if g.menu_data.get("pet_armor", false) else dog, -1.0, 0.0, 0.0, false)
		art.draw_set_transform(Vector2.ZERO)
	var left = get_tree().get_nodes_in_group("enemies").size()
	var sec = int(w.level_time)
	var stats = [[Loc.t("res_time"), "%d:%02d" % [sec / 60, sec % 60], Color(0.35, 0.8, 1.0)],
		[Loc.t("enemies"), str(left), Color(1.0, 0.35, 0.4)],
		["HP", "%d / %d" % [p.hp, p.max_hp], Color(0.35, 0.95, 0.5)],
		["$", str(p.money), Color(1.0, 0.75, 0.25)]]
	var cw = minf(150.0, (size.x - 520.0) / 4.0 - 10.0)
	for i in range(4):
		var at = Vector2(mid - (cw + 10.0) * 2.0 + i * (cw + 10.0) + 5.0, 430)
		art.draw_rect(Rect2(at, Vector2(cw, 72)), Color(0.07, 0.07, 0.13, 0.95))
		art.draw_rect(Rect2(at, Vector2(4, 72)), stats[i][2])
		art.draw_string(font, at + Vector2(14, 25), stats[i][0], HORIZONTAL_ALIGNMENT_LEFT, cw - 18, 14, Color(0.7, 0.73, 0.82))
		art.draw_string(font, at + Vector2(14, 57), stats[i][1], HORIZONTAL_ALIGNMENT_LEFT, cw - 18, 24, stats[i][2])

func add_item(box: VBoxContainer, label: String, action: Callable, main: bool = false):
	var b = Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(320, 58 if main else 50)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.62, 0.08, 0.14) if main else Color(0.11, 0.11, 0.19)
		if state == "hover": sb.bg_color = sb.bg_color.lightened(0.14)
		sb.border_color = Color(1.0, 0.71, 0.2) if main else Color(0.42, 0.82, 0.95)
		sb.border_width_left = 5
		sb.skew = Vector2(0.18, 0)
		sb.set_corner_radius_all(3)
		b.add_theme_stylebox_override(state, sb)
	Loc.fit(b, 300, 21 if main else 18)
	b.pressed.connect(action)
	box.add_child(b)

func toggle():
	# не відкриваємо поверх вікна смерті чи вибору
	if not root.visible and get_tree().paused: return
	var w = get_parent()
	var crew = w.get("crew") # у поїздці немає ні команди, ні кінця рівня
	if crew and (w.is_dead or w.level_finished): return
	root.visible = not root.visible
	# У спільній грі час не зупиняється: друг же грає далі
	if crew:
		if w.has_node("Player"): w.get_node("Player").frozen = root.visible
	else: get_tree().paused = root.visible
	if root.visible: show_page(false)
	elif get_parent().has_node("Player"): get_parent().get_node("Player").apply_zoom()

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		toggle()
