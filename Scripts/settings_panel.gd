extends VBoxContainer
# Список налаштувань. Однаковий у меню та на паузі.

signal lang_changed

const Loc = preload("res://Scripts/loc.gd")
const Cars = preload("res://Scripts/cars.gd")
const Touch = preload("res://Scripts/touch.gd")
const COL_W = 240.0
const OPTIONS = {
	"difficulty": [0, 1, 2, 3],
	"volume": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
	"music": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
	"zoom": [80, 90, 100, 110, 120, 140],
	"touch_size": [70, 85, 100, 120, 140],
	"fps_limit": [0, 30, 60, 120, 144, 240]
}
const ORDER = ["touch_size", "difficulty", "volume", "music", "zoom", "fullscreen", "vsync", "fps_limit", "show_fps", "minimap", "shake", "numbers", "bike", "fpv", "weather", "street"]
const SLIDERS = ["volume", "music", "zoom", "touch_size"] # там, де проценти: смужка, яку тягнуть

func _ready():
	add_theme_constant_override("separation", 5)
	var g = get_node("/root/Global")
	var pick = OptionButton.new()
	for i in range(Loc.LANGS.size()):
		pick.add_item(Loc.LANG_NAMES[i])
	pick.selected = Loc.LANGS.find(Loc.lang)
	pick.custom_minimum_size = Vector2(COL_W * 2 + 6, 32)
	pick.add_theme_font_size_override("font_size", 14)
	pick.item_selected.connect(func(i):
		g.settings["lang"] = Loc.LANGS[i]
		store()
		lang_changed.emit())
	add_child(pick)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	add_child(grid)
	for key in ORDER:
		if key in ["bike", "fpv"] and not Cars.ON: continue
		if key == "touch_size" and not Touch.enabled(): continue
		if OS.has_feature("web") and key in ["fullscreen", "vsync"]: continue
		if key in SLIDERS:
			grid.add_child(slider(key))
			continue
		var b = Button.new()
		b.custom_minimum_size = Vector2(COL_W, 32)
		b.clip_text = true
		b.pressed.connect(func():
			change(key, 1)
			show_value(b, key))
		# Права кнопка миші гортає назад
		b.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				change(key, -1)
				show_value(b, key))
		show_value(b, key)
		grid.add_child(b)

# Кнопка зі смужкою: натиснув або протягнув - стало стільки, де палець
func slider(key: String) -> Button:
	var b = Button.new()
	b.custom_minimum_size = Vector2(COL_W, 32)
	b.clip_text = true
	b.gui_input.connect(func(event):
		var press = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		var drag = event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT
		var wheel = 0
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP: wheel = 1
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: wheel = -1
		if press or drag: slide(key, (event.position.x - 12.0) / (b.size.x - 24.0))
		elif wheel != 0:
			var list = OPTIONS[key]
			var s = get_node("/root/Global").settings
			slide(key, float(clampi(list.find(s[key]) + wheel, 0, list.size() - 1)) / (list.size() - 1))
		else: return
		b.accept_event()
		show_value(b, key))
	b.draw.connect(func():
		var list = OPTIONS[key]
		var part = float(maxi(0, list.find(get_node("/root/Global").settings[key]))) / (list.size() - 1)
		var track = Rect2(12, b.size.y - 7, b.size.x - 24, 4)
		b.draw_rect(track, Color(0.28, 0.3, 0.38))
		b.draw_rect(Rect2(track.position, Vector2(track.size.x * part, 4)), Color(1.0, 0.78, 0.25))
		b.draw_circle(track.position + Vector2(track.size.x * part, 2), 5.5, Color.WHITE))
	show_value(b, key)
	return b

func slide(key: String, part: float):
	var s = get_node("/root/Global").settings
	var list = OPTIONS[key]
	var value = list[clampi(roundi(part * (list.size() - 1)), 0, list.size() - 1)]
	if value == s[key]: return
	s[key] = value
	store()

func change(key: String, step: int):
	var s = get_node("/root/Global").settings
	if OPTIONS.has(key):
		var list = OPTIONS[key]
		s[key] = list[posmod(list.find(s[key]) + step, list.size())]
	else:
		s[key] = not s[key]
	store()

func store():
	var g = get_node("/root/Global")
	g.apply_settings()
	g.save_game()

func show_value(b: Button, key: String):
	var v = get_node("/root/Global").settings[key]
	var txt = ""
	match key:
		"difficulty": txt = Loc.t("diff%d" % v)
		"volume": txt = "%d%%" % (v * 10)
		"music": txt = "%d%%" % (v * 10) if v > 0 else Loc.t("off")
		"zoom", "touch_size": txt = "%d%%" % v
		"fps_limit": txt = str(v) if v > 0 else Loc.t("no_limit")
		_: txt = Loc.t("on") if v else Loc.t("off")
	b.text = Loc.t("s_" + key) + ": " + txt
	Loc.fit(b, COL_W - 18, 13) # поля скошеної кнопки з'їдають краї
