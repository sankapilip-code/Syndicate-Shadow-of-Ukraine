extends Area2D

const SPEED = 750.0
var direction = Vector2.RIGHT
var is_enemy_bullet = false

func _ready():
	body_entered.connect(_on_body_entered)
	# Якщо в кулі є квадрат — робимо його витягнутим, як справжня куля-трасер!
	if has_node("ColorRect"):
		$ColorRect.size = Vector2(14, 4)
		$ColorRect.position = Vector2(-7, -2)
		$ColorRect.color = Color(1.0, 0.2, 0.2) if is_enemy_bullet else Color(1.0, 0.9, 0.2)
	await get_tree().create_timer(2.5).timeout
	queue_free()

func _physics_process(delta):
	position += direction * SPEED * delta
	rotation = direction.angle()

func _on_body_entered(body):
	if is_enemy_bullet:
		if body.name == "Player" and body.has_method("die"):
			body.die(true)
			queue_free()
		elif body is StaticBody2D:
			queue_free()
	else:
		if body.name == "Player":
			return
		if body.has_method("die"):
			body.die(true)
			queue_free()
		elif body is StaticBody2D:
			queue_free()
