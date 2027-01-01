extends CanvasLayer
# Пауза на Esc

const Loc = preload("res://Scripts/loc.gd")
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

# Дві сторінки: кнопки паузи або налаштування
func show_page(is_settings: bool):
	for child in center.get_children(): child.queue_free()
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	center.add_child(vbox)
	var title = Label.new()
	title.text = Loc.t("tab_settings" if is_settings else "pause")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	vbox.add_child(title)
	if is_settings:
		var panel = SettingsPanel.new()
		panel.lang_changed.connect(func():
			get_parent().relocalize()
			show_page(true))
		vbox.add_child(panel)
		add_item(vbox, Loc.t("back"), func(): show_page(false))
		return
	add_item(vbox, Loc.t("resume"), toggle)
	var crew = get_parent().crew
	if not crew or crew.is_host(): add_item(vbox, Loc.t("restart"), func():
		if crew:
			var w = get_parent().waves
			crew.net.start_level(get_parent().current_level, w != null, w.mode if w else "")
			return
		get_tree().paused = false
		get_node("/root/Global").open_level())
	add_item(vbox, Loc.t("tab_settings"), func(): show_page(true))
	add_item(vbox, Loc.t("to_menu"), func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://Scenes/menu.tscn"))
	var help = Label.new()
	help.text = Loc.t("help")
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(help)

func add_item(box: VBoxContainer, label: String, action: Callable):
	var b = Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(340, 46)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Loc.fit(b, 340, 18)
	b.pressed.connect(action)
	box.add_child(b)

func toggle():
	# не відкриваємо поверх вікна смерті чи вибору
	if not root.visible and get_tree().paused: return
	var w = get_parent()
	if w.crew and (w.is_dead or w.level_finished): return
	root.visible = not root.visible
	# У спільній грі час не зупиняється: друг же грає далі
	if w.crew:
		if w.has_node("Player"): w.get_node("Player").frozen = root.visible
	else: get_tree().paused = root.visible
	if root.visible: show_page(false)
	elif get_parent().has_node("Player"): get_parent().get_node("Player").apply_zoom()

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		toggle()
