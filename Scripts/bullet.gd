extends Area2D

var speed = 750.0
var pierce = 0 # скільки ворогів куля прошиває наскрізь. Така куля пробиває й щит
var hit_list = []
var direction = Vector2.RIGHT
var is_enemy_bullet = false
var ghost = false # куля друга: видно, але урон рахує його гра
var damage: int = 25

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
	body_entered.connect(_on_body_entered)
	# Якщо в кулі є квадрат — робимо його витягнутим, як справжня куля-трасер!
	if has_node("ColorRect"):
		var long = 34.0 if speed > 1000.0 else 14.0
		$ColorRect.size = Vector2(long, 4)
		$ColorRect.position = Vector2(-long * 0.5, -2)
		$ColorRect.color = Color(1.0, 0.2, 0.2) if is_enemy_bullet else Color(1.0, 0.9, 0.2)
	await get_tree().create_timer(2.5).timeout
	queue_free()

func _physics_process(delta):
	position += direction * speed * delta
	rotation = direction.angle()

func _on_body_entered(body):
	if ghost:
		if body is StaticBody2D or body.is_in_group("enemies"): queue_free()
		return
	if (body.name == "Player") == is_enemy_bullet and body.has_method("take_damage"):
		if hit_list.has(body): return
		if pierce == 0 and body.has_method("blocks") and body.blocks(direction):
			get_tree().call_group("sfx", "play", "block")
			get_tree().call_group("fx", "burst", global_position, Color(1.0, 0.85, 0.4), 5)
			body.alert(global_position - direction * 300.0)
			queue_free()
			return
		hit_list.append(body)
		body.take_damage(damage)
		if pierce > 0: pierce -= 1
		else: queue_free()
	elif body is StaticBody2D:
		queue_free()
