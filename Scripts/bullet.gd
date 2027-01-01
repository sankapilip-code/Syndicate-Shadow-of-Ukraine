extends Area2D

var speed = 750.0
var pierce = 0 # скільки ворогів куля прошиває наскрізь. Така куля пробиває й щит
var hit_list = []
var direction = Vector2.RIGHT
var is_enemy_bullet = false
var ghost = false # куля друга: видно, але урон рахує його гра
var damage: int = 25
var bounces = 0 # скільки разів ще відскочить від стіни
var walls = 0 # скільки стін ще проб'є наскрізь

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
	body_entered.connect(_on_body_entered)
	# Якщо в кулі є квадрат — робимо його витягнутим, як справжня куля-трасер!
	if has_node("ColorRect"):
		var long = 34.0 if speed > 1000.0 else 14.0
		$ColorRect.size = Vector2(long, 4)
		$ColorRect.position = Vector2(-long * 0.5, -2)
		$ColorRect.color = Color(1.0, 0.2, 0.2) if is_enemy_bullet else Color(1.0, 0.9, 0.2)
	await get_tree().create_timer(2.5, false).timeout # на паузі куля теж чекає
	queue_free()

func _physics_process(delta):
	position += direction * speed * delta * (get_parent().pace() if is_enemy_bullet and get_parent().has_method("pace") else 1.0)
	rotation = direction.angle()

func _on_body_entered(body):
	if body.has_meta("barricade"): # свої стріляють поверх, ворожі кулі застрягають
		if is_enemy_bullet:
			get_parent().extras.hit(body.get_meta("barricade"), damage)
			queue_free()
		return
	if ghost:
		if body is StaticBody2D or body.is_in_group("enemies"): queue_free()
		return
	if (body.name == "Player") == is_enemy_bullet and body.has_method("take_damage"):
		if hit_list.has(body): return
		if pierce == 0 and body.has_method("blocks") and body.blocks(direction):
			body.hit_plate(damage)
			body.alert(global_position - direction * 300.0)
			queue_free()
			return
		hit_list.append(body)
		if is_enemy_bullet:
			if body.has_method("reflects") and body.reflects(): return turn_back()
			body.take_damage(damage, false, global_position - direction * 200.0)
		else:
			var me = get_parent().get_node_or_null("Player")
			body.take_damage(me.hit_bonus(body, damage) if me else damage)
			if me: me.after_hit(body)
		if pierce > 0: pierce -= 1
		else: queue_free()
	elif body is StaticBody2D:
		# Кулі ворогів летять у кожного в кімнаті, тому бочку від них рахує лише господар
		if body.has_meta("barrel") and not (is_enemy_bullet and get_parent().crew and not get_parent().crew.is_host()): get_parent().hit_barrel(body.get_meta("barrel"), damage)
		elif walls > 0:
			walls -= 1
			damage = int(damage * 0.6)
			return
		elif bounces > 0 and bounce(): return
		queue_free()

func bounce() -> bool:
	var hit = get_parent().wall_hit(global_position - direction * 40.0, global_position + direction * 30.0)
	if hit.is_empty() or hit["normal"] == Vector2.ZERO: return false
	bounces -= 1
	damage = int(damage * 0.6)
	direction = direction.bounce(hit["normal"])
	global_position = hit["position"] + hit["normal"] * 8.0
	hit_list = []
	return true

# Відбита куля тепер своя і летить назад
func turn_back():
	is_enemy_bullet = false
	direction = (-direction).rotated(randf_range(-0.08, 0.08))
	hit_list = []
	if has_node("ColorRect"): $ColorRect.color = Color(0.4, 0.9, 1.0)
	get_tree().call_group("sfx", "play", "clink")
