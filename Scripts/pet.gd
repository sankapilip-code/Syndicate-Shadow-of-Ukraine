extends Node2D
# Пес-напарник: бігає слідом за героєм і кусає ворогів, які вже здійняли тривогу (тихе проходження не псує)

const Hero = preload("res://Scripts/hero_draw.gd")
# 0 - без напарника. [ключ назви, ціна, урон, пауза між укусами, швидкість, шерсть]
const KINDS = [
	["pet_none", 0],
	["pet_sirko", 1500, 14, 0.9, 300.0, Color(0.62, 0.63, 0.68)],
	["pet_rex", 4000, 26, 0.7, 350.0, Color(0.58, 0.36, 0.17)]]
const ARMOR_PRICE = 1200 # бронежилет і шолом: укуси в півтора раза сильніші
const REACH = 260.0

var world = null
var kind = 1
var armored = false
var trail: Array[Vector2] = []
var walk = 0.0
var flip = 1.0
var bite = 0.0 # щелепи щойно клацнули
var wait = 0.0
var foe: Node2D = null
var look_timer = 0.0

static func draw(v: CanvasItem, id: int, flip_: float, walk_: float, bite_: float, moving: bool, at := Vector2.ZERO):
	# 3 і 4 - ті самі пси в броні (так їх бачать друзі по мережі)
	var armor = id >= KINDS.size()
	var fur: Color = KINDS[id - 2 if armor else id][5]
	var dark = fur.darkened(0.35)
	v.draw_set_transform(at, 0.0, Vector2(flip_, 1.0))
	v.draw_circle(Vector2(0, 14), 11.0, Color(0, 0, 0, 0.25))
	for i in range(4): # лапи
		var x = [-11.0, -6.0, 7.0, 12.0][i]
		var step = sin(walk_ + [0.0, PI, PI, 0.0][i]) * 4.0 if moving else 0.0
		Hero.capsule(v, Vector2(x, 4), Vector2(x + step, 12 - maxf(0.0, step) * 0.5), 2.2, dark if i % 2 == 0 else fur)
	Hero.capsule(v, Vector2(-14, -2), Vector2(-21, -9 + sin(walk_ * 1.7) * 3.0), 1.8, dark) # хвіст
	Hero.capsule(v, Vector2(-9, 1), Vector2(8, 0), 7.0, fur)
	var head = Vector2(15, -7)
	v.draw_circle(head, 8.5, Hero.BLACK)
	v.draw_circle(head, 7.3, fur)
	for ear in [-4.0, 3.0]: v.draw_colored_polygon(PackedVector2Array([head + Vector2(ear - 3, -5), head + Vector2(ear, -13), head + Vector2(ear + 3, -5)]), dark)
	var open = 4.0 if bite_ > 0.0 else 0.0
	Hero.capsule(v, head + Vector2(4, 1), head + Vector2(10, 2 - open * 0.3), 2.6, fur.lightened(0.18))
	if open > 0.0: Hero.capsule(v, head + Vector2(3, 5), head + Vector2(9, 7), 1.6, fur.lightened(0.18))
	v.draw_circle(head + Vector2(11, 1 - open * 0.3), 1.8, Hero.BLACK)
	v.draw_circle(head + Vector2(2, -2), 1.9, Color.WHITE)
	v.draw_circle(head + Vector2(2.6, -2), 1.1, Hero.BLACK)
	v.draw_line(Vector2(9, -2), Vector2(12, 2), Color(0.85, 0.15, 0.2), 3.0) # нашийник
	if armor:
		var olive = Color(0.27, 0.34, 0.2)
		Hero.capsule(v, Vector2(-7, 0), Vector2(6, -0.5), 7.4, olive)
		for x in [-8.0, -1.0]:
			v.draw_rect(Rect2(x, -2, 5.6, 6), olive.darkened(0.4))
			v.draw_rect(Rect2(x, -2, 5.6, 1.8), olive.lightened(0.18))
		v.draw_line(Vector2(-10, -6), Vector2(8, -7), olive.darkened(0.3), 1.4)
		v.draw_rect(Rect2(-5, -7, 5, 1.6), Color(0.1, 0.45, 0.9)) # шеврон
		v.draw_rect(Rect2(-5, -5.4, 5, 1.6), Color(1.0, 0.84, 0.1))
		Hero.capsule(v, head + Vector2(-3, -5.5), head + Vector2(3, -6), 4.0, Color(0.36, 0.4, 0.46)) # шолом
		v.draw_line(head + Vector2(-6, -3.6), head + Vector2(7, -4.4), Color(0.2, 0.22, 0.27), 1.6)
		for i in range(3): v.draw_circle(Vector2(8.6 + i * 1.6, -1.6 + i * 2.0), 1.1, Color(0.9, 0.92, 0.96)) # шипи
	v.draw_set_transform(Vector2.ZERO)

func _ready():
	z_index = 57
	process_mode = Node.PROCESS_MODE_PAUSABLE

func hero():
	return world.get_node_or_null("Player")

func _process(delta):
	var p = hero()
	if p == null: return
	wait -= delta
	bite = maxf(0.0, bite - delta)
	look_timer -= delta
	if look_timer <= 0.0:
		look_timer = 0.25
		foe = find_foe(p)
	var before = global_position
	var speed: float = KINDS[kind][4]
	if global_position.distance_to(p.global_position) > 420.0: # відстав за стіною чи дверима
		global_position = p.global_position
		trail.clear()
		foe = null
	if is_instance_valid(foe) and not foe.is_dead and p.hp > 0 and not world.level_finished:
		trail.clear()
		if global_position.distance_to(foe.global_position) > 30.0:
			global_position = global_position.move_toward(foe.global_position, speed * delta)
		elif wait <= 0.0:
			wait = KINDS[kind][3]
			bite = 0.2
			foe.take_damage(int(KINDS[kind][2] * (1.5 if armored else 1.0)), world.crew.my_id() if world.crew else 1)
			get_tree().call_group("sfx", "play_at", "bark", global_position)
	else: follow(p, speed, delta)
	var moved = global_position - before
	walk = fposmod(walk + moved.length() * 0.09, TAU)
	if absf(moved.x) > 0.3: flip = signf(moved.x)
	queue_redraw()

func find_foe(p) -> Node2D:
	var best: Node2D = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_dead or e.alert_timer <= 0.0 or e.global_position.distance_to(p.global_position) > REACH: continue
		if not world.wall_hit(global_position, e.global_position).is_empty(): continue
		if best == null or e.global_position.distance_to(global_position) < best.global_position.distance_to(global_position): best = e
	return best

# Біжить слідом героя, тому не ходить крізь стіни
func follow(p, speed: float, delta: float):
	var goal: Vector2 = p.global_position
	if trail.is_empty() or trail[-1].distance_to(goal) > 14.0: trail.append(goal)
	if trail.size() > 60: trail = trail.slice(trail.size() - 60)
	if global_position.distance_to(goal) < 44.0:
		trail.clear()
		return
	if trail.size() > 1 and not world.wall_hit(global_position, goal).is_empty():
		while trail.size() > 1 and global_position.distance_to(trail[0]) < 6.0: trail.pop_front()
		global_position = global_position.move_toward(trail[0], speed * delta)
	else: global_position = global_position.move_toward(goal, speed * delta)

func _draw():
	draw(self, kind + 2 if armored else kind, flip, walk, bite, not trail.is_empty() or is_instance_valid(foe))
