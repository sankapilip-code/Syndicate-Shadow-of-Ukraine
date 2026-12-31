extends Area2D

const SPEED = 750.0
var direction = Vector2.RIGHT
var is_enemy_bullet = false
var damage: int = 25

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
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
	if (body.name == "Player") == is_enemy_bullet and body.has_method("take_damage"):
		body.take_damage(damage)
		queue_free()
	elif body is StaticBody2D:
		queue_free()
