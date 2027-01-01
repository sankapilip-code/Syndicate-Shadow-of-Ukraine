extends Node2D
# Хлопчик Макс: ходить слідом за Давідом або сидить і плаче в туалеті

const Hero = preload("res://Scripts/hero_draw.gd")
const FOLLOW_DIST = 58.0

var world = null
var crying = false
var trail: Array[Vector2] = [] # слід Давіда, тому Макс не ходить крізь стіни
var walk = 0.0
var power = 0.0 # 0 - стоїть, 1 - біжить: рухи плавно починаються й згасають
var speed = Vector2.ZERO # згладжена швидкість
var fear = 0.0 # 1 - присів і закрив голову
var danger = false # поруч ворог, який уже шукає
var look_timer = 0.0
var still = 0.0 # скільки стоїть спокійно
var strike = 0.0 # замах у фіналі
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
	if not crying and not world.finale_triggered and not get_tree().paused:
		follow(delta)
	var moved = global_position - last_pos
	last_pos = global_position
	if moved.length() > 90.0: moved = Vector2.ZERO # переставили на нове місце, а не пройшов
	if delta > 0.0: speed = speed.lerp(moved / delta, 1.0 - exp(-14.0 * delta))
	power = move_toward(power, clampf((speed.length() - 12.0) / 110.0, 0.0, 1.0), delta * 7.0)
	walk = fposmod(walk + moved.length() * 0.052, TAU)
	if absf(speed.x) > 25.0: flip = signf(speed.x)
	still = still + delta if power < 0.05 else 0.0
	strike = maxf(0.0, strike - delta)
	look_timer -= delta
	if look_timer <= 0.0:
		look_timer = 0.25
		danger = false
		if not world.finale_triggered:
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.alert_timer > 0.0 and e.global_position.distance_to(global_position) < 330.0: danger = true
	fear = move_toward(fear, 1.0 if danger and power < 0.3 and not crying else 0.0, delta * 5.0)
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
	var red = Color(0.9, 0.2, 0.25)
	var go = speed.normalized() * power
	var calm = 1.0 - power
	var sob = absf(sin(time * 7.0)) * maxf(0.0, sin(time * 1.7)) if crying else 0.0 # схлипує поривами
	var y = -absf(cos(walk)) * 2.6 * power + sin(time * 2.6) * 0.5 * calm + fear * (4.0 + sin(time * 38.0) * 0.4)
	if crying: y = 4.0 - sob * 1.6
	draw_circle(Vector2(0, 19), 10.0 + y * 0.35, Color(0, 0, 0, 0.3))
	if crying: # калюжка сліз
		draw_set_transform(Vector2(flip * 9.0, 21), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 7.0 + sin(time * 2.0) * 0.6, Color(0.45, 0.8, 1.0, 0.35))
		draw_set_transform(Vector2.ZERO)
	# Ноги з колінами й кросівки
	for s in [-1.0, 1.0]:
		if crying:
			var tap = maxf(0.0, sin(time * 3.2)) * 1.6 if s > 0 else 0.0
			Hero.capsule(self, Vector2(s * 4.0, 10), Vector2(s * 7.0 + flip * 4.0, 13), 2.8, jeans)
			Hero.capsule(self, Vector2(s * 7.0 + flip * 5.0, 17 - tap), Vector2(s * 7.0 + flip * 8.0, 17 - tap), 2.0, red)
			continue
		var a = walk + (PI if s > 0 else 0.0)
		var swing = sin(a) * 6.8
		var lift = maxf(0.0, cos(a)) * 5.2 * power
		var hip = Vector2(s * (4.0 - absf(go.x)), 8 + y)
		var foot = Vector2(s * (4.0 + fear * 1.5 - absf(go.x) * 1.8) + go.x * swing, 16.6 + go.y * swing * 0.45 - lift)
		var knee = hip.lerp(foot, 0.5) + Vector2(go.x * (1.2 + lift * 0.6) + s * fear * 2.6, -lift * 0.25)
		Hero.capsule(self, hip, knee, 2.7, jeans)
		Hero.capsule(self, knee, foot, 2.6, jeans)
		draw_line(hip, knee, jeans, 4.6)
		var toe = Vector2(flip * 3.2, -lift * 0.25 if sin(a) < 0.0 else lift * 0.2)
		Hero.capsule(self, foot + Vector2(0, 1.6), foot + Vector2(0, 1.6) + toe, 2.0, red)
		draw_line(foot + Vector2(-flip, 3.2), foot + Vector2(flip, 3.2) + toe, Color.WHITE, 1.2)
	# Верх тіла нахиляється в бік руху. Далі всі координати відносно цього нахилу
	var tilt = go.x * 0.13 + sin(walk) * 0.035 * power + sin(time * 1.3) * 0.015 * calm
	var trunk = Transform2D(tilt, Vector2(0, 8 + y)) * Transform2D(0.0, Vector2(0, -8))
	draw_set_transform_matrix(trunk)
	# Рюкзак підстрибує із запізненням
	var hop = sin(walk * 2.0 - 0.9) * 1.7 * power
	Hero.capsule(self, Vector2(-flip * 7.0, -2 + hop), Vector2(-flip * 7.6, 5 + hop), 4.0, bag)
	draw_line(Vector2(-flip * 10.0, 3 + hop), Vector2(-flip * 5.0, 3 + hop), bag.darkened(0.4), 1.5)
	draw_line(Vector2(-flip * 10.4, 6 + hop), Vector2(-flip * (11.4 + power), 9 + hop * 1.8), Color(1.0, 0.85, 0.3), 1.6) # брелок
	# Куртка з блискавкою, смужкою та коміром
	Hero.capsule(self, Vector2(-2.5, 1), Vector2(2.5, 1), 7.0, jacket)
	draw_rect(Rect2(-9, 2, 18, 2.5), Color(0.95, 0.95, 1.0))
	draw_line(Vector2(flip, -5), Vector2(flip, 8), jacket.darkened(0.45), 1.5)
	draw_line(Vector2(-4, -6), Vector2(4, -6), jacket.darkened(0.3), 2.5)
	draw_line(Vector2(-flip * 5.0, -5), Vector2(-flip * 4.4, 3), bag.darkened(0.2), 1.8) # лямка
	# Голова трохи відстає від тіла, а коли стоїть, роздивляється довкола
	var peek = sin(time * 0.9) * smoothstep(0.35, 0.8, absf(sin(time * 0.45))) * calm if not crying and fear < 0.5 else 0.0
	var nod = -tilt * 0.6 + peek * 0.07 + (0.12 * flip + sob * 0.1 if crying else 0.0) + fear * 0.1 * flip
	draw_set_transform_matrix(trunk * Transform2D(nod, Vector2(0, -14 + sin(walk * 2.0 - 0.6) * 0.8 * power)))
	draw_head(skin, hair, peek, go)
	draw_set_transform_matrix(trunk)
	draw_arms(jacket.darkened(0.12), skin, go)
	draw_set_transform(Vector2.ZERO)

func waving() -> bool:
	return still > 3.0 and fmod(still, 9.0) > 7.4 and not crying and not danger

# Руки з ліктями: махають у такт, витирають сльози, закривають голову або махають Давідові
func draw_arms(sleeve: Color, skin: Color, go: Vector2):
	for s in [-1.0, 1.0]:
		var shoulder = Vector2(s * 7.2, -2)
		var beat = -sin(walk + (PI if s > 0 else 0.0))
		var elbow = shoulder + Vector2(s * (1.6 - absf(go.x)) + go.x * beat * 3.6, 4.6 - absf(go.y) * 0.6)
		var hand = elbow + Vector2(go.x * (beat * 3.4 + 2.6) - s * absf(go.y) * 1.4, 4.4 - power * 2.6 + go.y * beat * 2.6)
		if crying:
			# Одна рука тре око, друга обіймає коліна, потім міняються
			var turn = sin(time * 1.1) * s
			var rub = Vector2(sin(time * 11.0) * 1.3, cos(time * 11.0) * 0.7)
			hand = Vector2(s * 3.4 + flip * 1.8, -11.5) + rub if turn > -0.25 else Vector2(s * 5.0 + flip * 3.0, 7)
			elbow = Vector2(s * 10.0, -4) if turn > -0.25 else Vector2(s * 9.5, 3)
		elif s == flip and strike > 0.0: # замах і удар
			var k = 1.0 - strike / 0.45
			hand = shoulder + Vector2.from_angle(lerpf(-2.5, 0.35, smoothstep(0.25, 0.7, k))) * Vector2(flip, 1.0) * 13.0
			elbow = shoulder.lerp(hand, 0.5) + Vector2(0, 1.5)
		elif s == flip and waving():
			elbow = shoulder + Vector2(s * 5.0, -2.5)
			hand = elbow + Vector2(s * 1.6 + sin(time * 13.0) * 3.2, -8.5)
		elbow = elbow.lerp(Vector2(s * 12.0, -9), fear)
		hand = hand.lerp(Vector2(s * 7.0, -21 + sin(time * 38.0) * 0.4), fear)
		Hero.capsule(self, shoulder, elbow, 2.2, sleeve)
		Hero.capsule(self, elbow, hand, 2.0, sleeve)
		draw_line(shoulder, elbow, sleeve, 4.0)
		draw_circle(hand, 3.0, Hero.BLACK)
		draw_circle(hand, 2.2, skin)

# Нуль у центрі голови
func draw_head(skin: Color, hair: Color, peek: float, go: Vector2):
	draw_circle(Vector2.ZERO, 10.6, Hero.BLACK)
	draw_circle(Vector2.ZERO, 9.2, skin)
	draw_circle(Vector2(-flip * 8.0, 1), 2.2, skin.darkened(0.1))
	Hero.capsule(self, Vector2(-5, -6), Vector2(5, -6), 3.6, hair)
	# Чубчик і вихор летять назад на бігу
	var wind = Vector2(-go.x * 3.4, sin(walk * 2.0) * 1.5 * power)
	draw_colored_polygon(PackedVector2Array([Vector2(flip * 1.0, -5), Vector2(flip * 9.0, -5), Vector2(flip * 7.0, -1) + wind * 0.5]), hair)
	draw_colored_polygon(PackedVector2Array([Vector2(-3, -9), Vector2(2, -9), Vector2(-flip * 3.0, -14) + wind]), hair)
	draw_colored_polygon(PackedVector2Array([Vector2(-1, -9), Vector2(4, -9), Vector2(flip * 1.5, -12.5) + wind]), hair.lightened(0.12))
	var blink = fmod(time, 3.3) < 0.13 or fmod(time, 7.1) < 0.12 or (crying and fmod(time * 1.1, 2.0) < 0.9)
	var wide = 1.0 + 0.25 * float(danger)
	for ex in [-2.6, 3.4]:
		var eye = Vector2(ex + flip * 1.6 + peek * 1.2, 1)
		if blink: draw_line(eye + Vector2(-2.2, 0.4), eye + Vector2(2.2, 0.4), skin.darkened(0.55), 1.5)
		else:
			draw_circle(eye, 2.3 * wide, Color.WHITE)
			draw_circle(eye + Vector2(flip * 0.6 + peek, 0.2 + go.y * 0.6), 1.3, Color(0.15, 0.3, 0.55))
			draw_circle(eye + Vector2(flip * 0.6 + peek - 0.4, -0.3), 0.45, Color.WHITE)
		var worry = (1.3 if ex < 0 else -1.3) * float(danger or crying) # брови хатинкою
		draw_line(eye + Vector2(-2, -3.4 + worry), eye + Vector2(2, -3.4 - worry), hair.darkened(0.4), 1.2)
		if crying:
			for n in 2:
				var k = fmod(time * 1.3 + n * 0.5 + ex * 0.1, 1.0)
				draw_circle(eye + Vector2(signf(ex) * k * 3.0, 2.0 + k * k * 13.0), 1.5 - k * 0.6, Color(0.45, 0.8, 1.0, 0.95 - k * 0.5))
	for cx in [-4.0, 5.0]: draw_circle(Vector2(cx + flip * 1.5, 4), 1.6, Color(0.95, 0.5, 0.45, 0.45 + 0.25 * power))
	var mouth = Vector2(flip * 2.0 + 0.4 + peek * 0.8, 5.5)
	if crying: draw_arc(mouth + Vector2(0, 1.5), 2.0, PI, TAU, 8, Hero.BLACK, 1.3)
	elif danger or power > 0.5: # захекався або злякався
		draw_circle(mouth, 1.5 + 0.4 * sin(time * 9.0), Color(0.45, 0.12, 0.14))
	elif waving():
		draw_circle(mouth, 2.2, Color(0.45, 0.12, 0.14))
		draw_rect(Rect2(mouth - Vector2(1.8, 2.4), Vector2(3.6, 1.6)), Color.WHITE)
	else: draw_arc(mouth + Vector2(0, -1.4), 2.0, 0.35, PI - 0.35, 8, Hero.BLACK, 1.2)

