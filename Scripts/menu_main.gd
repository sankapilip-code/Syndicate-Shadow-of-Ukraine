extends Control

const Hero = preload("res://Scripts/hero_draw.gd")
const Levels = preload("res://Scripts/levels.gd")
var current_tab = "lobby"
var level_lbl: Label = null
var title_lbl: Label = null

var lang = "ua"
var money = 300

var upgrades_lvl = {
	"speed": 1, "reload": 1, "fire_rate": 1, "melee_dmg": 1,
	"max_ammo": 1, "looting": 1, "stamina": 1, "crit": 1,
	"armor": 0, "reflex": 0, "magnet": 0, "vampire": 0
}

var owned_weapons = {"pistol": true}
var selected_gun = "pistol"
var weapon_shop = [
	["pistol", "ПІСТОЛЕТ GLOCK", 0, "GLOCK PISTOL"],
	["knuckles", "СТАЛЕВИЙ КАСТЕТ", 250, "STEEL KNUCKLES"],
	["bat", "БЕЙСБОЛЬНА БИТА", 400, "BASEBALL BAT"],
	["knife", "ТАКТИЧНИЙ НІЖ", 550, "TACTICAL KNIFE"],
	["uzi", "ПІСТОЛЕТ-КУЛЕМЕТ УЗІ", 1100, "UZI SUBMACHINE GUN"],
	["shotgun", "БОЙОВИЙ ДРОБОВИК", 1800, "COMBAT SHOTGUN"],
	["ak47", "АВТОМАТ АК-47", 2800, "AK-47 RIFLE"]
]

var car_level = 0
var car_stage_names = [
	"0: Іржава розвалюха",
	"1: Кузов та чорна фарба ($450)",
	"2: Спортивні титани ($850)",
	"3: Карбон спойлер і обвіс ($1400)",
	"4: Ксенон та неон днища ($2200)",
	"5: Золотий гіперкар ($3500)"
]
var car_stage_names_en = [
	"0: Rusty wreck",
	"1: Bodywork and black paint ($450)",
	"2: Sport titanium rims ($850)",
	"3: Carbon spoiler and body kit ($1400)",
	"4: Xenon and underbody neon ($2200)",
	"5: Golden hypercar ($3500)"
]
var car_prices = {1: 450, 2: 850, 3: 1400, 4: 2200, 5: 3500}

# Декор для бази у Звягелі!
var owned_decor = {"plant": false, "neon": false, "statue": false, "aquarium": false, "chandelier": false}
var decor_list = [
	["plant", "ВАЗОН ІЗ ПАЛЬМОЮ", 200, "POTTED PALM"],
	["neon", "НЕОН ВИВІСКА «ZVYAGEL»", 450, "NEON SIGN «ZVYAGEL»"],
	["statue", "ЗОЛОТА СТАТУЯ ДРАКОНА", 800, "GOLDEN DRAGON STATUE"],
	["aquarium", "НЕОНОВИЙ АКВАРІУМ", 1200, "NEON AQUARIUM"],
	["chandelier", "КРИШТАЛЕВА ЛЮСТРА", 1600, "CRYSTAL CHANDELIER"]
]

var skin_idx = 0; var mustache_idx = 0; var glasses_idx = 0; var chain_idx = 0
var hoodie_idx = 1; var pants_idx = 1; var hair_idx = 0; var hat_idx = 0

var owned_hoodies = {0: true, 1: true}; var owned_hats = {0: true}
var owned_glasses = {0: true}; var owned_chains = {0: true}

var hoodie_prices = {0: 0, 1: 0, 2: 350, 3: 650, 4: 950}
var hat_prices = {0: 0, 1: 400, 2: 850}
var glasses_prices = {0: 0, 1: 300, 2: 650}
var chain_prices = {0: 0, 1: 500, 2: 1200}

var skin_colors = [Color(0.95, 0.76, 0.62), Color(0.82, 0.58, 0.42), Color(0.36, 0.22, 0.15)]
var hoodie_colors = [Color.TRANSPARENT, Color(0.11, 0.11, 0.14), Color(0.9, 0.9, 0.95), Color(0.55, 0.15, 0.8), Color(0.85, 0.15, 0.22)]
var hair_colors = [Color(0.36, 0.21, 0.12), Color(0.92, 0.8, 0.35), Color(0.08, 0.08, 0.1), Color(0.8, 0.32, 0.12)]
var pants_colors = [Color.WHITE, Color(0.15, 0.16, 0.21), Color(0.15, 0.28, 0.48), Color(0.08, 0.08, 0.1)]

var coins = []
var dive_timer = 0.0
var vault_open_progress = 0.0

var bg_node: Node2D = null
var preview_node: Node2D = null
var tab_container: Control = null
var play_btn: Button = null
var endings_lbl: Label = null
var money_lbl: Label = null
var tab_btns = {}

const MENU_KEYS = ["lang", "upgrades_lvl", "car_level", "owned_decor", "skin_idx", "mustache_idx", "glasses_idx", "chain_idx", "hoodie_idx", "pants_idx", "hair_idx", "hat_idx", "owned_hoodies", "owned_hats", "owned_glasses", "owned_chains"]

# Текст мовою, вибраною в опціях
func loc(ua, en):
	return ua if lang == "ua" else en

func load_menu():
	var g = get_node_or_null("/root/Global")
	if not g: return
	g.load_game()
	for key in MENU_KEYS:
		if g.menu_data.has(key): set(key, g.menu_data[key])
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
	g.menu_data = data.duplicate(true)
	g.money = money
	g.owned_weapons = owned_weapons.keys()
	g.equipped_weapon = selected_gun
	g.has_armor = upgrades_lvl["armor"] > 0
	g.hoodie_color = skin_colors[skin_idx] if hoodie_idx == 0 else hoodie_colors[hoodie_idx]
	g.save_game()

func box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 4
	return sb

func make_theme() -> Theme:
	var th = Theme.new()
	th.set_stylebox("normal", "Button", box(Color(0.09, 0.08, 0.17, 0.95), Color(0.45, 0.25, 0.75)))
	th.set_stylebox("hover", "Button", box(Color(0.22, 0.12, 0.34), Color(1.0, 0.25, 0.6)))
	th.set_stylebox("pressed", "Button", box(Color(0.4, 0.1, 0.3), Color(1.0, 0.8, 0.2)))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color(0.92, 0.92, 1.0))
	th.set_color("font_hover_color", "Button", Color(1.0, 0.9, 0.5))
	return th

func _ready():
	load_menu()
	theme = make_theme()
	bg_node = Node2D.new()
	bg_node.draw.connect(_on_bg_draw)
	add_child(bg_node)
	
	preview_node = Node2D.new()
	preview_node.position = Vector2(720, 410)
	preview_node.scale = Vector2(2.6, 2.6)
	preview_node.draw.connect(_on_preview_draw)
	add_child(preview_node)
	
	title_lbl = Label.new()
	title_lbl.position = Vector2(30, 68)
	title_lbl.add_theme_font_size_override("font_size", 32)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.15))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.7, 0.05, 0.05))
	title_lbl.add_theme_constant_override("outline_size", 8)
	add_child(title_lbl)
	
	money_lbl = Label.new()
	money_lbl.position = Vector2(930, 18)
	money_lbl.size = Vector2(195, 42)
	money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money_lbl.add_theme_font_size_override("font_size", 30)
	money_lbl.add_theme_color_override("font_color", Color(0.2, 1.0, 0.4))
	add_child(money_lbl)
	
	var tabs = ["lobby", "locker", "weapons", "garage", "decor", "upgrades", "settings"]
	for i in range(tabs.size()):
		var t = tabs[i]
		var btn = Button.new()
		btn.position = Vector2(30 + i * 124, 18)
		btn.size = Vector2(118, 38)
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(func(): switch_tab(t))
		add_child(btn)
		tab_btns[t] = btn
		
	tab_container = Control.new()
	tab_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	tab_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tab_container)
	
	play_btn = Button.new()
	play_btn.position = Vector2(860, 545)
	play_btn.size = Vector2(255, 70)
	play_btn.add_theme_font_size_override("font_size", 32)
	var play_style = StyleBoxFlat.new()
	play_style.bg_color = Color(0.78, 0.08, 0.1)
	play_style.border_color = Color(1.0, 0.8, 0.2)
	play_style.set_border_width_all(3)
	play_style.set_corner_radius_all(8)
	play_btn.add_theme_stylebox_override("normal", play_style)
	play_btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
	play_btn.pressed.connect(_on_play)
	add_child(play_btn)
	
	level_lbl = Label.new()
	level_lbl.position = Vector2(760, 510)
	level_lbl.size = Vector2(355, 26)
	level_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	level_lbl.add_theme_font_size_override("font_size", 18)
	level_lbl.add_theme_constant_override("outline_size", 5)
	level_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(level_lbl)
	for step in [-1, 1]:
		var arrow = Button.new()
		arrow.text = "<" if step < 0 else ">"
		arrow.position = Vector2(660 if step < 0 else 704, 504)
		arrow.size = Vector2(40, 34)
		arrow.pressed.connect(func(): change_level(step))
		add_child(arrow)
	
	switch_tab("lobby")
func update_level_label():
	var g = get_node_or_null("/root/Global")
	var lvl = g.current_level if g else 1
	var info = Levels.info(lvl)
	level_lbl.text = loc("РІВЕНЬ", "LEVEL") + " %d/15: %s" % [lvl, loc(info["name"], info["name_en"])]

# Вибір серед уже відкритих рівнів
func change_level(step: int):
	var g = get_node_or_null("/root/Global")
	if not g: return
	g.current_level = clampi(g.current_level + step, 1, g.max_level)
	g.save_game()
	update_level_label()

# Два натискання, щоб не стерти прогрес випадково
func add_reset_btn():
	var b = Button.new()
	var confirm_txt = loc("ТОЧНО СТЕРТИ ВСЕ?", "REALLY ERASE EVERYTHING?")
	b.text = loc("ПОЧАТИ ГРУ ЗАНОВО", "START THE GAME OVER")
	b.position = Vector2(30, 280)
	b.size = Vector2(310, 34)
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(func():
		if b.text != confirm_txt:
			b.text = confirm_txt
			return
		var g = get_node_or_null("/root/Global")
		if g: g.reset_progress()
		get_tree().reload_current_scene())
	tab_container.add_child(b)

# Після першого проходження показує, скільки кінцівок відкрито
func update_endings_label():
	var g = get_node_or_null("/root/Global")
	if not g or g.endings.is_empty(): return
	if not endings_lbl:
		endings_lbl = Label.new()
		endings_lbl.position = Vector2(815, 480)
		endings_lbl.size = Vector2(300, 26)
		endings_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		endings_lbl.add_theme_font_size_override("font_size", 16)
		endings_lbl.add_theme_constant_override("outline_size", 5)
		endings_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		endings_lbl.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
		add_child(endings_lbl)
	var txt = "ГРУ ПРОЙДЕНО! КІНЦІВКИ %d/2" if lang == "ua" else "GAME COMPLETED! ENDINGS %d/2"
	endings_lbl.text = txt % g.endings.size()

func spawn_gold_splash():
	dive_timer = 0.7
	for i in range(40):
		coins.append({
			"pos": Vector2(720 + randf_range(-65, 65), preview_node.position.y + 35),
			"vel": Vector2(randf_range(-250, 250), randf_range(-350, -150)),
			"life": 1.1
		})

func _on_play():
	save_menu()
	get_tree().change_scene_to_file("res://Scenes/world.tscn")

func _process(delta):
	var target_vault = 1.0 if money >= 2000 else 0.0
	vault_open_progress = lerp(vault_open_progress, target_vault, delta * 3.0)
	
	if vault_open_progress > 0.85 and randf() < 0.25:
		coins.append({
			"pos": Vector2(680 + randf_range(-55, 55), 210),
			"vel": Vector2(randf_range(-40, 40), randf_range(20, 80)),
			"life": 1.4
		})
	
	var gold_height = clamp(money * 0.04, 0.0, 145.0)
	var base_y = 415.0 - gold_height * 0.55
	
	if dive_timer > 0:
		dive_timer -= delta
		preview_node.position.y = base_y - abs(sin(dive_timer * 12.0)) * 55.0
		preview_node.rotation = sin(dive_timer * 18.0) * 0.25
	else:
		preview_node.position.y = base_y
		preview_node.rotation = 0.0
		
	for i in range(coins.size() - 1, -1, -1):
		coins[i]["vel"].y += 680.0 * delta
		coins[i]["pos"] += coins[i]["vel"] * delta
		coins[i]["life"] -= delta
		if coins[i]["life"] <= 0:
			coins.remove_at(i)
			
	if preview_node: preview_node.queue_redraw()
	if bg_node: bg_node.queue_redraw()

func _on_bg_draw():
	var black = Color(0.03, 0.03, 0.05)
	var gold = Color(1.0, 0.84, 0.15)
	var gold_dark = Color(0.75, 0.55, 0.05)
	var cash_green = Color(0.18, 0.78, 0.28)
	
	# Нічне небо
	var sky = PackedVector2Array([Vector2(-200, -100), Vector2(1800, -100), Vector2(1800, 445), Vector2(-200, 445)])
	var top_col = Color(0.03, 0.03, 0.11)
	var low_col = Color(0.30, 0.08, 0.28)
	bg_node.draw_polygon(sky, PackedColorArray([top_col, top_col, low_col, low_col]))
	var now = Time.get_ticks_msec() * 0.002
	for i in range(70):
		var star = Vector2((i * 157) % 1150, (i * 71) % 250 + 70)
		bg_node.draw_circle(star, 1.3, Color(1, 1, 1, 0.45 + 0.35 * sin(now + i)))
	bg_node.draw_circle(Vector2(1030, 135), 46, Color(1.0, 0.95, 0.75, 0.12))
	bg_node.draw_circle(Vector2(1030, 135), 32, Color(1.0, 0.95, 0.8))
	# Багатоповерхівки з вікнами
	for i in range(22):
		var bw = 58 + (i * 37) % 42
		var bh = 90 + (i * 83) % 170
		var bx = -40 + i * 80
		bg_node.draw_rect(Rect2(bx, 445 - bh, bw, bh), Color(0.06, 0.05, 0.12))
		for wy in range(445 - bh + 12, 430, 22):
			for wx in range(bx + 9, bx + bw - 10, 18):
				if (wx * 3 + wy * 7 + i) % 11 < 3:
					bg_node.draw_rect(Rect2(wx, wy, 8, 10), Color(1.0, 0.78, 0.3, 0.75))
	
	# ДЕКОР 5: Кришталева люстра під стелею
	if owned_decor["chandelier"]:
		bg_node.draw_line(Vector2(720, 0), Vector2(720, 45), gold, 3.0)
		bg_node.draw_arc(Vector2(720, 65), 48, PI, TAU, 24, gold, 3.0)
		for lx in [-45, -22, 0, 22, 45]:
			bg_node.draw_circle(Vector2(720 + lx, 65), 6, Color(1.0, 0.95, 0.6))
			
	# ДЕКОР 2: Неонова вивіска «ZVYAGEL»
	if owned_decor["neon"]:
		bg_node.draw_rect(Rect2(625, 115, 190, 36), Color(0.05, 0.05, 0.12))
		bg_node.draw_rect(Rect2(625, 115, 190, 36), Color(0.15, 0.9, 1.0), false, 2.5)
		bg_node.draw_line(Vector2(635, 145), Vector2(805, 145), Color(1.0, 0.2, 0.55), 3.0)
	
	# БАНКІВСЬКИЙ СЕЙФ (зсунутий правіше на x=680, щоб не заважати кнопкам!)
	var vx = 680.0; var vy = 265.0; var vr = 90.0
	bg_node.draw_circle(Vector2(vx, vy), vr, Color(0.28, 0.2, 0.04))
	if vault_open_progress > 0.05:
		bg_node.draw_circle(Vector2(vx, vy), vr - 4, Color(1.0, 0.85, 0.2, 0.35 * vault_open_progress))
		for shelf in range(3):
			var sy = vy - 45 + shelf * 36
			bg_node.draw_line(Vector2(vx - 60, sy + 14), Vector2(vx + 60, sy + 14), gold_dark, 3.0)
			for item in range(4):
				var ix = vx - 52 + item * 28
				bg_node.draw_rect(Rect2(ix, sy, 22, 12), gold if (shelf + item) % 2 == 0 else cash_green)
	bg_node.draw_arc(Vector2(vx, vy), vr, 0, TAU, 36, gold, 6.0)
	
	var door_x = vx - vault_open_progress * 130.0
	bg_node.draw_circle(Vector2(door_x, vy), vr, Color(0.22, 0.24, 0.28))
	bg_node.draw_arc(Vector2(door_x, vy), vr, 0, TAU, 36, gold, 5.0)
	bg_node.draw_circle(Vector2(door_x, vy), 28, Color(0.12, 0.13, 0.16))
	for a in range(8):
		var ang = a * TAU / 8.0 + vault_open_progress * 3.0
		bg_node.draw_line(Vector2(door_x, vy), Vector2(door_x, vy) + Vector2(cos(ang), sin(ang)) * 66, gold, 4.0)
		
	bg_node.draw_rect(Rect2(-200, 445, 2000, 600), Color(0.07, 0.06, 0.10))
	bg_node.draw_line(Vector2(-200, 445), Vector2(1800, 445), Color(1.0, 0.2, 0.55), 4.0)
	bg_node.draw_line(Vector2(-200, 451), Vector2(1800, 451), Color(1.0, 0.2, 0.55, 0.25), 8.0)
	for lx in range(-160, 1600, 130):
		bg_node.draw_rect(Rect2(lx, 615, 70, 7), Color(0.8, 0.75, 0.5, 0.5))
	
	# ДЕКОР 1: Вазон із пальмою
	if owned_decor["plant"]:
		bg_node.draw_rect(Rect2(545, 410, 32, 35), Color(0.65, 0.32, 0.15))
		bg_node.draw_rect(Rect2(545, 410, 32, 35), black, false, 2.0)
		for leaf in [-22, -10, 0, 10, 22]:
			bg_node.draw_line(Vector2(561, 410), Vector2(561 + leaf, 375 + abs(leaf) * 0.4), Color(0.15, 0.75, 0.25), 5.0)
			
	# ДЕКОР 3: Золота статуя дракона на п'єдесталі
	if owned_decor["statue"]:
		bg_node.draw_rect(Rect2(585, 405, 36, 40), Color(0.2, 0.2, 0.25))
		bg_node.draw_circle(Vector2(603, 385), 16, gold)
		bg_node.draw_arc(Vector2(603, 385), 16, 0, TAU, 16, gold_dark, 2.0)
		
	# ДЕКОР 4: Неоновий акваріум
	if owned_decor["aquarium"]:
		bg_node.draw_rect(Rect2(815, 360, 75, 45), Color(0.1, 0.65, 0.9, 0.7))
		bg_node.draw_rect(Rect2(815, 360, 75, 45), black, false, 3.0)
		bg_node.draw_rect(Rect2(815, 405, 75, 40), Color(0.15, 0.15, 0.18))
	
	# ГОРА ЗОЛОТА ТА БАКСІВ під ногами Давіда
	var h_boost = clamp(money * 0.04, 0.0, 145.0)
	var w_boost = clamp(money * 0.03, 0.0, 90.0)
	if money > 0:
		var gold_pool = PackedVector2Array([
			Vector2(610 - w_boost, 490), Vector2(660 - w_boost * 0.5, 445 - h_boost * 0.6),
			Vector2(720, 435 - h_boost), Vector2(780 + w_boost * 0.5, 445 - h_boost * 0.6),
			Vector2(830 + w_boost, 490)
		])
		bg_node.draw_colored_polygon(gold_pool, gold)
		bg_node.draw_polyline(gold_pool, gold_dark, 3.0)
		var coin_count = clamp(int(money / 20), 5, 140)
		for m in range(coin_count):
			var spread_x = int(130 + w_boost * 1.8)
			var mx = (720 - spread_x / 2) + (m * 43) % max(spread_x, 10)
			var top_y = 445 - h_boost * 0.65
			var my = top_y + (m * 23) % max(int(485 - top_y), 10)
			bg_node.draw_circle(Vector2(mx, my), 6, Color(1.0, 0.95, 0.45))
			
	# АВТОМОБІЛЬ
	var cx = 860; var cy = 415
	bg_node.draw_rect(Rect2(cx + 10, cy + 52, 260, 10), Color(0, 0, 0, 0.5))
	if car_level >= 4:
		bg_node.draw_rect(Rect2(cx + 15, cy + 50, 250, 7), Color(0.15, 0.95, 1.0, 0.85))
	var body_col = Color(0.42, 0.25, 0.18) if car_level == 0 else (gold if car_level == 5 else Color(0.1, 0.11, 0.15))
	var chassis = PackedVector2Array([
		Vector2(cx, cy + 36), Vector2(cx + 5, cy + 16), Vector2(cx + 65, cy + 12),
		Vector2(cx + 105, cy - 18), Vector2(cx + 205, cy - 18), Vector2(cx + 255, cy + 10),
		Vector2(cx + 278, cy + 14), Vector2(cx + 280, cy + 36)
	])
	bg_node.draw_colored_polygon(chassis, body_col)
	bg_node.draw_polyline(chassis + PackedVector2Array([Vector2(cx, cy + 36)]), black, 2.5)
	var glass_col = Color(0.55, 0.7, 0.75, 0.5) if car_level < 3 else Color(0.04, 0.05, 0.08)
	var win_pts = PackedVector2Array([Vector2(cx + 75, cy + 10), Vector2(cx + 108, cy - 13), Vector2(cx + 198, cy - 13), Vector2(cx + 235, cy + 10)])
	bg_node.draw_colored_polygon(win_pts, glass_col)
	if car_level >= 3:
		bg_node.draw_rect(Rect2(cx + 255, cy - 14, 7, 26), black)
		bg_node.draw_rect(Rect2(cx + 242, cy - 18, 36, 6), gold if car_level == 5 else Color(0.85, 0.15, 0.2))
	var rim_col = Color(0.35, 0.35, 0.38) if car_level < 2 else (gold if car_level == 5 else Color(0.85, 0.9, 0.95))
	for wx in [cx + 55, cx + 225]:
		bg_node.draw_circle(Vector2(wx, cy + 36), 24, black)
		bg_node.draw_circle(Vector2(wx, cy + 36), 14, rim_col)
	for c in coins:
		bg_node.draw_circle(c["pos"], 7, gold)
	if current_tab != "lobby":
		var panel = Rect2(14, 122, 516, 320)
		bg_node.draw_rect(panel, Color(0.04, 0.03, 0.09, 0.88))
		bg_node.draw_rect(panel, Color(1.0, 0.25, 0.6, 0.8), false, 2.0)
func _on_preview_draw():
	var look = Hero.make_look({
		"skin_idx": skin_idx, "hair_idx": hair_idx, "pants_idx": pants_idx, "hoodie_idx": hoodie_idx,
		"hat_idx": hat_idx, "glasses_idx": glasses_idx, "chain_idx": chain_idx, "mustache_idx": mustache_idx,
		"upgrades_lvl": upgrades_lvl
	})
	Hero.body(preview_node, look, look["body"], 0.0, 0.0, 1.0)
	for side in [-1.0, 1.0]:
		Hero.capsule(preview_node, Vector2(side * 14, -5), Vector2(side * 17, 7), 3.5, look["body"])
		Hero.capsule(preview_node, Vector2(side * 17, 9), Vector2(side * 17, 10), 2.8, look["skin"])

func switch_tab(tab_name: String):
	update_endings_label()
	current_tab = tab_name
	for child in tab_container.get_children():
		child.queue_free()
		
	money_lbl.text = "$" + str(money)
	title_lbl.text = loc("SYNDICATE: ТІНЬ УКРАЇНИ", "SYNDICATE: SHADOW OF UKRAINE")
	update_level_label()
	play_btn.text = loc("В БІЙ!", "FIGHT!")
	tab_btns["lobby"].text = loc("СХОВИЩЕ", "VAULT")
	tab_btns["locker"].text = loc("ШАФКА", "LOCKER")
	tab_btns["weapons"].text = loc("ЗБРОЯ", "WEAPONS")
	tab_btns["garage"].text = loc("ГАРАЖ", "GARAGE")
	tab_btns["decor"].text = loc("ДЕКОР", "DECOR")
	tab_btns["upgrades"].text = loc("ПРОКАЧКА", "UPGRADES")
	tab_btns["settings"].text = loc("ОПЦІЇ", "OPTIONS")
	
	if tab_name == "lobby":
		var bank_hint = loc("БАНК ВІДКРИТО! ПІРНУТИ В ЗОЛОТО!", "BANK IS OPEN! DIVE INTO THE GOLD!") if money >= 2000 else loc("БАНК ВІДКРИЄТЬСЯ НА $2000 (ПІРНУТИ)", "BANK OPENS AT $2000 (DIVE)")
		add_btn(bank_hint, 520, 545, 330, spawn_gold_splash)
		
	elif tab_name == "locker":
		var y = 150
		add_btn(loc("КОЛІР ШКІРИ", "SKIN COLOR"), 30, y, 215, func(): skin_idx = (skin_idx + 1) % 3)
		add_btn(loc("ВУСА / БОРОДА", "MUSTACHE / BEARD"), 30, y + 40, 215, func(): mustache_idx = (mustache_idx + 1) % 3)
		add_btn(loc("КОЛІР ВОЛОССЯ", "HAIR COLOR"), 30, y + 80, 215, func(): hair_idx = (hair_idx + 1) % 4)
		add_btn(loc("ШТАНИ / В ТРУСАХ", "PANTS / UNDERWEAR"), 30, y + 120, 215, func(): pants_idx = (pants_idx + 1) % 4)
		var g_names = loc(["Без окулярів", "Чорні окуляри", "Неон окуляри"], ["No glasses", "Black glasses", "Neon glasses"])
		add_shop_btn(g_names[glasses_idx], glasses_prices, owned_glasses, glasses_idx, 30, y + 165, 225, func(ni): glasses_idx = ni)
		var c_names = loc(["Без цепочки", "Срібний ланцюг", "Золота голда"], ["No chain", "Silver chain", "Gold chain"])
		add_shop_btn(c_names[chain_idx], chain_prices, owned_chains, chain_idx, 30, y + 205, 225, func(ni): chain_idx = ni)
		var h_names = loc(["Голий торс", "Чорне худі", "Біле худі", "Неон худі", "Червоний бомбер"], ["Bare torso", "Black hoodie", "White hoodie", "Neon hoodie", "Red bomber"])
		add_shop_btn(h_names[hoodie_idx], hoodie_prices, owned_hoodies, hoodie_idx, 265, y, 240, func(ni): hoodie_idx = ni)
		var hat_names = loc(["Зачіска", "Червона кепка", "Балаклава"], ["Hairstyle", "Red cap", "Balaclava"])
		add_shop_btn(hat_names[hat_idx], hat_prices, owned_hats, hat_idx, 265, y + 40, 240, func(ni): hat_idx = ni)
		
	elif tab_name == "weapons":
		for i in range(weapon_shop.size()):
			var w = weapon_shop[i]
			var w_id = w.get(0); var w_name = loc(w.get(1), w.get(3)); var w_cost = w.get(2)
			var is_own = owned_weapons.has(w_id)
			var status = loc(" [В РУКАХ]", " [EQUIPPED]") if selected_gun == w_id else (loc(" [КУПЛЕНО]", " [OWNED]") if is_own else " - $" + str(w_cost))
			add_btn(w_name + status, 30, 145 + i * 40, 350, func():
				if is_own: selected_gun = w_id
				elif money >= w_cost: money -= w_cost; owned_weapons[w_id] = true; selected_gun = w_id
				switch_tab("weapons"))
				
	elif tab_name == "garage":
		add_btn(loc("ТАЧКА: ", "CAR: ") + loc(car_stage_names, car_stage_names_en)[car_level], 30, 175, 380, func(): pass)
		if car_level < 5:
			var next_cost = car_prices[car_level + 1]
			add_btn(loc("ПРОКАЧАТИ ТАЧКУ - $", "UPGRADE CAR - $") + str(next_cost), 30, 225, 380, func():
				if money >= next_cost:
					money -= next_cost; car_level += 1; spawn_gold_splash(); switch_tab("garage"))
		else:
			add_btn(loc("МАКСИМАЛЬНИЙ ЗОЛОТИЙ ТЮНІНГ!", "MAXIMUM GOLD TUNING!"), 30, 225, 380, func(): pass)
			
	elif tab_name == "decor":
		for i in range(decor_list.size()):
			var d = decor_list[i]
			var d_id = d.get(0); var d_name = loc(d.get(1), d.get(3)); var d_cost = d.get(2)
			var status = loc(" [ВСТАНОВЛЕНО]", " [INSTALLED]") if owned_decor[d_id] else " - $" + str(d_cost)
			add_btn(d_name + status, 30, 155 + i * 44, 360, func():
				if not owned_decor[d_id] and money >= d_cost:
					money -= d_cost; owned_decor[d_id] = true; spawn_gold_splash()
				switch_tab("decor"))
				
	elif tab_name == "upgrades":
		var up_list = [
			["speed", loc("ШВИДКІСТЬ", "SPEED"), 5, 300], ["reload", loc("ПЕРЕЗАРЯДКА", "RELOAD"), 5, 300],
			["fire_rate", loc("ТЕМП СТРІЛЬБИ", "FIRE RATE"), 5, 450], ["melee_dmg", loc("УДАР БИТИ/НОЖА", "BAT/KNIFE DMG"), 5, 380],
			["max_ammo", loc("ЗАПАС ПАТРОНІВ", "AMMO CAPACITY"), 5, 400], ["looting", loc("БОНУС БАКСІВ", "CASH BONUS"), 5, 550],
			["stamina", loc("БЛОК ЩИТОМ", "SHIELD BLOCK"), 5, 350], ["crit", loc("КРИТ. ПОСТРІЛ", "CRIT SHOT"), 5, 650],
			["armor", loc("БРОНЕЖИЛЕТ", "BODY ARMOR"), 1, 800], ["reflex", loc("УХИЛЕННЯ", "DODGE"), 1, 1100],
			["magnet", loc("МАГНІТ БАКСІВ", "CASH MAGNET"), 1, 900], ["vampire", loc("ЛІКУВАННЯ В БОЮ", "COMBAT HEALING"), 1, 1500]
		]
		for i in range(up_list.size()):
			var u = up_list[i]
			var key = u.get(0); var title = u.get(1); var max_l = u.get(2); var cost = u.get(3)
			var cur = upgrades_lvl[key]
			cost = cost * max(cur, 1)
			var col_x = 30 if i < 6 else 275
			var row_y = 155 + (i % 6) * 40
			var txt = title + " (" + str(cur) + "/" + str(max_l) + ")" + (loc(" [МАКС]", " [MAX]") if cur >= max_l else " - $" + str(cost))
			add_btn(txt, col_x, row_y, 235, func():
				if upgrades_lvl[key] < max_l and money >= cost:
					money -= cost; upgrades_lvl[key] += 1; switch_tab("upgrades"))
					
	elif tab_name == "settings":
		add_btn(loc("МОВА: УКРАЇНСЬКА", "LANGUAGE: ENGLISH"), 30, 180, 310, func(): lang = "en" if lang == "ua" else "ua"; switch_tab("settings"))
		# У браузері quit() лише зупиняє гру
		if not OS.has_feature("web"):
			add_btn(loc("ВИХІД", "QUIT"), 30, 230, 310, func(): get_tree().quit())
		add_reset_btn()

func add_shop_btn(label_txt: String, prices: Dictionary, owned: Dictionary, cur_idx: int, x: float, y: float, w: float, setter: Callable):
	var next_idx = (cur_idx + 1) % prices.size()
	var next_price = prices[next_idx]
	var status = loc(" -> КУПИТИ ($", " -> BUY ($") + str(next_price) + ")" if not owned.has(next_idx) else loc(" -> ОДЯГНУТИ", " -> WEAR")
	add_btn(label_txt + status, x, y, w, func():
		if owned.has(next_idx): setter.call(next_idx)
		elif money >= next_price: money -= next_price; owned[next_idx] = true; setter.call(next_idx)
		switch_tab("locker"))

func add_btn(txt: String, x: float, y: float, w: float, cb: Callable):
	var b = Button.new()
	b.text = txt
	b.position = Vector2(x, y)
	b.size = Vector2(w, 34)
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(cb)
	b.pressed.connect(save_menu)
	tab_container.add_child(b)
