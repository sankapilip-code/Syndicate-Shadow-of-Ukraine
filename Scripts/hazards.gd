extends Node2D
# Усе, що вибухає й горить: снаряди гранатомета, пляшки з Молотовим, вогонь на підлозі, удари боса об землю

const Gun = preload("res://Scripts/gun_draw.gd")
const SHELL_SPEED = 620.0
const BLAST = 130.0
const FIRE_RADIUS = 92.0
const FIRE_TIME = 5.5
const FIRE_TICK = 0.4

var world = null
var shells = []
var bottles = []
var fires = []
var slams = []
var was_busy = false

func _ready():
	add_to_group("hazards")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 15

# --- Що запускають інші скрипти ---
# mine: снаряд цього гравця. Чужі (онлайн) лише показуємо, урон рахує їхній власник
func fire_shell(pos: Vector2, dir: Vector2, dmg: int, mine: bool = true):
	shells.append({"pos": pos, "vel": dir * SHELL_SPEED, "time": 0.0, "damage": dmg, "mine": mine})
	if mine and world.crew: world.crew.send("shell", [pos, dir])

func throw_bottle(from: Vector2, to: Vector2, mine: bool = true):
	if mine and world.crew: world.crew.send("bottle", [from, to])
	var way = (to - from).limit_length(420.0)
	var hit = world.wall_hit(from, from + way)
	if not hit.is_empty(): way = hit["position"] + hit["normal"] * 14.0 - from
	bottles.append({"from": from, "to": from + way, "time": 0.0, "long": clampf(way.length() / 620.0, 0.12, 0.7), "mine": mine})

# Бос б'є об землю: червоне коло попереджає, потім удар
func add_slam(pos: Vector2, radius: float, delay: float, dmg: int, mine: bool = true):
	if mine and world.crew: world.crew.tell("slam", [pos, radius, delay, dmg])
	slams.append({"pos": pos, "radius": radius, "time": 0.0, "delay": delay, "damage": dmg, "area": world.blast_area(pos, radius)})

func start_fire(pos: Vector2, mine: bool = true):
	var area = world.blast_area(pos, FIRE_RADIUS)
	var flames = []
	for i in range(22):
		var edge: Vector2 = area[randi() % area.size()]
		flames.append([pos.lerp(edge, sqrt(randf()) * 0.9), randf_range(7.0, 14.0), randf() * TAU])
	flames.sort_custom(func(a, b): return a[0].y < b[0].y)
	fires.append({"pos": pos, "time": 0.0, "tick": 0.0, "area": area, "flames": flames, "mine": mine})
	get_tree().call_group("sfx", "play", "glass")
	get_tree().call_group("fx", "burst", pos, Color(1.0, 0.55, 0.12), 26)

# Чи горить підлога в цій точці. Вороги обходять вогонь
func burning(pos: Vector2) -> bool:
	for f in fires:
		if f["pos"].distance_to(pos) < FIRE_RADIUS: return true
	return false

func people() -> Array:
	var list = get_tree().get_nodes_in_group("enemies")
	list.append_array(get_tree().get_nodes_in_group("player"))
	return list

func _physics_process(delta):
	for i in range(shells.size() - 1, -1, -1):
		if move_shell(shells[i], delta): shells.remove_at(i)
	for i in range(bottles.size() - 1, -1, -1):
		bottles[i]["time"] += delta
		if bottles[i]["time"] >= bottles[i]["long"]:
			start_fire(bottles[i]["to"], bottles[i]["mine"])
			bottles.remove_at(i)
	for i in range(fires.size() - 1, -1, -1):
		var f = fires[i]
		f["time"] += delta
		f["tick"] -= delta
		if f["tick"] <= 0.0:
			f["tick"] = FIRE_TICK
			burn(f)
		if f["time"] >= FIRE_TIME: fires.remove_at(i)
	for i in range(slams.size() - 1, -1, -1):
		slams[i]["time"] += delta
		if slams[i]["time"] >= slams[i]["delay"]:
			hit_ground(slams[i])
			slams.remove_at(i)
	var busy = not (shells.is_empty() and bottles.is_empty() and fires.is_empty() and slams.is_empty())
	if busy or was_busy: queue_redraw()
	was_busy = busy

# Снаряд вибухає об стіну, об ворога або в кінці польоту
func move_shell(s: Dictionary, delta: float) -> bool:
	var step: Vector2 = s["vel"] * delta
	s["time"] += delta
	var hit = world.wall_hit(s["pos"], s["pos"] + step)
	var boom = not hit.is_empty() or s["time"] > 1.1
	if hit.is_empty(): s["pos"] += step
	else: s["pos"] = hit["position"] + hit["normal"] * 6.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(s["pos"]) < 30.0: boom = true
	if boom: world.blast(s["pos"], BLAST, s["damage"], 30 if s["mine"] else 0, s["mine"])
	return boom

func burn(f: Dictionary):
	if not f["mine"]: return
	for v in people():
		if not is_instance_valid(v) or v.global_position.distance_to(f["pos"]) > FIRE_RADIUS + 6.0: continue
		if not world.wall_hit(f["pos"], v.global_position).is_empty(): continue
		v.take_damage(9 if v.is_in_group("player") else 15)

func hit_ground(s: Dictionary):
	get_tree().call_group("sfx", "play", "boom")
	get_tree().call_group("fx", "shake", 12.0)
	get_tree().call_group("fx", "burst", s["pos"], Color(0.6, 0.55, 0.5), 34)
	for p in get_tree().get_nodes_in_group("player"):
		if p.global_position.distance_to(s["pos"]) <= s["radius"] and world.wall_hit(s["pos"], p.global_position).is_empty():
			p.take_damage(s["damage"], true)

func _draw():
	for f in fires: draw_fire(f)
	for s in slams:
		var k = s["time"] / s["delay"]
		draw_colored_polygon(s["area"], Color(1.0, 0.12, 0.08, 0.12 + 0.12 * k))
		draw_polyline(s["area"] + PackedVector2Array([s["area"][0]]), Color(1.0, 0.25, 0.15, 0.85), 3.0)
		draw_arc(s["pos"], s["radius"] * k, 0, TAU, 40, Color(1.0, 0.5, 0.3, 0.7), 3.0)
	for s in shells:
		var dir: Vector2 = s["vel"].normalized()
		for i in range(5): draw_circle(s["pos"] - dir * (8.0 + i * 8.0), 5.0 - i * 0.7, Color(0.8, 0.8, 0.8, 0.4 - i * 0.07))
		draw_line(s["pos"] - dir * 7.0, s["pos"] + dir * 5.0, Gun.BLACK, 9.0)
		draw_line(s["pos"] - dir * 6.0, s["pos"] + dir * 3.0, Color(0.36, 0.46, 0.2), 6.0)
		draw_circle(s["pos"] + dir * 4.0, 3.2, Gun.GOLD)
	for b in bottles:
		var k = b["time"] / b["long"]
		var at: Vector2 = b["from"].lerp(b["to"], k)
		draw_circle(at, 6.0, Color(0, 0, 0, 0.3))
		draw_set_transform(at - Vector2(0, sin(k * PI) * 40.0) - Gun.CENTER["molotov"].rotated(k * 9.0), k * 9.0)
		Gun.weapon(self, "molotov")
		draw_set_transform(Vector2.ZERO)

func draw_fire(f: Dictionary):
	var k = clampf(minf(f["time"] * 5.0, (FIRE_TIME - f["time"]) * 1.4), 0.0, 1.0)
	draw_colored_polygon(f["area"], Color(0.1, 0.05, 0.03, 0.4 * k))
	draw_circle(f["pos"], FIRE_RADIUS * 0.6, Color(1.0, 0.4, 0.05, 0.12 * k))
	var t = Time.get_ticks_msec() * 0.001
	for fl in f["flames"]:
		var h = fl[1] * k * (1.0 + 0.3 * sin(t * 11.0 + fl[2]))
		var sway = sin(t * 7.0 + fl[2]) * 2.5
		var at: Vector2 = fl[0]
		for layer in [[1.0, Color(0.95, 0.28, 0.06, 0.8)], [0.66, Color(1.0, 0.6, 0.12, 0.9)], [0.34, Color(1.0, 0.93, 0.55)]]:
			var w = h * layer[0]
			if w < 1.0: continue
			draw_primitive(PackedVector2Array([at + Vector2(-w * 0.62, 0), at + Vector2(sway * layer[0], -w * 2.0), at + Vector2(w * 0.62, 0)]), PackedColorArray([layer[1], layer[1], layer[1]]), PackedVector2Array())
			draw_circle(at, w * 0.62, layer[1])
