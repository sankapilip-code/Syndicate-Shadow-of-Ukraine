extends Node2D

const PLAYER_SCENE = preload("res://Scenes/player.tscn")

var player_node: CharacterBody2D = null
var shop_panel: PanelContainer
var info_label: Label
var shop_buttons = {}
var dummies = []

const SHOP_ITEMS = [
	{"id": "knuckles", "name": "Кастет (урон 20)", "price": 0},
	{"id": "pistol",   "name": "Пістолет (урон 25 | обойма 5)", "price": 0},
	{"id": "bat",      "name": "Бита (урон 30)", "price": 60},
	{"id": "knife",    "name": "Ніж (урон 50)", "price": 120},
	{"id": "uzi",      "name": "УЗІ (урон 25 | обойма 10)", "price": 220},
	{"id": "shotgun",  "name": "Дробовик (урон 100 | обойма 2)", "price": 320},
	{"id": "ak47",     "name": "АК-47 (урон 75 | обойма 20)", "price": 450},
	{"id": "armor",    "name": "Бронежилет (-35% урону)", "price": 180}
]

const OUTFIT_COLORS = [
	{"name": "Чорне худі", "col": Color(0.11, 0.11, 0.14)},
	{"name": "Червоне худі", "col": Color(0.68, 0.12, 0.18)},
	{"name": "Синій бомбер", "col": Color(0.14, 0.32, 0.65)},
	{"name": "Хакі куртка", "col": Color(0.22, 0.34, 0.18)}
]

func _ready():
	get_tree().paused = false
	for child in get_children():
		if child is CanvasItem:
			child.visible = false
			
	var g = get_node_or_null("/root/Global")
	if g and g.has_method("load_game"):
		g.load_game()
		
	build_lobby_arena()
	spawn_lobby_player()
	spawn_training_dummies()
	build_lobby_hud()
	refresh_ui()

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_B or event.keycode == KEY_TAB:
			toggle_shop()

func toggle_shop():
	if not shop_panel: return
	shop_panel.visible = not shop_panel.visible
	if player_node:
		player_node.set_physics_process(not shop_panel.visible)
	refresh_ui()
func add_wall(x: float, y: float, w: float, h: float):
	var sb = StaticBody2D.new()
	sb.collision_layer = 1
	sb.collision_mask = 1
	sb.position = Vector2(x + w * 0.5, y + h * 0.5)
	var cs = CollisionShape2D.new()
	var rect = RectangleShape2D.new()
	rect.size = Vector2(w, h)
	cs.shape = rect
	sb.add_child(cs)
	add_child(sb)

func build_lobby_arena():
	# Стіни тренувальної бази Давіда
	add_wall(-520, -320, 1040, 22)
	add_wall(-520, 300, 1040, 22)
	add_wall(-520, -320, 22, 642)
	add_wall(500, -320, 22, 642)

func spawn_lobby_player():
	if has_node("Player"):
		player_node = $Player
		player_node.visible = true
	else:
		player_node = PLAYER_SCENE.instantiate()
		player_node.name = "Player"
		add_child(player_node)
		
	player_node.global_position = Vector2(-260, 0)
	player_node.set_physics_process(true)
	if player_node.has_method("apply_saved_loadout"):
		player_node.apply_saved_loadout()
		
	if not player_node.has_node("Camera2D"):
		var cam = Camera2D.new()
		cam.enabled = true
		player_node.add_child(cam)

func spawn_training_dummies():
	var spots = [Vector2(280, -160), Vector2(340, 0), Vector2(280, 160)]
	for s in spots:
		var d = StaticBody2D.new()
		d.add_to_group("enemies")
		d.collision_layer = 1
		d.collision_mask = 1
		d.global_position = s
		
		var cs = CollisionShape2D.new()
		var rect = RectangleShape2D.new()
		rect.size = Vector2(26, 40)
		cs.shape = rect
		d.add_child(cs)
		
		var info = {"node": d, "hp": 100, "max_hp": 100, "respawn": 0.0, "hit_flash": 0.0}
		
		var script_code = GDScript.new()
		script_code.source_code = """extends StaticBody2D
var hp = 100
var max_hp = 100
var respawn_timer = 0.0
var hit_flash = 0.0

func _ready():
	add_to_group("enemies")

func _process(delta):
	if hit_flash > 0:
		hit_flash -= delta
		queue_redraw()
	if respawn_timer > 0:
		respawn_timer -= delta
		if respawn_timer <= 0:
			hp = max_hp
			for c in get_children():
				if c is CollisionShape2D: c.disabled = false
			queue_redraw()

func take_damage(dmg: int):
	if respawn_timer > 0: return
	hp -= dmg
	hit_flash = 0.14
	if hp <= 0:
		hp = 0
		respawn_timer = 2.0
		for c in get_children():
			if c is CollisionShape2D: c.set_deferred("disabled", true)
	queue_redraw()

func _draw():
	if respawn_timer > 0:
		draw_circle(Vector2.ZERO, 14, Color(0.4, 0.4, 0.45, 0.35))
		return
	var black = Color(0.05, 0.05, 0.07)
	var body_col = Color.WHITE if hit_flash > 0 else Color(0.95, 0.55, 0.15)
	draw_rect(Rect2(-18, -42, 36, 4), Color(0.1, 0.05, 0.05, 0.9))
	draw_rect(Rect2(-17, -41, 34.0 * (float(hp) / max_hp), 2.5), Color(1.0, 0.2, 0.3))
	draw_rect(Rect2(-4, 10, 8, 16), Color(0.45, 0.28, 0.14))
	draw_rect(Rect2(-14, -12, 28, 22), body_col)
	draw_rect(Rect2(-14, -12, 28, 22), black, false, 2.0)
	draw_circle(Vector2.ZERO, 7, Color(1.0, 0.15, 0.25))
	draw_circle(Vector2.ZERO, 3, Color.WHITE)
	draw_rect(Rect2(-10, -28, 20, 16), Color(0.85, 0.72, 0.55))
	draw_rect(Rect2(-10, -28, 20, 16), black, false, 2.0)
"""
		script_code.reload()
		d.set_script(script_code)
		add_child(d)
		dummies.append(info)
func _process(_delta):
	# У лобі нескінченні патрони для тестування зброї!
	if player_node:
		if player_node.pistol_reserve < 30: player_node.pistol_reserve = 30
		if player_node.uzi_reserve < 70: player_node.uzi_reserve = 70
		if player_node.shotgun_reserve < 10: player_node.shotgun_reserve = 10
		if player_node.ak_reserve < 200: player_node.ak_reserve = 200
	refresh_hud_only()
	queue_redraw()

func _draw():
	# Підлога бази та тренувальний тир
	draw_rect(Rect2(-2000, -1500, 4000, 3000), Color(0.05, 0.06, 0.08))
	draw_rect(Rect2(-500, -300, 1000, 600), Color(0.16, 0.18, 0.22))
	for x in range(-460, 500, 40):
		draw_line(Vector2(x, -300), Vector2(x, 300), Color(0.22, 0.25, 0.30, 0.45), 1.0)
	for y in range(-260, 300, 40):
		draw_line(Vector2(-500, y), Vector2(500, y), Color(0.22, 0.25, 0.30, 0.45), 1.0)
		
	# Розмітка тиру
	draw_line(Vector2(60, -290), Vector2(60, 290), Color(1.0, 0.2, 0.45, 0.7), 3.0)
	draw_rect(Rect2(-520, -320, 1040, 22), Color(0.08, 0.08, 0.11))
	draw_rect(Rect2(-520, 300, 1040, 22), Color(0.08, 0.08, 0.11))
	draw_rect(Rect2(-520, -320, 22, 642), Color(0.08, 0.08, 0.11))
	draw_rect(Rect2(500, -320, 22, 642), Color(0.08, 0.08, 0.11))

func make_box(border: Color) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.10, 0.95)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16; sb.content_margin_right = 16
	sb.content_margin_top = 12; sb.content_margin_bottom = 12
	return sb

func style_btn(btn: Button, accent: Color, w: int = 260, h: int = 36):
	btn.custom_minimum_size = Vector2(w, h)
	btn.add_theme_font_size_override("font_size", 14)
	var n = StyleBoxFlat.new()
	n.bg_color = accent.darkened(0.68); n.border_color = accent
	n.set_border_width_all(2); n.set_corner_radius_all(7)
	var hv = n.duplicate(); hv.bg_color = accent.darkened(0.38)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)
func build_lobby_hud():
	var layer = CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	
	# Верхня панель керування в лобі
	var top_bar = HBoxContainer.new()
	top_bar.position = Vector2(20, 18)
	top_bar.add_theme_constant_override("separation", 14)
	layer.add_child(top_bar)
	
	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 17)
	info_label.add_theme_stylebox_override("normal", make_box(Color(0.2, 0.85, 1.0)))
	top_bar.add_child(info_label)
	
	var btn_shop = Button.new()
	btn_shop.text = "МАГАЗИН / ОДЯГ [B]"
	style_btn(btn_shop, Color(1.0, 0.78, 0.2), 200, 44)
	btn_shop.pressed.connect(toggle_shop)
	top_bar.add_child(btn_shop)
	
	var btn_play = Button.new()
	btn_play.text = "ПОЧАТИ РІВЕНЬ ►"
	style_btn(btn_play, Color(0.2, 0.95, 0.55), 210, 44)
	btn_play.pressed.connect(func():
		var g = get_node_or_null("/root/Global")
		if g: g.save_game()
		if ResourceLoader.exists("res://Scenes/world.tscn"):
			get_tree().change_scene_to_file("res://Scenes/world.tscn")
	)
	top_bar.add_child(btn_play)
	
	# Вікно магазину та гардеробу (відкривається на B або кнопкою)
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	
	shop_panel = PanelContainer.new()
	shop_panel.visible = false
	shop_panel.add_theme_stylebox_override("panel", make_box(Color(1.0, 0.2, 0.48)))
	center.add_child(shop_panel)
	
	var hb = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	shop_panel.add_child(hb)
	
	# Ліва колонка: Одяг Давіда
	var l_vb = VBoxContainer.new()
	l_vb.add_theme_constant_override("separation", 8)
	hb.add_child(l_vb)
	
	var ol = Label.new(); ol.text = "ОБРАЗ ДАВІДА"; ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_vb.add_child(ol)
	for outfit in OUTFIT_COLORS:
		var ob = Button.new(); ob.text = outfit["name"]
		style_btn(ob, outfit["col"].lightened(0.3), 200, 34)
		ob.pressed.connect(func():
			var g = get_node_or_null("/root/Global")
			if g: g.hoodie_color = outfit["col"]; g.save_game()
			if player_node and player_node.get("hero_visual"): player_node.hero_visual.queue_redraw()
			refresh_ui()
		)
		l_vb.add_child(ob)
		
	var close_b = Button.new(); close_b.text = "ЗАКРИТИ І ТЕСТИТИ [B]"
	style_btn(close_b, Color(0.25, 0.85, 1.0), 200, 40)
	close_b.pressed.connect(toggle_shop)
	l_vb.add_child(close_b)
	
	var reset_b = Button.new(); reset_b.text = "Скинути прогрес"
	style_btn(reset_b, Color(0.9, 0.25, 0.3), 200, 30)
	reset_b.pressed.connect(func():
		var g = get_node_or_null("/root/Global")
		if g: g.reset_progress()
		if player_node and player_node.has_method("apply_saved_loadout"):
			player_node.apply_saved_loadout()
		refresh_ui()
	)
	l_vb.add_child(reset_b)
	
	# Права колонка: Зброя та броня
	var r_vb = VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 6)
	hb.add_child(r_vb)
	
	var sl = Label.new(); sl.text = "ЗБРОЯ ТА БРОНЯ (КЛАВІШІ 1-7)"; sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_vb.add_child(sl)
	for item in SHOP_ITEMS:
		var btn = Button.new()
		style_btn(btn, Color(1.0, 0.78, 0.2), 360, 34)
		btn.pressed.connect(func(): on_shop_item_pressed(item))
		r_vb.add_child(btn)
		shop_buttons[item["id"]] = btn

func on_shop_item_pressed(item: Dictionary):
	var g = get_node_or_null("/root/Global")
	if not g: return
	var id: String = item["id"]
	var price: int = item["price"]
	if id == "armor":
		if not g.has_armor and g.money >= price:
			g.money -= price; g.has_armor = true; g.save_game()
	elif g.owned_weapons.has(id):
		g.equipped_weapon = id; g.save_game()
	elif g.money >= price:
		g.money -= price; g.owned_weapons.append(id); g.equipped_weapon = id; g.save_game()
		
	if player_node and player_node.has_method("apply_saved_loadout"):
		player_node.apply_saved_loadout()
	refresh_ui()

func refresh_hud_only():
	var g = get_node_or_null("/root/Global")
	if not g or not info_label: return
	info_label.text = "БАЗА (ТИР) | РІВЕНЬ: %d/15 | ГРОШІ: %d$ | [WASD] Рух  [ЛКМ] Тест зброї  [1-7] Стволи" % [
		g.current_level, g.money
	]

func refresh_ui():
	refresh_hud_only()
	var g = get_node_or_null("/root/Global")
	if not g: return
	for item in SHOP_ITEMS:
		var id: String = item["id"]
		var btn: Button = shop_buttons.get(id)
		if not btn: continue
		if id == "armor":
			btn.text = "%s — %s" % [item["name"], ("КУПЛЕНО ✔" if g.has_armor else str(item["price"]) + "$")]
		elif g.owned_weapons.has(id):
			var state = "В РУКАХ ★" if g.equipped_weapon == id else "ВЗЯТИ В РУКИ"
			btn.text = "%s — %s" % [item["name"], state]
		else:
			btn.text = "%s — КУПИТИ (%d$)" % [item["name"], item["price"]]
