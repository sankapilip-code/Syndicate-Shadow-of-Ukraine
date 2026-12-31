extends Node2D
# Хлопчик Макс: ходить слідом за Давідом або сидить і плаче в туалеті

const Hero = preload("res://Scripts/hero_draw.gd")
const FOLLOW_DIST = 58.0

var world = null
var crying = false
var trail: Array[Vector2] = [] # слід Давіда, тому Макс не ходить крізь стіни
var walk = 0.0
var flip = 1.0
var last_pos = Vector2.ZERO
var time = 0.0

func _ready():
	z_index = 58
	last_pos = global_position

func start_at(pos: Vector2):
	global_position = pos
	last_pos = pos
	trail.clear()

func _process(delta):
	time += delta
	if not crying and not world.finale_triggered and not world.is_arriving and not get_tree().paused:
		follow(delta)
	var moved = global_position - last_pos
	last_pos = global_position
	if moved.length() > 0.3:
		walk += delta * 14.0
		if absf(moved.x) > 0.2: flip = signf(moved.x)
	else:
		walk = 0.0
	queue_redraw()

func follow(delta: float):
	if not world.has_node("Player"): return
	var target: Vector2 = world.get_node("Player").global_position
	if trail.is_empty() or trail[-1].distance_to(target) > 14.0: trail.append(target)
	var left = trail_length() - FOLLOW_DIST
	var step = minf(left, delta * (330.0 + maxf(0.0, left) * 1.5))
	while step > 0.0 and not trail.is_empty():
		var gap = global_position.distance_to(trail[0])
		if gap <= step:
			global_position = trail.pop_front()
			step -= gap
		else:
			global_position = global_position.move_toward(trail[0], step)
			step = 0.0

func trail_length() -> float:
	var sum = 0.0
	var from = global_position
	for p in trail:
		sum += from.distance_to(p)
		from = p
	return sum

func _draw():
	var skin = Color(0.96, 0.78, 0.65)
	var hair = Color(0.88, 0.70, 0.28)
	var jacket = Color(0.2, 0.55, 0.95)
	var jeans = Color(0.2, 0.27, 0.42)
	var bag = Color(0.85, 0.35, 0.15)
	var step = sin(walk) * 4.0
	var y = -absf(sin(walk)) * 2.0
	if crying: y = 4.0 + sin(time * 9.0) * 0.6
	draw_circle(Vector2(0, 19), 10.0, Color(0, 0, 0, 0.3))
	# Рюкзак за спиною
	Hero.capsule(self, Vector2(-flip * 7.0, -2 + y), Vector2(-flip * 7.0, 5 + y), 4.0, bag)
	draw_line(Vector2(-flip * 9.0, 3 + y), Vector2(-flip * 5.0, 3 + y), bag.darkened(0.4), 1.5)
	# Ноги й кросівки
	if crying:
		for s in [-1.0, 1.0]:
			Hero.capsule(self, Vector2(s * 4.0, 10), Vector2(s * 7.0 + flip * 4.0, 13), 2.8, jeans)
			Hero.capsule(self, Vector2(s * 7.0 + flip * 5.0, 17), Vector2(s * 7.0 + flip * 8.0, 17), 2.0, Color(0.9, 0.2, 0.25))
	else:
		for s in [-1.0, 1.0]:
			Hero.capsule(self, Vector2(s * 4.0, 8 + y), Vector2(s * 4.0 + step * s, 15), 2.8, jeans)
			Hero.capsule(self, Vector2(s * 4.0 + step * s, 18), Vector2(s * 4.0 + step * s + flip * 3.0, 18), 2.0, Color(0.9, 0.2, 0.25))
			draw_line(Vector2(s * 4.0 + step * s - 1.0, 19.5), Vector2(s * 4.0 + step * s + flip * 4.0, 19.5), Color.WHITE, 1.2)
	# Куртка з блискавкою, смужкою та коміром
	Hero.capsule(self, Vector2(-2.5, 1 + y), Vector2(2.5, 1 + y), 7.0, jacket)
	draw_rect(Rect2(-9, 2 + y, 18, 2.5), Color(0.95, 0.95, 1.0))
	draw_line(Vector2(flip, -5 + y), Vector2(flip, 8 + y), jacket.darkened(0.45), 1.5)
	draw_line(Vector2(-4, -6 + y), Vector2(4, -6 + y), jacket.darkened(0.3), 2.5)
	# Руки: коли плаче, закриває обличчя
	for s in [-1.0, 1.0]:
		var shoulder = Vector2(s * 7.5, -1 + y)
		var hand = Vector2(s * 9.0 - step * s * 0.7, 7 + y)
		if crying: hand = Vector2(s * 4.0 + flip * 2.0, -9 + y)
		Hero.capsule(self, shoulder, hand, 2.2, jacket.darkened(0.12))
		draw_circle(hand, 2.4, skin)
	# Голова
	var head = Vector2(0, -14 + y)
	draw_circle(head, 10.6, Hero.BLACK)
	draw_circle(head, 9.2, skin)
	draw_circle(head + Vector2(-flip * 8.0, 1), 2.2, skin.darkened(0.1))
	Hero.capsule(self, head + Vector2(-5, -6), head + Vector2(5, -6), 3.6, hair)
	draw_colored_polygon(PackedVector2Array([head + Vector2(flip * 1.0, -5), head + Vector2(flip * 9.0, -5), head + Vector2(flip * 7.0, -1)]), hair)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-3, -9), head + Vector2(2, -9), head + Vector2(-flip * 3.0, -14)]), hair)
	for ex in [-2.6, 3.4]:
		var eye = head + Vector2(ex + flip * 1.6, 1)
		draw_circle(eye, 2.3, Color.WHITE)
		draw_circle(eye + Vector2(flip * 0.6, 0.2), 1.3, Color(0.15, 0.3, 0.55))
		draw_line(eye + Vector2(-2, -3.4), eye + Vector2(2, -3.4), hair.darkened(0.4), 1.2)
		if crying:
			var drop = fmod(time * 9.0 + ex, 9.0)
			draw_circle(eye + Vector2(0, 2.0 + drop), 1.3, Color(0.45, 0.8, 1.0, 0.9))
	draw_circle(head + Vector2(-4 + flip * 1.5, 4), 1.6, Color(0.95, 0.5, 0.45, 0.45))
	draw_circle(head + Vector2(5 + flip * 1.5, 4), 1.6, Color(0.95, 0.5, 0.45, 0.45))
	var mouth = head + Vector2(flip * 2.0 + 0.4, 5.5)
	if crying: draw_arc(mouth + Vector2(0, 1.5), 1.8, PI, TAU, 8, Hero.BLACK, 1.2)
	else: draw_line(mouth + Vector2(-1.6, 0), mouth + Vector2(1.6, 0), Hero.BLACK, 1.2)
