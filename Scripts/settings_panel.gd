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
const ORDER = ["touch_size", "difficulty", "volume", "music", "zoom", "fullscreen", "vsync", "fps_limit", "show_fps", "minimap", "shake", "numbers", "bike"]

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
		if key == "bike" and not Cars.ON: continue
		if key == "touch_size" and not Touch.enabled(): continue
		if OS.has_feature("web") and key in ["fullscreen", "vsync"]: continue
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
