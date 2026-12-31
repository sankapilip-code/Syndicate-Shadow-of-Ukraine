extends Node

const Sfx = preload("res://Scripts/sfx.gd")
const SAVE_PATH = "user://savegame.save"

var current_level: int = 1
var max_level: int = 1
var money: int = 0
var has_armor: bool = false
var max_saved_with_us: bool = false
var endings: Array = [] # відкриті кінцівки: "good", "sad"

var hoodie_color: Color = Color(0.11, 0.11, 0.14)
var owned_weapons: Array = ["pistol"]
var equipped_weapon: String = "pistol"
var menu_data: Dictionary = {}

func _ready():
	load_game()

func save_game():
	var data = {
		"current_level": current_level,
		"max_level": max_level,
		"money": money,
		"has_armor": has_armor,
		"max_saved_with_us": max_saved_with_us,
		"endings": endings,
		"hoodie_r": hoodie_color.r,
		"hoodie_g": hoodie_color.g,
		"hoodie_b": hoodie_color.b,
		"owned_weapons": owned_weapons,
		"equipped_weapon": equipped_weapon,
		"menu_data": menu_data,
		"sound_on": Sfx.enabled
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
	Sfx.enabled = bool(data.get("sound_on", true))

func add_ending(id: String):
	if not endings.has(id): endings.append(id)
	save_game()

func reset_progress():
	current_level = 1
	max_level = 1
	money = 0
	has_armor = false
	max_saved_with_us = false
	endings = []
	hoodie_color = Color(0.11, 0.11, 0.14)
	owned_weapons = ["pistol"]
	equipped_weapon = "pistol"
	menu_data = {"lang": menu_data.get("lang", "ua")}
	save_game()
