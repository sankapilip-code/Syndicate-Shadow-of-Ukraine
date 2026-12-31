extends Node2D

const ENEMY_SCENE = preload("res://Scenes/enemy.tscn")
const LOOT_SCENE = preload("res://Scenes/loot.tscn")

var current_level = 1
var level_finished = false
var is_dead = false
var was_started = false
var total_enemies = 0
var finale_triggered = false
var start_grace_timer = 0.5

var is_arriving = true
var bike_pos = Vector2(-745, 480)
var bike_angle = 0.0

var win_panel: PanelContainer
var death_panel: PanelContainer
var choice_panel: PanelContainer
var story_panel: PanelContainer
var win_stats_label: Label
var death_stats_label: Label
var story_label: Label
const HUD_SCRIPT = preload("res://Scripts/hud.gd")
const SFX_SCRIPT = preload("res://Scripts/sfx.gd")
const FX_SCRIPT = preload("res://Scripts/fx.gd")
const PAUSE_SCRIPT = preload("res://Scripts/pause.gd")
var hud: Control = null

const NAV_CELL = 24.0
const Hero = preload("res://Scripts/hero_draw.gd")
const Levels = preload("res://Scripts/levels.gd")
var theme_info = {}
var nav: AStarGrid2D
var walls = []
var rooms = []
var furniture = []
var doors = []
var trees = []
var grass_tufts = []
var max_companion: Node2D = null
var max_pos = Vector2(-390, 20)

var flashbangs = []
var flash_screen_alpha = 0.0
var flashbang_ammo = 2

var clue_pos = Vector2.ZERO
var clue_collected = false
var max_toilet_pos = Vector2.ZERO
var max_event_done = false
var need_find_max = false # 5 рівень: ворогів немає, але Макса ще не знайдено
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	randomize()
	var g = get_node_or_null("/root/Global")
	if g:
		if g.has_method("load_game"): g.load_game()
		current_level = g.current_level
	theme_info = Levels.info(current_level)
	build_detailed_house_level()
	spawn_level_enemies()
	spawn_map_pickups()
	if has_node("Player"):
		$Player.visible = false
		$Player.set_physics_process(false)
		$Player.global_position = bike_pos
		if g:
			if $Player.get("money") != null: $Player.money = g.money
			if $Player.has_method("apply_saved_loadout"): $Player.apply_saved_loadout()
	if g and g.max_saved_with_us and current_level >= 13:
		max_companion = Node2D.new()
		max_companion.z_index = 58
		max_companion.draw.connect(_on_max_draw)
		add_child(max_companion)
	add_child(SFX_SCRIPT.new())
	add_child(FX_SCRIPT.new())
	add_child(PAUSE_SCRIPT.new())
	style_hud()
	create_win_menu()
	create_death_menu()
	create_max_choice_menu()
	create_story_popup()
	show_story_msg("РІВЕНЬ %d/15: %s" % [current_level, theme_info["name"]])

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R and is_dead:
			get_tree().paused = false
			get_tree().reload_current_scene()
			return
		if level_finished or is_dead or is_arriving or finale_triggered:
			return
		if event.keycode == KEY_G and flashbang_ammo > 0 and has_node("Player"):
			throw_flashbang()
		elif (event.keycode == KEY_E or event.keycode == KEY_F) and has_node("Player"):
			kick_nearest_door()

func throw_flashbang():
	flashbang_ammo -= 1
	var p_pos = $Player.global_position
	var dir = (get_global_mouse_position() - p_pos).normalized()
	if dir == Vector2.ZERO: dir = Vector2.RIGHT
	flashbangs.append({"pos": p_pos + dir * 24.0, "vel": dir * 680.0, "timer": 1.35})

func kick_nearest_door():
	if not has_node("Player"): return
	var p_pos = $Player.global_position
	for d in doors:
		if d["center"].distance_to(p_pos) < 85.0:
			open_door(d, p_pos, true)

func open_door(door_data: Dictionary, pusher_pos: Vector2, is_kick: bool = false):
	if door_data["is_open"]: return
	door_data["is_open"] = true
	if is_instance_valid(door_data["col_shape"]):
		door_data["col_shape"].set_deferred("disabled", true)
	var vertical = door_data["vertical"]
	var hinge = door_data["hinge"]
	var push_sign = (-1.0 if pusher_pos.x < hinge.x else 1.0) if vertical else (1.0 if pusher_pos.y < hinge.y else -1.0)
	door_data["target_angle"] = door_data["angle"] + push_sign * (PI * 0.55)
	var stun_radius = 105.0 if is_kick else 80.0
	for en in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(en) and en.global_position.distance_to(door_data["center"]) < stun_radius:
			if en.has_method("stun"): en.stun(2.5)
			elif en.has_method("apply_stun"): en.apply_stun(2.5)
func add_wall(x: float, y: float, w: float, h: float):
	walls.append(Rect2(x, y, w, h))
	var body = StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = Vector2(x + w * 0.5, y + h * 0.5)
	var col = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = Vector2(w, h)
	col.shape = shape
	body.add_child(col)
	add_child(body)

func add_door(hinge_x: float, hinge_y: float, length: float, vertical: bool):
	var center = Vector2(hinge_x, hinge_y + length * 0.5) if vertical else Vector2(hinge_x + length * 0.5, hinge_y)
	var size = Vector2(16, length) if vertical else Vector2(length, 16)
	var sb = StaticBody2D.new()
	sb.collision_layer = 1
	sb.collision_mask = 1
	sb.position = center
	var cs = CollisionShape2D.new()
	var rect = RectangleShape2D.new()
	rect.size = size
	cs.shape = rect
	sb.add_child(cs)
	add_child(sb)
	var door_data = {
		"hinge": Vector2(hinge_x, hinge_y), "center": center,
		"length": length, "vertical": vertical,
		"angle": PI / 2.0 if vertical else 0.0, "target_angle": PI / 2.0 if vertical else 0.0,
		"is_open": false, "col_shape": cs
	}
	var area = Area2D.new()
	area.position = center
	area.collision_layer = 0
	area.collision_mask = 1
	var acs = CollisionShape2D.new()
	var arect = RectangleShape2D.new()
	arect.size = size + Vector2(56, 56)
	acs.shape = arect
	area.add_child(acs)
	area.body_entered.connect(func(body):
		if body.is_in_group("player") or body.is_in_group("enemies") or body.name == "Player":
			open_door(door_data, body.global_position, false)
	)
	add_child(area)
	doors.append(door_data)

func add_prop(x: float, y: float, w: float, h: float, col: Color, kind: String = "box", solid: bool = true):
	furniture.append({"rect": Rect2(x, y, w, h), "col": col, "kind": kind})
	if solid:
		var body = StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 1
		body.position = Vector2(x + w * 0.5, y + h * 0.5)
		var c = CollisionShape2D.new()
		var s = RectangleShape2D.new()
		s.size = Vector2(w, h)
		c.shape = s
		body.add_child(c)
		add_child(body)
func build_detailed_house_level():
	grass_tufts.clear()
	for i in range(420):
		grass_tufts.append(Vector2(randf_range(-1100, 2700), randf_range(-850, 850)))
	trees = [
		Vector2(randf_range(-520, -430), randf_range(-430, -340)),
		Vector2(randf_range(-520, -430), randf_range(330, 420)),
		Vector2(randf_range(2400, 2500), randf_range(-420, -330)),
		Vector2(randf_range(2400, 2500), randf_range(330, 420))
	]
	if current_level == 15:
		rooms = [{"rect": Rect2(-320, -450, 1280, 900), "col": Color(0.24, 0.08, 0.11), "floor": "carpet"}]
		add_wall(-340, -470, 1320, 22); add_wall(-340, 450, 1320, 22)
		add_wall(960, -470, 22, 942); add_wall(-340, -470, 22, 425); add_wall(-340, 45, 22, 427)
		add_door(-330, -45, 90, true)
		add_prop(180, -240, 56, 56, Color(0.28, 0.22, 0.25), "pillar")
		add_prop(180, 184, 56, 56, Color(0.28, 0.22, 0.25), "pillar")
		add_prop(520, -240, 56, 56, Color(0.28, 0.22, 0.25), "pillar")
		add_prop(520, 184, 56, 56, Color(0.28, 0.22, 0.25), "pillar")
		add_prop(740, -140, 90, 280, Color(0.36, 0.16, 0.08), "desk")
		build_nav()
		return

	# Кожен рівень має своє планування, яке не міняється при повторі
	seed(current_level * 7919)
	build_big_house()
	randomize()
	build_nav()

# Великий будинок: сітка кімнат, двері завжди з'єднують усі кімнати
func build_big_house():
	var cols: int = theme_info["cols"]
	var rows = 3
	var rw = float(theme_info["rw"])
	var rh = float(theme_info["rh"])
	var left = -260.0
	var top = -rh * 1.5
	add_outer_walls(left, top, rw * cols, rh * rows)
	var right = left + rw * cols
	trees[2] = Vector2(right + 170, -370)
	trees[3] = Vector2(right + 170, 370)

	# Випадковий лабіринт (обхід у глибину)
	var opened = {}
	var visited = {Vector2i(0, 1): true}
	var stack = [Vector2i(0, 1)]
	while not stack.is_empty():
		var cur: Vector2i = stack.back()
		var options = []
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = cur + d
			if n.x >= 0 and n.x < cols and n.y >= 0 and n.y < rows and not visited.has(n):
				options.append(n)
		if options.is_empty():
			stack.pop_back()
			continue
		var next: Vector2i = options.pick_random()
		opened[[cur, next]] = true
		opened[[next, cur]] = true
		visited[next] = true
		stack.append(next)

	for c in range(cols):
		for r in range(rows):
			var cell = Vector2i(c, r)
			var x = left + c * rw
			var y = top + r * rh
			# Додаткові двері (30%), щоб були обхідні шляхи
			if c < cols - 1:
				if randf() < theme_info["open"]:
					pass # відкритий простір без стіни
				elif opened.has([cell, cell + Vector2i.RIGHT]) or randf() < theme_info["extra"]:
					add_vwall(x + rw - 10, y, y + rh, [y + rh * 0.5 - 45])
				else:
					add_wall(x + rw - 10, y, 20, rh)
			if r < rows - 1:
				if randf() < theme_info["open"]:
					pass
				elif opened.has([cell, cell + Vector2i.DOWN]) or randf() < theme_info["extra"]:
					add_hwall(y + rh - 10, x, x + rw, [x + rw * 0.5 - 45])
				else:
					add_wall(x, y + rh - 10, rw, 20)

			var kind = theme_info["kinds"].pick_random()
			if cell == Vector2i(1, 0): kind = "bath"
			furnish_room(Rect2(x, y, rw, rh), kind)

	max_toilet_pos = Vector2(left + rw * 1.5, top + rh * 0.5)
	clue_pos = Vector2(left + rw * (cols - 0.5), top + rh * 0.5)

# Меблі стоять у кутках, щоб не закривати двері
func furnish_room(rect: Rect2, kind: String):
	var floors = {
		"living": [Color(0.34, 0.22, 0.14), "wood"],
		"bedroom": [Color(0.20, 0.23, 0.32), "carpet"],
		"kitchen": [Color(0.42, 0.40, 0.34), "tile_k"],
		"storage": [Color(0.22, 0.25, 0.26), "concrete"],
		"office": [Color(0.25, 0.16, 0.18), "carpet"],
		"hall": [Color(0.24, 0.20, 0.22), "concrete"],
		"bath": [Color(0.32, 0.36, 0.41), "tile"]
	}
	rooms.append({"rect": rect, "col": floors[kind][0] * theme_info["tint"], "floor": floors[kind][1]})
	var p = rect.position + Vector2(12, 12)
	var q = rect.end - Vector2(12, 12)
	var brown = Color(0.42, 0.21, 0.10)
	var grey = Color(0.55, 0.58, 0.62)
	if kind in ["living", "bedroom", "office"]:
		var mid = rect.get_center()
		add_prop(mid.x - 90, mid.y - 60, 180, 120, Color(0.5, 0.12, 0.16, 0.75), "rug", false)
	match kind:
		"hall":
			add_prop(p.x + 30, p.y + 30, 50, 50, Color(0.35, 0.3, 0.34), "pillar")
			add_prop(q.x - 80, p.y + 30, 50, 50, Color(0.35, 0.3, 0.34), "pillar")
			add_prop(p.x + 30, q.y - 80, 50, 50, Color(0.35, 0.3, 0.34), "pillar")
			add_prop(q.x - 80, q.y - 80, 50, 50, Color(0.35, 0.3, 0.34), "pillar")
		"living":
			add_prop(p.x, p.y, 130, 55, Color(0.18, 0.35, 0.30), "sofa")
			add_prop(q.x - 110, p.y, 110, 30, Color(0.08, 0.08, 0.1), "tv")
			add_prop(p.x, q.y - 70, 90, 70, brown, "table")
			add_prop(q.x - 40, q.y - 40, 40, 40, Color(0.16, 0.45, 0.2), "plant")
		"bedroom":
			add_prop(p.x, p.y, 90, 100, Color(0.75, 0.75, 0.82), "bed")
			add_prop(q.x - 110, p.y, 110, 45, brown, "wardrobe")
			add_prop(q.x - 50, q.y - 50, 50, 50, brown, "table")
		"kitchen":
			add_prop(p.x, p.y, 130, 45, grey, "stove")
			add_prop(q.x - 50, p.y, 50, 90, Color(0.9, 0.92, 0.95), "fridge")
			add_prop(p.x + 40, q.y - 90, 90, 60, brown, "table")
		"storage":
			add_prop(p.x, p.y, 60, 60, Color(0.55, 0.38, 0.18), "crate")
			add_prop(p.x + 60, p.y, 60, 60, Color(0.45, 0.30, 0.14), "crate")
			add_prop(q.x - 45, p.y, 45, 45, Color(0.6, 0.18, 0.14), "barrel")
			add_prop(q.x - 45, p.y + 45, 45, 45, Color(0.18, 0.35, 0.55), "barrel")
			add_prop(q.x - 120, q.y - 80, 120, 80, Color(0.55, 0.38, 0.18), "crate")
		"office":
			add_prop(p.x, p.y, 130, 60, brown, "desk")
			add_prop(q.x - 120, p.y, 120, 35, brown, "wardrobe")
			add_prop(q.x - 90, q.y - 55, 90, 55, grey, "safe")
		"bath":
			add_prop(p.x, p.y, 120, 60, Color(0.85, 0.93, 0.98), "bath")
			add_prop(q.x - 42, p.y, 42, 52, Color(0.95, 0.96, 1.0), "toilet")
			add_prop(q.x - 52, q.y - 42, 52, 42, Color(0.92, 0.94, 0.98), "sink")

# --- Пошук шляху для ворогів ---
func build_nav():
	var area: Rect2 = rooms[0]["rect"]
	for r in rooms:
		area = area.merge(r["rect"])
	area = area.grow(360)
	nav = AStarGrid2D.new()
	nav.region = Rect2i(Vector2i((area.position / NAV_CELL).floor()), Vector2i((area.size / NAV_CELL).ceil()))
	nav.cell_size = Vector2(NAV_CELL, NAV_CELL)
	nav.offset = Vector2(NAV_CELL, NAV_CELL) * 0.5
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	var solids = walls.duplicate()
	for f in furniture:
		if f["kind"] != "rug": solids.append(f["rect"])
	for s in solids:
		# Запас під розмір тіла ворога
		var big: Rect2 = s.grow_individual(13, 24, 13, 16)
		var from = Vector2i((big.position / NAV_CELL).floor())
		var to = Vector2i((big.end / NAV_CELL).ceil())
		for cx in range(from.x, to.x):
			for cy in range(from.y, to.y):
				var id = Vector2i(cx, cy)
				if nav.is_in_boundsv(id) and big.has_point(Vector2(id) * NAV_CELL + nav.offset):
					nav.set_point_solid(id)

func free_cell(pos: Vector2) -> Vector2i:
	var start = Vector2i((pos / NAV_CELL).floor())
	for radius in range(0, 8):
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				var id = start + Vector2i(dx, dy)
				if nav.is_in_boundsv(id) and not nav.is_point_solid(id):
					return id
	return start

func free_pos(pos: Vector2) -> Vector2:
	return Vector2(free_cell(pos)) * NAV_CELL + nav.offset

func get_nav_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a = free_cell(from)
	var b = free_cell(to)
	if not nav.is_in_boundsv(a) or not nav.is_in_boundsv(b):
		return PackedVector2Array()
	return nav.get_point_path(a, b, true)

# Зовнішні стіни з вхідними дверима зліва
func add_outer_walls(left: float, top: float, w: float, h: float):
	var right = left + w
	var bottom = top + h
	add_wall(left - 20, top - 20, w + 40, 22)
	add_wall(left - 20, bottom, w + 40, 22)
	add_wall(right, top - 20, 22, h + 42)
	add_wall(left - 20, top - 20, 22, -45 - (top - 20))
	add_wall(left - 20, 45, 22, bottom + 22 - 45)
	add_door(left - 10, -45, 90, true)

# Горизонтальна стіна з прорізами під двері (door_xs - зліва направо)
func add_hwall(y: float, x_from: float, x_to: float, door_xs: Array):
	var cur = x_from
	for dx in door_xs:
		add_wall(cur, y, dx - cur, 20)
		add_door(dx, y + 10, 90, false)
		cur = dx + 90
	add_wall(cur, y, x_to - cur, 20)

# Вертикальна стіна з прорізами під двері (door_ys - згори вниз)
func add_vwall(x: float, y_from: float, y_to: float, door_ys: Array):
	var cur = y_from
	for dy in door_ys:
		add_wall(x, cur, 20, dy - cur)
		add_door(x + 10, dy, 90, true)
		cur = dy + 90
	add_wall(x, cur, 20, y_to - cur)

func make_room(x: float, y: float, w: float, h: float, col: Color, floor_type: String) -> Dictionary:
	return {"rect": Rect2(x, y, w, h), "col": col, "floor": floor_type}

func spawn_map_pickups():
	var count = randi_range(7, 10)
	for i in range(count):
		if rooms.is_empty(): break
		var r = rooms[randi() % rooms.size()]["rect"]
		var pos = Vector2(randf_range(r.position.x + 70, r.end.x - 70), randf_range(r.position.y + 70, r.end.y - 70))
		var item = LOOT_SCENE.instantiate()
		if ResourceLoader.exists("res://Scenes/loot.gd"): item.set_script(load("res://Scenes/loot.gd"))
		if i % 3 == 0:
			item.set("loot_type", "medkit"); item.set("amount", 25)
		elif i % 3 == 1:
			item.set("loot_type", "ammo")
		else:
			item.set("loot_type", "money"); item.set("amount", randi_range(8, 20))
		item.global_position = free_pos(pos)
		add_child(item)

func spawn_level_enemies():
	for child in get_children():
		if child.is_in_group("enemies") or child.name.begins_with("Enemy"):
			child.queue_free()
	if current_level == 15:
		for pos in [Vector2(120, -280), Vector2(120, 280), Vector2(580, -260), Vector2(580, 260)]:
			var g_e = ENEMY_SCENE.instantiate()
			g_e.global_position = pos; g_e.set("enemy_role", "guard"); g_e.set("weapon_type", "ak47")
			add_child(g_e)
		var boss = ENEMY_SCENE.instantiate()
		boss.global_position = Vector2(790, 0); boss.set("enemy_role", "boss"); boss.set("weapon_type", "knuckles")
		add_child(boss)
		total_enemies = 5; was_started = true
		return
		
	var available_weapons = ["pistol", "knife"]
	if current_level >= 3: available_weapons.append("uzi")
	if current_level >= 5: available_weapons.append("shotgun")
	if current_level >= 7: available_weapons.append("ak47")
	if current_level >= 11: available_weapons.append("ak47")
	
	var cnt = 4 + current_level
	
	var used_positions: Array[Vector2] = []
	var spawned = 0
	var attempts = 0
	while spawned < cnt and attempts < 600:
		attempts += 1
		var room_data = rooms[randi() % rooms.size()]
		if room_data["floor"] == "tile": continue
		var r: Rect2 = room_data["rect"]
		if r.size.x < 200 or r.size.y < 180: continue
		var pos = Vector2(randf_range(r.position.x + 75, r.end.x - 75), randf_range(r.position.y + 75, r.end.y - 75))
		if pos.distance_to(Vector2(-240, 0)) < 250.0: continue
		var too_close = false
		for up in used_positions:
			if up.distance_to(pos) < 105.0:
				too_close = true; break
		if too_close: continue
		pos = free_pos(pos)
		used_positions.append(pos)
		
		var e = ENEMY_SCENE.instantiate()
		e.global_position = pos
		var is_guard = current_level >= 4 and randf() < (current_level - 3) * 0.08
		e.set("enemy_role", "guard" if is_guard else "bandit")
		e.set("weapon_type", available_weapons[randi() % available_weapons.size()])
		add_child(e)
		spawned += 1
	total_enemies = spawned; was_started = true

func get_player_hp() -> int:
	if not has_node("Player"): return 100
	var p = $Player
	for prop in ["hp", "health", "current_hp", "player_hp"]:
		if p.get(prop) != null: return int(p.get(prop))
	return 100
func _process(delta):
	for d in doors:
		d["angle"] = lerp_angle(d["angle"], d["target_angle"], delta * 12.0)
		if not d["is_open"] and has_node("Player") and $Player.visible:
			if d["center"].distance_to($Player.global_position) < 62.0:
				open_door(d, $Player.global_position, false)
	if flash_screen_alpha > 0.0:
		flash_screen_alpha = max(0.0, flash_screen_alpha - delta * 1.4)
	for i in range(flashbangs.size() - 1, -1, -1):
		var fb = flashbangs[i]
		fb["pos"] += fb["vel"] * delta
		fb["vel"] = fb["vel"].lerp(Vector2.ZERO, delta * 5.0)
		fb["timer"] -= delta
		if fb["timer"] <= 0.0:
			explode_flashbang(fb["pos"])
			flashbangs.remove_at(i)
	if is_arriving:
		var target_stop = Vector2(-345, 0)
		bike_pos = bike_pos.move_toward(target_stop, delta * 420.0)
		bike_angle = 0.0
		if has_node("Player"):
			$Player.global_position = bike_pos
		if bike_pos.distance_to(target_stop) < 8.0:
			is_arriving = false
			bike_angle = 0.0
			if has_node("Player"):
				$Player.global_position = Vector2(-315, 0)
				$Player.visible = true
				$Player.set_physics_process(true)
		queue_redraw()
		return
	if start_grace_timer > 0.0:
		start_grace_timer -= delta
	if max_companion and has_node("Player") and $Player.visible:
		var target_follow = $Player.global_position - Vector2.from_angle($Player.rotation) * 52.0
		max_pos = max_pos.lerp(target_follow, delta * 5.5)
		max_companion.global_position = max_pos
		max_companion.rotation = $Player.rotation
		max_companion.queue_redraw()
	if has_node("Player") and not is_dead and not level_finished and not finale_triggered:
		if get_player_hp() <= 0:
			trigger_death()
	if has_node("Player") and $Player.visible and not level_finished and not is_dead:
		check_story_triggers()
	if was_started and start_grace_timer <= 0.0 and not level_finished and not is_dead and not finale_triggered:
		var alive_enemies = []
		for en in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(en) and not en.is_queued_for_deletion():
				var en_hp = en.get("hp") if en.get("hp") != null else en.get("health")
				if en_hp == null or en_hp > 0:
					alive_enemies.append(en)
					if current_level == 15 and en.get("enemy_role") == "boss" and en_hp != null and en_hp <= 1:
						trigger_boss_finale(en)
						return
		if alive_enemies.is_empty():
			# Рівень 5 не завершується без вибору щодо Макса, HUD показує дорогу до нього
			need_find_max = current_level == 5 and not max_event_done
			var choosing = choice_panel and choice_panel.visible
			if not need_find_max and not choosing: trigger_level_win()
	update_hud_text()
	queue_redraw()

func explode_flashbang(pos: Vector2):
	flash_screen_alpha = 0.75
	get_tree().call_group("sfx", "play", "boom")
	get_tree().call_group("fx", "shake", 12.0)
	var space_state = get_world_2d().direct_space_state
	for en in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(en): continue
		if en.global_position.distance_to(pos) <= 360.0:
			var query = PhysicsRayQueryParameters2D.create(pos, en.global_position)
			var res = space_state.intersect_ray(query)
			if res.is_empty() or res.collider == en:
				if en.has_method("stun"): en.stun(5.0)
				elif en.has_method("apply_stun"): en.apply_stun(5.0)

func check_story_triggers():
	var p_pos = $Player.global_position
	var story_levels = [1, 3, 10]
	if not clue_collected and story_levels.has(current_level):
		if p_pos.distance_to(clue_pos) < 65.0:
			clue_collected = true
			if current_level == 1: show_story_msg("ЗНАЙДЕНО ЗАПИСИ: В блокноті вказані адреси людей організації у Звягелі.")
			elif current_level == 3: show_story_msg("ДОКУМЕНТИ: Ти дізнався ім'я заступника глави організації — ВОРОН!")
			elif current_level == 10: show_story_msg("ДОПИТ ЗАСТУПНИКА ВОРОНА: Він здав адреси всієї охорони та головної бази!")
	if current_level == 5 and not max_event_done:
		if p_pos.distance_to(max_toilet_pos) < 85.0:
			max_event_done = true
			get_tree().paused = true
			if choice_panel: choice_panel.visible = true

func get_level_story(lvl: int) -> String:
	match lvl:
		1: return "ЗВЯГЕЛЬ. БУДИНОК #1 ЗАЧИЩЕНО.\nДавід знайшов записи з адресами людей кримінальної організації!"
		3: return "ЗВЯГЕЛЬ. БУДИНОК #3.\nУ документах вказано ім'я заступника глави організації — ВОРОН."
		10: return "ДОПИТ ЗАСТУПНИКА ВОРОНА:\nВін здав адреси всієї охорони та місцезнаходження головної бази!"
		13:
			var g = get_node_or_null("/root/Global")
			if g and g.max_saved_with_us:
				return "Вночі бандити приходили за Максом, але він встиг сховатися. Тепер Макс іде за спиною у Давіда!"
			return "ЗВЯГЕЛЬ. БУНКЕР ЗАЧИЩЕНО.\nДавід згадує хлопчика, якого залишив у лікарні. Далі він іде сам..."
		_: return "ЗВЯГЕЛЬ. РАЙОН #" + str(lvl) + " ЗАЧИЩЕНО.\nДавід продовжує помсту за свою сім'ю..."

func trigger_boss_finale(_boss_node = null):
	if finale_triggered: return
	finale_triggered = true
	get_tree().paused = true
	var g = get_node_or_null("/root/Global")
	var with_max = g.max_saved_with_us if g else false
	if with_max: show_story_msg("ХОРОША КІНЦІВКА!\nГлава схопив Давіда за горло (1 HP), але Макс підкрався зі спини і вбив Главу ножем! Ви вижили разом.")
	else: show_story_msg("СУМНА КІНЦІВКА...\nГлава схопив Давіда за горло. Давід встиг вдарити його ножем і вбити, але Глава встиг задушити Давіда...")
	await get_tree().create_timer(4.5, true).timeout
	get_tree().paused = false
	if with_max: trigger_level_win()
	else: trigger_death()

func trigger_level_win():
	if level_finished: return
	level_finished = true
	get_tree().call_group("sfx", "play", "win")
	var g = get_node_or_null("/root/Global")
	if g:
		if has_node("Player"):
			if $Player.get("money") != null: g.money = $Player.money
			if $Player.has_method("save_loadout_to_global"): $Player.save_loadout_to_global()
		g.current_level = min(15, current_level + 1)
		g.max_level = max(g.max_level, g.current_level)
		if g.has_method("save_game"): g.save_game()
	if win_stats_label:
		win_stats_label.text = "%s\n\nЗнищено ворогів: %d" % [get_level_story(current_level), total_enemies]
	if win_panel: win_panel.visible = true

func trigger_death():
	if is_dead: return
	is_dead = true
	get_tree().call_group("sfx", "play", "death")
	var g = get_node_or_null("/root/Global")
	if g and has_node("Player") and $Player.get("money") != null:
		g.money = $Player.money
		if g.has_method("save_game"): g.save_game()
	if death_stats_label:
		death_stats_label.text = "Рівень %d: %s\nЗалишилось ворогів: %d" % [current_level, theme_info["name"], get_tree().get_nodes_in_group("enemies").size()]
	if death_panel:
		death_panel.visible = true
	get_tree().paused = true
func _draw():
	draw_rect(Rect2(-1400, -1200, 4400, 2400), theme_info["ground"])
	for gt in grass_tufts:
		draw_line(gt, gt + Vector2(-3, -7), theme_info["ground"].lightened(0.18), 2.0)
		draw_line(gt, gt + Vector2(3, -6), theme_info["ground"].darkened(0.25), 2.0)
	draw_rect(Rect2(-950, 440, 490, 90), Color(0.16, 0.17, 0.19))
	draw_rect(Rect2(-550, -35, 90, 565), Color(0.16, 0.17, 0.19))
	draw_rect(Rect2(-550, -35, 290, 70), Color(0.20, 0.21, 0.24))
	for r in rooms:
		var rect: Rect2 = r["rect"]
		draw_rect(rect, r["col"])
		if r["floor"] == "wood":
			for y in range(int(rect.position.y) + 18, int(rect.end.y), 18):
				draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(0.18, 0.11, 0.06, 0.55), 1.5)
		elif r["floor"].begins_with("tile"):
			for x in range(int(rect.position.x) + 28, int(rect.end.x), 28):
				draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), Color(0.2, 0.23, 0.27, 0.6), 1.0)
			for y in range(int(rect.position.y) + 28, int(rect.end.y), 28):
				draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(0.2, 0.23, 0.27, 0.6), 1.0)
		draw_rect(rect, Color(0.05, 0.05, 0.07), false, 3.0)
	for f in furniture:
		var fr: Rect2 = f["rect"]
		draw_rect(Rect2(fr.position + Vector2(4, 5), fr.size), Color(0, 0, 0, 0.3))
		draw_rect(fr, f["col"])
		draw_rect(fr, Color(0.04, 0.04, 0.06), false, 2.0)
		draw_details(fr, f["kind"], f["col"])
	var story_levels = [1, 3, 10]
	if not clue_collected and story_levels.has(current_level):
		draw_circle(clue_pos, 15, Color(1.0, 0.85, 0.2, 0.4))
		draw_rect(Rect2(clue_pos.x - 8, clue_pos.y - 10, 16, 20), Color(0.96, 0.94, 0.82))
	if current_level == 5 and not max_event_done:
		draw_circle(max_toilet_pos, 18, Color(0.2, 0.65, 1.0, 0.35))
		draw_rect(Rect2(max_toilet_pos.x - 9, max_toilet_pos.y - 9, 18, 18), Color(0.2, 0.55, 0.95))
	for w in walls:
		draw_rect(w, theme_info["wall"])
		draw_rect(w, theme_info["wall"].lightened(0.3), false, 1.5)
	for d in doors:
		var p1 = d["hinge"]
		var p2 = p1 + Vector2.from_angle(d["angle"]) * d["length"]
		draw_line(p1, p2, Color(0.68, 0.38, 0.16), 9.0)
	for t in trees:
		draw_circle(t + Vector2(6, 8), 44, Color(0, 0, 0, 0.35))
		draw_circle(t, 42, Color(0.09, 0.25, 0.11))
		draw_circle(t - Vector2(8, 8), 26, Color(0.15, 0.38, 0.16))
	draw_david_bicycle(bike_pos, bike_angle, is_arriving)
	for fb in flashbangs:
		draw_circle(fb["pos"], 6, Color(0.25, 0.35, 0.25))
		draw_circle(fb["pos"], 3, Color(1.0, 0.9, 0.3))
	if flash_screen_alpha > 0.0:
		draw_rect(Rect2(-1800, -1400, 5000, 2800), Color(1.0, 1.0, 1.0, flash_screen_alpha))

# Дрібні деталі меблів
func draw_details(r: Rect2, kind: String, col: Color):
	var c = r.get_center()
	var dark = col.darkened(0.35)
	var light = col.lightened(0.3)
	match kind:
		"rug": draw_rect(r.grow(-12), light, false, 3.0)
		"sofa":
			draw_rect(Rect2(r.position, Vector2(r.size.x, 16)), dark)
			draw_line(Vector2(c.x, r.position.y + 16), Vector2(c.x, r.end.y), dark, 2.0)
		"bed":
			draw_rect(Rect2(r.position + Vector2(10, 8), Vector2(r.size.x - 20, 24)), Color.WHITE)
			draw_rect(Rect2(r.position + Vector2(0, 42), r.size - Vector2(0, 42)), Color(0.55, 0.14, 0.18))
		"tv": draw_rect(r.grow(-6), Color(0.3, 0.7, 1.0))
		"stove":
			for k in range(3):
				draw_circle(Vector2(r.position.x + 25 + k * 40, c.y), 13, Color(0.1, 0.1, 0.12))
		"fridge": draw_line(Vector2(r.position.x, c.y), Vector2(r.end.x, c.y), dark, 3.0)
		"wardrobe":
			draw_line(Vector2(c.x, r.position.y), Vector2(c.x, r.end.y), dark, 3.0)
			draw_circle(c + Vector2(-8, 0), 3, light); draw_circle(c + Vector2(8, 0), 3, light)
		"crate":
			draw_line(r.position, r.end, dark, 3.0)
			draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), dark, 3.0)
		"barrel": draw_circle(c, 18, light); draw_circle(c, 12, col)
		"table", "desk":
			draw_rect(r.grow(-7), light)
			draw_rect(Rect2(c - Vector2(10, 7), Vector2(20, 14)), Color(0.9, 0.9, 0.85))
		"plant": draw_circle(c, 17, light); draw_circle(c, 9, dark)
		"safe": draw_circle(c, 12, dark); draw_circle(c, 4, Color(1.0, 0.8, 0.2))
		"bath": draw_rect(r.grow(-10), Color(0.45, 0.75, 0.95))
		"toilet", "sink": draw_circle(c, 13, Color(0.6, 0.75, 0.85))

func _on_max_draw():
	if not max_companion: return
	var black = Color(0.05, 0.05, 0.07)
	max_companion.draw_rect(Rect2(-10, -6, 20, 16), Color(0.2, 0.55, 0.95))
	max_companion.draw_rect(Rect2(-10, -6, 20, 16), black, false, 1.5)
	max_companion.draw_rect(Rect2(-8, -20, 16, 14), Color(0.95, 0.76, 0.62))
	max_companion.draw_rect(Rect2(-8, -20, 16, 14), black, false, 1.5)
	max_companion.draw_rect(Rect2(-9, -24, 18, 6), Color(0.85, 0.68, 0.25))

func draw_david_bicycle(pos: Vector2, ang: float, with_rider: bool):
	var g = get_node_or_null("/root/Global")
	var black = Color(0.05, 0.05, 0.08)
	var frame_col = Color(0.90, 0.16, 0.22)
	var chrome = Color(0.88, 0.92, 0.98)
	var look = Hero.make_look(g.menu_data if g else {})
	var skin = look["skin"]
	var hoodie = look["body"]
	var pants = look["pants"]
	var pedal_phase = Time.get_ticks_msec() * 0.016 if with_rider else 0.0
	var bounce = sin(pedal_phase * 2.0) * 1.2 if with_rider else 0.0
	draw_set_transform(pos, ang, Vector2.ONE)
	draw_rect(Rect2(-42, 14, 84, 6), Color(0, 0, 0, 0.45))
	for wx in [-26, 26]:
		draw_circle(Vector2(wx, 4), 14, black)
		draw_circle(Vector2(wx, 4), 10, Color(0.24, 0.26, 0.30))
		draw_circle(Vector2(wx, 4), 4, chrome)
		for sp in range(4):
			var sa = pedal_phase + sp * (PI * 0.25)
			draw_line(Vector2(wx, 4) - Vector2.from_angle(sa) * 9, Vector2(wx, 4) + Vector2.from_angle(sa) * 9, Color(0.65, 0.7, 0.78), 1.2)
	draw_line(Vector2(-26, 4), Vector2(-3, 4), frame_col, 4.0)
	draw_line(Vector2(-26, 4), Vector2(-11, -13), frame_col, 4.0)
	draw_line(Vector2(-11, -13), Vector2(15, -13), frame_col, 4.0)
	draw_line(Vector2(-3, 4), Vector2(-11, -13), frame_col, 4.0)
	draw_line(Vector2(-3, 4), Vector2(15, -13), frame_col, 4.0)
	draw_line(Vector2(15, -13), Vector2(26, 4), chrome, 4.0)
	draw_line(Vector2(13, -19), Vector2(19, -19), black, 4.0)
	draw_circle(Vector2(21, -13), 3.0, Color(1.0, 0.92, 0.35))
	draw_rect(Rect2(-17, -17, 11, 4), black)
	if with_rider:
		var foot_off = Vector2(cos(pedal_phase) * 7.0, sin(pedal_phase) * 6.0)
		var back_foot = -foot_off
		draw_line(Vector2(-11, -15 + bounce), Vector2(-3, 4) + back_foot, pants.darkened(0.25), 5.0)
		draw_rect(Rect2(-7 + back_foot.x, 2 + back_foot.y, 9, 4), Color(0.75, 0.75, 0.78))
		var torso = PackedVector2Array([Vector2(-18, -15 + bounce), Vector2(-4, -15 + bounce), Vector2(1, -34 + bounce), Vector2(-14, -35 + bounce)])
		draw_colored_polygon(torso, hoodie)
		draw_polyline(torso + PackedVector2Array([Vector2(-18, -15 + bounce)]), black, 1.8)
		Hero.head(self, Vector2(-4, -44 + bounce), look, 1.0)
		draw_line(Vector2(-4, -30 + bounce), Vector2(15, -19), hoodie, 5.5)
		draw_circle(Vector2(15, -19), 3.5, skin)
		draw_line(Vector2(-11, -15 + bounce), Vector2(-3, 4) + foot_off, pants, 5.5)
		draw_rect(Rect2(-7 + foot_off.x, 2 + foot_off.y, 10, 4.5), Color.WHITE)
		draw_rect(Rect2(-7 + foot_off.x, 2 + foot_off.y, 10, 4.5), black, false, 1.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func style_hud():
	if has_node("HUD"):
		for child in $HUD.get_children():
			if child is Label: child.visible = false
	if has_node("CanvasLayer/Label"):
		$CanvasLayer/Label.visible = false
	var layer = CanvasLayer.new(); layer.layer = 15; add_child(layer)
	hud = HUD_SCRIPT.new()
	hud.world = self
	layer.add_child(hud)

func update_hud_text():
	if not hud: return
	hud.visible = not is_dead and not level_finished
	hud.queue_redraw()

func make_neon_button(txt: String, col: Color) -> Button:
	var btn = Button.new(); btn.text = txt; btn.custom_minimum_size = Vector2(360, 52)
	btn.process_mode = Node.PROCESS_MODE_ALWAYS
	btn.add_theme_font_size_override("font_size", 19)
	var norm = StyleBoxFlat.new(); norm.bg_color = col.darkened(0.55); norm.border_color = col
	norm.set_border_width_all(2); norm.set_corner_radius_all(26)
	norm.shadow_color = Color(col.r, col.g, col.b, 0.3); norm.shadow_size = 6
	var hov = norm.duplicate(); hov.bg_color = col.darkened(0.2); hov.shadow_size = 12
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return btn

func make_neon_card(border_col: Color) -> PanelContainer:
	var panel = PanelContainer.new(); panel.custom_minimum_size = Vector2(520, 430)
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -260; panel.offset_right = 260; panel.offset_top = -215; panel.offset_bottom = 215
	var sb = StyleBoxFlat.new(); sb.bg_color = Color(0.06, 0.05, 0.11, 0.98); sb.border_color = border_col
	sb.border_width_top = 10; sb.border_width_bottom = 2; sb.border_width_left = 2; sb.border_width_right = 2
	sb.set_corner_radius_all(22); sb.set_content_margin_all(24)
	sb.shadow_color = Color(border_col.r, border_col.g, border_col.b, 0.35); sb.shadow_size = 30
	panel.add_theme_stylebox_override("panel", sb)
	return panel

# Череп для вікна смерті
func make_skull() -> Control:
	var icon = Control.new()
	icon.custom_minimum_size = Vector2(0, 92)
	icon.draw.connect(func():
		var c = Vector2(icon.size.x * 0.5, 42)
		var bone = Color(0.93, 0.92, 0.86)
		var dark = Color(0.08, 0.03, 0.07)
		icon.draw_circle(c, 44, Color(1.0, 0.2, 0.35, 0.18))
		icon.draw_circle(c + Vector2(0, -4), 30, bone)
		icon.draw_rect(Rect2(c.x - 18, c.y + 14, 36, 22), bone)
		icon.draw_circle(c + Vector2(-12, 0), 9, dark)
		icon.draw_circle(c + Vector2(12, 0), 9, dark)
		icon.draw_colored_polygon(PackedVector2Array([c + Vector2(0, 8), c + Vector2(-5, 17), c + Vector2(5, 17)]), dark)
		for tx in [-9, 0, 9]:
			icon.draw_line(c + Vector2(tx, 24), c + Vector2(tx, 36), dark, 3.0)
	)
	return icon

func create_win_menu():
	win_panel = make_neon_card(Color(0.2, 0.95, 0.45))
	win_panel.visible = false
	$CanvasLayer.add_child(win_panel)
	var vbox = VBoxContainer.new(); vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16); win_panel.add_child(vbox)
	var t = Label.new(); t.text = "РІВЕНЬ ПРОЙДЕНО!"; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 28); t.add_theme_color_override("font_color", Color(0.2, 0.95, 0.45))
	vbox.add_child(t)
	win_stats_label = Label.new(); win_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD; win_stats_label.add_theme_font_size_override("font_size", 17)
	vbox.add_child(win_stats_label)
	var b1 = make_neon_button("У ЛОБІ / МАГАЗИН", Color(0.2, 0.95, 0.45))
	b1.pressed.connect(func():
		get_tree().paused = false
		if ResourceLoader.exists("res://Scenes/menu.tscn"): get_tree().change_scene_to_file("res://Scenes/menu.tscn")
		elif ResourceLoader.exists("res://Scenes/menu 1.tscn"): get_tree().change_scene_to_file("res://Scenes/menu 1.tscn")
		else: get_tree().reload_current_scene()
	)
	vbox.add_child(b1)

func create_death_menu():
	death_panel = make_neon_card(Color(1.0, 0.2, 0.35))
	death_panel.visible = false
	var dim = ColorRect.new()
	dim.color = Color(0.12, 0.0, 0.03, 0.72)
	dim.visible = false
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	$CanvasLayer.add_child(dim)
	$CanvasLayer.add_child(death_panel)
	death_panel.visibility_changed.connect(func(): dim.visible = death_panel.visible)
	var vbox = VBoxContainer.new(); vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14); death_panel.add_child(vbox)
	var t = Label.new(); t.text = "ТИ ЗАГИНУВ"; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 44); t.add_theme_color_override("font_color", Color(1.0, 0.25, 0.4))
	t.add_theme_color_override("font_outline_color", Color(0.3, 0.0, 0.05)); t.add_theme_constant_override("outline_size", 10)
	vbox.add_child(make_skull())
	vbox.add_child(t)
	death_stats_label = Label.new(); death_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_stats_label.add_theme_font_size_override("font_size", 17); vbox.add_child(death_stats_label)
	var b_retry = make_neon_button("ПОВТОРИТИ РІВЕНЬ (R)", Color(1.0, 0.2, 0.35))
	b_retry.pressed.connect(func(): get_tree().paused = false; get_tree().reload_current_scene())
	vbox.add_child(b_retry)
	var b_lobby = make_neon_button("У ЛОБІ / МАГАЗИН", Color(0.25, 0.85, 1.0))
	b_lobby.pressed.connect(func():
		get_tree().paused = false
		if ResourceLoader.exists("res://Scenes/menu.tscn"): get_tree().change_scene_to_file("res://Scenes/menu.tscn")
		elif ResourceLoader.exists("res://Scenes/menu 1.tscn"): get_tree().change_scene_to_file("res://Scenes/menu 1.tscn")
	)
	vbox.add_child(b_lobby)

func create_max_choice_menu():
	choice_panel = make_neon_card(Color(1.0, 0.8, 0.15))
	choice_panel.visible = false
	$CanvasLayer.add_child(choice_panel)
	var vbox = VBoxContainer.new(); vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14); choice_panel.add_child(vbox)
	var t = Label.new(); t.text = "РІВЕНЬ 5: ЗАЧИНЕНИЙ ТУАЛЕТ"; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 24); t.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	vbox.add_child(t)
	var desc = Label.new()
	desc.text = "У зачиненому туалеті будинку Давід знаходить наляканого хлопчика МАКСА, сім'ю якого також вбили ці бандити.\nЦей вибір вплине на фінал гри:"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD; desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.add_theme_font_size_override("font_size", 17); vbox.add_child(desc)
	var b1 = make_neon_button("ЗАБРАТИ МАКСА З СОБОЮ", Color(0.2, 0.95, 0.4))
	b1.pressed.connect(func():
		var g = get_node_or_null("/root/Global")
		if g: g.max_saved_with_us = true; if g.has_method("save_game"): g.save_game()
		choice_panel.visible = false; get_tree().paused = false
	)
	vbox.add_child(b1)
	var b2 = make_neon_button("ЗАЛИШИТИ ХЛОПЧИКА ТУТ", Color(0.7, 0.7, 0.75))
	b2.pressed.connect(func():
		var g = get_node_or_null("/root/Global")
		if g: g.max_saved_with_us = false; if g.has_method("save_game"): g.save_game()
		choice_panel.visible = false; get_tree().paused = false
	)
	vbox.add_child(b2)

func create_story_popup():
	story_panel = PanelContainer.new(); story_panel.visible = false
	story_panel.custom_minimum_size = Vector2(560, 100); story_panel.position = Vector2(360, 75)
	var sb = StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.04, 0.1, 0.95); sb.border_color = Color(1.0, 0.8, 0.2)
	sb.set_border_width_all(2); sb.set_corner_radius_all(10); sb.set_content_margin_all(16)
	story_panel.add_theme_stylebox_override("panel", sb)
	$CanvasLayer.add_child(story_panel)
	story_label = Label.new(); story_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; story_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	story_label.add_theme_font_size_override("font_size", 17); story_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_panel.add_child(story_label)

func show_story_msg(txt: String):
	if not story_panel or not story_label: return
	story_label.text = txt; story_panel.visible = true
	await get_tree().create_timer(4.2, true).timeout
	if is_instance_valid(story_panel): story_panel.visible = false
