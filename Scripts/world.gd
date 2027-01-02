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

# Машина Давіда біля будинку: у багажнику патрони й аптечка
const CAR_SPOT = Vector2(-505, 130)
var has_car = Cars.ON
var trunk_used = false
var need_car = false # ворогів нема: лишилося дійти до машини
var leaving = 0.0 # секунди, відколи сіли в машину
var car_id = "zhuk"
var car_conf = {}

const RESULT_SCRIPT = preload("res://Scripts/result_screen.gd")
var result: Control = null # екран перемоги або смерті
var start_money = 0
var level_time = 0.0
var arena = Rect2() # межі двору, далі вийти не можна
const StreetCars = preload("res://Scripts/street_cars.gd")
var parked = [] # машини на вулиці
const BANK_SCRIPT = preload("res://Scripts/sprite_bank.gd")
const LOOT_SCRIPT = preload("res://Scripts/loot.gd")
var bank = null # запечені малюнки ворогів і предметів
var redraw_timer = 0.0
var house = Rect2()
const WEATHER_SCRIPT = preload("res://Scripts/weather.gd")
const HAZARDS_SCRIPT = preload("res://Scripts/hazards.gd")
const WAVES_SCRIPT = preload("res://Scripts/waves.gd")
const CREW_SCRIPT = preload("res://Scripts/crew.gd")
const BOSS_ROLES = {5: "brute", 10: "hawk", 18: "brute", 20: "hawk"} # боси посеред гри, Глава чекає на 15 рівні
var hazards: Node2D = null
const TOUCH_SCRIPT = preload("res://Scripts/touch.gd")
const PET_SCRIPT = preload("res://Scripts/pet.gd")
const LOOT_SCRIPT_SCENE = preload("res://Scenes/loot.tscn")
var waves: Node = null # лише в нескінченному режимі
const EXTRAS_SCRIPT = preload("res://Scripts/extras.gd")
const TUTORIAL = preload("res://Scripts/tutorial.gd")
# Виміряно по всіх рівнях: на цих ворогів було забагато проти сусідніх
const COUNT_FIX = {4: -1, 7: -2, 13: -2, 14: -1}
var extras: Node2D = null
var slow_time = 0.0 # скільки ще діє ультимейт
var enemy_level = 1 # сила ворогів
var alarm = false # чи хтось уже помітив гравця
var silent_kills = 0
var online = false
var crew = null # спільна гра з друзями (crew.gd)
var entered = false # чи гравець уже зайшов у будинок
var choice_panel: PanelContainer
var story_panel: PanelContainer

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
const Cars = preload("res://Scripts/cars.gd")
const Quests = preload("res://Scripts/quests.gd")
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
var flashbang_ammo = 1
var nades = [] # осколкові гранати гравців
var frag_ammo = 1
var barrels = [] # червоні бочки, що вибухають
const BARREL_RADIUS = 150.0
const NADE_RADIUS = 145.0
const NADE_DAMAGE = 100 # в епіцентрі; до краю слабшає, тож гуртом усіх уже не виносить
const NADE_EDGE = 0.35 # частка урону на самому краю
const MAX_NADES = 3 # більше з собою не понесеш
const NADE_PAUSE = 2.0 # секунди між кидками
var nade_wait = 0.0
const THROW_RANGE = 430.0
var looks = [] # у хвилях вороги беруть вигляд із цього списку: усе запечено ще на старті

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
		current_level = g.endless_map if g.endless else g.current_level
		var net = get_node_or_null("/root/Net")
		online = net != null and net.active
		if online: current_level = net.level
		has_car = Cars.ON # пішки прийшов - машину все одно підженуть, щоб було на чому поїхати
		trunk_used = g.on_foot
		car_id = str(g.menu_data.get("car_id", "zhuk"))
		car_conf = g.menu_data.get("cars", {}).get(car_id, {})
	theme_info = Levels.info(current_level)
	if has_car: add_car_body()
	build_detailed_house_level()
	add_arena_edges()
	var map = MAP_SCRIPT.new()
	map.world = self
	add_child(map)
	enemy_level = current_level
	hazards = HAZARDS_SCRIPT.new()
	hazards.world = self
	add_child(hazards)
	bank = BANK_SCRIPT.new()
	add_child(bank)
	if g and g.endless:
		waves = WAVES_SCRIPT.new()
		waves.world = self
		waves.remote = online and not get_node("/root/Net").is_host()
		add_child(waves)
	if online:
		crew = CREW_SCRIPT.new()
		crew.world = self
		crew.net = get_node("/root/Net")
		add_child(crew)
	# Усі предмети запікаємо одразу, щоб не було ривка, коли випаде перший
	for kind in ["money", "medkit", "ammo", "frag", "flash"] + Gun.CENTER.keys(): LOOT_SCRIPT.make_sprite(bank, kind).free()
	prepare_looks()
	spawn_level_enemies()
	spawn_map_pickups()
	if has_node("Player"):
		$Player.global_position = Vector2(-425, 40)
		if waves and waves.mode == "defend": # хату боронять зсередини, вороги ж ідуть з вулиці
			$Player.global_position = free_pos(Vector2(house.position.x + 200.0, 0))
		if g:
			if $Player.get("money") != null: $Player.money = g.money
			if $Player.has_method("apply_saved_loadout"): $Player.apply_saved_loadout()
		start_money = $Player.money
		frag_ammo = mini(MAX_NADES, 1 + $Player.bonus("frags"))
		var cam = $Player.get_node_or_null("Camera2D")
		if cam: # камера не показує порожнечу за краєм карти
			cam.limit_left = int(arena.position.x) - 70; cam.limit_right = int(arena.end.x) + 70
			cam.limit_top = int(arena.position.y) - 70; cam.limit_bottom = int(arena.end.y) + 70

	# У команді Макс завжди з вами після 5 рівня, наодинці - якщо ти його забрав
	if g and (g.max_saved_with_us or online) and current_level >= (6 if online else 13) and not waves:
		max_companion = MAX_SCRIPT.new()
		max_companion.world = self
		add_child(max_companion)
		max_companion.start_at(Vector2(-440, 90))
	if current_level == 5 and not waves:
		crying_max = MAX_SCRIPT.new()
		crying_max.world = self
		crying_max.crying = true
		crying_max.position = max_toilet_pos
		add_child(crying_max)
	var sky = WEATHER_SCRIPT.new()
	sky.world = self
	add_child(sky)
	add_child(SFX_SCRIPT.new())
	add_child(FX_SCRIPT.new())
	add_child(PAUSE_SCRIPT.new())
	extras = EXTRAS_SCRIPT.new()
	extras.world = self
	if TOUCH_SCRIPT.enabled() and has_node("Player"):
		var pad = TOUCH_SCRIPT.new()
		pad.world = self
		add_child(pad)
		$Player.touch = pad
	add_child(extras) # після пальців: вибір фрази забирає дотик першим
	if TUTORIAL.wanted(g, self):
		var lesson = TUTORIAL.new()
		lesson.world = self
		add_child(lesson)
	spawn_pet()
	style_hud()
	create_max_choice_menu()
	create_story_popup()
	show_story_msg(level_title())
	get_tree().call_group("sfx", "play", "bell")

func level_title() -> String:
	if waves and waves.mode == "guns": return Loc.t("m_guns")
	if waves and waves.mode == "bosses": return "%s: %d   •   %s" % [Loc.t("m_bosses"), maxi(1, waves.wave), Loc.t("wave_best") % get_node("/root/Global").best_boss]
	if waves and waves.mode in ["night", "defend"]: # у цих режимів свої рекорди
		var top = int(WAVES_SCRIPT.Goals.stats(get_node("/root/Global")).get("best_" + waves.mode, 0))
		return "%s: %d   •   %s" % [Loc.t("m_" + waves.mode), maxi(1, waves.wave), Loc.t("wave_best") % top]
	if waves: return "%s %d   •   %s" % [Loc.t("wave"), maxi(1, waves.wave), Loc.t("wave_best") % WAVES_SCRIPT.best(get_node_or_null("/root/Global"))]
	return "%s %d/20: %s" % [Loc.t("level"), current_level, Loc.t("l%d" % current_level)]

# Після зміни мови на паузі вікна треба створити заново
func relocalize():
	for child in $CanvasLayer.get_children():
		if child.name != "Label": child.queue_free()
	create_max_choice_menu()
	create_story_popup()
	update_hud_text()
	for item in get_tree().get_nodes_in_group("loot"): item.update_label()

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R and is_dead:
			if result and is_instance_valid(result) and result.t < 0.8: return # R — ще й перезарядка: не перескакуємо екран смерті
			if crew:
				if crew.is_host(): crew.net.start_level(current_level, waves != null, waves.mode if waves else "")
				return
			get_tree().paused = false
			get_node("/root/Global").open_level()
			return
		if get_tree().paused: return

		if level_finished or is_dead or finale_triggered:
			return
		if has_node("Player") and ($Player.hp <= 0 or $Player.frozen): return
		if event.physical_keycode == KEY_G and flashbang_ammo > 0 and has_node("Player"):
			throw_flashbang()
		elif event.physical_keycode == KEY_Q and frag_ammo > 0 and has_node("Player"): throw_nade()
		elif event.physical_keycode in [KEY_E, KEY_F] and has_node("Player"):
			if near_trunk(): open_trunk()
			else: kick_nearest_door()

func add_car_body():
	var body = StaticBody2D.new()
	body.position = CAR_SPOT
	var col = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	var half = Cars.half_size(car_id)
	shape.size = Vector2(half.y, half.x) * 2.0
	col.shape = shape
	body.add_child(col)
	add_child(body)

func near_trunk() -> bool:
	return has_car and not trunk_used and has_node("Player") and $Player.global_position.distance_to(CAR_SPOT) < 125.0

# Один раз за рівень: патрони, аптечка й граната
func open_trunk():
	trunk_used = true
	$Player.pickup_loot("ammo", 1)
	$Player.hp = mini($Player.max_hp, $Player.hp + 50)
	flashbang_ammo += 1
	get_tree().call_group("sfx", "play", "ding")
	get_tree().call_group("fx", "number", $Player.global_position, Loc.t("trunk_done"), Color(0.4, 1.0, 0.5))

func throw_flashbang():
	flashbang_ammo -= 1
	var p_pos = $Player.global_position
	# Починає від гравця, а не за 24 пікселі попереду: інакше граната з'являлась уже за стіною
	var vel = throw_speed(p_pos)
	add_flashbang(p_pos, vel, true)
	if crew: crew.send("flash", [p_pos, vel])

# Граната гальмує так, що зупиняється там, куди показує приціл
func throw_speed(from: Vector2) -> Vector2:
	var way = $Player.aim_point() - from
	if way == Vector2.ZERO: way = Vector2.RIGHT
	return way.normalized() * clampf(way.length(), 70.0, THROW_RANGE) * 5.0

# Осколкова граната: випадає з ворогів, кидають на Q
func throw_nade():
	if nade_wait > 0.0: return
	nade_wait = NADE_PAUSE
	frag_ammo -= 1
	var from = $Player.global_position
	var vel = throw_speed(from)
	add_nade(from, vel, nade_damage(), true)
	get_tree().call_group("sfx", "play", "swing_bat")
	if crew: crew.send("nade", [from, vel])

func nade_damage() -> int:
	return int(NADE_DAMAGE * (1.0 + 0.05 * (enemy_level - 1)))

# mine = false: граната друга, урон ворогам рахує його гра
func add_nade(pos: Vector2, vel: Vector2, dmg: int, mine: bool):
	var n = {"pos": pos, "vel": vel, "timer": 1.1, "spin": 0.0, "damage": dmg, "mine": mine}
	move_grenade(n, 0.02)
	nades.append(n)

func update_nades(delta: float):
	nade_wait = maxf(0.0, nade_wait - delta)
	for i in range(nades.size() - 1, -1, -1):
		var n = nades[i]
		move_grenade(n, delta)
		n["spin"] += n["vel"].length() * delta * 0.05
		n["vel"] *= exp(-5.0 * delta)
		n["timer"] -= delta
		if n["timer"] > 0.0: continue
		nades.remove_at(i)
		blast(n["pos"], NADE_RADIUS, n["damage"], 30 if n["mine"] else 0, n["mine"], NADE_EDGE)

# Підказка з'являється один раз за всю гру
func tip(key: String):
	var g = get_node_or_null("/root/Global")
	if not g: return
	var seen = g.menu_data.get("tips")
	if typeof(seen) != TYPE_ARRAY: seen = []
	if seen.has(key) or get_tree().get_first_node_in_group("tutorial"): return # поки йде навчання, зайвих підказок нема
	seen.append(key)
	g.menu_data["tips"] = seen
	show_story_msg(Loc.t("tip_" + key))

func add_flashbang(pos: Vector2, vel: Vector2, mine: bool):
	var fb = {"pos": pos, "vel": vel, "timer": 1.35, "spin": 0.0, "mine": mine}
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
	if hit["normal"] == Vector2.ZERO: # кинуто зсередини стіни: летить назад
		g["vel"] = -g["vel"] * 0.55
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
	add_frag(from, to, dmg, true)
	if crew: crew.tell("frag", [from, to, dmg])
	return true

func add_frag(from: Vector2, to: Vector2, dmg: int, mine: bool):
	frags.append({"from": from, "to": to, "time": 0.0, "damage": dmg, "beeps": 0, "area": blast_area(to, FRAG_RADIUS), "mine": mine})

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
	blast(f["to"], FRAG_RADIUS, f["damage"], f["damage"], f["mine"])

# Вибух: усі поруч, кого не прикриває стіна, отримують урон. Гравець може мати окремий
# mine = false: вибух друга чи господаря, по ворогах його рахує власник
func blast(pos: Vector2, radius: float, dmg: int, hero_dmg: int, mine: bool = true, edge: float = 1.0):
	get_tree().call_group("sfx", "play", "boom")
	get_tree().call_group("fx", "shake", 11.0)
	get_tree().call_group("fx", "burst", pos, Color(1.0, 0.6, 0.15), 40)
	get_tree().call_group("fx", "burst", pos, Color(0.35, 0.35, 0.35), 25)
	var victims = get_tree().get_nodes_in_group("enemies") if mine else []
	if has_node("Player") and hero_dmg > 0: victims.append($Player)
	for v in victims:
		if not is_instance_valid(v) or v.global_position.distance_to(pos) > radius: continue
		if wall_hit(pos, v.global_position).is_empty():
			var near = lerpf(1.0, edge, v.global_position.distance_to(pos) / radius)
			v.take_damage(hero_dmg if v.is_in_group("player") else int(dmg * near))
			if v.is_in_group("enemies") and v.is_dead: Quests.add(get_node_or_null("/root/Global"), "blast")
	if not mine: return
	for i in range(barrels.size()): # сусідні бочки вибухають слідом
		var b = barrels[i]
		if b["hp"] > 0 and b["pos"].distance_to(pos) < radius and wall_hit(pos, b["pos"]).is_empty(): hit_barrel(i, 999)

# Червона бочка: два влучання, і вибух. У спільній грі про нього повідомляє той, хто влучив
func hit_barrel(i: int, dmg: int):
	var b = barrels[i]
	if b["hp"] <= 0: return
	b["hp"] -= dmg
	get_tree().call_group("fx", "burst", b["pos"], Color(1.0, 0.6, 0.2), 6)
	get_tree().call_group("sfx", "play", "clink")
	if b["hp"] > 0: return
	tip("barrel")
	if crew: crew.send("barrel", [i, true])
	await get_tree().create_timer(0.12, false).timeout
	blow_barrel(i, true, true)

func blow_barrel(i: int, mine: bool, loud: bool):
	var b = barrels[i]
	if b["gone"]: return
	b["hp"] = 0
	b["gone"] = true
	if is_instance_valid(b["body"]): b["body"].queue_free()
	if loud: blast(b["pos"], BARREL_RADIUS, int(NADE_DAMAGE * (1.0 + 0.05 * (enemy_level - 1))), 35, mine)
	queue_redraw()

func kick_nearest_door():
	if not has_node("Player"): return
	var p_pos = $Player.global_position
	for d in doors:
		if d["center"].distance_to(p_pos) < 85.0:
			open_door(d, p_pos, true)

func open_door(door_data: Dictionary, pusher_pos: Vector2, is_kick: bool = false):
	if door_data["is_open"]: return
	door_data["is_open"] = true
	if crew: crew.send("door", [doors.find(door_data), pusher_pos])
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

# Невидимі стіни по краю двору. Самі бетонні блоки малює map_draw.gd
func add_arena_edges():
	var h: Rect2 = rooms[0]["rect"]
	for r in rooms: h = h.merge(r["rect"])
	house = h
	var tall = clampf(h.end.y + 260.0, 720.0, 860.0)
	arena = Rect2(-1460, -tall, h.end.x + 320 + 1460, tall * 2.0)
	for e in [Rect2(arena.position.x - 60, -tall - 60, 60, tall * 2.0 + 120), Rect2(arena.end.x, -tall - 60, 60, tall * 2.0 + 120),
			Rect2(arena.position.x, -tall - 60, arena.size.x, 60), Rect2(arena.position.x, tall, arena.size.x, 60)]:
		add_wall(e.position.x, e.position.y, e.size.x, e.size.y)
		walls.pop_back() # на мінікарті їх не показуємо

func is_outside(pos: Vector2) -> bool:
	return not house.has_point(pos)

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
		if kind == "barrel" and col.r > col.b:
			body.set_meta("barrel", barrels.size())
			barrels.append({"pos": body.position, "hp": 50, "gone": false, "body": body})
# Крізь машини не пройти, за ними можна сховатися від куль
func add_parked_cars():
	parked = StreetCars.layout(current_level)
	for c in parked:
		var body = StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 1
		body.position = c["pos"]
		body.rotation = c["rot"]
		var col = CollisionShape2D.new()
		var shape = RectangleShape2D.new()
		shape.size = StreetCars.HALF * 2.0 - Vector2(6, 6)
		col.shape = shape
		body.add_child(col)
		add_child(body)

func build_detailed_house_level():
	add_parked_cars()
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
			add_prop(p.x + 52, p.y, 45, 45, Color(0.6, 0.18, 0.14), "barrel")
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
	for c in parked: solids.append(StreetCars.box(c))
	if has_car: solids.append(Rect2(CAR_SPOT - Vector2(32, 72), Vector2(64, 144)))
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
		if i == 3:
			item.set("loot_type", "medkit"); item.set("amount", 25)
		elif i % 3 != 2:
			item.set("loot_type", "ammo")
		else:
			item.set("loot_type", "money"); item.set("amount", randi_range(25, 60))
		# На кожному рівні десь лежить зброя ближнього бою
		if i == 1: item.set("loot_type", "frag")
		if i == 0: item.set("loot_type", ["bat", "bat", "knife", "knuckles"].pick_random())
		item.global_position = free_pos(pos)
		add_child(item)

# Створює ворога. Боси самі беруть потрібну зброю
func spawn_enemy(role: String, weapon: String, pos: Vector2) -> Node2D:
	var e = ENEMY_SCENE.instantiate()
	e.global_position = pos
	if not looks.is_empty(): e.variant = looks.pick_random()
	e.set("enemy_role", role)
	e.set("weapon_type", {"brute": "bat", "hawk": "sniper", "dog": "bite", "medic": "pistol"}.get(role, weapon))
	add_child(e)
	if crew: crew.enemy_added(e)
	return e

# Нових ворогів посеред бою малюємо з готових картинок. Без цього кожна хвиля починалася з ривка
func prepare_looks():
	var kits = []
	if current_level == 10: kits = [["dog", "bite"]]
	if waves:
		kits = [["dog", "bite"], ["medic", "pistol"], ["shield", "pistol"], ["shield", "bat"], ["brute", "bat"], ["hawk", "sniper"], ["guard", "mg"], ["runner", "knife"], ["runner", "bat"]]
		for gun in ["pistol", "knife", "bat", "uzi", "shotgun", "ak47"]:
			for role in ["bandit", "guard", "tank"]: kits.append([role, gun])
		for i in range(6): looks.append((current_level * 7 + i * 11) % 48) # у всіх у кімнаті однакові
	for kit in kits:
		for look in (looks if waves else [0, 1, 2]):
			var e = ENEMY_SCENE.instantiate()
			e.puppet = true
			e.enemy_role = kit[0]
			e.weapon_type = kit[1]
			e.variant = look
			add_child(e)
			e.free()

# Скільки разів більше ворогів, коли грають кілька людей
func crowd() -> float:
	return float(crew.net.players.size()) if crew else 1.0 # удвох - удвічі більше ворогів, утрьох - утричі

# Хто трапляється на цьому рівні: [роль, зброя]
func pick_enemy(lvl: int) -> Array:
	var guns = ["pistol", "knife", "bat"]
	if lvl >= 3: guns.append("uzi")
	if lvl >= 5: guns.append("shotgun")
	if lvl >= 7: guns.append("ak47")
	if lvl >= 11: guns.append("ak47")
	var roll = randf()
	if lvl >= 3 and roll < 0.11: return ["dog", "bite"]
	if lvl >= 4 and roll > 0.93: return ["medic", "pistol"]
	if lvl >= 6 and roll > 0.83: return ["shield", "pistol" if randf() < 0.6 else "bat"]
	if lvl >= 4 and randf() < (lvl - 3) * 0.08:
		return ["guard", "mg" if lvl >= 12 and randf() < 0.2 else guns.pick_random()]
	return ["bandit", guns.pick_random()]

# Бос чекає в найдальшій від входу кімнаті
func spawn_mini_boss():
	var spot = Vector2.ZERO
	for r in rooms:
		var c: Vector2 = r["rect"].get_center()
		if r["floor"] != "tile" and c.distance_to(Vector2(-240, 0)) > spot.distance_to(Vector2(-240, 0)): spot = c
	spawn_enemy(BOSS_ROLES[current_level], "", free_pos(spot))

# Хтось помітив гравця: бонуса за тихе проходження вже не буде
func raise_alarm():
	alarm = true

func on_silent_kill(p: Node2D):
	silent_kills += 1
	Quests.add(get_node_or_null("/root/Global"), "quiet")
	p.money += 10
	get_tree().call_group("fx", "number", p.global_position, Loc.t("silent") + " +$10", Color(0.55, 0.85, 1.0))

func spawn_level_enemies():
	for child in get_children():
		if child.is_in_group("enemies") or child.name.begins_with("Enemy"):
			child.queue_free()
	if waves or (crew and not crew.is_host()):
		was_started = true
		return
	if current_level == 15:
		for pos in [Vector2(120, -280), Vector2(120, 280), Vector2(580, -260), Vector2(580, 260)]:
			spawn_enemy("guard", "ak47", pos)
		spawn_enemy("boss", "knuckles", Vector2(680, 0))
		var extra = 0
		if get_node("/root/Global").settings["difficulty"] > 0: # останній бій не має бути легшим за 14 рівень
			for kit in [["shield", "pistol", Vector2(420, -110)], ["shield", "pistol", Vector2(420, 110)], ["medic", "pistol", Vector2(620, -200)], ["guard", "shotgun", Vector2(320, -280)], ["guard", "shotgun", Vector2(320, 280)]]:
				spawn_enemy(kit[0], kit[1], free_pos(kit[2]))
				extra += 1
		total_enemies = 5 + extra; was_started = true
		return
		

	var diff = get_node("/root/Global").settings["difficulty"]
	var cnt = int(round((5.0 + 1.25 * current_level) * [0.75, 1.15, 1.35, 1.55][diff] * crowd())) + int(COUNT_FIX.get(current_level, 0))
	cnt = mini(cnt, 72) # більше не вмістить ні карта, ні телефон
	var has_boss = BOSS_ROLES.has(current_level)
	if has_boss:
		cnt -= 3
		spawn_mini_boss()
	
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
		if pos.distance_to(Vector2(-240, 0)) < 430.0: continue # біля входу спершу порожньо
		var too_close = false
		for up in used_positions:
			if up.distance_to(pos) < 105.0:
				too_close = true; break
		if too_close: continue
		pos = free_pos(pos)
		used_positions.append(pos)
		
		var kit = pick_enemy(current_level)
		spawn_enemy(kit[0], kit[1], pos)
		spawned += 1
	total_enemies = spawned + int(has_boss); was_started = true

func get_player_hp() -> int:
	if not has_node("Player"): return 100
	var p = $Player
	for prop in ["hp", "health", "current_hp", "player_hp"]:
		if p.get(prop) != null: return int(p.get(prop))
	return 100

func _process(delta):
	if get_tree().paused: return # раніше гранати й двері рухались навіть на паузі
	if not level_finished and not is_dead: level_time += delta
	# Щойно зайшов у дім: коротка мить захисту, щоб роздивитися
	if not entered and has_node("Player") and house.grow(-20).has_point($Player.global_position):
		entered = true
		$Player.shield_timer = maxf($Player.shield_timer, 1.5)
	update_frags(delta * pace())
	update_nades(delta)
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
			explode_flashbang(fb["pos"], fb["mine"])
			flashbangs.remove_at(i)
	if start_grace_timer > 0.0:
		start_grace_timer -= delta

	if has_node("Player") and not is_dead and not level_finished and not finale_triggered:
		if get_player_hp() <= 0 and not crew: # разом програють, лише коли лежать усі (crew.gd)
			trigger_death()
	if need_car and not level_finished and not is_dead: board_car(delta)
	if has_node("Player") and $Player.visible and not level_finished and not is_dead:
		check_story_triggers()
	if waves == null and not (crew and not crew.is_host()) and was_started and start_grace_timer <= 0.0 and not level_finished and not is_dead and not finale_triggered:
		var alive_enemies = []
		for en in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(en) and not en.is_queued_for_deletion():
				var en_hp = en.get("hp") if en.get("hp") != null else en.get("health")
				if en_hp == null or en_hp > 0:
					alive_enemies.append(en)
					if current_level == 15 and not crew and en.get("enemy_role") == "boss" and en_hp != null and en_hp <= 1:
						trigger_boss_finale(en)
						return
		if alive_enemies.is_empty():
			# Рівень 5 не завершується без вибору щодо Макса, HUD показує дорогу до нього
			need_find_max = current_level == 5 and not max_event_done
			var choosing = choice_panel and choice_panel.visible
			if not need_find_max and not choosing:
				if has_car:
					if not need_car and crew: crew.tell("car", [])
					need_car = true
				else: trigger_level_win()
	# Двері, гранати й панель оновлюємо 60 разів на секунду, хоч би скільки було кадрів
	redraw_timer -= delta
	if redraw_timer <= 0.0:
		redraw_timer = maxf(0.0, redraw_timer + 1.0 / 60.0)
		update_hud_text()
		queue_redraw()

func explode_flashbang(pos: Vector2, mine: bool = true):
	# Крізь стіну спалах ледь видно
	flash_screen_alpha = (0.75 if mine else 0.35) if has_node("Player") and wall_hit(pos, $Player.global_position).is_empty() else 0.2
	get_tree().call_group("sfx", "play", "boom")
	get_tree().call_group("fx", "shake", 12.0)
	if not mine: return
	for en in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(en): continue
		if en.global_position.distance_to(pos) <= 360.0:
			if wall_hit(pos, en.global_position).is_empty():
				if en.has_method("stun"): en.stun(5.0)
				elif en.has_method("apply_stun"): en.apply_stun(5.0)

# Рівень закінчується, коли хтось із команди дійшов до машини і вона рушила
func board_car(delta: float):
	if leaving <= 0.0:
		var heroes = [$Player] if $Player.visible and $Player.hp > 0 else []
		if crew: heroes += crew.mates.values().filter(func(m): return m.hp > 0)
		if not heroes.any(func(h): return h.global_position.distance_to(CAR_SPOT) < 120.0): return
		get_tree().call_group("sfx", "play", "door")
		$Player.visible = false
		$Player.set_physics_process(false) # сидить у машині
		$Player.set_process_input(false)
		$Player.shield_timer = 5.0
	leaving += delta
	queue_redraw()
	if leaving >= 1.1 and not (crew and not crew.is_host()): trigger_level_win() # гостю про перемогу скаже господар

# Як далеко вже від'їхала машина
func car_shift() -> Vector2:
	var t = maxf(0.0, leaving - 0.25)
	return Vector2(-420.0 * t * t, 0)

func check_story_triggers():
	var p_pos = $Player.global_position
	var story_levels = [1, 3, 10]
	if not clue_collected and story_levels.has(current_level):
		if p_pos.distance_to(clue_pos) < 65.0:
			clue_collected = true
			show_story_msg(Loc.t("clue%d" % current_level))
	if current_level == 5 and not max_event_done and crew and not waves:
		# У команді паузи й вибору нема: досить, щоб хтось із вас підійшов
		var near = p_pos.distance_to(max_toilet_pos) < 85.0
		for m in crew.mates.values(): near = near or m.global_position.distance_to(max_toilet_pos) < 85.0
		if near:
			max_event_done = true
			if crying_max:
				crying_max.crying = false
				crying_max.start_at(max_toilet_pos)
			show_story_msg(Loc.t("team_max"))
	elif current_level == 5 and not max_event_done:
		if p_pos.distance_to(max_toilet_pos) < 85.0:
			max_event_done = true
			get_tree().paused = true
			story_panel.visible = false
			if choice_panel: choice_panel.visible = true

func get_level_story(lvl: int) -> String:
	if crew and lvl <= 15: # у команди свій сюжет
		if lvl in [1, 5, 10, 13, 15]: return Loc.t("team%d" % lvl)
		return Loc.t("team_n") % lvl
	if lvl in [1, 3, 10, 16, 20]: return Loc.t("story%d" % lvl)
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
	# Обидві кінцівки зараховуються як проходження гри: нагорода та сама, що й за інші рівні
	$Player.learn("boss")
	$Player.money += (50 + current_level * 15) / (2 if replay(g) else 1)
	Quests.add(g, "level")
	$Player.keep_found_weapons()
	g.add_ending("good" if with_max else "sad")
	g.max_level = maxi(g.max_level, 16) # відкрилась друга частина
	var ending = ENDING_SCRIPT.new()
	add_child(ending)
	ending.play(self, boss_node, with_max)

# Пройдений рівень удруге платить удвічі менше, щоб його не фармили. Останній рівень max_level не переступає, тому ще й список
func replay(g: Node) -> bool:
	var beaten: Array = g.menu_data.get("beaten", [])
	var again: bool = g.max_level > current_level or beaten.has(float(current_level)) or beaten.has(current_level)
	if not again: g.menu_data["beaten"] = beaten + [current_level]
	return again

func trigger_level_win():
	if level_finished: return
	level_finished = true
	if crew and crew.is_host(): crew.tell("over", [true, alarm])
	get_tree().call_group("sfx", "play", "win")
	var g = get_node_or_null("/root/Global")
	var found = []
	var quiet_pay = 0 if alarm else 100 + current_level * 25
	if g:
		if has_node("Player"):
			var again = replay(g)
			if again: quiet_pay /= 2
			$Player.money += (50 + current_level * 15) / (2 if again else 1) + quiet_pay # нагорода за рівень
			found = $Player.keep_found_weapons()
		Quests.add(g, "level")
		# У кімнаті друга можна пройти далекий рівень, але свої рівні він не відкриває
		if current_level <= g.max_level:
			g.current_level = min(20, current_level + 1)
			g.max_level = max(g.max_level, g.current_level)
		if g.has_method("save_game"): g.save_game()
	show_result(true, found)
	if quiet_pay > 0: result.subtitle = Loc.t("ghost") % quiet_pay

func show_result(win: bool, guns: Array):
	story_panel.visible = false
	result = RESULT_SCRIPT.new()
	result.win = win
	result.world = self
	result.online = crew != null
	result.crew = crew
	result.title = Loc.t("win" if win else "dead")
	result.subtitle = level_title()
	if win and not waves: result.story = get_level_story(current_level)
	if win and waves: result.title = Loc.t("victory")
	result.guns = guns
	result.total = maxi(1, total_enemies)
	result.killed = total_enemies if win else clampi(total_enemies - get_tree().get_nodes_in_group("enemies").size(), 0, total_enemies)
	result.seconds = int(level_time)
	if has_node("Player"):
		result.hero_gun = $Player.current_weapon
		result.earned = maxi(0, $Player.money - start_money)
		result.streak = $Player.best_streak
	$CanvasLayer.add_child(result)
	update_hud_text()
	get_tree().paused = true
func trigger_death():
	if is_dead: return
	is_dead = true
	get_tree().call_group("sfx", "play", "death")
	var g = get_node_or_null("/root/Global")
	if g and has_node("Player") and $Player.get("money") != null:
		g.money = $Player.money
		if g.has_method("save_game"): g.save_game()
	show_result(false, $Player.temp_weapons.duplicate() if has_node("Player") else [])

# Тут лише те, що рухається. Нерухому карту малює map_draw.gd
func _draw():
	var story_levels = [1, 3, 10]
	if not clue_collected and story_levels.has(current_level):
		draw_circle(clue_pos, 15, Color(1.0, 0.85, 0.2, 0.4))
		draw_rect(Rect2(clue_pos.x - 8, clue_pos.y - 10, 16, 20), Color(0.96, 0.94, 0.82))
	if current_level == 5 and not max_event_done:
		draw_circle(max_toilet_pos, 30, Color(0.2, 0.65, 1.0, 0.18 + 0.08 * sin(Time.get_ticks_msec() * 0.005)))
	for b in barrels: # бочка намальована на карті, тож закриваємо її кіптявою
		if not b["gone"]: continue
		draw_circle(b["pos"], 30.0, Color(0.05, 0.04, 0.04, 0.5))
		draw_rect(Rect2(b["pos"] - Vector2(23.5, 23.5), Vector2(47, 47)), Color(0.09, 0.075, 0.07))
		for k in range(7): draw_circle(b["pos"] + Vector2.from_angle(k * 2.4) * (6.0 + k * 2.2), 2.6, Color(0.42, 0.14, 0.1) if k % 2 == 0 else Color(0.25, 0.22, 0.2))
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
	if has_car: draw_parked_car()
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
	for n in nades:
		draw_arc(n["pos"], NADE_RADIUS, 0, TAU, 48, Color(1.0, 0.7, 0.2, 0.35), 2.0)
		draw_grenade("frag", n["pos"], maxf(0.0, n["timer"] - 0.6) * 60.0, n["spin"], n["timer"] < 0.5 and fmod(n["timer"], 0.16) < 0.08)
	for fb in flashbangs:
		draw_grenade("flash", fb["pos"], maxf(0.0, fb["timer"] - 0.75) * 40.0, fb["spin"], fb["timer"] < 0.5 and fmod(fb["timer"], 0.16) < 0.08)
	if flash_screen_alpha > 0.0:
		draw_rect(Rect2(eye - Vector2(2000, 1600), Vector2(4000, 3200)), Color(1.0, 1.0, 1.0, flash_screen_alpha))


# Тінь на підлозі показує, на якій висоті летить граната
func draw_grenade(kind: String, pos: Vector2, height: float, spin: float, lit: bool):
	draw_set_transform(pos + Vector2(0, 7), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 8.0 - height * 0.08, Color(0, 0, 0, 0.35))
	draw_set_transform(pos - Vector2(0, height), spin, Vector2.ONE * (0.95 + height * 0.008))
	Gun.grenade(self, kind, lit)
	draw_set_transform(Vector2.ZERO)

func draw_parked_car():
	var at = CAR_SPOT + car_shift()
	draw_set_transform(at + Vector2(7, 9), -PI * 0.5)
	draw_rect(Rect2(-68, -28, 136, 56), Color(0, 0, 0, 0.35))
	draw_set_transform(at, -PI * 0.5)
	Cars.top(self, car_id, Cars.paint(car_id, car_conf), car_conf)
	if not trunk_used:
		draw_arc(Vector2(-58, 0), 24, 0, TAU, 24, Color(0.4, 1.0, 0.5, 0.45 + 0.3 * sin(Time.get_ticks_msec() * 0.005)), 3.0)
	draw_set_transform(Vector2.ZERO)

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
	story_panel.custom_minimum_size = Vector2(540, 60)
	story_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	story_panel.offset_left = -250; story_panel.offset_right = 290; story_panel.offset_top = 66
	var sb = StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.04, 0.1, 0.95); sb.border_color = Color(1.0, 0.8, 0.2)
	sb.set_border_width_all(2); sb.set_corner_radius_all(10); sb.set_content_margin_all(16)
	story_panel.add_theme_stylebox_override("panel", sb)
	$CanvasLayer.add_child(story_panel)
	story_label = Label.new(); story_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; story_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	story_label.add_theme_font_size_override("font_size", 16); story_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_panel.add_child(story_label)

func show_story_msg(txt: String):
	if not story_panel or not story_label: return
	story_label.text = txt; story_panel.visible = true
	# Старий таймер не повинен ховати новіше повідомлення
	story_id += 1
	var my_id = story_id
	await get_tree().create_timer(4.2, false).timeout
	if my_id == story_id and is_instance_valid(story_panel): story_panel.visible = false

# Під час ультимейта все вороже вповільнене
const SLOW = 0.35
func pace() -> float:
	return SLOW if slow_time > 0.0 else 1.0

func paused_menu() -> bool:
	return get_children().any(func(c): return c.get_script() == PAUSE_SCRIPT and c.root.visible)

# Напарник, якого гравець вибрав у меню. У гонці зброї його немає: інакше рахував би вбивства за гравця
func spawn_pet():
	var g = get_node_or_null("/root/Global")
	var kind = int(g.menu_data.get("pet", 0)) if g else 0
	if kind <= 0 or kind >= PET_SCRIPT.KINDS.size() or not has_node("Player") or (waves and waves.mode == "guns"): return
	var pet = PET_SCRIPT.new()
	pet.world = self
	pet.kind = kind
	pet.armored = g.menu_data.get("pet_armor", false) == true
	pet.position = $Player.position + Vector2(-34, 16)
	add_child(pet)
