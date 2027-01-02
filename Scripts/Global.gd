extends Node

const Loc = preload("res://Scripts/loc.gd")
const Sfx = preload("res://Scripts/sfx.gd")
const SAVE_PATH = "user://savegame.save"
const DEFAULT_SETTINGS = {
	"lang": "ua", "difficulty": 1, "volume": 8, "music": 5, "fullscreen": false, "vsync": true,
	"fps_limit": 0, "show_fps": false, "shake": true, "numbers": true, "touch_size": 100,
	"minimap": true, "zoom": 100, "bike": true, "weather": true, "street": true, "fpv": true, "nick": "", "last_ip": ""
}

var current_level: int = 1
var max_level: int = 1
var money: int = 0
var has_armor: bool = false
var max_saved_with_us: bool = false
var endings: Array = [] # відкриті кінцівки: "good", "sad"
var best_wave: int = 0 # рекорд нескінченного режиму
var best_boss: int = 0 # скільки раундів пройдено в режимі «Боси»
var best_gun: int = 0 # найшвидша гонка зброї, секунди. 0 - ще не проходив
var skill_xp: int = 0 # досвід за вбивства, у броні росте втричі швидше
const MAX_SKILL = 20
# Сюди вставити запрошення на свій сервер, наприклад "https://discord.gg/xxxxxxx". Поки порожньо, кнопка пише «скоро»
const DISCORD = ""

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
var mode = "" # "" - звичайні хвилі, "bosses", "guns"
var on_foot = false # машину розбито дорогою, на рівень прийшли пішки

# Вбудований шрифт не має ієрогліфів і хангиля: у браузері замість них були б квадратики
const ASIAN_FONT = preload("res://fonts/droid_sans_fallback.woff2")

func _ready():
	var font = ThemeDB.fallback_font
	font.fallbacks = font.fallbacks + [ASIAN_FONT]
	Loc.touch = preload("res://Scripts/touch.gd").enabled()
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
	push_save()
	if fps_label.visible: fps_label.text = "FPS %d" % Engine.get_frames_per_second()

# Гра у фоні (перейшли в Discord чи браузер) не повинна вантажити комп'ютер.
# На рівні кадрів лишаємо більше: в онлайні друзі грають далі
func _notification(what):
	# Кнопка «назад» на телефоні працює як Esc, а не закриває гру
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		for down in [true, false]:
			var e = InputEventKey.new()
			e.keycode = KEY_ESCAPE
			e.physical_keycode = KEY_ESCAPE
			e.pressed = down
			Input.parse_input_event(e)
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

# Запис на диск іде окремим потоком: антивірус перевіряє файл, і гра завмирала на кожній монеті
var to_write = null
var write_task = -1
const BACKUP_PATH = "user://savegame.bak"

func save_game():
	# Копія, щоб гра могла міняти дані, поки попередні ще пишуться
	to_write = save_data().duplicate(true)
	push_save()
	if not is_inside_tree(): finish_save() # гра вже закривається, чекати кадру нікому

func push_save():
	if write_task >= 0:
		if not WorkerThreadPool.is_task_completed(write_task): return
		WorkerThreadPool.wait_for_task_completion(write_task)
		write_task = -1
	if to_write == null: return
	write_task = WorkerThreadPool.add_task(write_save.bind(to_write))
	to_write = null

# Дочекатися, поки все запишеться: перед читанням і виходом
func finish_save():
	while write_task >= 0 or to_write != null:
		if write_task >= 0: WorkerThreadPool.wait_for_task_completion(write_task)
		write_task = -1
		push_save()

func _exit_tree():
	finish_save()

# Дві копії: якщо комп'ютер вимкнеться посеред запису, друга лишиться цілою
static func write_save(data: Dictionary):
	for path in [SAVE_PATH, BACKUP_PATH]:
		var file = FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_var(data)
			file.close()

static func read_save(path: String):
	if not FileAccess.file_exists(path): return null
	var file = FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() < 8: return null
	var data = file.get_var()
	return data if typeof(data) == TYPE_DICTIONARY else null

func save_data() -> Dictionary:
	return {
		"current_level": current_level,
		"max_level": max_level,
		"money": money,
		"has_armor": has_armor,
		"max_saved_with_us": max_saved_with_us,
		"endings": endings,
		"best_wave": best_wave,
		"best_boss": best_boss,
		"best_gun": best_gun,
		"skill_xp": skill_xp,
		"hoodie_r": hoodie_color.r,
		"hoodie_g": hoodie_color.g,
		"hoodie_b": hoodie_color.b,
		"owned_weapons": owned_weapons,
		"equipped_weapon": equipped_weapon,
		"menu_data": menu_data,
		"settings": settings
	}

# Рівень вантажиться довше за кадр. Напис замість завмерлої картинки
var cover: CanvasLayer = null
var opening = 0 # номер останнього запуску: у кімнаті господар може почати рівень знову, поки цей ще вантажиться

# Новий рівень сюжету починається з дороги туди
func drive_to_level():
	race_mode = false
	on_foot = false
	if load("res://Scripts/cars.gd").ON and settings["bike"]: get_tree().change_scene_to_file("res://Scenes/drive.tscn")
	else: open_level()

func open_level():
	opening += 1
	var mine = opening
	if cover: cover.free()
	cover = CanvasLayer.new()
	cover.layer = 110
	var back = ColorRect.new()
	back.color = Color(0.03, 0.03, 0.06)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(back)
	var label = Label.new()
	label.text = Loc.t("loading")
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 30)
	back.add_child(label)
	add_child(cover)
	for i in range(2): await get_tree().process_frame
	if mine != opening: return
	get_tree().change_scene_to_file("res://Scenes/world.tscn")
	for i in range(4): await get_tree().process_frame
	if mine != opening: return
	var fade = cover.create_tween()
	fade.tween_property(back, "modulate:a", 0.0, 0.25)
	fade.tween_callback(close_cover)

func close_cover():
	opening += 1
	if cover: cover.queue_free()
	cover = null

func load_game():
	finish_save()
	var data = read_save(SAVE_PATH)
	if data == null: data = read_save(BACKUP_PATH)
	if data == null: return

	current_level = clamp(int(data.get("current_level", 1)), 1, 20)
	max_level = clamp(int(data.get("max_level", current_level)), current_level, 20)
	money = max(0, int(data.get("money", 0)))
	has_armor = bool(data.get("has_armor", false))
	best_wave = maxi(0, int(data.get("best_wave", 0)))
	best_boss = maxi(0, int(data.get("best_boss", 0)))
	best_gun = maxi(0, int(data.get("best_gun", 0)))
	skill_xp = maxi(0, int(data.get("skill_xp", 0)))
	max_saved_with_us = bool(data.get("max_saved_with_us", false))
	var saved_endings = data.get("endings", [])
	if typeof(saved_endings) == TYPE_ARRAY:
		endings = saved_endings
	# Хто вже пройшов Главу, тому друга частина відкрита одразу
	if max_level == 15 and not endings.is_empty(): max_level = 16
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
	settings["music"] = clampi(settings["music"], 0, 10)
	settings["zoom"] = clampi(settings["zoom"], 80, 140)
	settings["touch_size"] = clampi(settings["touch_size"], 70, 140)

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
	best_boss = 0
	best_gun = 0
	skill_xp = 0
	hoodie_color = Color(0.11, 0.11, 0.14)
	owned_weapons = ["pistol"]
	equipped_weapon = "pistol"
	menu_data = {}
	save_game()
