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
var hud_label: RichTextLabel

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
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	randomize()
	var g = get_node_or_null("/root/Global")
	if g:
		if g.has_method("load_game"): g.load_game()
		current_level = g.current_level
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
	style_hud()
	create_win_menu()
	create_death_menu()
	create_max_choice_menu()
	create_story_popup()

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
	for i in range(180):
		grass_tufts.append(Vector2(randf_range(-1100, 1500), randf_range(-850, 850)))
	trees = [
		Vector2(randf_range(-520, -430), randf_range(-430, -340)),
		Vector2(randf_range(-520, -430), randf_range(330, 420)),
		Vector2(randf_range(1240, 1340), randf_range(-420, -330)),
		Vector2(randf_range(1240, 1340), randf_range(330, 420))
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
		return

	# Рівні чергують три планування: 1,4,7... / 2,5,8... / 3,6,9...
	match (current_level - 1) % 3:
		0: build_layout_classic()
		1: build_layout_corridor()
		2: build_layout_hall()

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

# Планування 2: довгий коридор і шість кімнат
func build_layout_corridor():
	var left = -260.0
	var top = -450.0
	var rw = randf_range(430, 470)
	var w = rw * 3.0
	var right = left + w
	var bottom = 450.0
	rooms = [
		make_room(left, -90, w, 180, Color(0.22, 0.25, 0.26), "concrete"),
		make_room(left, top, rw, 360, Color(0.34, 0.22, 0.14), "wood"),
		make_room(left + rw, top, rw, 360, Color(0.32, 0.36, 0.41), "tile"),
		make_room(left + rw * 2, top, rw, 360, Color(0.25, 0.16, 0.18), "carpet"),
		make_room(left, 90, rw, 360, Color(0.18, 0.22, 0.30), "carpet"),
		make_room(left + rw, 90, rw, 360, Color(0.30, 0.20, 0.13), "wood"),
		make_room(left + rw * 2, 90, rw, 360, Color(0.22, 0.25, 0.26), "concrete")
	]
	add_outer_walls(left, top, w, bottom - top)
	var door_xs = [left + 180, left + rw + 180, left + rw * 2 + 180]
	add_hwall(-100, left, right, door_xs)
	add_hwall(80, left, right, door_xs)
	for i in [1, 2]:
		add_wall(left + rw * i - 10, top, 20, -100 - top)
		add_wall(left + rw * i - 10, 100, 20, bottom - 100)

	add_prop(left + 40, top + 40, 150, 68, Color(0.42, 0.21, 0.10), "desk")
	add_prop(left + rw + 30, top + 25, 52, 42, Color(0.92, 0.94, 0.98), "sink")
	add_prop(left + rw * 2 - 75, top + 25, 42, 52, Color(0.95, 0.96, 1.0), "toilet")
	add_prop(right - 180, top + 40, 145, 68, Color(0.42, 0.21, 0.10), "desk")
	add_prop(left + 40, bottom - 110, 44, 90, Color(0.28, 0.31, 0.35), "crate")
	add_prop(left + rw + 140, bottom - 100, 150, 68, Color(0.28, 0.31, 0.35), "crate")
	add_prop(right - 90, bottom - 140, 56, 110, Color(0.28, 0.31, 0.35), "crate")

	max_toilet_pos = Vector2(left + rw * 1.5, top + 110)
	clue_pos = Vector2(right - 110, top + 160)

# Планування 3: велика зала з колонами і три кімнати праворуч
func build_layout_hall():
	var left = -260.0
	var top = -460.0
	var w = 1400.0
	var right = left + w
	var bottom = 460.0
	var split_x = left + randf_range(820, 880)
	var rh = (bottom - top) / 3.0
	rooms = [
		make_room(left, top, split_x - left, bottom - top, Color(0.30, 0.20, 0.13), "wood"),
		make_room(split_x, top, right - split_x, rh, Color(0.32, 0.36, 0.41), "tile"),
		make_room(split_x, top + rh, right - split_x, rh, Color(0.25, 0.16, 0.18), "carpet"),
		make_room(split_x, top + rh * 2, right - split_x, rh, Color(0.18, 0.22, 0.30), "carpet")
	]
	add_outer_walls(left, top, w, bottom - top)
	add_vwall(split_x - 10, top, bottom, [top + 110, -45.0, bottom - 200])
	add_hwall(top + rh - 10, split_x + 10, right, [])
	add_hwall(top + rh * 2 - 10, split_x + 10, right, [])

	for px in [left + 270, left + 560]:
		for py in [-220.0, 164.0]:
			add_prop(px, py, 56, 56, Color(0.28, 0.22, 0.25), "pillar")
	add_prop(left + 390, top + 30, 150, 68, Color(0.28, 0.31, 0.35), "crate")
	add_prop(left + 390, bottom - 100, 150, 68, Color(0.28, 0.31, 0.35), "crate")
	add_prop(split_x + 40, top + 25, 52, 42, Color(0.92, 0.94, 0.98), "sink")
	add_prop(right - 65, top + 25, 42, 52, Color(0.95, 0.96, 1.0), "toilet")
	add_prop(split_x + 180, -120, 145, 68, Color(0.42, 0.21, 0.10), "desk")
	add_prop(split_x + 180, bottom - 110, 145, 68, Color(0.42, 0.21, 0.10), "desk")

	max_toilet_pos = Vector2((split_x + right) * 0.5, top + 110)
	clue_pos = Vector2(right - 110, 70)

# Планування 1: класичний будинок
func build_layout_classic():
	var house_w = randi_range(1260, 1420)
	var house_h = randi_range(860, 960)
	var left = -260.0
	var top = -house_h * 0.5
	var right = left + house_w
	var bottom = top + house_h
	
	var split_x1 = left + randf_range(360, 430)
	var split_x2 = split_x1 + randf_range(340, 410)
	var split_y = randf_range(-40, 40)
	var toilet_y = top + 210.0
	
	rooms = [
		{"rect": Rect2(left, top, split_x1 - left, house_h), "col": Color(0.34, 0.22, 0.14), "floor": "wood"},
		{"rect": Rect2(split_x1, top, split_x2 - split_x1, toilet_y - top), "col": Color(0.32, 0.36, 0.41), "floor": "tile"},
		{"rect": Rect2(split_x1, toilet_y, split_x2 - split_x1, split_y + 120 - toilet_y), "col": Color(0.18, 0.22, 0.30), "floor": "carpet"},
		{"rect": Rect2(split_x1, split_y + 120, split_x2 - split_x1, bottom - (split_y + 120)), "col": Color(0.22, 0.25, 0.26), "floor": "concrete"},
		{"rect": Rect2(split_x2, top, right - split_x2, split_y - top), "col": Color(0.25, 0.16, 0.18), "floor": "carpet"},
		{"rect": Rect2(split_x2, split_y, right - split_x2, bottom - split_y), "col": Color(0.30, 0.20, 0.13), "floor": "wood"}
	]
	add_wall(left - 20, top - 20, house_w + 40, 22)
	add_wall(left - 20, bottom, house_w + 40, 22)
	add_wall(right, top - 20, 22, house_h + 42)
	add_wall(left - 20, top - 20, 22, abs(top - 20) - 45)
	add_wall(left - 20, 45, 22, bottom + 22 - 45)
	add_door(left - 10, -45, 90, true)
	
	var d1_y = top + 270.0
	var d1b_y = bottom - 180.0
	add_wall(split_x1, top, 20, d1_y - top)
	add_door(split_x1 + 10, d1_y, 90, true)
	add_wall(split_x1, d1_y + 90, 20, d1b_y - (d1_y + 90))
	add_door(split_x1 + 10, d1b_y, 90, true)
	add_wall(split_x1, d1b_y + 90, 20, bottom - (d1b_y + 90))
	
	var td_x = split_x1 + 50
	add_wall(split_x1 + 20, toilet_y, td_x - (split_x1 + 20), 18)
	add_door(td_x, toilet_y + 9, 90, false)
	add_wall(td_x + 90, toilet_y, split_x2 - (td_x + 90), 18)
	add_wall(split_x1 + 20, split_y + 120, split_x2 - (split_x1 + 20), 18)
	
	var d2_y = top + 140.0
	var d3_y = bottom - 190.0
	add_wall(split_x2, top, 20, d2_y - top)
	add_door(split_x2 + 10, d2_y, 90, true)
	add_wall(split_x2, d2_y + 90, 20, d3_y - (d2_y + 90))
	add_door(split_x2 + 10, d3_y, 90, true)
	add_wall(split_x2, d3_y + 90, 20, bottom - (d3_y + 90))
	add_wall(split_x2 + 20, split_y, right - (split_x2 + 20), 18)
	
	add_prop(left + 140, -160, 44, 90, Color(0.28, 0.31, 0.35), "crate")
	add_prop(left + 140, 70, 44, 90, Color(0.28, 0.31, 0.35), "crate")
	add_prop(split_x1 + 35, top + 25, 52, 42, Color(0.92, 0.94, 0.98), "sink")
	add_prop(split_x2 - 65, top + 25, 42, 52, Color(0.95, 0.96, 1.0), "toilet")
	add_prop(split_x1 + 140, split_y + 20, 90, 50, Color(0.42, 0.21, 0.10), "desk")
	add_prop(split_x2 + 140, top + 110, 145, 68, Color(0.42, 0.21, 0.10), "desk")
	add_prop(split_x2 + 140, bottom - 150, 150, 68, Color(0.28, 0.31, 0.35), "crate")
	
	max_toilet_pos = Vector2((split_x1 + split_x2) * 0.5, top + 110)
	clue_pos = Vector2(split_x2 + 210, top + 145)
func spawn_map_pickups():
	var count = randi_range(4, 6)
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
			item.set("loot_type", "money"); item.set("amount", randi_range(40, 100))
		item.global_position = pos
		add_child(item)

func spawn_level_enemies():
	for child in get_children():
		if child.is_in_group("enemies") or child.name.begins_with("Enemy"):
			child.queue_free()
	if current_level == 15:
		for pos in [Vector2(120, -280), Vector2(120, 280), Vector2(360, -140), Vector2(360, 140), Vector2(580, -260), Vector2(580, 260)]:
			var g_e = ENEMY_SCENE.instantiate()
			g_e.global_position = pos; g_e.set("enemy_role", "guard"); g_e.set("weapon_type", "ak47")
			add_child(g_e)
		var boss = ENEMY_SCENE.instantiate()
		boss.global_position = Vector2(790, 0); boss.set("enemy_role", "boss"); boss.set("weapon_type", "knuckles")
		add_child(boss)
		total_enemies = 7; was_started = true
		return
		
	var available_weapons = ["pistol", "shotgun", "uzi", "knife"]
	if current_level >= 3: available_weapons.append("ak47")
	
	var min_bots = clamp(5 + int(current_level / 2), 6, 10)
	var max_bots = clamp(7 + int(current_level / 2), 8, 13)
	var cnt = randi_range(min_bots, max_bots)
	
	var used_positions: Array[Vector2] = []
	var spawned = 0
	var attempts = 0
	while spawned < cnt and attempts < 200:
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
		used_positions.append(pos)
		
		var e = ENEMY_SCENE.instantiate()
		e.global_position = pos
		var is_guard = current_level >= 10 or (current_level >= 4 and randf() < 0.35)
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
			if current_level == 5 and not max_event_done: pass
			else: trigger_level_win()
	update_hud_text()
	queue_redraw()

func explode_flashbang(pos: Vector2):
	flash_screen_alpha = 0.75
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
		13: return "Вночі бандити приходили за Максом, але він встиг сховатися. Тепер Макс іде за спиною у Давіда!"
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
	var g = get_node_or_null("/root/Global")
	if g:
		if has_node("Player"):
			if $Player.get("money") != null: g.money = $Player.money
			if $Player.has_method("save_loadout_to_global"): $Player.save_loadout_to_global()
		g.current_level = min(15, current_level + 1)
		if g.has_method("save_game"): g.save_game()
	if win_stats_label:
		win_stats_label.text = "%s\n\nЗнищено ворогів: %d" % [get_level_story(current_level), total_enemies]
	if win_panel: win_panel.visible = true

func trigger_death():
	if is_dead: return
	is_dead = true
	var g = get_node_or_null("/root/Global")
	if g and has_node("Player") and $Player.get("money") != null:
		g.money = $Player.money
		if g.has_method("save_game"): g.save_game()
	if death_stats_label:
		death_stats_label.text = "Давід загинув на рівні %d.\nОбери дію нижче або натисни R:" % current_level
	if death_panel:
		death_panel.visible = true
	get_tree().paused = true
func _draw():
	draw_rect(Rect2(-1200, -900, 2800, 1800), Color(0.14, 0.29, 0.13))
	for gt in grass_tufts:
		draw_line(gt, gt + Vector2(-3, -7), Color(0.20, 0.42, 0.17), 2.0)
		draw_line(gt, gt + Vector2(3, -6), Color(0.11, 0.22, 0.10), 2.0)
	draw_rect(Rect2(-950, 440, 490, 90), Color(0.16, 0.17, 0.19))
	draw_rect(Rect2(-550, -35, 90, 565), Color(0.16, 0.17, 0.19))
	draw_rect(Rect2(-550, -35, 290, 70), Color(0.20, 0.21, 0.24))
	for r in rooms:
		var rect: Rect2 = r["rect"]
		draw_rect(rect, r["col"])
		if r["floor"] == "wood":
			for y in range(int(rect.position.y) + 18, int(rect.end.y), 18):
				draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(0.18, 0.11, 0.06, 0.55), 1.5)
		elif r["floor"] == "tile":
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
	var story_levels = [1, 3, 10]
	if not clue_collected and story_levels.has(current_level):
		draw_circle(clue_pos, 15, Color(1.0, 0.85, 0.2, 0.4))
		draw_rect(Rect2(clue_pos.x - 8, clue_pos.y - 10, 16, 20), Color(0.96, 0.94, 0.82))
	if current_level == 5 and not max_event_done:
		draw_circle(max_toilet_pos, 18, Color(0.2, 0.65, 1.0, 0.35))
		draw_rect(Rect2(max_toilet_pos.x - 9, max_toilet_pos.y - 9, 18, 18), Color(0.2, 0.55, 0.95))
	for w in walls:
		draw_rect(w, Color(0.07, 0.07, 0.09))
		draw_rect(w, Color(0.26, 0.28, 0.32), false, 1.5)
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
		draw_rect(Rect2(-1500, -1200, 3500, 2400), Color(1.0, 1.0, 1.0, flash_screen_alpha))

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
	var skin = Color(0.95, 0.76, 0.62)
	var hoodie = g.hoodie_color if (g and g.get("hoodie_color") != null) else Color(0.11, 0.11, 0.14)
	var pants = Color(0.15, 0.16, 0.22)
	var hair = Color(0.36, 0.21, 0.12)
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
		draw_rect(Rect2(-12, -50 + bounce, 16, 15), skin)
		draw_rect(Rect2(-12, -50 + bounce, 16, 15), black, false, 1.8)
		draw_rect(Rect2(0, -45 + bounce, 3, 3), black)
		draw_rect(Rect2(-14, -54 + bounce, 19, 7), hair)
		draw_rect(Rect2(-14, -54 + bounce, 19, 7), black, false, 1.5)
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
	var panel = PanelContainer.new(); panel.position = Vector2(14, 14)
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.09, 0.88); sb.border_color = Color(1.0, 0.18, 0.45, 0.95)
	sb.set_border_width_all(2); sb.set_corner_radius_all(8)
	sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 6; sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb); layer.add_child(panel)
	hud_label = RichTextLabel.new()
	hud_label.bbcode_enabled = true; hud_label.fit_content = true; hud_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	hud_label.add_theme_font_size_override("normal_font_size", 15)
	panel.add_child(hud_label)

func update_hud_text():
	if not hud_label or not has_node("Player"): return
	var p = $Player
	var p_hp = get_player_hp()
	var p_money = int(p.get("money")) if p.get("money") != null else 0
	var gun = str(p.get("current_gun")) if p.get("current_gun") != null else "pistol"
	var gun_name = gun.to_upper()
	var ammo_str = "∞"
	if gun == "pistol" and p.get("pistol_mag") != null:
		gun_name = "ПІСТОЛЕТ"; ammo_str = "%d/%d" % [p.pistol_mag, p.pistol_reserve]
	elif gun == "ak47" and p.get("ak_mag") != null:
		gun_name = "АК-47"; ammo_str = "%d/%d" % [p.ak_mag, p.ak_reserve]
	elif gun == "uzi" and p.get("uzi_mag") != null:
		gun_name = "УЗІ"; ammo_str = "%d/%d" % [p.uzi_mag, p.uzi_reserve]
	elif gun == "shotgun" and p.get("shotgun_mag") != null:
		gun_name = "ДРОБОВИК"; ammo_str = "%d/%d" % [p.shotgun_mag, p.shotgun_reserve]
	elif p.get("melee_weapon") != null:
		var m = str(p.get("melee_weapon"))
		var m_names = {"knuckles": "КАСТЕТ", "knife": "НІЖ", "bat": "БИТА"}
		gun_name = m_names.get(m, m.to_upper())
	var hp_col = "#ff3b5c" if p_hp <= 35 else "#3dff7f"
	hud_label.text = "[b][color=#ff2e7a]LVL %d/15[/color] | HP: [color=%s]%d[/color] | %s: [color=#ffd23f]%s[/color] | [G]: [color=#4dd2ff]%d[/color] | [color=#4dff88]%d$[/color][/b]" % [
		current_level, hp_col, p_hp, gun_name, ammo_str, flashbang_ammo, p_money
	]
func make_neon_button(txt: String, col: Color) -> Button:
	var btn = Button.new(); btn.text = txt; btn.custom_minimum_size = Vector2(340, 44)
	btn.process_mode = Node.PROCESS_MODE_ALWAYS
	btn.add_theme_font_size_override("font_size", 17)
	var norm = StyleBoxFlat.new(); norm.bg_color = Color(0.08, 0.07, 0.16); norm.border_color = col
	norm.set_border_width_all(2); norm.set_corner_radius_all(8)
	var hov = norm.duplicate(); hov.bg_color = col.darkened(0.55)
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	return btn

func make_neon_card(border_col: Color) -> PanelContainer:
	var panel = PanelContainer.new(); panel.custom_minimum_size = Vector2(560, 400)
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -280; panel.offset_right = 280; panel.offset_top = -200; panel.offset_bottom = 200
	var sb = StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.04, 0.1, 0.97); sb.border_color = border_col
	sb.set_border_width_all(3); sb.set_corner_radius_all(14); sb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", sb)
	return panel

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
	$CanvasLayer.add_child(death_panel)
	var vbox = VBoxContainer.new(); vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14); death_panel.add_child(vbox)
	var t = Label.new(); t.text = "ТИ ЗАГИНУВ"; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 28); t.add_theme_color_override("font_color", Color(1.0, 0.2, 0.35))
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
