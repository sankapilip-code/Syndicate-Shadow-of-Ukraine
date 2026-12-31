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
var bike_pos = Vector2(-1080, 485)
var bike_vel = Vector2.ZERO
var bike_face = 1.0
var bike_phase = 0.0
var manual_bike = true
const BIKE_SPEED = 430.0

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
const ENDING_SCRIPT = preload("res://Scripts/ending.gd")
const MAX_SCRIPT = preload("res://Scripts/max_boy.gd")
const MAP_SCRIPT = preload("res://Scripts/map_view.gd")
const Loc = preload("res://Scripts/loc.gd")
var hud: Control = null

const NAV_CELL = 24.0
const Hero = preload("res://Scripts/hero_draw.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const WALL_LAYER = 2 # окремий шар стін, зачинених дверей і колон: гранати й вибухи крізь них не проходять
const Levels = preload("res://Scripts/levels.gd")
var theme_info = {}
var nav: AStarGrid2D
var walls = []
var rooms = []
var furniture = []
var doors = []
var trees = []
var max_companion: Node2D = null
var crying_max: Node2D = null # Макс у туалеті на 5 рівні
var story_id = 0

var flashbangs = []
var frags = [] # гранати ворогів
const FRAG_RADIUS = 115.0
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
	var map = MAP_SCRIPT.new()
	map.world = self
	add_child(map)
	spawn_level_enemies()
	spawn_map_pickups()
	if has_node("Player"):
		$Player.visible = false
		$Player.set_physics_process(false)
		$Player.global_position = bike_pos
		if g:
			if $Player.get("money") != null: $Player.money = g.money
			if $Player.has_method("apply_saved_loadout"): $Player.apply_saved_loadout()
	if g: manual_bike = g.settings["bike"]
	if g and g.max_saved_with_us and current_level >= 13:
		max_companion = MAX_SCRIPT.new()
		max_companion.world = self
		add_child(max_companion)
	if current_level == 5:
		crying_max = MAX_SCRIPT.new()
		crying_max.world = self
		crying_max.crying = true
		crying_max.position = max_toilet_pos
		add_child(crying_max)
	add_child(SFX_SCRIPT.new())
	add_child(FX_SCRIPT.new())
	add_child(PAUSE_SCRIPT.new())
	style_hud()
	create_win_menu()
	create_death_menu()
	create_max_choice_menu()
	create_story_popup()
	show_story_msg(level_title())
	get_tree().call_group("sfx", "play", "bell")

func level_title() -> String:
	return "%s %d/15: %s" % [Loc.t("level"), current_level, Loc.t("l%d" % current_level)]

# Після зміни мови на паузі вікна треба створити заново
func relocalize():
	for child in $CanvasLayer.get_children():
		if child.name != "Label": child.queue_free()
	create_win_menu()
	create_death_menu()
	create_max_choice_menu()
	create_story_popup()
	update_hud_text()
	for item in get_tree().get_nodes_in_group("loot"): item.update_label()

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R and is_dead:
			get_tree().paused = false
			get_tree().reload_current_scene()
			return
		if get_tree().paused: return
		if is_arriving:
			if manual_bike and event.physical_keycode == KEY_E: get_off_bike()
			return
		if level_finished or is_dead or finale_triggered:
			return
		if event.physical_keycode == KEY_G and flashbang_ammo > 0 and has_node("Player"):
			throw_flashbang()
		elif event.physical_keycode in [KEY_E, KEY_F] and has_node("Player"):
			kick_nearest_door()

func throw_flashbang():
	flashbang_ammo -= 1
	var p_pos = $Player.global_position
	var dir = (get_global_mouse_position() - p_pos).normalized()
	if dir == Vector2.ZERO: dir = Vector2.RIGHT
	# Починає від гравця, а не за 24 пікселі попереду: інакше граната з'являлась уже за стіною
	var fb = {"pos": p_pos, "vel": dir * 680.0, "timer": 1.35, "spin": 0.0}
	move_grenade(fb, 0.035)
	flashbangs.append(fb)

# Перша стіна на шляху (порожньо, якщо шлях вільний). Меблі та людей не рахує
func wall_hit(from: Vector2, to: Vector2) -> Dictionary:
	if from.is_equal_approx(to): return {}
	return get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, WALL_LAYER))

# Летить і відскакує від стін та зачинених дверей
func move_grenade(g: Dictionary, delta: float):
	var step: Vector2 = g["vel"] * delta
	var hit = wall_hit(g["pos"], g["pos"] + step + step.normalized() * 8.0)
	if hit.is_empty():
		g["pos"] += step
		return
	g["pos"] = hit["position"] + hit["normal"] * 8.0
	g["vel"] = g["vel"].bounce(hit["normal"]) * 0.55
	if g["vel"].length() > 60.0: get_tree().call_group("sfx", "play", "clink")

# Ділянка, куди дістане вибух: коло, обрізане стінами
func blast_area(pos: Vector2, radius: float) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(48):
		var to = pos + Vector2.from_angle(TAU * i / 48.0) * radius
		var hit = wall_hit(pos, to)
		pts.append(to if hit.is_empty() else pos.lerp(hit["position"], 0.98))
	return pts

# Граната ворога: летить у точку, де стояв гравець, і вибухає через 1.4 секунди
func throw_frag(from: Vector2, to: Vector2, dmg: int) -> bool:
	if frags.size() >= 2 or not wall_hit(from, to).is_empty(): return false
	frags.append({"from": from, "to": to, "time": 0.0, "damage": dmg, "beeps": 0, "area": blast_area(to, FRAG_RADIUS)})
	return true

func update_frags(delta: float):
	for i in range(frags.size() - 1, -1, -1):
		var f = frags[i]
		f["time"] += delta
		if f["time"] > 0.6 + f["beeps"] * 0.2:
			f["beeps"] += 1
			get_tree().call_group("sfx", "play", "beep")
		if f["time"] >= 1.4:
			explode_frag(f)
			frags.remove_at(i)

func frag_pos(f: Dictionary) -> Vector2:
	return f["from"].lerp(f["to"], minf(1.0, f["time"] / 0.6))

func explode_frag(f: Dictionary):
	var pos: Vector2 = f["to"]
	get_tree().call_group("sfx", "play", "boom")
	get_tree().call_group("fx", "shake", 11.0)
	get_tree().call_group("fx", "burst", pos, Color(1.0, 0.6, 0.15), 40)
	get_tree().call_group("fx", "burst", pos, Color(0.35, 0.35, 0.35), 25)
	var victims = get_tree().get_nodes_in_group("enemies")
	if has_node("Player"): victims.append($Player)
	for v in victims:
		if not is_instance_valid(v) or v.global_position.distance_to(pos) > FRAG_RADIUS: continue
		if wall_hit(pos, v.global_position).is_empty(): v.take_damage(f["damage"])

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
	if start_grace_timer <= 0.0: get_tree().call_group("sfx", "play_at", "door", door_data["center"])
	# Приголомшує тільки вибивання дверей гравцем. Раніше вороги приголомшували самі себе
	if not is_kick: return
	for en in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(en) and en.global_position.distance_to(door_data["center"]) < 105.0:
			en.stun(2.0)
func add_wall(x: float, y: float, w: float, h: float):
	walls.append(Rect2(x, y, w, h))
	var body = StaticBody2D.new()
	body.collision_layer = 1 | WALL_LAYER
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
	sb.collision_layer = 1 | WALL_LAYER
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
		body.collision_layer = 1 | WALL_LAYER if kind == "pillar" else 1
		body.collision_mask = 1
		body.position = Vector2(x + w * 0.5, y + h * 0.5)
		var c = CollisionShape2D.new()
		var s = RectangleShape2D.new()
		s.size = Vector2(w, h)
		c.shape = s
		body.add_child(c)
		add_child(body)
func build_detailed_house_level():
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
		"bath": [Color(0.32, 0.36, 0.41), "tile"],
		"club": [Color(0.13, 0.10, 0.17), "dance"],
		"casino": [Color(0.32, 0.12, 0.14), "carpet"],
		"ward": [Color(0.36, 0.40, 0.41), "tile_k"],
		"garage": [Color(0.25, 0.25, 0.26), "concrete"]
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
		"club":
			add_prop(p.x, p.y, 42, 88, Color(0.12, 0.12, 0.15), "speaker")
			add_prop(q.x - 42, p.y, 42, 88, Color(0.12, 0.12, 0.15), "speaker")
			add_prop(p.x, q.y - 46, 145, 46, Color(0.3, 0.14, 0.1), "bar")
			add_prop(q.x - 90, q.y - 55, 90, 55, Color(0.4, 0.15, 0.4), "sofa")
		"casino":
			add_prop(p.x, p.y, 124, 42, Color(0.25, 0.1, 0.12), "slots")
			add_prop(q.x - 124, p.y, 124, 42, Color(0.25, 0.1, 0.12), "slots")
			add_prop(p.x, q.y - 80, 150, 80, Color(0.35, 0.18, 0.08), "roulette")
			add_prop(q.x - 40, q.y - 40, 40, 40, Color(0.16, 0.45, 0.2), "plant")
		"ward":
			add_prop(p.x, p.y, 80, 108, Color(0.7, 0.75, 0.78), "ward_bed")
			add_prop(q.x - 80, p.y, 80, 108, Color(0.7, 0.75, 0.78), "ward_bed")
			add_prop(p.x, q.y - 36, 105, 36, Color(0.75, 0.8, 0.82), "wardrobe")
			add_prop(q.x - 52, q.y - 42, 52, 42, Color(0.92, 0.94, 0.98), "sink")
		"garage":
			add_prop(p.x, p.y, 52, 52, Color(0.55, 0.38, 0.18), "crate")
			add_prop(p.x + 52, p.y, 45, 45, Color(0.18, 0.35, 0.55), "barrel")
			add_prop(q.x - 60, p.y, 60, 60, Color(0.4, 0.4, 0.44), "tires")
			add_prop(p.x, q.y - 68, 120, 40, brown, "bench")
			add_prop(q.x - 60, q.y - 60, 60, 60, Color(0.55, 0.38, 0.18), "crate")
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
			add_prop(q.x - 117, q.y - 30, 74, 30, brown, "shelf")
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
			add_prop(q.x - 120, p.y, 120, 35, brown, "shelf")
			add_prop(q.x - 90, q.y - 55, 90, 55, grey, "safe")
			add_prop(p.x, q.y - 40, 40, 40, Color(0.16, 0.45, 0.2), "plant")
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
		boss.global_position = Vector2(680, 0); boss.set("enemy_role", "boss"); boss.set("weapon_type", "knuckles")
		add_child(boss)
		total_enemies = 5; was_started = true
		return
		
	var available_weapons = ["pistol", "knife"]
	if current_level >= 3: available_weapons.append("uzi")
	if current_level >= 5: available_weapons.append("shotgun")
	if current_level >= 7: available_weapons.append("ak47")
	if current_level >= 11: available_weapons.append("ak47")
	
	var diff = get_node("/root/Global").settings["difficulty"]
	var cnt = int(round((5.0 + 1.25 * current_level) * [0.75, 1.0, 1.25][diff]))
	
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
# Гравець сам кермує велосипедом (або їде автоматично, якщо так вибрано в опціях)
func ride_bike(delta: float):
	var front = -340.0 if current_level == 15 else -280.0 # стіна будинку
	var stop = Vector2(front - 65.0, 0)
	if manual_bike:
		var dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		if dir == Vector2.ZERO:
			dir = Vector2(
				int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
				int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))).normalized()
		bike_vel = bike_vel.lerp(dir * BIKE_SPEED, minf(1.0, delta * (3.5 if dir != Vector2.ZERO else 2.0)))
		bike_pos += bike_vel * delta
		for t in trees:
			if bike_pos.distance_to(t) < 44.0: bike_pos = t + t.direction_to(bike_pos) * 44.0
		bike_pos = bike_pos.clamp(Vector2(-1350, -620), Vector2(front - 45.0, 620))
	else:
		var goal = Vector2(-505, 485) if bike_pos.x < -510 else (Vector2(-505, 0) if bike_pos.y > 5 else stop)
		var before = bike_pos
		bike_pos = bike_pos.move_toward(goal, delta * BIKE_SPEED)
		bike_vel = (bike_pos - before) / maxf(delta, 0.001)
	bike_phase += bike_vel.length() * delta * 0.045
	if absf(bike_vel.x) > 15.0: bike_face = signf(bike_vel.x)
	if has_node("Player"): $Player.global_position = bike_pos
	if max_companion: max_companion.start_at(bike_pos + Vector2(-24.0 * bike_face, -24))
	if bike_pos.distance_to(stop) < 26.0: get_off_bike()

func get_off_bike():
	is_arriving = false
	bike_vel = Vector2.ZERO
	if max_companion: max_companion.start_at(bike_pos + Vector2(-30.0 * bike_face, 0))
	if has_node("Player"):
		$Player.global_position = bike_pos + Vector2(30, 0)
		$Player.visible = true
		$Player.set_physics_process(true)

func _process(delta):
	if get_tree().paused: return # раніше гранати й двері рухались навіть на паузі
	update_frags(delta)
	for d in doors:
		d["angle"] = lerp_angle(d["angle"], d["target_angle"], delta * 12.0)
		if not d["is_open"] and has_node("Player") and $Player.visible:
			if d["center"].distance_to($Player.global_position) < 62.0:
				open_door(d, $Player.global_position, false)
	if flash_screen_alpha > 0.0:
		flash_screen_alpha = max(0.0, flash_screen_alpha - delta * 1.4)
	for i in range(flashbangs.size() - 1, -1, -1):
		var fb = flashbangs[i]
		move_grenade(fb, delta)
		fb["spin"] += fb["vel"].length() * delta * 0.05
		fb["vel"] = fb["vel"].lerp(Vector2.ZERO, delta * 5.0)
		fb["timer"] -= delta
		if fb["timer"] <= 0.0:
			explode_flashbang(fb["pos"])
			flashbangs.remove_at(i)
	if is_arriving:
		ride_bike(delta)
		update_hud_text()
		queue_redraw()
		return
	if start_grace_timer > 0.0:
		start_grace_timer -= delta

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
	# Крізь стіну спалах ледь видно
	flash_screen_alpha = 0.75 if has_node("Player") and wall_hit(pos, $Player.global_position).is_empty() else 0.2
	get_tree().call_group("sfx", "play", "boom")
	get_tree().call_group("fx", "shake", 12.0)
	for en in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(en): continue
		if en.global_position.distance_to(pos) <= 360.0:
			if wall_hit(pos, en.global_position).is_empty():
				if en.has_method("stun"): en.stun(5.0)
				elif en.has_method("apply_stun"): en.apply_stun(5.0)

func check_story_triggers():
	var p_pos = $Player.global_position
	var story_levels = [1, 3, 10]
	if not clue_collected and story_levels.has(current_level):
		if p_pos.distance_to(clue_pos) < 65.0:
			clue_collected = true
			show_story_msg(Loc.t("clue%d" % current_level))
	if current_level == 5 and not max_event_done:
		if p_pos.distance_to(max_toilet_pos) < 85.0:
			max_event_done = true
			get_tree().paused = true
			story_panel.visible = false
			if choice_panel: choice_panel.visible = true

func get_level_story(lvl: int) -> String:
	if lvl in [1, 3, 10]: return Loc.t("story%d" % lvl)
	if lvl == 13:
		var g = get_node_or_null("/root/Global")
		return Loc.t("story13_max" if g and g.max_saved_with_us else "story13_alone")
	return Loc.t("story_n") % lvl

func trigger_boss_finale(boss_node):
	if finale_triggered or is_dead or level_finished: return
	finale_triggered = true
	level_finished = true
	get_tree().paused = true
	story_panel.visible = false
	update_hud_text()
	var g = get_node("/root/Global")
	var with_max = max_companion != null
	# Обидві кінцівки зараховуються як проходження гри
	$Player.save_loadout_to_global()
	g.add_ending("good" if with_max else "sad")
	var ending = ENDING_SCRIPT.new()
	add_child(ending)
	ending.play(self, boss_node, with_max)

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
		win_stats_label.text = get_level_story(current_level) + "\n\n" + Loc.t("killed") % total_enemies
	story_panel.visible = false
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
		death_stats_label.text = level_title() + "\n" + Loc.t("left") % get_tree().get_nodes_in_group("enemies").size()
	story_panel.visible = false
	if death_panel:
		death_panel.visible = true
	get_tree().paused = true
# Тут лише те, що рухається. Нерухому карту малює map_draw.gd
func _draw():
	var story_levels = [1, 3, 10]
	if not clue_collected and story_levels.has(current_level):
		draw_circle(clue_pos, 15, Color(1.0, 0.85, 0.2, 0.4))
		draw_rect(Rect2(clue_pos.x - 8, clue_pos.y - 10, 16, 20), Color(0.96, 0.94, 0.82))
	if current_level == 5 and not max_event_done:
		draw_circle(max_toilet_pos, 30, Color(0.2, 0.65, 1.0, 0.18 + 0.08 * sin(Time.get_ticks_msec() * 0.005)))
	var cam = get_viewport().get_camera_2d()
	var eye = cam.get_screen_center_position() if cam else Vector2.ZERO
	for d in doors:
		if d["center"].distance_to(eye) > 1100.0: continue
		var p1 = d["hinge"]
		var along = Vector2.from_angle(d["angle"])
		var p2 = p1 + along * d["length"]
		draw_line(p1 + Vector2(4, 6), p2 + Vector2(4, 6), Color(0, 0, 0, 0.3), 9.0)
		draw_line(p1, p2, Color(0.05, 0.04, 0.05), 12.0)
		draw_line(p1 + along * 1.5, p2 - along * 1.5, Color(0.68, 0.38, 0.16), 8.5)
		draw_line(p1 + along * 8, p1 + along * (d["length"] * 0.45), Color(0.52, 0.28, 0.11), 3.5)
		draw_line(p1 + along * (d["length"] * 0.55), p2 - along * 14, Color(0.52, 0.28, 0.11), 3.5)
		draw_circle(p2 - along * 8, 3.5, Color(1.0, 0.82, 0.3))
	draw_david_bicycle(bike_pos, 0.0, is_arriving)
	for f in frags:
		var landed = f["time"] >= 0.6
		var blink = fmod(f["time"], 0.2) < 0.1
		var area: PackedVector2Array = f["area"]
		var danger = Color(1.0, 0.15, 0.1, 0.16 if landed and blink else 0.08)
		for i in range(area.size()):
			draw_primitive(PackedVector2Array([f["to"], area[i], area[(i + 1) % area.size()]]), PackedColorArray([danger, danger, danger]), PackedVector2Array())
		draw_polyline(area + PackedVector2Array([area[0]]), Color(1.0, 0.2, 0.15, 0.7), 2.0)
		var t = minf(1.0, f["time"] / 0.6)
		draw_grenade("frag", frag_pos(f), sin(t * PI) * 34.0, t * 13.0, blink)
	for fb in flashbangs:
		draw_grenade("flash", fb["pos"], maxf(0.0, fb["timer"] - 0.75) * 40.0, fb["spin"], fb["timer"] < 0.5 and fmod(fb["timer"], 0.16) < 0.08)
	if flash_screen_alpha > 0.0:
		draw_rect(Rect2(-1800, -1400, 5000, 2800), Color(1.0, 1.0, 1.0, flash_screen_alpha))


# Тінь на підлозі показує, на якій висоті летить граната
func draw_grenade(kind: String, pos: Vector2, height: float, spin: float, lit: bool):
	draw_set_transform(pos + Vector2(0, 7), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 8.0 - height * 0.08, Color(0, 0, 0, 0.35))
	draw_set_transform(pos - Vector2(0, height), spin, Vector2.ONE * (0.95 + height * 0.008))
	Gun.grenade(self, kind, lit)
	draw_set_transform(Vector2.ZERO)

func draw_david_bicycle(pos: Vector2, ang: float, with_rider: bool):
	var g = get_node_or_null("/root/Global")
	var black = Color(0.05, 0.05, 0.08)
	var frame_col = Color(0.90, 0.16, 0.22)
	var chrome = Color(0.88, 0.92, 0.98)
	var look = Hero.make_look(g.menu_data if g else {})
	var skin = look["skin"]
	var hoodie = look["body"]
	var pants = look["pants"]
	var pedal_phase = bike_phase if with_rider else 0.0
	var bounce = sin(pedal_phase * 2.0) * 1.2 if with_rider else 0.0
	draw_set_transform(pos, ang, Vector2(bike_face, 1.0))
	draw_rect(Rect2(-42, 14, 84, 6), Color(0, 0, 0, 0.45))
	if max_companion: # багажник для Макса
		draw_line(Vector2(-36, -10), Vector2(-12, -10), chrome, 4.0)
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
	hud.visible = not is_dead and not level_finished and not finale_triggered
	hud.queue_redraw()

func make_neon_button(txt: String, col: Color) -> Button:
	var btn = Button.new(); btn.text = txt; btn.custom_minimum_size = Vector2(360, 52)
	btn.process_mode = Node.PROCESS_MODE_ALWAYS
	Loc.fit(btn, 360, 19)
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
	var t = Label.new(); t.text = Loc.t("win"); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 28); t.add_theme_color_override("font_color", Color(0.2, 0.95, 0.45))
	vbox.add_child(t)
	win_stats_label = Label.new(); win_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD; win_stats_label.add_theme_font_size_override("font_size", 17)
	vbox.add_child(win_stats_label)
	var b1 = make_neon_button(Loc.t("lobby_btn"), Color(0.2, 0.95, 0.45))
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
	var t = Label.new(); t.text = Loc.t("dead"); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 44); t.add_theme_color_override("font_color", Color(1.0, 0.25, 0.4))
	t.add_theme_color_override("font_outline_color", Color(0.3, 0.0, 0.05)); t.add_theme_constant_override("outline_size", 10)
	vbox.add_child(make_skull())
	vbox.add_child(t)
	death_stats_label = Label.new(); death_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_stats_label.add_theme_font_size_override("font_size", 17); vbox.add_child(death_stats_label)
	var b_retry = make_neon_button(Loc.t("retry"), Color(1.0, 0.2, 0.35))
	b_retry.pressed.connect(func(): get_tree().paused = false; get_tree().reload_current_scene())
	vbox.add_child(b_retry)
	var b_lobby = make_neon_button(Loc.t("lobby_btn"), Color(0.25, 0.85, 1.0))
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
	var t = Label.new(); t.text = Loc.t("choice_title"); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 24); t.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	vbox.add_child(t)
	var desc = Label.new()
	desc.text = Loc.t("choice_text")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD; desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.add_theme_font_size_override("font_size", 17); vbox.add_child(desc)
	var b1 = make_neon_button(Loc.t("take_max"), Color(0.2, 0.95, 0.4))
	b1.pressed.connect(func():
		var g = get_node_or_null("/root/Global")
		if g: g.max_saved_with_us = true; if g.has_method("save_game"): g.save_game()
		if crying_max: crying_max.crying = false; crying_max.start_at(max_toilet_pos)
		choice_panel.visible = false; get_tree().paused = false
	)
	vbox.add_child(b1)
	var b2 = make_neon_button(Loc.t("leave_max"), Color(0.7, 0.7, 0.75))
	b2.pressed.connect(func():
		var g = get_node_or_null("/root/Global")
		if g: g.max_saved_with_us = false; if g.has_method("save_game"): g.save_game()
		choice_panel.visible = false; get_tree().paused = false
	)
	vbox.add_child(b2)

func create_story_popup():
	story_panel = PanelContainer.new(); story_panel.visible = false
	story_panel.custom_minimum_size = Vector2(500, 80)
	story_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	story_panel.offset_left = -250; story_panel.offset_right = 250; story_panel.offset_top = 125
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
	# Старий таймер не повинен ховати новіше повідомлення
	story_id += 1
	var my_id = story_id
	await get_tree().create_timer(4.2, false).timeout
	if my_id == story_id and is_instance_valid(story_panel): story_panel.visible = false
