extends CanvasLayer
# Пауза на Esc

const Sfx = preload("res://Scripts/sfx.gd")

var root: Control = null
var sound_btn: Button = null

func _ready():
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = ColorRect.new()
	root.color = Color(0.02, 0.02, 0.07, 0.8)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	center.add_child(vbox)
	var title = Label.new()
	title.text = "ПАУЗА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	vbox.add_child(title)
	add_item(vbox, "ПРОДОВЖИТИ (Esc)", toggle)
	add_item(vbox, "ПОЧАТИ РІВЕНЬ ЗАНОВО", func():
		get_tree().paused = false
		get_tree().reload_current_scene())
	sound_btn = add_item(vbox, "", func():
		Sfx.enabled = not Sfx.enabled
		var g = get_node_or_null("/root/Global")
		if g: g.save_game()
		update_sound_text())
	update_sound_text()
	add_item(vbox, "У МЕНЮ", func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://Scenes/menu.tscn"))
	var help = Label.new()
	help.text = "WASD - рух | ЛКМ - атака | ПКМ - блок | R - перезарядка\n1, 2, 3 - зброя | G - граната | E - вибити двері / підняти"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(help)

func add_item(box: VBoxContainer, label: String, action: Callable) -> Button:
	var b = Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(340, 48)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(action)
	box.add_child(b)
	return b

func update_sound_text():
	sound_btn.text = "ЗВУК: УВІМКНЕНО" if Sfx.enabled else "ЗВУК: ВИМКНЕНО"

func toggle():
	# не відкриваємо поверх вікна смерті чи вибору
	if not root.visible and get_tree().paused: return
	root.visible = not root.visible
	get_tree().paused = root.visible

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		toggle()
