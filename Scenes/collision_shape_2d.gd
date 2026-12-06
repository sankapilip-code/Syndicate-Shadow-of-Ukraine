extends Area2D

# Типи луту: "money", "knife", "bat", "pistol", "ak47", "ammo_pistol", "ammo_ak"
var loot_type = "money"
var amount = 20

func _ready():
	body_entered.connect(_on_body_entered)
	update_visuals()

func update_visuals():
	if not has_node("ColorRect") or not has_node("Label"):
		return
	match loot_type:
		"money":
			$ColorRect.color = Color(0.2, 0.9, 0.2) # Зелені бакси
			$Label.text = "$" + str(amount)
		"knife":
			$ColorRect.color = Color(0.8, 0.8, 0.9) # Сріблястий ніж
			$Label.text = "Ніж [E]"
		"bat":
			$ColorRect.color = Color(0.7, 0.4, 0.1) # Дерев'яна бита
			$Label.text = "Бита [E]"
		"pistol":
			$ColorRect.color = Color(0.3, 0.6, 1.0) # Синій пістолет
			$Label.text = "Пістолет [E]"
		"ak47":
			$ColorRect.color = Color(1.0, 0.3, 0.1) # Вогняний Калаш
			$Label.text = "АК-47 [E]"
		"ammo_pistol":
			$ColorRect.color = Color(0.4, 0.8, 1.0)
			$Label.text = "9mm +" + str(amount) + " [E]"
		"ammo_ak":
			$ColorRect.color = Color(1.0, 0.6, 0.2)
			$Label.text = "7.62 +" + str(amount) + " [E]"

# Гроші підбираються автоматично при наступанні!
func _on_body_entered(body):
	if body.name == "Player" and loot_type == "money":
		body.money += amount
		queue_free()

# Зброя і патрони підбираються на клавішу E поруч!
func _input(event):
	if loot_type == "money":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			var player = get_parent().get_node_or_null("Player")
			if player and global_position.distance_to(player.global_position) < 65.0:
				player.pickup_loot(loot_type, amount)
				queue_free()
