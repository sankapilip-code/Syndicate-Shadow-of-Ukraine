extends Node

const Loc = preload("res://Scripts/loc.gd")
const Sfx = preload("res://Scripts/sfx.gd")
const SAVE_PATH = "user://savegame.save"
const DEFAULT_SETTINGS = {
	"lang": "ua", "difficulty": 1, "volume": 8, "fullscreen": false, "vsync": true,
	"fps_limit": 0, "show_fps": false, "shake": true, "numbers": true,
	"minimap": true, "zoom": 100, "bike": true, "nick": "", "last_ip": ""
}

var current_level: int = 1
var max_level: int = 1
var money: int = 0
var has_armor: bool = false
var max_saved_with_us: bool = false
var endings: Array = [] # відкриті кінцівки: "good", "sad"
var best_wave: int = 0 # рекорд нескінченного режиму
var skill_xp: int = 0 # досвід за вбивства, у броні росте втричі швидше
const MAX_SKILL = 20

var hoodie_color: Color = Color(0.11, 0.11, 0.14)
var owned_weapons: Array = ["pistol"]
var equipped_weapon: String = "pistol"
var menu_data: Dictionary = {}
var settings: Dictionary = DEFAULT_SETTINGS.duplicate()
var fps_label: Label = null
# Лише на час гри, у збереження не потрапляє
var race_mode = false # вільна гонка замість шляху до рівня
var endless = false # нескінченний режим
var endless_map = 4
var on_foot = false # машину розбито дорогою, на рівень прийшли пішки

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer = CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	fps_label = Label.new()
	fps_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	fps_label.position += Vector2(12, -30)
	fps_label.add_theme_constant_override("outline_size", 5)
	fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(fps_label)
	load_game()
	apply_settings()

func _process(_delta):
	if fps_label.visible: fps_label.text = "FPS %d" % Engine.get_frames_per_second()

# Гра у фоні (перейшли в Discord чи браузер) не повинна вантажити комп'ютер.
# На рівні кадрів лишаємо більше: в онлайні друзі грають далі
func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_IN: limit_fps(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT: limit_fps(true)

func limit_fps(away: bool):
	var top = settings["fps_limit"]
	if away:
		var quiet = 60 if get_tree().get_first_node_in_group("player") else 30
		top = quiet if top == 0 else mini(top, quiet)
	Engine.max_fps = top

func apply_settings():
	Loc.lang = settings["lang"]
	fps_label.visible = settings["show_fps"]
	limit_fps(false)
	var volume = settings["volume"] / 10.0
	AudioServer.set_bus_mute(0, volume <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))
	if DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings["vsync"] else DisplayServer.VSYNC_DISABLED)
	var is_full = DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if settings["fullscreen"] != is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)

func save_game():
	var data = {
		"current_level": current_level,
		"max_level": max_level,
		"money": money,
		"has_armor": has_armor,
		"max_saved_with_us": max_saved_with_us,
		"endings": endings,
		"best_wave": best_wave,
		"skill_xp": skill_xp,
		"hoodie_r": hoodie_color.r,
		"hoodie_g": hoodie_color.g,
		"hoodie_b": hoodie_color.b,
		"owned_weapons": owned_weapons,
		"equipped_weapon": equipped_weapon,
		"menu_data": menu_data,
		"settings": settings
	}
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_var(data)
		file.close()

func load_game():
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return
	var data = file.get_var()
	file.close()
	if typeof(data) != TYPE_DICTIONARY:
		return

	current_level = clamp(int(data.get("current_level", 1)), 1, 15)
	max_level = clamp(int(data.get("max_level", current_level)), current_level, 15)
	money = max(0, int(data.get("money", 0)))
	has_armor = bool(data.get("has_armor", false))
	best_wave = maxi(0, int(data.get("best_wave", 0)))
	skill_xp = maxi(0, int(data.get("skill_xp", 0)))
	max_saved_with_us = bool(data.get("max_saved_with_us", false))
	var saved_endings = data.get("endings", [])
	if typeof(saved_endings) == TYPE_ARRAY:
		endings = saved_endings
	hoodie_color = Color(
		float(data.get("hoodie_r", 0.11)),
		float(data.get("hoodie_g", 0.11)),
		float(data.get("hoodie_b", 0.14))
	)
	var saved_w = data.get("owned_weapons", ["pistol"])
	if typeof(saved_w) == TYPE_ARRAY and saved_w.size() > 0:
		owned_weapons = saved_w
	var eq = str(data.get("equipped_weapon", "pistol"))
	if owned_weapons.has(eq):
		equipped_weapon = eq
	var saved_menu = data.get("menu_data", {})
	if typeof(saved_menu) == TYPE_DICTIONARY:
		menu_data = saved_menu
	load_settings(data)

# Беремо лише відомі налаштування правильного типу
func load_settings(data: Dictionary):
	var saved = data.get("settings")
	if typeof(saved) != TYPE_DICTIONARY:
		# Збереження зі старої версії: мова була в меню, а звук окремо
		saved = {"lang": menu_data.get("lang", "ua")}
		if not data.get("sound_on", true): saved["volume"] = 0
	for key in DEFAULT_SETTINGS:
		if typeof(saved.get(key)) == typeof(DEFAULT_SETTINGS[key]): settings[key] = saved[key]
	if not Loc.LANGS.has(settings["lang"]): settings["lang"] = "ua"
	settings["difficulty"] = clampi(settings["difficulty"], 0, 3)
	settings["volume"] = clampi(settings["volume"], 0, 10)
	settings["zoom"] = clampi(settings["zoom"], 80, 140)

func skill_cost(lvl: int) -> int:
	return 150 + 60 * lvl

# [рівень скілу, досвід на цьому рівні, скільки треба до наступного]
func skill() -> Array:
	var lvl = 0
	var left = skill_xp
	while lvl < MAX_SKILL and left >= skill_cost(lvl):
		left -= skill_cost(lvl)
		lvl += 1
	return [lvl, left, skill_cost(lvl)]

# Чи відкрився новий рівень скілу
func add_xp(amount: int) -> bool:
	var before = skill()[0]
	if before >= MAX_SKILL: return false
	skill_xp += amount
	return skill()[0] > before

func add_ending(id: String):
	if not endings.has(id): endings.append(id)
	save_game()

# Налаштування залишаються, стирається лише прогрес
func reset_progress():
	current_level = 1
	max_level = 1
	money = 0
	has_armor = false
	max_saved_with_us = false
	endings = []
	best_wave = 0
	skill_xp = 0
	hoodie_color = Color(0.11, 0.11, 0.14)
	owned_weapons = ["pistol"]
	equipped_weapon = "pistol"
	menu_data = {}
	save_game()
