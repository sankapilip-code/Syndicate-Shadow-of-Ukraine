extends Control

const LobbyLife = preload("res://Scripts/lobby_life.gd")
const LobbyStreet = preload("res://Scripts/lobby_street.gd")
const Wanted = preload("res://Scripts/wanted.gd")
const Music = preload("res://Scripts/music.gd")
const Season = preload("res://Scripts/season.gd")
const Hero = preload("res://Scripts/hero_draw.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const Sfx = preload("res://Scripts/sfx.gd")
const Cars = preload("res://Scripts/cars.gd")
const Quests = preload("res://Scripts/quests.gd")
const Loc = preload("res://Scripts/loc.gd")
const SettingsPanel = preload("res://Scripts/settings_panel.gd")
var current_tab = "lobby"
var level_lbl: Label = null
var title_lbl: Label = null

var money = 300

var upgrades_lvl = {
	"speed": 1, "reload": 1, "fire_rate": 1, "melee_dmg": 1,
	"max_ammo": 1, "looting": 1, "stamina": 1, "crit": 1,
	"health": 1, "frags": 1, "armor": 0, "reflex": 0, "magnet": 0, "vampire": 0
}

var owned_weapons = {"pistol": true}
var selected_gun = "pistol"
var weapon_shop = [["pistol", 0], ["knuckles", 250], ["bat", 400], ["knife", 550], ["uzi", 1100], ["shotgun", 1800], ["ak47", 2800], ["molotov", 1500], ["sniper", 4200], ["mg", 5500], ["launcher", 7000]]
const GUN_ZOOM = {"pistol": 1.6, "knuckles": 1.7, "uzi": 1.6, "knife": 1.6, "bat": 1.45, "shotgun": 1.35, "ak47": 1.3, "sniper": 1.15, "mg": 1.15, "launcher": 1.35, "molotov": 1.9}
const Waves = preload("res://Scripts/waves.gd")
const Pet = preload("res://Scripts/pet.gd")
const Modes = preload("res://Scripts/modes.gd")
const Goals = preload("res://Scripts/goals.gd")
var mods = {} # прокачка зброї: {зброя: {mag, sil, laser, paint, color}}
const MODS = [["mag", 900], ["sil", 700], ["laser", 600], ["paint", 400]]
var modes: Control = null # відкритий екран вибору режиму
@onready var net = get_node_or_null("/root/Net")

var cars = {} # куплені машини та їхня прокачка
var car_id = "zhuk"
var view_car = 0 # яку машину показує гараж
var quests = {}
var race_best = 0.0

# Декор для бази у Звягелі!
var owned_decor = {"plant": false, "neon": false, "statue": false, "aquarium": false, "chandelier": false,
	"carpet": false, "flag": false, "garland": false, "guns": false, "speakers": false, "arcade": false}
var decor_list = [["plant", 200], ["neon", 450], ["statue", 800], ["aquarium", 1200], ["chandelier", 1600],
	["carpet", 300], ["flag", 500], ["garland", 700], ["guns", 900], ["speakers", 1100], ["arcade", 2000]]

var skin_idx = 0; var mustache_idx = 0; var glasses_idx = 0; var chain_idx = 0
var hoodie_idx = 1; var pants_idx = 1; var legs_idx = 0; var hair_idx = 0; var hat_idx = 0

var owned_hoodies = {0: true, 1: true}; var owned_hats = {0: true}
var owned_glasses = {0: true}; var owned_chains = {0: true}

var hoodie_prices = {0: 0, 1: 0, 2: 350, 3: 650, 4: 950, 5: 1400, 6: 1800, 7: 2200, 8: 2600, 9: 3500, 10: 8000, 11: 150, 12: 150, 13: 500, 14: 900}
var hat_prices = {0: 0, 1: 400, 2: 850, 3: 1500, 4: 600, 5: 1000, 6: 10000, 7: 750}
var glasses_prices = {0: 0, 1: 300, 2: 650, 3: 900, 4: 1200, 5: 500}
var chain_prices = {0: 0, 1: 500, 2: 1200, 3: 900, 4: 3000}

var skin_colors = [Color(0.95, 0.76, 0.62), Color(0.82, 0.58, 0.42), Color(0.36, 0.22, 0.15)]

var coins = []
var dive_timer = 0.0
var vault_open_progress = 0.0
var vault_btn: Button = null # сам сейф і є кнопкою банку
var vault_hover = 0.0
var vault_shake = 0.0
var drip = 0.0 # монети, що сиплються з Давида
var life: Node = null # перехожі, машина, кіт, салюти (lobby_life.gd)
var viewing = false # режим «роздивитися»: без кнопок, камерою керує гравець
var view_at = Vector2(110, -130)
var view_zoom = 1.15
var view_hidden = []
var view_ui: Control = null
var view_drag = -1.0 # скільки протягнули з моменту натискання; -1 - не тягнемо
var touches = {}
var toast_lbl: Label = null
var look_btn: Button = null
var discord_btn: Button = null
const VAULT = Vector2(215, -128)

var bg_node: Node2D = null
var preview_node: Node2D = null
var wanted: Control = null
var tab_container: Control = null
var play_btn: Button = null
var endings_lbl: Label = null
var money_lbl: Label = null
var tab_btns = {}
const Updater = preload("res://Scripts/updater.gd")
const Version = preload("res://Scripts/version.gd")
const GROUPS = {"tasks": ["contracts", "goals"], "gear": ["weapons", "upgrades", "garage"], "hero": ["locker", "partner", "decor"]}
var last_in = {} # група -> яку її вкладку відкривали востаннє
var has_online = false # вкладка є, але без кнопки зліва: у неї заходять через «Режими гри»

var armor_off = false # куплений бронежилет можна зняти
var tips = [] # підказки, які вже показували (world.gd)
const MENU_KEYS = ["tips", "armor_off", "upgrades_lvl", "cars", "car_id", "quests", "race_best", "owned_decor", "skin_idx", "mustache_idx", "glasses_idx", "chain_idx", "hoodie_idx", "pants_idx", "legs_idx", "hair_idx", "hat_idx", "owned_hoodies", "owned_hats", "owned_glasses", "owned_chains", "pet", "owned_pets", "pet_armor", "own_armor", "mods", "gift_day"]

func load_menu():
	var g = get_node_or_null("/root/Global")
	if not g: return
	g.load_game()
	var fresh = upgrades_lvl.duplicate()
	var fresh_decor = owned_decor.duplicate()
	for key in MENU_KEYS:
		if g.menu_data.has(key): set(key, g.menu_data[key])
	upgrades_lvl.merge(fresh) # прокачка, якої ще не було в старому збереженні
	owned_decor.merge(fresh_decor) # і декор теж
	if cars.is_empty(): cars = Cars.from_old_level(int(g.menu_data.get("car_level", 0)))
	if not cars.has(car_id): car_id = "zhuk"
	if not cars.has("zhuk"): cars["zhuk"] = Cars.new_conf()
	view_car = Cars.index(car_id)
	quests = Quests.ready(quests)
	money = g.money
	owned_weapons = {}
	for w in g.owned_weapons: owned_weapons[w] = true
	selected_gun = g.equipped_weapon
	if g.has_armor: upgrades_lvl["armor"] = 1

func save_menu():
	var g = get_node_or_null("/root/Global")
	if not g: return
	var data = {}
	for key in MENU_KEYS: data[key] = get(key)
	for key in ["daily", "stats", "ach", "beaten"]: # їх ведуть goals.gd і world.gd прямо в menu_data
		if g.menu_data.has(key): data[key] = g.menu_data[key]
	g.menu_data = data.duplicate(true)
	g.money = money
	g.owned_weapons = owned_weapons.keys()
	g.equipped_weapon = selected_gun
	g.has_armor = upgrades_lvl["armor"] > 0 and not armor_off
	g.hoodie_color = skin_colors[skin_idx] if hoodie_idx == 0 else Hero.HOODIES[hoodie_idx]
	g.save_game()

var party_node: Node2D = null # уся компанія на вулиці, коли ми в кімнаті
var pet_node: Node2D = null # напарник сидить у сховищі
var party_since = {} # id гравця -> коли з'явився, щоб вистрибував

var pet = 0 # напарник: 0 - без нього
var gift_day = "" # коли востаннє забирали подарунок
var owned_pets = {0: true}
var pet_armor = false # броня зараз на псі
var own_armor = false

const INK = Color(0.045, 0.045, 0.07)
const MOON = Vector2(620, 118)
const PET_SPOT = Vector2(66, 16) # де в сховищі сидить напарник
var pet_hop = 0.0
const RED = Color(0.88, 0.13, 0.2)
const AMBER = Color(1.0, 0.71, 0.2)
const ICE = Color(0.42, 0.82, 0.95)
const CASH = Color(0.36, 0.95, 0.52)
const PANEL_X = 716.0
const PANEL_Y = 92.0
# Куди дивиться камера: [точка сцени, місце на екрані, наближення]. Давід стоїть у точці (0, 0)
const SHOTS = {
	"lobby": [Vector2(0, -60), Vector2(412, 395), 1.0],
	"locker": [Vector2(0, -75), Vector2(500, 350), 1.7],
	"weapons": [Vector2(0, -70), Vector2(500, 370), 1.35],
	"garage": [Vector2(530, -40), Vector2(505, 390), 1.25],
	"contracts": [Vector2(-10, -60), Vector2(450, 395), 1.0],
	"decor": [Vector2(95, -120), Vector2(500, 350), 0.86],
	"upgrades": [Vector2(0, -70), Vector2(500, 370), 1.35],
	"partner": [Vector2(0, -70), Vector2(500, 370), 1.35],
	"goals": [Vector2(-10, -60), Vector2(450, 395), 1.0],
	"online": [Vector2(-10, -60), Vector2(450, 395), 1.0],
	"settings": [Vector2(-10, -60), Vector2(450, 395), 1.0]
}

var skyline: Array = [] # три шари будинків для ефекту глибини
var sky_node: Node2D = null
var rain_node: Node2D = null
var face_tex: Texture2D = null
var live_node: Node2D = null # усе, що рухається; решту сцени малюємо лише після змін
var scene_key = ""
# Сцена з сейфом і золотом складається з сотень фігур. Малюємо її один раз у картинку,
# а щокадру показуємо лише картинку: на телефоні меню інакше гальмувало й гріло його
const ART = Rect2(-780, -345, 1880, 470) # разом з вулицею для режиму «роздивитися»
var art_vp: SubViewport = null
var art: Node2D = null
var art_sprite: Sprite2D = null
var art_k = 0.0
var coin_tex: Texture2D = null
var ui_node: Control = null
var name_lbl: Label = null
var quit_btn: Button = null
var focus = Vector2(0, -60)
var anchor = Vector2(412, 395)
var zoom = 1.0
var clock = 0.0

# Скошена кнопка з кольоровою смугою ліворуч
func slab(bg: Color, edge: Color, skew: float = 0.0) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.border_width_left = 4
	sb.set_corner_radius_all(3)
	sb.skew = Vector2(skew, 0)
	sb.content_margin_left = 16
	sb.content_margin_right = 10
	return sb

func make_theme() -> Theme:
	var th = Theme.new()
	for type in ["Button", "OptionButton"]:
		th.set_stylebox("normal", type, slab(Color(0.11, 0.115, 0.16, 0.94), Color(0.3, 0.32, 0.4)))
		th.set_stylebox("hover", type, slab(Color(0.19, 0.17, 0.2, 0.98), AMBER))
		th.set_stylebox("pressed", type, slab(Color(0.3, 0.09, 0.12), RED))
		var ring = StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = Color(AMBER, 0.8)
		ring.set_border_width_all(1)
		ring.set_corner_radius_all(3)
		th.set_stylebox("focus", type, ring)
		th.set_color("font_color", type, Color(0.9, 0.91, 0.95))
		th.set_color("font_hover_color", type, Color(1.0, 0.9, 0.68))
		th.set_color("font_pressed_color", type, Color.WHITE)
	return th

func make_label(pos: Vector2, area: Vector2, px: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l = Label.new()
	l.position = pos
	l.size = area
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	return l

var redraw_timer = 0.0

func layer(draw_func: Callable) -> Node2D:
	var n = Node2D.new()
	n.draw.connect(draw_func)
	add_child(n)
	return n

func _ready():
	load_menu()
	theme = make_theme()
	coin_tex = make_coin()
	face_tex = make_coin_face()
	add_child(Sfx.new())
	add_child(Music.new())
	sky_node = layer(_on_sky_draw)
	for i in range(3): skyline.append(layer(draw_skyline.bind(i)))
	bg_node = layer(_on_bg_draw)
	art_vp = SubViewport.new()
	art_vp.transparent_bg = true
	art_vp.disable_3d = true
	add_child(art_vp)
	art = Node2D.new()
	art.draw.connect(_on_art_draw)
	art_vp.add_child(art)
	art_sprite = Sprite2D.new()
	art_sprite.centered = false
	art_sprite.position = ART.position
	art_sprite.texture = art_vp.get_texture()
	art_sprite.material = CanvasItemMaterial.new()
	art_sprite.material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	bg_node.add_child(art_sprite) # першим: рухомі речі й Давід лишаються поверх
	live_node = Node2D.new()
	live_node.draw.connect(_on_live_draw)
	bg_node.add_child(live_node)
	preview_node = Node2D.new()
	preview_node.scale = Vector2(2.6, 2.6)
	preview_node.draw.connect(_on_preview_draw)
	bg_node.add_child(preview_node)
	life = LobbyLife.new()
	add_child(life)
	life.setup(self, bg_node)
	life.decorate(art)
	party_node = Node2D.new()
	party_node.draw.connect(_on_party_draw)
	bg_node.add_child(party_node)
	pet_node = Node2D.new()
	pet_node.scale = Vector2(2.1, 2.1)
	pet_node.draw.connect(_on_pet_draw)
	bg_node.add_child(pet_node)
	life.gift_ready = gift_day != today()
	rain_node = layer(_on_rain_draw)
	ui_node = Control.new()
	ui_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_node.draw.connect(_on_ui_draw)
	add_child(ui_node)

	title_lbl = make_label(Vector2(34, 20), Vector2(420, 60), 44, Color(1.0, 0.95, 0.88))
	title_lbl.add_theme_constant_override("shadow_offset_x", 3)
	title_lbl.add_theme_constant_override("shadow_offset_y", 4)
	title_lbl.add_theme_color_override("font_shadow_color", RED)
	name_lbl = make_label(Vector2(38, 76), Vector2(420, 26), 17, AMBER)
	# Для перевірки: сім дотиків по назві гри дають гроші. Прибрати перед справжнім випуском
	title_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	title_lbl.gui_input.connect(_on_title_tap)
	money_lbl = make_label(Vector2(916, 25), Vector2(196, 40), 26, CASH, HORIZONTAL_ALIGNMENT_RIGHT)

	var tabs = ["lobby", "tasks", "gear", "hero", "settings"] # мало кнопок, зате великі
	has_online = net != null and not OS.has_feature("web")
	for i in range(tabs.size()):
		var t = tabs[i]
		tab_btns[t] = nav_button(140 + i * 68, func(): switch_tab(t))
		tab_btns[t].size.y = 58
		add_icon(tab_btns[t], t)
	# У браузері quit() лише зупиняє гру
	if not OS.has_feature("web"):
		quit_btn = nav_button(140 + tabs.size() * 68 + 16, func(): get_tree().quit())

	tab_container = Control.new()
	tab_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	tab_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tab_container)

	level_lbl = make_label(Vector2(762, 516), Vector2(316, 26), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	level_lbl.clip_text = true
	for step in [-1, 1]:
		var arrow = Button.new()
		arrow.text = "<" if step < 0 else ">"
		arrow.position = Vector2(PANEL_X if step < 0 else 1084.0, 512)
		arrow.size = Vector2(40, 34)
		arrow.pressed.connect(func(): change_level(step))
		wire_sound(arrow)
		add_child(arrow)

	play_btn = Button.new()
	play_btn.position = Vector2(PANEL_X + 8, 572)
	play_btn.size = Vector2(392, 58)
	for state in [["normal", RED, AMBER], ["hover", Color(1.0, 0.24, 0.26), Color.WHITE], ["pressed", Color(0.65, 0.07, 0.13), AMBER]]:
		var sb = slab(state[1], state[2], 0.18)
		sb.border_width_left = 9
		sb.shadow_color = Color(RED, 0.4)
		sb.shadow_size = 12
		play_btn.add_theme_stylebox_override(state[0], sb)
	play_btn.add_theme_color_override("font_color", Color.WHITE)
	play_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	play_btn.pressed.connect(_on_play)
	wire_sound(play_btn)
	add_child(play_btn)

	add_extra_buttons()
	if net: net.changed.connect(_on_net_changed)
	if net: net.leave_level()
	add_updater.call_deferred()
	switch_tab("online" if has_online and (net.active or net.error != "") else "lobby")
	fit_screen()
	get_viewport().size_changed.connect(fit_screen)
	move_camera(1.0)

# Меню розкладене на 1152x648. На вищих чи ширших екранах ставимо його по центру
func fit_screen():
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	size = Vector2(1152, 648)
	position = ((get_viewport_rect().size - size) * 0.5).max(Vector2.ZERO).round()

func nav_button(y: float, cb: Callable) -> Button:
	var b = Button.new()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.position = Vector2(34, y)
	b.size = Vector2(226, 39)
	b.pressed.connect(cb)
	wire_sound(b)
	add_child(b)
	# Під курсором кнопка виїжджає трохи вперед. На телефоні курсора нема: палець лишав би її висунутою
	if Loc.touch: return b
	b.mouse_entered.connect(func(): b.create_tween().tween_property(b, "position:x", 44.0, 0.08))
	b.mouse_exited.connect(func(): b.create_tween().tween_property(b, "position:x", 34.0, 0.12))
	return b

# Маленький малюнок праворуч на кнопці вкладки
func add_icon(b: Button, kind: String):
	b.draw.connect(draw_icon.bind(b, kind))

func draw_icon(b: Button, kind: String):
	var c = Vector2(b.size.x - 26, b.size.y * 0.5)
	var col = Color(1.0, 0.82, 0.3, 0.95)
	var dim = Color(0.07, 0.07, 0.11)
	match kind:
		"lobby": # сейф
			b.draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), col)
			b.draw_circle(c, 7.0, dim)
			for i in range(4): b.draw_line(c, c + Vector2.from_angle(i * PI * 0.5 + PI * 0.25) * 6.0, col, 1.8)
		"tasks": # зірка
			var star = PackedVector2Array()
			for i in range(10): star.append(c + Vector2.from_angle(i * TAU / 10.0 - PI * 0.5) * (13.0 if i % 2 == 0 else 5.5))
			b.draw_colored_polygon(star, col)
		"gear": # приціл
			b.draw_arc(c, 9.5, 0, TAU, 24, col, 2.5)
			for i in range(4): b.draw_line(c + Vector2.from_angle(i * PI * 0.5) * 5.0, c + Vector2.from_angle(i * PI * 0.5) * 14.0, col, 2.5)
			b.draw_circle(c, 2.0, col)
		"hero": # людина
			b.draw_circle(c - Vector2(0, 6), 6.0, col)
			b.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 12), c + Vector2(-8, 3), c + Vector2(8, 3), c + Vector2(11, 12)]), col)
		_: # шестерня
			for i in range(8): b.draw_line(c, c + Vector2.from_angle(i * TAU / 8.0) * 13.0, col, 4.5)
			b.draw_circle(c, 9.0, col)
			b.draw_circle(c, 3.8, dim)

func wire_sound(b: Button):
	b.pressed.connect(click_sound.bind(1.0))
	b.mouse_entered.connect(click_sound.bind(0.25))

# Після «В БІЙ!» меню вже може бути поза деревом сцени, тоді get_tree() порожній і гра падала
func click_sound(loudness: float):
	if is_inside_tree(): get_tree().call_group("sfx", "play", "click", loudness)

# Дві маленькі кнопки лобі: роздивитися все довкола та наш Discord
func add_extra_buttons():
	look_btn = small_button(Loc.t("look"), Rect2(716, 27, 188, 36), Color(0.08, 0.12, 0.2), ICE, open_view)
	discord_btn = small_button("DISCORD", Rect2(34, 552, 226, 40), Color(0.28, 0.31, 0.78), Color(0.72, 0.76, 1.0), open_discord)
	toast_lbl = make_label(Vector2(276, 556), Vector2(430, 30), 15, Color(0.85, 0.88, 1.0))
	toast_lbl.modulate.a = 0.0

func small_button(txt: String, area: Rect2, bg: Color, edge: Color, cb: Callable) -> Button:
	var b = Button.new()
	b.text = txt
	b.clip_text = true
	Loc.fit(b, area.size.x - 16, 16)
	b.position = area.position
	b.size = area.size
	for state in [["normal", bg], ["hover", bg.lightened(0.18)], ["pressed", bg.darkened(0.25)]]:
		b.add_theme_stylebox_override(state[0], slab(state[1], edge, 0.12))
	b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	wire_sound(b)
	add_child(b)
	return b

func toast(text: String):
	toast_lbl.text = text
	toast_lbl.modulate.a = 1.0
	create_tween().tween_property(toast_lbl, "modulate:a", 0.0, 0.8).set_delay(2.2)

func open_discord():
	var url: String = get_node("/root/Global").DISCORD
	if url == "": return toast(Loc.t("discord_soon"))
	OS.shell_open(url)

# Подарунок під ялинкою: раз на день трохи грошей
func today() -> String:
	return Time.get_date_string_from_system()

func open_gift():
	if gift_day == today(): return toast(Loc.t("gift_later"))
	gift_day = today()
	var prize = [100, 150, 150, 200, 300].pick_random()
	money += prize
	save_menu()
	money_lbl.text = "$" + str(money)
	life.gift_ready = false
	for i in range(3): life.firework(Vector2(randf_range(-40, 320), randf_range(-430, -340)), i == 0)
	spawn_gold_splash()
	get_tree().call_group("sfx", "play", "win")
	toast(Loc.t("gift_got") % prize)

func open_wanted():
	if is_instance_valid(wanted): return
	wanted = Wanted.new()
	add_child(wanted)
	get_tree().call_group("sfx", "play", "ding")

# --- Режим «роздивитися» ---
func open_view():
	if viewing: return
	close_modes()
	if current_tab != "lobby" and not party_shown(): switch_tab("lobby")
	viewing = true
	view_at = Vector2(110, -130)
	view_zoom = 1.15
	view_drag = -1.0
	touches.clear()
	view_hidden = []
	for child in get_children():
		if child is Control and child.visible:
			child.visible = false
			view_hidden.append(child)
	view_ui = Control.new()
	view_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view_ui)
	var hint = make_label(Vector2(0, 606), Vector2(1152, 30), 15, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	hint.reparent(view_ui)
	hint.text = Loc.t("look_hint")
	create_tween().tween_property(hint, "modulate:a", 0.0, 1.0).set_delay(4.0)
	var back = small_button(Loc.t("look_close"), Rect2(952, 24, 170, 46), Color(0.55, 0.07, 0.13), AMBER, close_view)
	back.reparent(view_ui)

func close_view():
	if not viewing: return
	viewing = false
	view_ui.queue_free()
	view_ui = null
	for child in view_hidden:
		if is_instance_valid(child): child.visible = true
	view_hidden = []

func view_move(by: Vector2):
	view_at = (view_at - by / zoom).clamp(Vector2(-420, -300), Vector2(700, 30))

func view_scale(k: float):
	view_zoom = clampf(view_zoom * k, 0.85, 2.4)

# Натискання повз кнопки: у лобі оживають речі, а під час огляду ще й тягнеться камера
func _gui_input(event):
	if not (current_tab == "lobby" or party_shown() or viewing) or is_instance_valid(modes): return
	if event is InputEventMouseButton:
		if viewing and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP: return view_scale(1.1)
		if viewing and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN: return view_scale(1.0 / 1.1)
		if event.button_index != MOUSE_BUTTON_LEFT: return
		if not viewing:
			if event.pressed: poke(event.position)
			return
		# Під час огляду відрізняємо дотик від протягування
		if event.pressed: view_drag = 0.0
		else:
			if view_drag >= 0.0 and view_drag < 12.0: poke(event.position)
			view_drag = -1.0
	elif viewing and event is InputEventMouseMotion and view_drag >= 0.0:
		view_drag += event.relative.length()
		if touches.size() < 2: view_move(event.relative)
	elif viewing and event is InputEventMagnifyGesture:
		view_scale(event.factor)

# Двома пальцями наближаємо (телефон)
func _input(event):
	if not viewing: return
	if event is InputEventScreenTouch:
		if event.pressed: touches[event.index] = event.position
		else: touches.erase(event.index)
	elif event is InputEventScreenDrag and touches.has(event.index):
		if touches.size() == 2:
			var keys = touches.keys()
			var other: Vector2 = touches[keys[1] if keys[0] == event.index else keys[0]]
			var before: float = touches[event.index].distance_to(other)
			if before > 10.0: view_scale(event.position.distance_to(other) / before)
			view_drag = 100.0
		touches[event.index] = event.position

func poke(screen: Vector2):
	var at = (screen - bg_node.position) / zoom
	if pet > 0 and current_tab == "lobby" and at.distance_to(PET_SPOT + Vector2(0, -24)) < 40.0:
		pet_hop = 0.5
		get_tree().call_group("sfx", "play", "bark")
		return
	if Rect2(LobbyLife.GIFT + Vector2(-26, -52), Vector2(52, 58)).has_point(at): return open_gift()
	if at.distance_to(VAULT) < 95.0: return spawn_gold_splash()
	if LobbyStreet.POSTERS.has_point(at): return open_wanted()
	if screen.distance_to(MOON) < 52.0: return life.santa() # місяць позаду всього, тож перевіряється після речей перед ним
	life.tap(at, preview_node.position, money)

func _unhandled_key_input(event):
	if not event.is_action_pressed("ui_cancel"): return
	if is_instance_valid(wanted): wanted.queue_free()
	elif viewing: close_view()
	elif is_instance_valid(modes): close_modes()
	elif current_tab != "lobby": switch_tab("lobby")

# --- Режими гри ---
func open_modes():
	close_modes()
	save_menu()
	var g = get_node("/root/Global")
	modes = Modes.new()
	modes.look = Hero.make_look(g.menu_data)
	var lvl = Loc.t("level") + " %d/20" % g.current_level
	modes.records = {"story": lvl, "waves": Loc.t("wave_best") % g.best_wave,
		"bosses": Loc.t("wave_best") % g.best_boss,
		"night": Loc.t("wave_best") % int(Goals.stats(g).get("best_night", 0)),
		"defend": Loc.t("wave_best") % int(Goals.stats(g).get("best_defend", 0)),
		"guns": Loc.t("wave_best_time") % clock_text(g.best_gun) if g.best_gun > 0 else Loc.t("no_record")}
	if is_guest():
		for id in ["story", "waves", "bosses", "guns", "night", "defend"]: modes.blocked[id] = Loc.t("m_host")
	if not has_online: modes.blocked["online"] = Loc.t("m_no_web")
	modes.picked.connect(pick_mode)
	add_child(modes)

func close_modes():
	if is_instance_valid(modes): modes.queue_free()
	modes = null

static func clock_text(sec: int) -> String:
	return "%d:%02d" % [sec / 60, sec % 60]

func pick_mode(id: String):
	if modes.blocked.has(id): return deny()
	click_sound(1.0)
	close_modes()
	if id != "online" and in_room(): # у кімнаті режим спершу вибирають, а починає кнопка «В бій»
		if is_guest(): return refuse_guest()
		net.choose_mode(id)
		if current_tab != "online": switch_tab("online")
		return
	match id:
		"story": _on_play()
		"waves": start_endless()
		"online": switch_tab("online")
		_: start_arena(id)

# Боси підряд і гонка зброї на одному з просторих будинків. У кімнаті запускає господар для всіх
func start_arena(mode: String):
	save_menu()
	var g = get_node("/root/Global")
	var map = Waves.MAPS.pick_random()
	if is_guest(): return refuse_guest()
	if in_room(): return net.start_level(map, true, mode)
	g.endless = true
	g.mode = mode
	g.endless_map = map
	g.on_foot = false
	g.open_level()

var secret_taps = 0
var force_until = 0 # друге натискання «В бій» запускає, не чекаючи готовності

func _on_title_tap(event):
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT): return
	secret_taps += 1
	if secret_taps < 7: return
	secret_taps = 0
	money += 100000
	save_menu()
	spawn_gold_splash()
	switch_tab(current_tab)

func update_level_label():
	var g = get_node_or_null("/root/Global")
	var lvl = g.current_level if g else 1
	level_lbl.text = Loc.t("level") + " %d/20: %s" % [lvl, Loc.t("l%d" % lvl)]
	var px = 17
	while px > 11 and ThemeDB.fallback_font.get_string_size(level_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 310: px -= 1
	level_lbl.add_theme_font_size_override("font_size", px)
	ui_node.queue_redraw()

# Вибір серед уже відкритих рівнів
func change_level(step: int):
	var g = get_node_or_null("/root/Global")
	if not g: return
	g.current_level = clampi(g.current_level + step, 1, g.max_level)
	g.save_game()
	update_level_label()

# Два натискання, щоб не стерти прогрес випадково
func add_reset_btn():
	var confirm_txt = Loc.t("reset_sure")
	var b = add_btn(Loc.t("reset"), 628, 452, 486, func(): pass, false)
	b.pressed.connect(func():
		if b.text != confirm_txt:
			b.text = confirm_txt
			b.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
			return
		var g = get_node_or_null("/root/Global")
		if g: g.reset_progress()
		get_tree().reload_current_scene())

# Після першого проходження показує, скільки кінцівок відкрито
func update_endings_label():
	var g = get_node_or_null("/root/Global")
	if not g or g.endings.is_empty(): return
	if not endings_lbl: endings_lbl = make_label(Vector2(38, 102), Vector2(420, 22), 13, ICE)
	endings_lbl.text = Loc.t("endings_done") % g.endings.size()

func gold_height() -> float:
	return clampf(money * 0.04, 0.0, 145.0)

# Скільки монет вилітає за один стрибок: без грошей жодної, далі чим багатший, тим більше
func splash_size() -> int:
	return 0 if money <= 0 else clampi(6 + money / 40, 6, 160)

func spawn_gold_splash():
	if money <= 0: # у порожньому сейфі пірнати нікуди
		vault_shake = 0.5
		return deny()
	dive_timer = 0.7
	get_tree().call_group("sfx", "play", "coin")
	for i in range(splash_size()):
		coins.append({
			"pos": Vector2(randf_range(-65, 65), preview_node.position.y + 35),
			"vel": Vector2(randf_range(-250, 250), randf_range(-350, -150)),
			"life": 1.1
		})

func _on_net_changed():
	label_play()
	if current_tab == "online": switch_tab("online")

# Випадковий просторий будинок, хвилі до першої смерті
func start_endless():
	save_menu()
	var g = get_node("/root/Global")
	var map = Waves.MAPS.pick_random()
	if is_guest(): return refuse_guest()
	if in_room(): return net.start_level(map, true)
	g.endless = true
	g.mode = ""
	g.endless_map = map
	g.on_foot = false
	g.open_level()

# Ми в гостях або ще з'єднуємось: гру запускає господар
func is_guest() -> bool:
	return net != null and (net.connecting or (net.active and not net.is_host()))

func label_play():
	var guest = is_guest() and net.active and not net.connecting
	play_btn.text = Loc.t("ready_on" if net.ready_ids.has(net.my_id()) else "ready_off") if guest else Loc.t("fight_wait" if is_guest() else "fight")
	play_btn.modulate = Color(0.62, 0.62, 0.7) if is_guest() and not guest else (Color(0.55, 1.0, 0.65) if guest and net.ready_ids.has(net.my_id()) else Color.WHITE)
	Loc.fit(play_btn, 380, 30)

func refuse_guest():
	if net.active: net.come_back()
	deny()
	switch_tab("online")

func in_room() -> bool:
	return net != null and net.active

func _on_play():
	save_menu()
	var g = get_node("/root/Global")
	if is_guest():
		if net.active and not net.connecting: # гість каже, що готовий
			net.come_back()
			net.set_ready(not net.ready_ids.has(net.my_id()))
			if current_tab != "online": switch_tab("online")
			return
		return refuse_guest()
	if in_room(): # одразу для всіх, у вибраному режимі
		var waiting = net.players.keys().filter(func(id): return id != 1 and not net.ready_ids.has(id))
		if not waiting.is_empty() and Time.get_ticks_msec() > force_until: # друг ще одягається
			force_until = Time.get_ticks_msec() + 3000
			play_btn.text = Loc.t("ready_wait") % waiting.size()
			Loc.fit(play_btn, 380, 24)
			return deny()
		force_until = 0
		if net.room_mode == "story": return net.start_level(g.current_level, false)
		if net.room_mode == "waves": return start_endless()
		return start_arena(net.room_mode)
	g.endless = false
	g.mode = ""
	g.race_mode = false
	g.on_foot = false
	if Cars.ON and g.settings["bike"]: get_tree().change_scene_to_file("res://Scenes/drive.tscn")
	else: g.open_level()

func start_race():
	save_menu()
	get_node("/root/Global").race_mode = true
	get_tree().change_scene_to_file("res://Scenes/drive.tscn")

func move_camera(part: float):
	var shot = SHOTS[current_tab]
	var up = gold_height() * 0.55 if shot[0].x == 0.0 and shot[2] > 1.0 else 0.0 # Давід стоїть на горі золота
	if viewing: shot = [view_at, Vector2(576, 340), view_zoom]
	focus = focus.lerp(shot[0] - (Vector2.ZERO if viewing else Vector2(0, up)), part)
	anchor = anchor.lerp(shot[1], part)
	zoom = lerpf(zoom, shot[2], part)
	var sway = (get_local_mouse_position() / Vector2(1152, 648) - Vector2(0.5, 0.5)).clampf(-0.5, 0.5)
	bg_node.scale = Vector2(zoom, zoom)
	bg_node.position = anchor - focus * zoom - sway * 14.0
	# Далекі будинки зсуваються менше за ближні
	var street = bg_node.position.y - 24.0 * zoom
	for i in range(3):
		var depth = 0.12 + i * 0.14
		skyline[i].position = Vector2(-(focus.x * zoom + sway.x * 30.0) * depth, street - 430.0 * (1.0 + (zoom - 1.0) * depth))
		skyline[i].scale = Vector2.ONE * (1.0 + (zoom - 1.0) * depth)

func _process(delta):
	clock += delta
	# Двері відчиняються тим ширше, чим більше грошей: без жодної монети сейф зачинений
	var target = clampf(0.2 + money / 2500.0, 0.0, 1.0) if money > 0 else 0.0
	vault_open_progress = lerpf(vault_open_progress, target, minf(1.0, delta * 3.0))
	if absf(vault_open_progress - target) < 0.002: vault_open_progress = target
	vault_shake = maxf(0.0, vault_shake - delta)
	if is_instance_valid(vault_btn):
		vault_btn.position = bg_node.position + VAULT * zoom - vault_btn.size * 0.5
		vault_hover = move_toward(vault_hover, 1.0 if vault_btn.is_hovered() else 0.0, delta * 5.0)
	if money > 0: # золото сиплеться з Давида, що багатший, то густіше
		drip += delta * clampf(money / 900.0, 0.4, 14.0)
		while drip >= 1.0:
			drip -= 1.0
			coins.append({"pos": preview_node.position + Vector2(randf_range(-30, 30), randf_range(-40, 30)), "vel": Vector2(randf_range(-60, 60), randf_range(-90, 20)), "life": 0.7})
	if vault_open_progress > 0.85 and randf() < delta * 15.0:
		coins.append({"pos": Vector2(215 + randf_range(-45, 45), -130), "vel": Vector2(randf_range(-40, 40), randf_range(20, 80)), "life": 0.6})
	preview_node.position = Vector2(0, -67.0 - gold_height() * 0.55)
	preview_node.rotation = 0.0
	if dive_timer > 0:
		dive_timer -= delta
		preview_node.position.y -= absf(sin(dive_timer * 12.0)) * 55.0
		preview_node.rotation = sin(dive_timer * 18.0) * 0.25
	for i in range(coins.size() - 1, -1, -1):
		coins[i]["vel"].y += 680.0 * delta
		coins[i]["pos"] += coins[i]["vel"] * delta
		coins[i]["life"] -= delta
		if coins[i]["life"] <= 0: coins.remove_at(i)
	move_camera(minf(1.0, delta * (14.0 if viewing else 6.0)))
	preview_node.visible = not party_shown()
	life.car.visible = current_tab != "garage" # у гаражі видно тільки свою машину
	life.update(delta, bg_node)
	pet_hop = maxf(0.0, pet_hop - delta)
	pet_node.visible = current_tab == "lobby" and pet > 0
	pet_node.position = PET_SPOT + Vector2(0, -28.0 - (sin(pet_hop / 0.5 * PI) * 26.0 if pet_hop > 0.0 else 0.0))
	if life.hop > 0.0: preview_node.position.y -= sin(life.hop / 0.45 * PI) * 22.0
	look_btn.visible = (current_tab == "lobby" or party_shown()) and not viewing
	discord_btn.visible = (current_tab == "lobby" or party_shown()) and not viewing
	# Дощ і блиск оновлюємо 60 разів на секунду, хоч би скільки було кадрів
	redraw_timer -= delta
	if redraw_timer <= 0.0:
		redraw_timer = maxf(0.0, redraw_timer + 1.0 / 60.0)
		preview_node.queue_redraw()
		party_node.queue_redraw()
		pet_node.queue_redraw()
		live_node.queue_redraw()
		rain_node.queue_redraw()
		life.redraw()
	var key = "%d %d %.3f %s %s" % [money, view_car, vault_open_progress, owned_decor, cars]
	if key != scene_key:
		scene_key = key
		bg_node.queue_redraw()
		art_k = 0.0
	sharpen()

# Картинка має бути такою ж чіткою, як екран: перемальовуємо, коли камера наблизилась чи вікно змінилось
func sharpen():
	var k = clampf(ceilf(get_viewport().get_final_transform().get_scale().x * zoom * 4.0) / 4.0, 1.0, 2.0) # ширше 4096 пікселів старі телефони не тягнуть
	if k == art_k: return
	art_k = k
	art_vp.size = Vector2i(ART.size * k)
	art_sprite.scale = Vector2.ONE / k
	art.scale = Vector2.ONE * k
	art.position = -ART.position * k
	art.queue_redraw()
	art_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _on_art_draw():
	var real = bg_node # усі функції малюють у bg_node, тож на час малювання підставляємо картинку
	bg_node = art
	var gold = Color(1.0, 0.82, 0.24)
	draw_building(gold)
	draw_lamp()
	draw_wall_decor(gold)
	draw_gold(gold)
	draw_decor(gold)
	var shown = Cars.LIST[view_car]["id"]
	if Cars.ON: Cars.side(bg_node, Vector2(472, -2), shown, cars.get(shown, {}))
	bg_node = real

# Стики бордюру, крихти асфальту, колії, люк і сніг уздовж краю
func road_details():
	for x in range(-1500, 2500, 46): bg_node.draw_line(Vector2(x, 34), Vector2(x - 4, 43), Color(0.14, 0.14, 0.18), 1.6)
	for i in range(520):
		var p = Vector2(-1100 + (i * 397) % 2900, 48 + (i * 113) % 210)
		bg_node.draw_rect(Rect2(p, Vector2(2.0 + i % 3, 1.5)), Color(1, 1, 1, 0.05 + (i % 4) * 0.015) if i % 3 else Color(0, 0, 0, 0.3))
	for y in [128.0, 178.0]: bg_node.draw_rect(Rect2(-1500, y, 4000, 13), Color(0, 0, 0, 0.16))
	for x in [-520.0, 610.0]:
		bg_node.draw_set_transform(Vector2(x, 150), 0.0, Vector2(1.0, 0.3))
		bg_node.draw_circle(Vector2.ZERO, 34.0, Color(0.2, 0.2, 0.25))
		bg_node.draw_circle(Vector2.ZERO, 28.0, Color(0.1, 0.1, 0.13))
		for k in range(-2, 3): bg_node.draw_line(Vector2(-24, k * 9), Vector2(24, k * 9), Color(0.22, 0.22, 0.27), 3.0)
		bg_node.draw_set_transform(Vector2.ZERO)
	if Season.current() != "winter": return
	var bank = PackedVector2Array([Vector2(-1500, 45)])
	for x in range(-1500, 2501, 12): bank.append(Vector2(x, 43.0 + sin(x * 0.07) * 1.8 + sin(x * 0.023) * 2.2 + 4.0))
	bank.append(Vector2(2500, 45))
	for x in range(2500, -1501, -40): bank.append(Vector2(x, 42))
	bg_node.draw_polyline(bank.slice(1, bank.size() - 64), Color(0.75, 0.8, 0.94, 0.9), 5.0)

# --- Сцена ---
func _on_sky_draw():
	var top = Color(0.02, 0.03, 0.07)
	var low = Color(0.24, 0.13, 0.17)
	sky_node.draw_rect(Rect2(-900, -2000, 3600, 1501), top) # коли дивляться високо вгору
	sky_node.draw_polygon(PackedVector2Array([Vector2(-900, -500), Vector2(2700, -500), Vector2(2700, 560), Vector2(-900, 560)]), PackedColorArray([top, top, low, low]))
	sky_node.draw_rect(Rect2(-900, 559, 3600, 1000), low) # і нижче: небо не масштабується разом з камерою
	for i in range(170):
		sky_node.draw_rect(Rect2((i * 157) % 2100 - 450, (i * 71) % 640 - 340, 1.4 + (i % 3) * 0.7, 1.4 + (i % 3) * 0.7), Color(0.85, 0.92, 1.0, 0.25 + (i % 5) * 0.1))
	var moon = MOON
	for i in range(6): sky_node.draw_circle(moon, 150 - i * 20, Color(0.75, 0.85, 1.0, 0.022))
	sky_node.draw_circle(moon, 44, Color(0.93, 0.93, 0.86))
	for c in [[-14, -10, 9], [12, 6, 12], [-8, 18, 6], [18, -18, 5]]:
		sky_node.draw_circle(moon + Vector2(c[0], c[1]), c[2], Color(0.8, 0.81, 0.77))

# Нижній край шару лежить на y = 430
func draw_skyline(i: int):
	var n = skyline[i]
	var walls = [Color(0.1, 0.09, 0.14), Color(0.07, 0.068, 0.105), Color(0.045, 0.045, 0.072)][i]
	var x = -900
	var k = i * 17 + 3
	while x < 1900:
		k += 1
		var w = [70, 86, 104][i] + (k * 37) % 48
		var h = [250, 185, 110][i] + (k * 83) % [130, 120, 90][i]
		n.draw_rect(Rect2(x, 430 - h, w, h + 60), walls)
		if k % 3 == 0:
			n.draw_line(Vector2(x + w * 0.5, 430 - h), Vector2(x + w * 0.5, 402 - h), walls, 3.0)
			n.draw_circle(Vector2(x + w * 0.5, 401 - h), 2.2, Color(1.0, 0.25, 0.2))
		elif k % 3 == 1:
			n.draw_rect(Rect2(x + 12, 416 - h, 24, 16), walls)
		for wy in range(430 - h + 14, 424, 19):
			for wx in range(x + 9, x + w - 12, 15):
				var roll = (wx * 13 + wy * 7 + k * 31) % 17
				if roll < 4:
					n.draw_rect(Rect2(wx, wy, 7, 9), Color(ICE if roll == 0 else Color(1.0, 0.74, 0.36), [0.22, 0.36, 0.6][i]))
		x += w + [4, 12, 34][i]
	n.draw_rect(Rect2(-1200, 430, 3600, 900), Color(0.045, 0.045, 0.072))

func _on_rain_draw():
	var season = Season.current()
	var weather: bool = get_node("/root/Global").settings["weather"]
	var whole = Rect2(-position, get_viewport_rect().size).grow(30)
	if season == "winter":
		rain_node.draw_set_transform(bg_node.position, 0.0, bg_node.scale)
		if current_tab == "lobby": Season.fir(rain_node, Vector2(152, 36), 0.62, clock)
		rain_node.draw_set_transform(Vector2.ZERO)
	if not weather: return
	if season == "winter":
		return Season.fall(rain_node, season, whole, clock, int(whole.get_area() / 5200.0))
	if season == "autumn": Season.fall(rain_node, season, whole, clock, 26)
	elif season == "spring": Season.fall(rain_node, season, whole, clock, 40)
	var pts = PackedVector2Array()
	var area = Rect2(-position, get_viewport_rect().size).grow(30)
	for i in range(int(area.get_area() / 7500.0)):
		var speed = 720.0 + (i * 53) % 380
		var y = fposmod(i * 97.0 + clock * speed, area.size.y)
		var p = area.position + Vector2(fposmod(i * 173.0 - y * 0.16, area.size.x), y)
		pts.append(p)
		pts.append(p + Vector2(-3.2, 20.0))
	rain_node.draw_multiline(pts, Color(0.72, 0.84, 1.0, 0.17), 1.2)

func _on_bg_draw():
	var gold = Color(1.0, 0.82, 0.24)
	# Тротуар і мокра дорога
	bg_node.draw_rect(Rect2(-1500, -26, 4000, 60), Color(0.15, 0.15, 0.185))
	for x in range(-1500, 2500, 74): bg_node.draw_line(Vector2(x, -26), Vector2(x - 26, 34), Color(0.09, 0.09, 0.12), 2.0)
	bg_node.draw_rect(Rect2(-1500, 34, 4000, 9), Color(0.27, 0.27, 0.32))
	bg_node.draw_rect(Rect2(-1500, 43, 4000, 700), Color(0.075, 0.077, 0.1))
	road_details() # після асфальту, інакше він усе це зафарбує
	for x in range(-1500, 2500, 170): bg_node.draw_rect(Rect2(x, 126, 92, 8), Color(0.72, 0.66, 0.42, 0.5))
	draw_puddles(gold)

func _on_live_draw():
	var gold = Color(1.0, 0.82, 0.24)
	var flick = 0.5 + 0.5 * sin(clock * 9.0) * sin(clock * 2.3)
	live_node.draw_circle(Vector2(-55, -286), 26, Color(1.0, 0.83, 0.5, 0.1 * flick))
	for i in range(9): # краплі в калюжах
		var t = fposmod(clock * 1.3 + i * 0.37, 1.0)
		live_node.draw_set_transform(Vector2(-90 + (i * 83) % 700, 76 + (i * 29) % 20), 0.0, Vector2(1.0, 0.35))
		live_node.draw_arc(Vector2.ZERO, 3.0 + t * 12.0, 0, TAU, 18, Color(0.75, 0.87, 1.0, 0.32 * (1.0 - t)), 1.3)
	live_node.draw_set_transform(Vector2.ZERO)
	if money > 0:
		for i in range(4): # блиск золота
			var t = fposmod(clock * 0.7 + i * 0.29, 1.0)
			var at = Vector2(-62 + i * 41, -8 - gold_height() * 0.3 + (i % 2) * 8)
			var r = sin(t * PI) * 7.0
			live_node.draw_line(at - Vector2(r, 0), at + Vector2(r, 0), Color(1, 1, 0.9, 0.9), 1.3)
			live_node.draw_line(at - Vector2(0, r), at + Vector2(0, r), Color(1, 1, 0.9, 0.9), 1.3)
	if owned_decor["flag"]: draw_flag()
	if owned_decor["neon"]: draw_neon()
	if owned_decor["aquarium"]: draw_fish()
	if current_tab == "lobby":
		draw_vault_plate()
		life.draw_phrase(live_node, preview_node.position + Vector2(0, -78))
	for c in coins:
		# Монета крутиться в польоті
		var w = 16.0 * (0.3 + 0.7 * absf(cos(clock * 7.0 + c["vel"].x)))
		live_node.draw_texture_rect(face_tex, Rect2(c["pos"] - Vector2(w * 0.5, 8), Vector2(w, 16)), false)

# Підказка на сейфі замість великої кнопки: сяйво по колу й маленька табличка
func draw_vault_plate():
	var rich = money > 0
	var pulse = 0.5 + 0.5 * sin(clock * 3.0)
	var glow = (0.18 + 0.2 * pulse) if rich else 0.0
	glow += vault_hover * 0.45
	for i in range(3):
		live_node.draw_arc(VAULT, 94.0 + i * 4.0, 0, TAU, 64, Color(1.0, 0.83, 0.3, glow / (i + 1.5)), 3.0)
	if rich:
		for i in range(3): # вогники бігають по кільцю
			var at = VAULT + Vector2.from_angle(clock * 0.9 + i * TAU / 3.0) * 95.0
			live_node.draw_circle(at, 5.0, Color(1.0, 0.85, 0.35, 0.28))
			live_node.draw_circle(at, 2.0, Color(1.0, 0.97, 0.8))
	var shake = sin(clock * 60.0) * 7.0 * vault_shake
	var grow = 1.0 + vault_hover * 0.08
	var plate = Rect2(VAULT + Vector2(-82 * grow + shake, -108), Vector2(164, 30) * grow) # нижче неонової вивіски
	live_node.draw_rect(plate.grow(2), Color(0.05, 0.04, 0.03, 0.9))
	live_node.draw_rect(plate, Color(0.24, 0.17, 0.05) if rich else Color(0.13, 0.14, 0.17))
	live_node.draw_rect(plate, Color(1.0, 0.83, 0.3, 0.6 + 0.4 * vault_hover) if rich else Color(0.45, 0.47, 0.55), false, 2.0)
	var txt = Loc.t("bank_dive" if rich else "bank_empty")
	var f = ThemeDB.fallback_font
	var px = 16
	while px > 9 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > plate.size.x - 10: px -= 1
	live_node.draw_string(f, plate.position + Vector2(0, plate.size.y * 0.5 + px * 0.36), txt, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, px, Color(1.0, 0.92, 0.6) if rich else Color(0.7, 0.72, 0.8))

# Прапор майорить: хвиля біжить від щогли, складки темніші, по краю обшивка
func draw_flag():
	var cols = 16
	var at = func(i: int, h: float) -> Vector2:
		var k = float(i) / cols
		return Vector2(-260 + k * 104.0, -246 + h + sin(k * 8.0 - clock * 4.2) * 8.0 * k + k * k * 5.0)
	for half in [[0.0, Color(0.05, 0.38, 0.82)], [30.0, Color(1.0, 0.84, 0.08)]]:
		for i in range(cols):
			var light = cos((i + 0.5) / cols * 8.0 - clock * 4.2) * 0.16 * (float(i) / cols)
			var col: Color = half[1].lightened(light) if light > 0.0 else half[1].darkened(-light)
			live_node.draw_colored_polygon(PackedVector2Array([at.call(i, half[0]), at.call(i + 1, half[0]), at.call(i + 1, half[0] + 30.5), at.call(i, half[0] + 30.5)]), col)
	var edge = PackedVector2Array()
	for i in range(cols + 1): edge.append(at.call(i, 0.0))
	for i in range(cols, -1, -1): edge.append(at.call(i, 60.5))
	live_node.draw_polyline(edge, INK, 1.6)

func draw_neon():
	var on = 1.0 if fposmod(clock + 2.0, 5.0) > 0.16 else 0.35
	for i in range(4): live_node.draw_rect(Rect2(120, -288, 190, 46).grow(4 + i * 5), Color(0.2, 0.9, 1.0, 0.045 * on))
	live_node.draw_rect(Rect2(120, -288, 190, 46), INK)
	live_node.draw_rect(Rect2(124, -284, 182, 38), Color(0.3, 0.95, 1.0, on), false, 2.5)
	var f = ThemeDB.fallback_font
	live_node.draw_string_outline(f, Vector2(120, -255), "ZVYAGEL", HORIZONTAL_ALIGNMENT_CENTER, 190, 28, 9, Color(1.0, 0.2, 0.4, 0.3 * on))
	live_node.draw_string(f, Vector2(120, -255), "ZVYAGEL", HORIZONTAL_ALIGNMENT_CENTER, 190, 28, Color(1.0, 0.55, 0.65, on))

func draw_fish():
	for i in range(4): # водорості
		var px = 272.0 + i * 25
		live_node.draw_polyline(PackedVector2Array([Vector2(px, -14), Vector2(px + sin(clock * 2.0 + i) * 4.0, -26), Vector2(px + sin(clock * 2.0 + i + 1.0) * 6.0, -37)]), Color(0.2, 0.75, 0.4), 3.0)
	for i in range(3):
		var phase = clock * (0.6 + i * 0.2) + i * 2.0
		var dir = signf(cos(phase))
		var p = Vector2(310.0 + sin(phase) * 34.0, -46 + i * 10)
		var fish = [Color(1.0, 0.5, 0.15), Color(1.0, 0.85, 0.25), Color(1.0, 0.35, 0.5)][i]
		live_node.draw_colored_polygon(PackedVector2Array([p + Vector2(dir * 7, 0), p + Vector2(0, -4), p - Vector2(dir * 6, 0), p + Vector2(0, 4)]), fish)
		live_node.draw_colored_polygon(PackedVector2Array([p - Vector2(dir * 4, 0), p - Vector2(dir * 11, 4), p - Vector2(dir * 11, -4)]), fish)

# Цегляне сховище: сейф, дах, труби, графіті
func draw_building(gold: Color):
	var b = Rect2(75, -300, 285, 274)
	bg_node.draw_rect(b, Color(0.23, 0.12, 0.115))
	for row in range(18):
		var y = b.position.y + row * 15.2
		bg_node.draw_line(Vector2(75, y), Vector2(360, y), Color(0.14, 0.075, 0.075), 1.6)
		for col in range(9):
			var x = 75 + col * 34 + (17 if row % 2 else 0)
			if x > 76 and x < 360: bg_node.draw_line(Vector2(x, y), Vector2(x, y + 15.2), Color(0.14, 0.075, 0.075), 1.4)
			if (row * 7 + col * 5) % 11 == 0 and x < 326: bg_node.draw_rect(Rect2(x + 1, y + 1, 31, 13), Color(0.31, 0.165, 0.15))
	bg_node.draw_rect(Rect2(66, -312, 303, 16), Color(0.11, 0.11, 0.14))
	bg_node.draw_rect(Rect2(66, -312, 303, 4), Color(0.25, 0.26, 0.31))
	bg_node.draw_rect(Rect2(75, -44, 285, 18), Color(0.12, 0.12, 0.15))
	bg_node.draw_line(Vector2(348, -296), Vector2(348, -26), Color(0.09, 0.1, 0.12), 9.0)
	bg_node.draw_line(Vector2(346, -296), Vector2(346, -26), Color(0.32, 0.35, 0.4), 2.5)
	for y in [-250, -160, -70]: Gun.part(bg_node, 341, y, 14, 5, Color(0.24, 0.26, 0.31))
	for i in range(46): # вищерблена й закопчена цегла
		var at = Vector2(82 + (i * 97) % 262, -290 + (i * 61) % 240)
		bg_node.draw_line(at, at + Vector2(7 + i % 9, 0), Color(0.42, 0.24, 0.21, 0.55) if i % 2 else Color(0.09, 0.05, 0.05, 0.5), 1.4)
	for path in [[Vector2(84, -262), Vector2(96, -244), Vector2(91, -228), Vector2(104, -212)], [Vector2(326, -92), Vector2(314, -78), Vector2(320, -62), Vector2(309, -46)]]:
		bg_node.draw_polyline(PackedVector2Array(path), Color(0.06, 0.03, 0.03), 2.2)
	# Камера спостереження
	bg_node.draw_line(Vector2(80, -286), Vector2(92, -278), INK, 5.0)
	Gun.part(bg_node, 88, -284, 24, 11, Color(0.62, 0.65, 0.71))
	Gun.part(bg_node, 112, -282, 5, 7, Color(0.12, 0.13, 0.17))
	bg_node.draw_circle(Vector2(93, -276), 1.8, RED)
	# Сейф
	var c = Vector2(215, -128)
	bg_node.draw_circle(c, 91, Color(0.09, 0.09, 0.12))
	bg_node.draw_circle(c, 80, Color(0.17, 0.12, 0.05))
	if vault_open_progress > 0.05:
		bg_node.draw_circle(c, 78, Color(1.0, 0.8, 0.3, 0.3 * vault_open_progress))
		draw_treasure(c, gold)
	# Рама: шліфована сталь, болти й отвори під засуви
	bg_node.draw_arc(c, 85, 0, TAU, 64, Color(0.36, 0.39, 0.46), 11.0)
	bg_node.draw_arc(c, 88.5, 0, TAU, 64, Color(0.6, 0.64, 0.72), 2.0)
	bg_node.draw_arc(c, 80.5, 0, TAU, 64, Color(0.16, 0.17, 0.21), 2.5)
	bg_node.draw_arc(c, 85, PI * 1.1, PI * 1.6, 24, Color(0.72, 0.76, 0.84, 0.7), 3.0)
	for i in range(24):
		var at = c + Vector2.from_angle(i * TAU / 24.0) * 85
		bg_node.draw_circle(at, 3.0, Color(0.12, 0.13, 0.16))
		bg_node.draw_circle(at - Vector2(0.6, 0.6), 2.0, Color(0.55, 0.58, 0.66))
		bg_node.draw_line(at - Vector2(1.4, 0), at + Vector2(1.4, 0), Color(0.16, 0.17, 0.2), 0.8)
	# Двері відкочуються вбік
	var door = c - Vector2(vault_open_progress * 118.0, 0)
	var turn = vault_open_progress * -1.6
	bg_node.draw_circle(door, 79, Color(0.05, 0.05, 0.07))
	bg_node.draw_circle(door, 76, Color(0.3, 0.33, 0.39))
	for i in range(48): # насічка по краю
		var d = Vector2.from_angle(i * TAU / 48.0 + turn)
		bg_node.draw_line(door + d * 73, door + d * 78, Color(0.17, 0.19, 0.23), 2.2)
	bg_node.draw_arc(door, 71, PI * 1.05, PI * 1.7, 24, Color(0.56, 0.6, 0.68), 4.0)
	bg_node.draw_circle(door, 60, Color(0.22, 0.245, 0.29))
	for i in range(5): bg_node.draw_arc(door, 56 - i * 7.5, 0, TAU, 48, Color(0.31, 0.34, 0.4, 0.55), 1.2) # коло шліфування
	for i in range(16):
		var at = door + Vector2.from_angle(i * TAU / 16.0 + 0.2 + turn) * 66
		bg_node.draw_circle(at, 2.8, Color(0.1, 0.11, 0.14))
		bg_node.draw_circle(at - Vector2(0.6, 0.6), 1.8, Color(0.62, 0.66, 0.74))
	for i in range(9): # подряпини
		var at = door + Vector2.from_angle(i * 2.1 + turn) * (24 + (i * 13) % 28)
		bg_node.draw_line(at, at + Vector2(9, -4).rotated(i * 0.7), Color(0.6, 0.65, 0.73, 0.4), 1.0)
	bg_node.draw_arc(door, 60, 0, TAU, 40, Color(0.11, 0.12, 0.15), 3.0)
	for i in range(8): # засуви
		var d = Vector2.from_angle(i * TAU / 8.0 + turn)
		bg_node.draw_line(door + d * 49, door + d * 72, Color(0.1, 0.11, 0.14), 11.0)
		bg_node.draw_line(door + d * 50, door + d * 71, Color(0.62, 0.66, 0.73), 7.0)
		bg_node.draw_line(door + d * 51 + d.orthogonal() * 1.8, door + d * 70 + d.orthogonal() * 1.8, Color(0.88, 0.92, 0.98), 1.6)
		bg_node.draw_line(door + d * 58 - d.orthogonal() * 3.4, door + d * 58 + d.orthogonal() * 3.4, Color(0.3, 0.32, 0.38), 1.6)
	for i in range(40): # кодовий диск навколо штурвала
		var d = Vector2.from_angle(i * TAU / 40.0 + turn * 2.0)
		bg_node.draw_line(door + d * (17.0 if i % 5 else 15.0), door + d * 20, Color(0.88, 0.9, 0.95), 1.0)
	for i in range(3): # штурвал
		var d = Vector2.from_angle(i * PI / 3.0 + turn * 2.0)
		bg_node.draw_line(door - d * 36, door + d * 36, Color(0.09, 0.07, 0.03), 8.0)
		bg_node.draw_line(door - d * 35, door + d * 35, gold.darkened(0.12), 4.5)
		bg_node.draw_line(door - d * 33 + d.orthogonal(), door + d * 33 + d.orthogonal(), Color(1.0, 0.95, 0.65, 0.8), 1.2)
		for s in [-1.0, 1.0]:
			bg_node.draw_circle(door + d * 36 * s, 6.2, Color(0.09, 0.07, 0.03))
			bg_node.draw_circle(door + d * 36 * s, 5.0, gold)
			bg_node.draw_circle(door + d * 36 * s - Vector2(1.5, 1.5), 1.6, Color(1.0, 0.97, 0.75))
	bg_node.draw_circle(door, 13, Color(0.09, 0.07, 0.03))
	bg_node.draw_circle(door, 10.5, gold)
	bg_node.draw_circle(door - Vector2(3, 3), 3.5, Color(1.0, 0.95, 0.7))

func draw_ingot(at: Vector2, w: float, gold: Color):
	Gun.shape(bg_node, PackedVector2Array([at + Vector2(-w * 0.5, 0), at + Vector2(-w * 0.38, -8), at + Vector2(w * 0.38, -8), at + Vector2(w * 0.5, 0)]), gold.darkened(0.12))
	bg_node.draw_line(at + Vector2(-w * 0.36, -7), at + Vector2(w * 0.36, -7), Color(1.0, 0.96, 0.7), 1.6)
	bg_node.draw_rect(Rect2(at + Vector2(-w * 0.2, -5), Vector2(w * 0.4, 2.8)), gold.darkened(0.35), false, 0.8)

func draw_cash(at: Vector2, w: float):
	Gun.part(bg_node, at.x - w * 0.5, at.y - 7, w, 7, Color(0.17, 0.55, 0.28))
	bg_node.draw_line(at + Vector2(-w * 0.5, -2), at + Vector2(w * 0.5, -2), Color(0.75, 0.92, 0.75, 0.6), 0.8)
	bg_node.draw_rect(Rect2(at.x - 3, at.y - 7, 6, 7), Color(0.95, 0.9, 0.72))

func draw_gem(at: Vector2, k: float, col: Color):
	var pts = PackedVector2Array([at + Vector2(-6, -7) * k, at + Vector2(-3.4, -10) * k, at + Vector2(3.4, -10) * k, at + Vector2(6, -7) * k, at])
	Gun.shape(bg_node, pts, col)
	bg_node.draw_colored_polygon(PackedVector2Array([pts[1], pts[2], at + Vector2(1.6, -7) * k, at + Vector2(-1.6, -7) * k]), col.lightened(0.55))
	bg_node.draw_line(at + Vector2(-1.6, -7) * k, at, col.lightened(0.35), 0.9)
	bg_node.draw_line(pts[0], pts[3], col.lightened(0.45), 0.9)

func draw_crown(at: Vector2, gold: Color):
	Gun.shape(bg_node, PackedVector2Array([at + Vector2(-11, 0), at + Vector2(-13, -13), at + Vector2(-6, -7), at + Vector2(0, -16), at + Vector2(6, -7), at + Vector2(13, -13), at + Vector2(11, 0)]), gold)
	bg_node.draw_line(at + Vector2(-10.5, -2), at + Vector2(10.5, -2), gold.darkened(0.35), 2.2)
	for i in range(3): bg_node.draw_circle(at + Vector2(-7 + i * 7, -2), 1.7, [RED, ICE, RED][i])
	for p in [Vector2(-13, -13), Vector2(0, -16), Vector2(13, -13)]: bg_node.draw_circle(at + p, 2.0, Color(1.0, 0.95, 0.7))

# Нутро сейфа: депозитні скриньки, полиці, зливки, гроші, мішок, корона, каміння
func draw_treasure(c: Vector2, gold: Color):
	for bx in range(8):
		for by in range(10):
			var b = Rect2(c + Vector2(-72 + bx * 18, -70 + by * 14), Vector2(16, 12))
			if b.get_center().distance_to(c) > 68: continue
			bg_node.draw_rect(b, Color(0.42, 0.3, 0.13))
			bg_node.draw_line(b.position, b.position + Vector2(16, 0), Color(0.68, 0.51, 0.24), 1.2)
			bg_node.draw_rect(b, Color(0.17, 0.11, 0.04), false, 1.0)
			bg_node.draw_circle(b.get_center() + Vector2(4, 0), 1.3, Color(0.12, 0.08, 0.03))
			bg_node.draw_rect(Rect2(b.position + Vector2(2.5, 4), Vector2(5, 3)), Color(0.85, 0.75, 0.5, 0.7))
	for k in range(4): bg_node.draw_circle(c - Vector2(0, 14), 66 - k * 14, Color(1.0, 0.84, 0.42, 0.09))
	for row in range(3):
		var y = c.y - 20 + row * 32
		var half = sqrt(76.0 * 76.0 - pow(y - c.y + 2, 2)) - 1.0
		bg_node.draw_rect(Rect2(c.x - half, y + 2.5, half * 2, 4), Color(0, 0, 0, 0.4))
		bg_node.draw_rect(Rect2(c.x - half, y, half * 2, 3.6), Color(0.52, 0.55, 0.62))
		bg_node.draw_line(Vector2(c.x - half, y + 0.6), Vector2(c.x + half, y + 0.6), Color(0.85, 0.88, 0.95), 1.0)
	for i in range(3): draw_ingot(c + Vector2(-32 + i * 21, -20), 20, gold)
	for i in range(2): draw_ingot(c + Vector2(-21.5 + i * 21, -28), 20, gold)
	draw_crown(c + Vector2(40, -20), gold)
	for col in range(4):
		for k in range(3 - col % 2): draw_cash(c + Vector2(-54 + col * 23, 12 - k * 7.6), 21)
	draw_gem(c + Vector2(38, 12), 1.0, Color(0.2, 0.75, 1.0))
	draw_gem(c + Vector2(50, 12), 1.0, Color(0.95, 0.15, 0.3))
	draw_gem(c + Vector2(62, 12), 1.0, Color(0.2, 0.85, 0.4))
	# Мішок
	var sack = c + Vector2(-34, 44)
	bg_node.draw_circle(sack - Vector2(0, 10), 11.5, INK)
	bg_node.draw_circle(sack - Vector2(0, 10), 10.2, Color(0.72, 0.57, 0.34))
	Gun.shape(bg_node, PackedVector2Array([sack + Vector2(-6, -26), sack + Vector2(6, -26), sack + Vector2(3, -19), sack + Vector2(-3, -19)]), Color(0.72, 0.57, 0.34))
	bg_node.draw_line(sack + Vector2(-4, -19.5), sack + Vector2(4, -19.5), Color(0.4, 0.27, 0.12), 2.2)
	bg_node.draw_string(ThemeDB.fallback_font, sack + Vector2(-8, -5), "$", HORIZONTAL_ALIGNMENT_CENTER, 16, 14, Color(0.25, 0.16, 0.05))
	for i in range(3): draw_ingot(c + Vector2(-4 + i * 21, 44), 20, gold)
	for i in range(2): draw_ingot(c + Vector2(6.5 + i * 21, 36), 20, gold)
	draw_ingot(c + Vector2(17, 28), 20, gold)
	for i in range(13): # розсипані внизу монети
		bg_node.draw_texture_rect(coin_tex, Rect2(c + Vector2(-34 + i * 5, 60 - (i * 7) % 6), Vector2(12, 8)), false, gold)

func draw_lamp():
	var x = -128.0
	for i in range(3):
		var spread = 95.0 + i * 38.0
		bg_node.draw_colored_polygon(PackedVector2Array([Vector2(-64, -286), Vector2(-46, -286), Vector2(-55 + spread, 26), Vector2(-55 - spread, 26)]), Color(1.0, 0.83, 0.5, 0.05))
	bg_node.draw_line(Vector2(x, 20), Vector2(x, -290), INK, 9.0)
	bg_node.draw_line(Vector2(x - 1, 20), Vector2(x - 1, -290), Color(0.25, 0.27, 0.33), 4.0)
	bg_node.draw_arc(Vector2(x + 30, -288), 30, PI, PI * 1.5, 12, Color(0.2, 0.22, 0.27), 6.0)
	bg_node.draw_line(Vector2(x + 28, -318), Vector2(-52, -304), Color(0.2, 0.22, 0.27), 6.0)
	bg_node.draw_colored_polygon(PackedVector2Array([Vector2(-66, -304), Vector2(-44, -304), Vector2(-34, -288), Vector2(-76, -288)]), Color(0.16, 0.17, 0.21))
	bg_node.draw_circle(Vector2(-55, -286), 8, Color(1.0, 0.93, 0.72))
	bg_node.draw_circle(Vector2(-55, -286), 26, Color(1.0, 0.83, 0.5, 0.12))
	Gun.part(bg_node, x - 9, 4, 18, 18, Color(0.17, 0.18, 0.22))

# Монета спереду: рубчик, обідок і тризуб
func make_coin_face() -> Texture2D:
	var img = Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in range(48):
		for x in range(48):
			var p = Vector2(x - 23.5, y - 23.5)
			var d = p.length()
			if d > 23.0: continue
			var col = Color(1.0, 0.8, 0.22)
			if d > 20.5: col = Color(0.42, 0.25, 0.03)
			elif d > 17.5: col = Color(1.0, 0.88, 0.45) if int((p.angle() + PI) * 9.0) % 2 else Color(0.86, 0.62, 0.12)
			elif d > 16.0: col = Color(0.62, 0.41, 0.06)
			else:
				var a = Vector2(absf(p.x), p.y)
				if (a.x < 1.6 and a.y > -11 and a.y < 11) or (a.x > 6.0 and a.x < 9.0 and a.y > -9 and a.y < 5) or (a.x < 9.0 and a.y > 2.5 and a.y < 5.5): col = Color(0.6, 0.38, 0.05)
				elif p.x + p.y < -13: col = Color(1.0, 0.94, 0.62)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Одна картинка монети: сотні монет малюються за один виклик
func make_coin() -> Texture2D:
	var img = Image.create(56, 40, false, Image.FORMAT_RGBA8)
	for y in range(40):
		for x in range(56):
			var top = Vector2((x - 27.5) / 25.6, (y - 16.0) / 15.2).length()
			var low = Vector2((x - 27.5) / 26.4, (y - 22.4) / 16.8).length()
			if top < 1.0: img.set_pixel(x, y, Color.WHITE if top < 0.72 or top > 0.84 else Color(0.8, 0.76, 0.7))
			elif low < 1.0: img.set_pixel(x, y, Color(0.42, 0.32, 0.12))
	return ImageTexture.create_from_image(img)

func ellipse(at: Vector2, size_: Vector2, col: Color):
	bg_node.draw_set_transform(at, 0.0, size_)
	bg_node.draw_circle(Vector2.ZERO, 1.0, col)
	bg_node.draw_set_transform(Vector2.ZERO)

# Калюжі відбивають ліхтар, сейф і неон
func draw_puddles(gold: Color):
	ellipse(Vector2(-10, 84), Vector2(135, 19), Color(0.13, 0.145, 0.2))
	ellipse(Vector2(-48, 82), Vector2(44, 9), Color(1.0, 0.82, 0.5, 0.16))
	ellipse(Vector2(225, 72), Vector2(95, 13), Color(0.13, 0.145, 0.2))
	ellipse(Vector2(215, 71), Vector2(48, 6), Color(gold, 0.12 + 0.15 * vault_open_progress))
	ellipse(Vector2(520, 88), Vector2(150, 17), Color(0.12, 0.135, 0.185))
	if owned_decor["neon"]: ellipse(Vector2(190, 72), Vector2(66, 7), Color(0.2, 0.9, 1.0, 0.2))

# Гора золота
	bg_node.draw_set_transform(Vector2.ZERO)

# Гора золота росте разом із грошима
func draw_gold(gold: Color):
	ellipse(Vector2(0, 2), Vector2(62, 11), Color(0, 0, 0, 0.4))
	if money <= 0: return
	var h = gold_height()
	var w = clampf(money * 0.03, 0.0, 90.0)
	var pile = PackedVector2Array([Vector2(-108 - w, 8), Vector2(-60 - w * 0.6, -14 - h * 0.35), Vector2(-24, -14 - h * 0.66), Vector2(0, -16 - h * 0.7), Vector2(24, -14 - h * 0.66), Vector2(60 + w * 0.6, -14 - h * 0.35), Vector2(108 + w, 8)])
	if money >= 150: # з кількома монетами купи ще нема, лежать самі монети
		bg_node.draw_colored_polygon(pile, gold.darkened(0.38))
		bg_node.draw_polyline(pile, Color(0.3, 0.18, 0.02), 2.5)
	var count = clampi(ceili(money / 14.0), 1, 170)
	for m in range(count):
		var u = fposmod(m * 0.618, 1.0) * 2.0 - 1.0
		var top = lerpf(-14.0 - h * 0.68, 4.0, pow(absf(u), 0.85))
		var at = Vector2(u * (102 + w), lerpf(top, 5.0, fposmod(m * 0.377, 1.0)))
		bg_node.draw_texture_rect(coin_tex, Rect2(at - Vector2(7, 4), Vector2(14, 10)), false, gold if m % 3 else Color(1.0, 0.93, 0.55))
	for m in range(mini(int(money / 150.0), 9)): # пачки доларів
		var at = Vector2(-84 + (m * 47) % 168, -4 - (m % 3) * 7)
		draw_cash(at + Vector2(0, 4), 25)
		if m % 2: draw_cash(at + Vector2(3, -4), 25)
	# Скарби, що з'являються разом із багатством
	if money >= 400:
		for i in range(mini(int(money / 400.0), 6)): draw_ingot(Vector2(-70 + (i * 53) % 150, 5 - (i % 2) * 6), 24, gold)
	if money >= 900: draw_gem(Vector2(-46, 2 - h * 0.12), 1.3, Color(0.95, 0.15, 0.3))
	if money >= 1300: draw_gem(Vector2(58, 4 - h * 0.05), 1.3, Color(0.2, 0.75, 1.0))
	if money >= 1800: draw_crown(Vector2(-78, 3), gold)

# Декор, що лежить і висить позаду гори золота
func draw_wall_decor(gold: Color):
	if owned_decor["carpet"]:
		var rug = PackedVector2Array([Vector2(-215, 4), Vector2(215, 4), Vector2(250, 30), Vector2(-250, 30)])
		bg_node.draw_colored_polygon(rug, Color(0.6, 0.08, 0.12))
		bg_node.draw_polyline(rug + PackedVector2Array([rug[0]]), gold.darkened(0.15), 2.5)
		bg_node.draw_line(Vector2(-224, 9), Vector2(224, 9), gold.darkened(0.25), 1.2)
		bg_node.draw_line(Vector2(-240, 25), Vector2(240, 25), gold.darkened(0.25), 1.2)
		for i in range(23): bg_node.draw_line(Vector2(-248 + i * 22.5, 30), Vector2(-250 + i * 22.5, 35), gold, 1.4)
	if owned_decor["flag"]:
		bg_node.draw_line(Vector2(-262, 20), Vector2(-262, -250), INK, 7.0)
		bg_node.draw_line(Vector2(-262, 20), Vector2(-262, -250), Color(0.75, 0.78, 0.85), 3.0)
		bg_node.draw_circle(Vector2(-262, -254), 5.0, gold)
	if owned_decor["guns"]: # дві гвинтівки навхрест і щит
		var at = Vector2(318, -250)
		bg_node.draw_circle(at, 27, INK)
		bg_node.draw_circle(at, 25, Color(0.34, 0.2, 0.11))
		bg_node.draw_arc(at, 22, 0, TAU, 32, gold, 2.0)
		for turn in [-0.6, PI + 0.6]:
			bg_node.draw_set_transform(at, turn, Vector2(1.15, 1.15))
			Gun.weapon(bg_node, "ak47" if turn < 0 else "shotgun", -14.0)
		bg_node.draw_set_transform(Vector2.ZERO)
	if owned_decor["garland"]:
		var ends = [[Vector2(-128, -312), Vector2(75, -306)], [Vector2(75, -306), Vector2(360, -306)]]
		for span in ends:
			var pts = PackedVector2Array()
			for i in range(13): pts.append(span[0].lerp(span[1], i / 12.0) + Vector2(0, sin(i * PI / 12.0) * 26.0))
			bg_node.draw_polyline(pts, Color(0.12, 0.2, 0.12), 2.0)
			for i in range(1, 12):
				var col = [Color(1.0, 0.25, 0.3), Color(1.0, 0.85, 0.2), Color(0.3, 0.8, 1.0), Color(0.4, 1.0, 0.45)][i % 4]
				bg_node.draw_circle(pts[i] + Vector2(0, 6), 8.0, Color(col, 0.18))
				bg_node.draw_circle(pts[i] + Vector2(0, 6), 3.4, col)
				bg_node.draw_circle(pts[i] + Vector2(-1, 5), 1.1, Color.WHITE)

func draw_decor(gold: Color):
	if owned_decor["arcade"]:
		var at = Vector2(-236, 14)
		Gun.shape(bg_node, PackedVector2Array([at + Vector2(-24, 0), at + Vector2(-24, -104), at + Vector2(22, -104), at + Vector2(22, -64), at + Vector2(30, -52), at + Vector2(22, -44), at + Vector2(22, 0)]), Color(0.3, 0.1, 0.5))
		bg_node.draw_rect(Rect2(at + Vector2(-22, -101), Vector2(42, 15)), Color(1.0, 0.75, 0.15))
		bg_node.draw_string(ThemeDB.fallback_font, at + Vector2(-22, -89), "SYNDI", HORIZONTAL_ALIGNMENT_CENTER, 42, 11, INK)
		bg_node.draw_rect(Rect2(at + Vector2(-19, -83), Vector2(36, 30)), INK)
		bg_node.draw_rect(Rect2(at + Vector2(-17, -81), Vector2(32, 26)), Color(0.08, 0.35, 0.45))
		for p in [[-9, -74, Color(0.4, 1.0, 0.5)], [2, -66, Color(1.0, 0.35, 0.35)], [9, -76, Color(1.0, 0.85, 0.2)]]:
			bg_node.draw_rect(Rect2(at + Vector2(p[0], p[1]), Vector2(6, 5)), p[2])
		bg_node.draw_line(at + Vector2(-8, -45), at + Vector2(-11, -54), Color(0.75, 0.78, 0.85), 2.5)
		bg_node.draw_circle(at + Vector2(-11, -55), 3.6, RED)
		for i in range(3): bg_node.draw_circle(at + Vector2(2 + i * 7, -46), 2.4, [RED, ICE, CASH][i])
		bg_node.draw_rect(Rect2(at + Vector2(-9, -28), Vector2(16, 12)), Color(0.14, 0.05, 0.24))
		bg_node.draw_line(at + Vector2(-5, -22), at + Vector2(3, -22), gold, 2.0)
	if owned_decor["speakers"]:
		for s in [[Vector2(405, 16), 1.0], [Vector2(440, 20), 0.82]]:
			var at: Vector2 = s[0]
			var k: float = s[1]
			Gun.part(bg_node, at.x - 17 * k, at.y - 74 * k, 34 * k, 74 * k, Color(0.16, 0.16, 0.2))
			for cone in [[-54, 8.0], [-24, 13.0]]:
				var c = at + Vector2(0, cone[0] * k)
				bg_node.draw_circle(c, cone[1] * k, Color(0.5, 0.52, 0.6))
				bg_node.draw_circle(c, cone[1] * k * 0.75, INK)
				bg_node.draw_circle(c, cone[1] * k * 0.3, RED)
		for note in [Vector2(393, -82), Vector2(425, -100), Vector2(450, -74)]:
			bg_node.draw_circle(note, 3.4, ICE)
			bg_node.draw_line(note + Vector2(3, 0), note + Vector2(3, -12), ICE, 1.6)
			bg_node.draw_line(note + Vector2(3, -12), note + Vector2(9, -9), ICE, 1.6)
	if owned_decor["plant"]:
		for i in range(7):
			var a = -PI * 0.5 + (i - 3) * 0.36
			var mid = Vector2(-160, -34) + Vector2.from_angle(a) * 32
			var end = mid + Vector2(signf(i - 3.0) * 13.0, 8.0 + absf(i - 3) * 3.0)
			bg_node.draw_polyline(PackedVector2Array([Vector2(-160, -30), mid, end]), Color(0.07, 0.22, 0.12), 7.0)
			bg_node.draw_polyline(PackedVector2Array([Vector2(-160, -30), mid, end]), Color(0.2, 0.62, 0.3), 4.0)
		Gun.shape(bg_node, PackedVector2Array([Vector2(-176, -32), Vector2(-144, -32), Vector2(-149, 8), Vector2(-171, 8)]), Color(0.62, 0.3, 0.17))
		Gun.part(bg_node, -179, -36, 38, 7, Color(0.72, 0.37, 0.22))
	if owned_decor["statue"]:
		var at = Vector2(103, 4)
		Gun.part(bg_node, at.x - 22, at.y - 30, 44, 32, Color(0.24, 0.25, 0.3))
		Gun.part(bg_node, at.x - 26, at.y - 35, 52, 6, Color(0.36, 0.38, 0.44))
		var coil = PackedVector2Array()
		for i in range(22): coil.append(at + Vector2(sin(i * 0.62) * (17.0 - i * 0.45), -38 - i * 2.7))
		bg_node.draw_polyline(coil, Color(0.32, 0.2, 0.02), 13.0)
		bg_node.draw_polyline(coil, gold, 9.0)
		var hd = at + Vector2(3, -101)
		Gun.shape(bg_node, PackedVector2Array([hd + Vector2(-11, -5), hd + Vector2(2, -10), hd + Vector2(20, -2), hd + Vector2(20, 4), hd + Vector2(0, 9), hd + Vector2(-11, 5)]), gold)
		for hx in [-6, 0]: bg_node.draw_line(hd + Vector2(hx, -7), hd + Vector2(hx - 9, -19), gold.darkened(0.2), 3.5)
		bg_node.draw_circle(hd + Vector2(6, -3), 2.3, RED)
	if owned_decor["aquarium"]:
		var tank = Rect2(262, -56, 96, 50)
		Gun.part(bg_node, 266, -6, 88, 16, Color(0.17, 0.18, 0.23))
		for i in range(3): bg_node.draw_rect(tank.grow(4 + i * 5), Color(0.2, 0.75, 1.0, 0.05))
		bg_node.draw_rect(tank, Color(0.06, 0.38, 0.58))
		bg_node.draw_rect(Rect2(262, -14, 96, 8), Color(0.78, 0.66, 0.4))
		bg_node.draw_rect(tank, INK, false, 3.0)
		bg_node.draw_line(Vector2(270, -50), Vector2(280, -20), Color(1, 1, 1, 0.3), 2.5)
	if owned_decor["chandelier"]:
		var at = Vector2(8, -262)
		bg_node.draw_line(Vector2(75, -306), Vector2(8, -306), Color(0.2, 0.22, 0.27), 5.0)
		bg_node.draw_line(Vector2(8, -306), at, gold, 2.5)
		bg_node.draw_circle(at + Vector2(0, 10), 58, Color(1.0, 0.9, 0.6, 0.09))
		bg_node.draw_arc(at, 40, 0, PI, 20, gold, 3.5)
		bg_node.draw_line(at - Vector2(40, 0), at + Vector2(40, 0), gold, 3.0)
		for i in range(5):
			var p = at + Vector2(-40 + i * 20, 0)
			bg_node.draw_line(p, p - Vector2(0, 10), Color(0.95, 0.93, 0.85), 4.0)
			bg_node.draw_circle(p - Vector2(0, 14), 4.0, Color(1.0, 0.85, 0.4))
			var drop = at + Vector2(-32 + i * 16, 22 + 17.0 * sin((i + 0.5) / 5.0 * PI))
			bg_node.draw_colored_polygon(PackedVector2Array([drop, drop + Vector2(4, 7), drop + Vector2(0, 14), drop + Vector2(-4, 7)]), Color(0.8, 0.95, 1.0, 0.85))


func _on_preview_draw():
	var look = Hero.make_look({
		"skin_idx": skin_idx, "hair_idx": hair_idx, "pants_idx": pants_idx, "legs_idx": legs_idx, "hoodie_idx": hoodie_idx,
		"hat_idx": hat_idx, "glasses_idx": glasses_idx, "chain_idx": chain_idx, "mustache_idx": mustache_idx,
		"upgrades_lvl": upgrades_lvl,
		"armor_off": armor_off
	})
	var y = sin(clock * 2.2) * 0.45 # дихає
	Hero.body(preview_node, look, look["body"], Vector3.ZERO, y, 1.0)
	var sleeve = Hero.sleeve(look)
	if dive_timer > 0 or current_tab == "locker":
		for side in [-1.0, 1.0]:
			var hand = Vector2(side * 17, 9 + y) if dive_timer <= 0 else Vector2(side * 22, -20)
			Hero.capsule(preview_node, Vector2(side * 13, -6 + y), hand - Vector2(0, 2), 3.2, sleeve)
			Gun.fist(preview_node, hand, look["skin"])
		return
	# Тримає вибрану зброю
	preview_node.draw_set_transform(Vector2(-4, y + 1), 0.22, Vector2(0.92, 0.92))
	Gun.weapon(preview_node, selected_gun)
	Gun.hands(preview_node, selected_gun, sleeve, look["skin"])
	preview_node.draw_set_transform(Vector2.ZERO)

# Напарник час від часу розвертається й озирається
func _on_pet_draw():
	if pet <= 0: return
	Pet.draw(pet_node, pet + 2 if pet_armor else pet, 1.0 if fposmod(clock, 9.0) < 6.0 else -1.0, 0.0, 0.0, false)

# --- Кімната: усі друзі стоять поруч на вулиці ---
func party_shown() -> bool:
	return current_tab == "online" and in_room() and net.players.size() > 0

func party_spot(i: int, count: int) -> Vector2:
	return Vector2(-18.0 + (i - (count - 1) * 0.5) * 86.0, -44.0 + (i % 2) * 10.0)

func _on_party_draw():
	if not party_shown():
		party_since.clear()
		return
	var ids = net.players.keys() # той самий порядок, що й у клітинках кімнати
	var font = ThemeDB.fallback_font
	for i in range(ids.size()):
		var id: int = ids[i]
		if not party_since.has(id): party_since[id] = clock
		var pop = clampf((clock - party_since[id]) * 4.0, 0.0, 1.0)
		var look = Hero.make_look(net.players[id]["look"])
		var at = party_spot(i, ids.size())
		var y = sin(clock * 2.2 + i * 1.7) * 0.45
		party_node.draw_set_transform(at, 0.0, Vector2.ONE * 2.2 * (pop + sin(pop * PI) * 0.15))
		Hero.body(party_node, look, look["body"], Vector3.ZERO, y, 1.0)
		var ready = net.ready_ids.has(id)
		for side in [-1.0, 1.0]: # руки: готовий піднімає кулак угору
			var hand = Vector2(side * 17, 9 + y)
			if ready and side > 0: hand = Vector2(20, -18 + sin(clock * 7.0) * 2.0)
			Hero.capsule(party_node, Vector2(side * 13, -6 + y), hand - Vector2(0, 2), 3.2, Hero.sleeve(look))
			Gun.fist(party_node, hand, look["skin"])
		party_node.draw_set_transform(Vector2.ZERO)
		var nick: String = net.players[id]["nick"]
		var wide = minf(84.0, font.get_string_size(nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14.0)
		var tag = Rect2(at + Vector2(-wide * 0.5, -96 - (i % 2) * 18), Vector2(wide, 19))
		party_node.draw_rect(tag, Color(0.03, 0.04, 0.07, 0.85))
		party_node.draw_rect(Rect2(tag.position + Vector2(0, 17), Vector2(wide, 2)), CASH if ready else (AMBER if id == 1 else ICE))
		party_node.draw_string(font, tag.position + Vector2(0, 14), nick, HORIZONTAL_ALIGNMENT_CENTER, wide, 13, Color.WHITE)

# --- Інтерфейс ---
func say(v: CanvasItem, pos: Vector2, txt: String, px: int, col: Color, width: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT):
	var f = ThemeDB.fallback_font
	while px > 9 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width: px -= 1
	v.draw_string(f, pos, txt, align, width, px, col)

func _on_ui_draw():
	var dark = Color(0.02, 0.022, 0.04, 0.9)
	var none = Color(0.02, 0.022, 0.04, 0.0)
	# Затемнення ліворуч і знизу, щоб текст читався поверх міста
	ui_node.draw_rect(Rect2(-900, -900, 1100, 2500), dark)
	ui_node.draw_polygon(PackedVector2Array([Vector2(200, -900), Vector2(400, -900), Vector2(400, 1600), Vector2(200, 1600)]), PackedColorArray([dark, none, none, dark]))
	ui_node.draw_polygon(PackedVector2Array([Vector2(-900, 470), Vector2(2100, 470), Vector2(2100, 648), Vector2(-900, 648)]), PackedColorArray([none, none, dark, dark]))
	ui_node.draw_rect(Rect2(-900, 648, 3000, 900), dark)
	ui_node.draw_rect(Rect2(34, 122, 226, 2), Color(RED, 0.9))
	ui_node.draw_rect(Rect2(34, 122, 60, 4), AMBER)
	# Гроші
	ui_node.draw_colored_polygon(PackedVector2Array([Vector2(930, 22), Vector2(1124, 22), Vector2(1124, 68), Vector2(918, 68)]), Color(0.04, 0.06, 0.06, 0.88))
	ui_node.draw_line(Vector2(918, 68), Vector2(1124, 68), CASH, 2.0)
	Gun.part(ui_node, 936, 37, 26, 16, Color(0.16, 0.55, 0.28))
	ui_node.draw_circle(Vector2(949, 45), 4.5, Color(0.8, 0.95, 0.7))
	# Рівні: пройдені, поточний, закриті
	var g = get_node_or_null("/root/Global")
	if g:
		for i in range(20):
			var pip = Rect2(PANEL_X + i * 20.55, 554, 17, 6)
			ui_node.draw_rect(pip, AMBER if i + 1 == g.current_level else (Color(0.62, 0.65, 0.73) if i < g.max_level else Color(0.2, 0.21, 0.27)))
	if current_tab == "lobby": return
	var r = panel_rect()
	ui_node.draw_rect(r, Color(0.035, 0.037, 0.06, 0.93))
	ui_node.draw_rect(Rect2(r.position, Vector2(r.size.x, 34)), Color(0.12, 0.05, 0.075, 0.95))
	ui_node.draw_rect(Rect2(r.position, Vector2(5, 34)), RED)
	if group_of(current_tab) != current_tab: return # тут замість заголовка кнопки вкладок
	say(ui_node, r.position + Vector2(18, 24), Loc.t("tab_" + current_tab), 17, Color(1.0, 0.94, 0.86), r.size.x - 40)

func panel_rect() -> Rect2:
	return Rect2(616, PANEL_Y, 508, 402) if current_tab == "settings" else Rect2(PANEL_X, PANEL_Y, 408, 402)

# Версія внизу ліворуч, а в зібраній грі ще й кнопка оновлення
func add_updater():
	var boot = get_node_or_null("/root/Boot")
	# Веб оновлюється сам, а цей блок валив його на запуску ("null function")
	if not boot or OS.has_feature("web"): return
	boot.started()
	var label = Label.new()
	label.text = "v" + Version.V
	label.position = Vector2(34, 612)
	label.add_theme_font_size_override("font_size", 13)
	label.modulate.a = 0.6
	quit_btn.get_parent().add_child(label)
	if not OS.has_feature("template"): return
	var updater = Updater.new()
	updater.button = nav_button(564, func(): pass)
	add_child(updater)

func group_of(tab_name: String) -> String:
	for group in GROUPS:
		if tab_name in GROUPS[group]: return group
	return tab_name

# Вкладки групи: кнопки замість заголовка панелі
func add_sub_tabs(tab_name: String):
	var group = group_of(tab_name)
	if not GROUPS.has(group): return
	var list = GROUPS[group].filter(func(t): return Cars.ON or t != "garage")
	var w = 400.0 / list.size()
	for i in range(list.size()):
		var t: String = list[i]
		var b = add_btn(Loc.t("tab_" + t), PANEL_X + 4 + i * w, PANEL_Y + 2, w - 4, func(): switch_tab(t), false)
		b.size.y = 36
		if t == tab_name:
			b.add_theme_stylebox_override("normal", slab(Color(0.62, 0.08, 0.14, 0.96), AMBER))
			b.add_theme_color_override("font_color", Color.WHITE)

func switch_tab(tab_name: String):
	if GROUPS.has(tab_name): tab_name = last_in.get(tab_name, GROUPS[tab_name][0])
	last_in[group_of(tab_name)] = tab_name
	close_modes()
	if viewing: close_view() # вкладку відкрили не з кнопки (онлайн): повертаємо інтерфейс
	if look_btn:
		look_btn.text = Loc.t("look")
		Loc.fit(look_btn, 172, 16)
	if tab_name != current_tab: # нова вкладка м'яко в'їжджає збоку
		tab_container.position.x = 26.0
		tab_container.modulate.a = 0.2
		var show = tab_container.create_tween().set_parallel()
		show.tween_property(tab_container, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		show.tween_property(tab_container, "modulate:a", 1.0, 0.16)
	update_endings_label()
	current_tab = tab_name
	if tab_name != "garage": view_car = Cars.index(car_id)
	for child in tab_container.get_children():
		child.queue_free()
	money_lbl.text = "$" + str(money)
	var title = Loc.t("title").replace("：", ":").split(":")
	title_lbl.text = title[0].strip_edges()
	name_lbl.text = title[1].strip_edges() if title.size() > 1 else ""
	update_level_label()
	label_play()
	for t in tab_btns:
		var b = tab_btns[t]
		b.text = Loc.t("tab_" + t)
		Loc.fit(b, 200, 19)
		if t == group_of(tab_name):
			# і під пальцем, що «прилип», відкрита вкладка лишається червоною
			for state in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(state, slab(Color(0.62, 0.08, 0.14, 0.96), AMBER))
			b.add_theme_color_override("font_color", Color.WHITE)
		else:
			for state in ["normal", "hover", "pressed"]: b.remove_theme_stylebox_override(state)
			b.remove_theme_color_override("font_color")
	if quit_btn:
		quit_btn.text = Loc.t("quit")
		Loc.fit(quit_btn, 200, 14)

	var x = PANEL_X + 12
	var y = PANEL_Y + 46
	add_sub_tabs(tab_name)
	match tab_name:
		"lobby":
			add_vault_button()
			var g = get_node_or_null("/root/Global")
			var sk = g.skill()
			var worn = upgrades_lvl["armor"] > 0 and not armor_off
			add_info(Rect2(PANEL_X + 8, 364, 392, 74), func(c):
				var violet = Color(0.75, 0.55, 1.0)
				say(c, Vector2(16, 24), "%s %d" % [Loc.t("skill"), sk[0]], 17, violet, 110)
				say(c, Vector2(130, 24), Loc.t("skill_gain") % (sk[0] * 3), 13, Color.WHITE, 246, HORIZONTAL_ALIGNMENT_RIGHT)
				c.draw_rect(Rect2(16, 33, 360, 7), Color(0, 0, 0, 0.7))
				c.draw_rect(Rect2(16, 33, 360.0 * clampf(float(sk[1]) / sk[2], 0.0, 1.0), 7), violet)
				say(c, Vector2(16, 60), Loc.t("skill_vest" if worn else "skill_bare"), 12, AMBER if worn else Color(0.7, 0.74, 0.82), 362))
			var door = Modes.Door.new()
			door.position = Vector2(PANEL_X + 8, 443)
			door.size = Vector2(392, 62)
			door.pressed.connect(open_modes)
			wire_sound(door)
			tab_container.add_child(door)
		"online":
			fill_online(x, y)
		"partner":
			for i in range(Pet.KINDS.size()):
				var cost: int = Pet.KINDS[i][1]
				var own = owned_pets.has(i)
				add_card(Rect2(x, y + i * 88, 384, 80), func():
					if own: pet = i
					elif money >= cost: money -= cost; owned_pets[i] = true; pet = i
					else: deny()
					, pet == i, func(c):
						say(c, Vector2(16, 32), Loc.t(Pet.KINDS[i][0]), 18, Color.WHITE, 260)
						var state = Loc.t("pet_on") if pet == i else (Loc.t("owned") if own else "$%d" % cost)
						say(c, Vector2(16, 60), state.strip_edges(), 14, AMBER if pet == i else (ICE if own else price_color(cost)), 260)
						if i > 0:
							Pet.draw(c, i + 2 if pet_armor else i, 1.0, 0.0, 0.0, false, Vector2(320, 40)))
			add_card(Rect2(x, y + 270, 384, 64), func():
				if own_armor: pet_armor = not pet_armor
				elif money >= Pet.ARMOR_PRICE: money -= Pet.ARMOR_PRICE; own_armor = true; pet_armor = true
				else: deny()
				, pet_armor, func(c):
					say(c, Vector2(16, 26), Loc.t("pet_armor"), 16, Color.WHITE, 280)
					var state = Loc.t("pet_on") if pet_armor else (Loc.t("owned").strip_edges() if own_armor else "$%d" % Pet.ARMOR_PRICE)
					say(c, Vector2(16, 49), state + "   •   " + Loc.t("pet_armor_tip"), 12, AMBER if pet_armor else (ICE if own_armor else price_color(Pet.ARMOR_PRICE)), 290)
					Pet.draw(c, maxi(1, pet) + 2, 1.0, 0.0, 0.0, false, Vector2(330, 36)))
		"locker":
			fill_locker(x, y)
		"weapons":
			for i in range(weapon_shop.size()):
				var id = weapon_shop[i][0]
				var cost = weapon_shop[i][1]
				var own = owned_weapons.has(id)
				var held = selected_gun == id
				add_card(Rect2(x + (i % 3) * 130, y + int(i / 3.0) * 72, 124, 69), func():
					if own: selected_gun = id
					elif money >= cost: money -= cost; owned_weapons[id] = true; selected_gun = id
					else: deny()
					, held, func(c):
						var k = GUN_ZOOM[id]
						c.draw_set_transform(Vector2(64, 20) - Gun.CENTER[id] * k, 0.0, Vector2(k, k))
						Gun.weapon(c, id)
						c.draw_set_transform(Vector2.ZERO)
						if not own: c.draw_rect(Rect2(4, 1, 119, 36), Color(0.05, 0.05, 0.08, 0.4))
						say(c, Vector2(10, 49), Loc.t("w_" + id), 12, Color.WHITE, 108)
						var state = Loc.t("equipped") if held else (Loc.t("owned") if own else "$%d" % cost)
						say(c, Vector2(10, 63), state.strip_edges(), 11, AMBER if held else (ICE if own else price_color(cost)), 108))
			fill_mods(x, y + 292)
		"garage":
			fill_garage(x, y)
		"contracts":
			fill_contracts(x, y)
		"goals":
			fill_goals(x, y)
		"decor":
			for i in range(decor_list.size()):
				var id = decor_list[i][0]
				var cost = decor_list[i][1]
				var own = owned_decor[id]
				add_card(Rect2(x + (i % 2) * 195, y + int(i / 2.0) * 58, 189, 53), func():
					if own: return
					if money >= cost: money -= cost; owned_decor[id] = true; spawn_gold_splash()
					else: deny()
					, own, func(c):
						say(c, Vector2(10, 23), Loc.t("d_" + id), 12, Color.WHITE, 170)
						say(c, Vector2(10, 43), Loc.t("installed").strip_edges() if own else "$%d" % cost, 13, ICE if own else price_color(cost), 170))
		"upgrades":
			var list = [
				["speed", 5, 300], ["reload", 5, 300], ["fire_rate", 5, 450], ["melee_dmg", 5, 380],
				["max_ammo", 5, 400], ["looting", 5, 550], ["stamina", 5, 350], ["crit", 5, 650],
				["health", 5, 450], ["frags", 4, 350],
				["armor", 1, 800], ["reflex", 1, 1100], ["magnet", 1, 900], ["vampire", 1, 1500]
			]
			for i in range(list.size()):
				var key = list[i][0]
				var top = list[i][1]
				var cur = upgrades_lvl[key]
				var cost = list[i][2] * maxi(cur, 1)
				var full = cur >= top
				add_card(Rect2(x + (i % 2) * 195, y + int(i / 2.0) * 50, 189, 46), func():
					if full:
						if key == "armor": armor_off = not armor_off
						return
					if money >= cost: money -= cost; upgrades_lvl[key] += 1
					else: deny()
					, full, func(c):
						say(c, Vector2(12, 19), Loc.t("u_" + key), 13, Color.WHITE, 168)
						draw_pips(c, Vector2(12, 29), cur, top, 88.0)
						say(c, Vector2(106, 39), Loc.t("vest_off" if armor_off else "vest_on") if full and key == "armor" else Loc.t("max").strip_edges() if full else "$%d" % cost, 13, AMBER if full else price_color(cost), 74, HORIZONTAL_ALIGNMENT_RIGHT))
		"settings":
			var panel = SettingsPanel.new()
			panel.position = Vector2(628, PANEL_Y + 46)
			panel.lang_changed.connect(func(): switch_tab("settings"))
			tab_container.add_child(panel)
			add_reset_btn()

# Кімната: ім'я, адреса друга, список гравців
static func mode_title(id: String) -> String:
	return Loc.t("endless" if id == "waves" else "m_" + id)

# Гравці кімнати картками з їхніми героями
func add_player_card(r: Rect2, profile: Dictionary, boss: bool, ready: bool):
	add_info(r, func(c):
		var w = r.size.x
		if profile.is_empty():
			c.draw_arc(Vector2(w * 0.5, 36), 18.0, 0, TAU, 24, Color(0.3, 0.32, 0.42), 2.0)
			say(c, Vector2(0, 43), "+", 22, Color(0.45, 0.47, 0.55), w, HORIZONTAL_ALIGNMENT_CENTER)
			return
		c.draw_circle(Vector2(w * 0.5, 40), 27.0, Color(0.42, 0.82, 0.95, 0.14))
		var look = Hero.make_look(profile["look"])
		c.draw_set_transform(Vector2(w * 0.5, 39), 0.0, Vector2(1.1, 1.1))
		Hero.body(c, look, look["body"], Vector3.ZERO, 0.0, 1.0)
		c.draw_set_transform(Vector2.ZERO)
		if boss: # корона господаря
			c.draw_colored_polygon(PackedVector2Array([Vector2(6, 22), Vector2(6, 8), Vector2(11, 14), Vector2(16, 6), Vector2(21, 14), Vector2(26, 8), Vector2(26, 22)]), AMBER)
		elif ready:
			c.draw_circle(Vector2(w - 15, 15), 10.0, CASH)
			c.draw_polyline(PackedVector2Array([Vector2(w - 20, 15), Vector2(w - 16, 19), Vector2(w - 10, 11)]), INK, 3.0)
		say(c, Vector2(2, r.size.y - 7), profile["nick"], 12, Color.WHITE, w - 4, HORIZONTAL_ALIGNMENT_CENTER))

func add_mode_card(r: Rect2):
	var id: String = net.room_mode
	var tint: Color = Color.WHITE
	for m in Modes.LIST:
		if m[0] == id: tint = m[1]
	var b = add_btn("", r.position.x, r.position.y, r.size.x, func():
		if is_guest(): deny()
		else: open_modes(), false)
	b.size = r.size
	b.add_theme_stylebox_override("normal", slab(tint.darkened(0.72), tint))
	b.add_theme_stylebox_override("hover", slab(tint.darkened(0.6), Color.WHITE))
	b.draw.connect(func():
		say(b, Vector2(18, 20), Loc.t("room_mode"), 11, tint.lightened(0.3), 340)
		var name_ = mode_title(id)
		if id == "story": name_ += "  •  %s %d" % [Loc.t("level"), get_node("/root/Global").current_level]
		say(b, Vector2(18, 41), name_.to_upper(), 18, Color.WHITE, 344)
		say(b, Vector2(18, 57), Loc.t("m_host" if is_guest() else "room_pick"), 11, Color(0.75, 0.78, 0.86), 344)
		if not is_guest(): b.draw_colored_polygon(PackedVector2Array([Vector2(r.size.x - 26, 22), Vector2(r.size.x - 14, 32), Vector2(r.size.x - 26, 42)]), tint))

func fill_online(x: float, y: float):
	var g = get_node("/root/Global")
	var nick = add_field(Loc.t("on_nick"), g.settings["nick"], x, y, 384, net.NICK_LENGTH)
	nick.editable = not in_room() and not net.connecting
	nick.text_changed.connect(func(v): g.settings["nick"] = v)
	if in_room() or net.connecting:
		if net.is_host():
			var give = net.room_code if net.room_code != "" else net.my_code if net.my_code != "" else net.my_address()
			var ab = add_btn(Loc.t("on_code" if net.room_code + net.my_code != "" else "on_addr") % give + "   " + Loc.t("on_copy"), x, y + 62, 384, func(): DisplayServer.clipboard_set(give), false)
			ab.size.y = 44
			Loc.fit(ab, 370, 20 if net.room_code != "" else 16)
			ab.add_theme_color_override("font_color", AMBER)
		else:
			if net.my_code != "" and net.connecting:
				var cb = add_btn(Loc.t("on_code") % net.my_code + "   " + Loc.t("on_copy"), x, y + 62, 384, func(): DisplayServer.clipboard_set(net.my_code), false)
				cb.size.y = 44
				Loc.fit(cb, 370, 16)
				cb.add_theme_color_override("font_color", AMBER)
			else: add_info(Rect2(x, y + 62, 384, 44), func(c): say(c, Vector2(16, 28), Loc.t("on_connect") if net.connecting else Loc.t("on_wait"), 15, AMBER, 352))
		var ids = net.players.keys()
		for i in range(net.MAX_PLAYERS):
			add_player_card(Rect2(x + i * 97, y + 112, 93, 92), net.players[ids[i]] if i < ids.size() else {}, i < ids.size() and ids[i] == 1, i < ids.size() and net.ready_ids.has(ids[i]))
		add_mode_card(Rect2(x, y + 210, 384, 64))
		var leave = add_btn(Loc.t("on_leave"), x, y + 318, 384, func(): net.stop(), false)
		leave.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))
		if net.is_host() and net.room_code != "": pass # сервер уже дав короткий код, більше нічого не треба
		elif net.is_host() and net.code_state == "ok":
			var fc = LineEdit.new()
			fc.position = Vector2(x, y + 280)
			fc.size = Vector2(234, 34)
			fc.max_length = 120
			fc.placeholder_text = Loc.t("on_friend_code")
			fc.add_theme_stylebox_override("normal", slab(Color(0.07, 0.075, 0.11, 0.97), ICE))
			tab_container.add_child(fc)
			var lb = add_btn(Loc.t("on_link"), x + 240, y + 280, 144, func(): pass, false)
			lb.size.y = 34
			Loc.fit(lb, 134, 15)
			lb.pressed.connect(func():
				if fc.text.strip_edges() == "": fc.text = DisplayServer.clipboard_get().left(120) # забули вставити
				var ok = net.add_friend(fc.text)
				lb.text = Loc.t("on_link_ok" if ok else "on_link_bad")
				Loc.fit(lb, 134, 15)
				lb.add_theme_color_override("font_color", CASH if ok else Color(1.0, 0.45, 0.42)))
		elif net.is_host() and net.players.size() == 1 and net.code_state != "fail":
			var ib = add_btn(Loc.t("on_code_wait" if net.code_state == "wait" else "on_get_code"), x, y + 280, 384, func(): net.open_code(), false)
			ib.size.y = 34
			Loc.fit(ib, 370, 15)
			ib.add_theme_color_override("font_color", CASH)
			Loc.fit(ib, 370, 15)
	else:
		var hb = add_btn(Loc.t("on_host"), x, y + 66, 384, func():
			g.save_game()
			net.host(), false)
		hb.size.y = 46
		hb.add_theme_stylebox_override("normal", slab(Color(0.06, 0.3, 0.16, 0.96), CASH))
		var old = net.typed if net.typed != "" else g.settings["last_ip"]
		var ip = add_field(Loc.t("on_ip"), "" if old.begins_with("127.") else old, x, y + 122, 384, 120)
		ip.placeholder_text = "192.168.1.5"
		var jb = add_btn(Loc.t("on_join"), x, y + 184, 384, func():
			if not net.is_code(ip.text) and not net.is_short(ip.text): g.settings["last_ip"] = ip.text.strip_edges()
			g.save_game()
			net.join(ip.text), false)
		jb.size.y = 46
		jb.add_theme_stylebox_override("normal", slab(Color(0.06, 0.2, 0.32, 0.96), ICE))
		if net.error != "":
			var why = Loc.t(net.error)
			add_info(Rect2(x, y + 238, 384, 36), func(c): say(c, Vector2(16, 24), why, 14, Color(1.0, 0.45, 0.42), 352))
	# У кімнаті підказка замінює поле коду, коли воно не потрібне
	var tip_y = 294
	if in_room() or net.connecting:
		var field = net.is_host() and net.room_code == "" and (net.code_state == "ok" or (net.players.size() == 1 and net.code_state != "fail"))
		if field: return
		tip_y = 280
	add_info(Rect2(x, y + tip_y, 384, 34 if tip_y == 280 else 50), func(c):
		var tip = "on_beta"
		if net.is_host() and net.error != "": tip = net.error
		elif net.is_host() and net.room_code != "": tip = "on_tip_room"
		elif net.is_host(): tip = {"ok": "on_tip_host", "fail": "on_no_code", "silent": "on_silent"}.get(net.code_state, tip)
		elif net.connecting and net.my_code != "": tip = "on_tip_guest"
		c.draw_multiline_string(ThemeDB.fallback_font, Vector2(16, 14 if tip_y == 280 else 23), Loc.t(tip), HORIZONTAL_ALIGNMENT_LEFT, 356, 11 if tip_y == 280 else 13, 2, Color(0.75, 0.8, 0.88)))

func add_field(caption: String, value: String, x: float, y: float, w: float, limit: int) -> LineEdit:
	var l = Label.new()
	l.text = caption
	l.position = Vector2(x, y - 4)
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", ICE)
	tab_container.add_child(l)
	var e = LineEdit.new()
	e.text = value
	e.max_length = limit
	e.position = Vector2(x, y + 17)
	e.size = Vector2(w, 34)
	e.add_theme_stylebox_override("normal", slab(Color(0.07, 0.075, 0.11, 0.97), ICE))
	tab_container.add_child(e)
	return e

func browse_car(step: int):
	view_car = posmod(view_car + step, Cars.LIST.size())
	# Куплена машина вибирається одразу
	if cars.has(Cars.LIST[view_car]["id"]): car_id = Cars.LIST[view_car]["id"]

func fill_garage(x: float, y: float):
	var id: String = Cars.LIST[view_car]["id"]
	var own = cars.has(id)
	var part_lvl = cars.get(id, Cars.new_conf())
	for step in [-1, 1]:
		add_card(Rect2(x if step < 0 else x + 340, y, 44, 40), browse_car.bind(step), false, func(c):
			say(c, Vector2(2, 28), "<" if step < 0 else ">", 20, AMBER, 42, HORIZONTAL_ALIGNMENT_CENTER))
	add_info(Rect2(x + 50, y, 284, 40), func(c):
		say(c, Vector2(14, 27), Cars.car_name(id), 18, Color.WHITE, 196)
		say(c, Vector2(214, 27), "%d/%d" % [view_car + 1, Cars.LIST.size()], 13, ICE, 58, HORIZONTAL_ALIGNMENT_RIGHT))
	# Смужки: яскрава - зараз, бліда - після повної прокачки
	var full = Cars.new_conf()
	for p in Cars.PARTS: full[p] = Cars.MAX_LVL
	var now = Cars.stats(id, part_lvl)
	var best = Cars.stats(id, full)
	add_info(Rect2(x, y + 46, 384, 86), func(c):
		var row = 0
		for s in [["speed", 1530.0], ["accel", 1050.0], ["grip", 665.0], ["hp", 400.0]]:
			var top = 19 + row * 19
			say(c, Vector2(14, top + 3), Loc.t("s_" + s[0]), 12, Color(0.8, 0.83, 0.9), 116)
			c.draw_rect(Rect2(136, top - 7, 234, 9), Color(0.2, 0.21, 0.27))
			c.draw_rect(Rect2(136, top - 7, 234 * minf(1.0, best[s[0]] / s[1]), 9), Color(AMBER, 0.28))
			c.draw_rect(Rect2(136, top - 7, 234 * minf(1.0, now[s[0]] / s[1]), 9), AMBER)
			row += 1)
	if own:
		for i in range(Cars.PARTS.size()):
			var part = Cars.PARTS[i]
			var lvl = part_lvl[part]
			var cost = Cars.part_price(id, lvl)
			add_card(Rect2(x + (i % 2) * 195, y + 138 + int(i / 2.0) * 52, 189, 47), func():
				if lvl >= Cars.MAX_LVL: return
				if money >= cost: money -= cost; cars[id][part] += 1; get_tree().call_group("sfx", "play", "ding")
				else: deny()
				, lvl >= Cars.MAX_LVL, func(c):
					say(c, Vector2(12, 19), Loc.t("c_" + part), 13, Color.WHITE, 168)
					draw_pips(c, Vector2(12, 29), lvl, Cars.MAX_LVL, 88.0)
					say(c, Vector2(106, 39), Loc.t("max").strip_edges() if lvl >= Cars.MAX_LVL else "$%d" % cost, 13, AMBER if lvl >= Cars.MAX_LVL else price_color(cost), 74, HORIZONTAL_ALIGNMENT_RIGHT))
	else:
		var price: int = Cars.LIST[view_car]["price"]
		add_card(Rect2(x, y + 138, 384, 150), func():
			if money >= price: money -= price; cars[id] = Cars.new_conf(); car_id = id; spawn_gold_splash()
			else: deny()
			, false, func(c):
				say(c, Vector2(12, 66), Loc.t("buy_car"), 22, Color.WHITE, 360, HORIZONTAL_ALIGNMENT_CENTER)
				say(c, Vector2(12, 106), "$%d" % price, 30, price_color(price), 360, HORIZONTAL_ALIGNMENT_CENTER))
	if own:
		add_card(Rect2(x, y + 296, 189, 46), func(): cars[id]["paint"] = (cars[id]["paint"] + 1) % Cars.PAINTS.size(), false, func(c):
			say(c, Vector2(12, 29), Loc.t("paint"), 14, Color.WHITE, 128)
			c.draw_circle(Vector2(166, 23), 12, Color.WHITE)
			c.draw_circle(Vector2(166, 23), 10, Cars.paint(id, part_lvl)))
	add_race_button(Rect2(x + 195 if own else x, y + 296, 189 if own else 384, 46))

func add_race_button(r: Rect2):
	var b = add_btn(Loc.t("race"), r.position.x, r.position.y, r.size.x, start_race, false)
	b.size.y = r.size.y
	b.add_theme_stylebox_override("normal", slab(Color(0.55, 0.3, 0.03, 0.97), AMBER))
	b.tooltip_text = Loc.t("race_tip")

func fill_contracts(x: float, y: float):
	for i in range(3):
		var q = quests["list"][i]
		var ready = q["have"] >= q["goal"]
		add_card(Rect2(x, y + i * 88, 384, 80), func():
			var pay = Quests.claim(quests, i)
			if pay > 0: money += pay; spawn_gold_splash()
			, ready, func(c):
				say(c, Vector2(16, 26), Loc.t("q_" + q["kind"]) % int(q["goal"]), 15, Color.WHITE, 352)
				c.draw_rect(Rect2(16, 38, 352, 8), Color(0.23, 0.24, 0.31))
				c.draw_rect(Rect2(16, 38, 352.0 * q["have"] / q["goal"], 8), CASH if ready else AMBER)
				say(c, Vector2(16, 67), Loc.t("claim") if ready else "%d / %d" % [int(q["have"]), int(q["goal"])], 14, CASH if ready else Color(0.75, 0.78, 0.86), 230)
				say(c, Vector2(250, 67), "$%d" % int(q["pay"]), 17, CASH, 118, HORIZONTAL_ALIGNMENT_RIGHT))
	add_info(Rect2(x, y + 268, 384, 74), func(c):
		say(c, Vector2(16, 30), Loc.t("q_done") % int(quests["done"]), 15, Color.WHITE, 352)
		if Cars.ON: say(c, Vector2(16, 56), "%s: %.1f" % [Loc.t("race_rec"), float(race_best)], 14, AMBER, 352))

# Прокачка вибраної зброї. Ближній бій не покращується, гранатомет і коктейль без глушника
func fill_mods(x: float, y: float):
	var id: String = selected_gun
	if id in ["knife", "bat", "knuckles"] or not owned_weapons.has(id): return
	var have: Dictionary = mods.get(id, {})
	for i in range(MODS.size()):
		var key: String = MODS[i][0]
		var cost: int = MODS[i][1]
		if key != "paint" and id in ["launcher", "molotov"] and key != "mag": continue
		var own: bool = have.get(key, false)
		add_card(Rect2(x + i * 97, y, 93, 64), func():
			var m: Dictionary = mods.get(id, {})
			if m.get(key, false):
				if key == "paint": m["color"] = (int(m.get("color", 0)) + 1) % 6
			elif money >= cost: money -= cost; m[key] = true
			else: deny()
			mods[id] = m
			, own, func(c):
				say(c, Vector2(6, 22), Loc.t("mod_" + key), 12, Color.WHITE, 82, HORIZONTAL_ALIGNMENT_CENTER)
				say(c, Vector2(6, 46), "$%d" % cost if not own else (Loc.t("mod_next") if key == "paint" else Loc.t("installed").strip_edges()), 11, ICE if own else price_color(cost), 82, HORIZONTAL_ALIGNMENT_CENTER))

# Щоденне завдання зверху, під ним досягнення. Виконане забирають натиском
func fill_goals(x: float, y: float):
	var g = get_node("/root/Global")
	var d: Dictionary = Goals.daily(g)
	var done: bool = d["have"] >= d["goal"]
	add_card(Rect2(x, y, 384, 72), func():
		var pay = Goals.claim_daily(g)
		if pay > 0: money += pay; spawn_gold_splash()
		, done and not d["taken"], func(c):
			say(c, Vector2(16, 20), Loc.t("daily") + "  $%d" % int(d["pay"]), 13, AMBER, 352)
			say(c, Vector2(16, 42), Loc.t("day_" + d["kind"]) % int(d["goal"]), 15, Color.WHITE, 352)
			var state = Loc.t("daily_taken") if d["taken"] else (Loc.t("claim") if done else "%d / %d" % [int(d["have"]), int(d["goal"])])
			say(c, Vector2(16, 63), state, 13, CASH if done else Color(0.75, 0.78, 0.86), 352))
	var names = Goals.ACH.keys()
	for i in range(names.size()):
		var id: String = names[i]
		var need: int = Goals.ACH[id][1]
		var got: bool = id in Goals.taken(g)
		var now = mini(need, Goals.have(g, id))
		add_card(Rect2(x + (i % 2) * 195, y + 77 + int(i / 2.0) * 45, 189, 42), func():
			var pay = Goals.claim(g, id)
			if pay > 0: money += pay; spawn_gold_splash()
			, now >= need and not got, func(c):
				say(c, Vector2(10, 18), Loc.t("a_" + id), 12, AMBER if got else Color.WHITE, 170)
				var state = "✔" if got else (Loc.t("claim") if now >= need else "%d / %d  •  $%d" % [now, need, Goals.ACH[id][2]])
				say(c, Vector2(10, 35), state, 11, CASH if now >= need else Color(0.65, 0.68, 0.76), 170))

func price_color(cost: int) -> Color:
	return CASH if money >= cost else Color(1.0, 0.45, 0.42)

# Не вистачає грошей: сума блимає червоним
func deny():
	get_tree().call_group("sfx", "play", "empty")
	money_lbl.modulate = Color(1.0, 0.3, 0.3)
	create_tween().tween_property(money_lbl, "modulate", Color.WHITE, 0.6)

func draw_pips(c: CanvasItem, at: Vector2, cur: int, top: int, width: float):
	var w = width / top
	for i in range(top): c.draw_rect(Rect2(at.x + i * w, at.y, w - 4.0, 8), AMBER if i < cur else Color(0.23, 0.24, 0.31))

# Картка-кнопка. Вміст малює painter, після натискання вкладка оновлюється
func add_card(r: Rect2, cb: Callable, active: bool, painter: Callable) -> Button:
	var b = Button.new()
	b.position = r.position
	b.size = r.size
	if active: b.add_theme_stylebox_override("normal", slab(Color(0.2, 0.14, 0.08, 0.96), AMBER))
	b.draw.connect(func(): painter.call(b))
	wire_sound(b)
	b.pressed.connect(func():
		cb.call()
		save_menu()
		switch_tab(current_tab))
	tab_container.add_child(b)
	return b

func add_info(r: Rect2, painter: Callable):
	var p = Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel", slab(Color(0.075, 0.08, 0.12, 0.95), ICE))
	p.draw.connect(func(): painter.call(p))
	tab_container.add_child(p)

func add_look_card(i: int, key: String, col: Color, cb: Callable):
	add_card(Rect2(PANEL_X + 12 + (i % 2) * 195, PANEL_Y + 46 + int(i / 2.0) * 50, 189, 45), cb, false, func(c):
		say(c, Vector2(12, 28), Loc.t(key), 12, Color.WHITE, 138)
		if col.a > 0.0:
			c.draw_circle(Vector2(170, 22), 10, INK)
			c.draw_circle(Vector2(170, 22), 8, col)
		else: say(c, Vector2(156, 28), "%d/3" % (mustache_idx + 1), 13, ICE, 28))

func add_shop_card(i: int, kind: String, prices: Dictionary, owned: Dictionary, cur: int, setter: Callable):
	var next = (cur + 1) % prices.size()
	var cost = prices[next]
	var own = owned.has(next)
	add_card(Rect2(PANEL_X + 12, PANEL_Y + 150 + i * 62, 384, 57), func():
		if own: setter.call(next)
		elif money >= cost: money -= cost; owned[next] = true; setter.call(next)
		else: deny()
		, false, func(c):
			say(c, Vector2(16, 23), Loc.t("%s%d" % [kind, cur]), 15, Color.WHITE, 352)
			say(c, Vector2(16, 45), Loc.t("%s%d" % [kind, next]) + (Loc.t("wear") if own else Loc.t("buy") + str(cost) + ")"), 13, ICE if own else price_color(cost), 352))

# Невидима кнопка поверх сейфа: натискаєш на нього й пірнаєш у золото
func add_vault_button():
	vault_btn = Button.new()
	vault_btn.size = Vector2(190, 225)
	vault_btn.position = anchor - focus * zoom + VAULT * zoom - vault_btn.size * 0.5
	vault_btn.focus_mode = Control.FOCUS_NONE
	vault_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]: vault_btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	vault_btn.pressed.connect(spawn_gold_splash)
	tab_container.add_child(vault_btn)

func add_btn(txt: String, x: float, y: float, w: float, cb: Callable, save: bool = true) -> Button:
	var b = Button.new()
	b.text = txt
	b.clip_text = true # до position, інакше кнопка запам'ятає стару ширину
	Loc.fit(b, w - 16, 14)
	b.position = Vector2(x, y)
	b.size = Vector2(w, 34)
	b.pressed.connect(cb)
	if save: b.pressed.connect(save_menu)
	wire_sound(b)
	tab_container.add_child(b)
	return b

# --- Шафка: категорії, а в кожній картки з приміркою ---
const LOCKER_CATS = ["cat_top", "cat_head", "cat_face", "cat_neck", "cat_body"]
var locker_cat = "cat_top"

func look_now(extra: Dictionary) -> Dictionary:
	var data = {"skin_idx": skin_idx, "hair_idx": hair_idx, "pants_idx": pants_idx, "legs_idx": legs_idx, "hoodie_idx": hoodie_idx,
		"hat_idx": hat_idx, "glasses_idx": glasses_idx, "chain_idx": chain_idx, "mustache_idx": mustache_idx}
	data.merge(extra, true)
	return Hero.make_look(data)

func fill_locker(x: float, y: float):
	for i in range(LOCKER_CATS.size()):
		var id: String = LOCKER_CATS[i]
		var tab = add_card(Rect2(x + i * 77.5, y, 74, 34), func(): locker_cat = id, locker_cat == id, func(c):
			say(c, Vector2(3, 22), Loc.t(id), 12, Color.WHITE, 68, HORIZONTAL_ALIGNMENT_CENTER))
		tab.add_theme_font_size_override("font_size", 12)
	y += 42
	match locker_cat:
		"cat_top": add_wear(x, y, "hoodie", hoodie_prices, owned_hoodies, hoodie_idx, func(ni): hoodie_idx = ni)
		"cat_head": add_wear(x, y, "hat", hat_prices, owned_hats, hat_idx, func(ni): hat_idx = ni)
		"cat_face": add_wear(x, y, "glasses", glasses_prices, owned_glasses, glasses_idx, func(ni): glasses_idx = ni)
		"cat_neck": add_wear(x, y, "chain", chain_prices, owned_chains, chain_idx, func(ni): chain_idx = ni)
		"cat_body":
			var rows = [["skin", skin_colors[skin_idx], func(): skin_idx = (skin_idx + 1) % 3],
				["hair", Hero.HAIRS[hair_idx], func(): hair_idx = (hair_idx + 1) % Hero.HAIRS.size()],
				["pants", Hero.PANTS[pants_idx], func(): pants_idx = (pants_idx + 1) % Hero.PANTS.size()],
				["legs", Color.TRANSPARENT, func(): legs_idx = (legs_idx + 1) % 3],
				["beard", Color.TRANSPARENT, func(): mustache_idx = (mustache_idx + 1) % 3]]
			for i in range(rows.size()):
				var key: String = rows[i][0]
				var col: Color = rows[i][1]
				add_card(Rect2(x, y + i * 46, 384, 42), rows[i][2], false, func(c):
					say(c, Vector2(16, 27), Loc.t(key), 15, Color.WHITE, 240)
					if col.a > 0.0:
						c.draw_circle(Vector2(354, 21), 13, INK)
						c.draw_circle(Vector2(354, 21), 11, col)
					elif key == "legs": say(c, Vector2(262, 27), Loc.t("legs%d" % legs_idx), 15, ICE, 110, HORIZONTAL_ALIGNMENT_RIGHT)
					else: say(c, Vector2(330, 27), "%d/3" % (mustache_idx + 1), 15, ICE, 44))

func add_wear(x: float, y: float, kind: String, prices: Dictionary, owned: Dictionary, cur: int, setter: Callable):
	var cols = 5 if prices.size() > 12 else 4
	var cw = 388.0 / cols - 4.0
	for i in range(prices.size()):
		var cost: int = prices[i]
		var own = owned.has(i)
		var look = look_now({kind + "_idx": i})
		add_card(Rect2(x + (i % cols) * (cw + 4.0), y + int(i / float(cols)) * 89, cw, 84), func():
			if own: setter.call(i)
			elif money >= cost: money -= cost; owned[i] = true; setter.call(i)
			else: deny()
			, cur == i, func(c):
				var head_only = kind in ["hat", "glasses"]
				c.draw_set_transform(Vector2(cw * 0.5, 31 if head_only else 35), 0.0, Vector2.ONE * (1.45 if head_only else 1.05))
				if head_only: Hero.head(c, Vector2(0, 0), look, 1.0)
				else: Hero.torso(c, look, look["body"], 0.0, 1.0)
				c.draw_set_transform(Vector2.ZERO)
				var title = Loc.t("%s%d" % [kind, i])
				# Довга назва з кількох слів іде у два рядки, щоб не обрізалась
				var two = " " in title and ThemeDB.fallback_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > cw - 8
				c.draw_rect(Rect2(4, 47 if two else 55, cw - 8, 35 if two else 27), Color(0.03, 0.03, 0.06, 0.88))
				if two:
					var cut = title.rfind(" ")
					say(c, Vector2(4, 57), title.substr(0, cut), 10, Color.WHITE, cw - 8, HORIZONTAL_ALIGNMENT_CENTER)
					say(c, Vector2(4, 68), title.substr(cut + 1), 10, Color.WHITE, cw - 8, HORIZONTAL_ALIGNMENT_CENTER)
				else: say(c, Vector2(4, 66), title, 11, Color.WHITE, cw - 8, HORIZONTAL_ALIGNMENT_CENTER)
				var state = Loc.t("pet_on") if cur == i else (Loc.t("owned").strip_edges() if own else "$%d" % cost)
				say(c, Vector2(4, 79), state, 11, AMBER if cur == i else (ICE if own else price_color(cost)), cw - 8, HORIZONTAL_ALIGNMENT_CENTER))
