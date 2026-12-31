extends Area2D

@export var loot_type: String = "money"
@export var amount: int = 25

var player_in_range = null
var bob_time = 0.0
var visual_node: Node2D = null
var label_node: Label = null

func _ready():
	bob_time = randf() * 6.0
	if has_node("ColorRect"): $ColorRect.visible = false
	if has_node("Label"): $Label.visible = false
	
	collision_layer = 0
	collision_mask = 1
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	
	visual_node = Node2D.new()
	visual_node.z_index = 20
	visual_node.draw.connect(_on_loot_draw)
	add_child(visual_node)
	
	label_node = Label.new()
	label_node.position = Vector2(-65, -36)
	label_node.size = Vector2(130, 22)
	label_node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_node.add_theme_font_size_override("font_size", 13)
	label_node.add_theme_color_override("font_outline_color", Color.BLACK)
	label_node.add_theme_constant_override("outline_size", 4)
	add_child(label_node)
	update_label()

func update_label():
	var names = {
		"money": "$" + str(amount),
		"medkit": "Аптечка +25 HP",
		"ammo": "Патрони",
		"ammo_pistol": "Патрони 9мм",
		"ammo_ak": "Патрони 7.62",
		"knuckles": "Кастет [E]",
		"knife": "Ніж [E]",
		"bat": "Бита [E]",
		"katana": "Катана [E]",
		"pistol": "Пістолет [E]",
		"revolver": "Револьвер [E]",
		"uzi": "УЗІ [E]",
		"shotgun": "Дробовик [E]",
		"ak47": "АК-47 [E]",
		"sniper": "Снайперка [E]"
	}
	label_node.text = names.get(loot_type, loot_type)
	label_node.visible = (loot_type in ["money", "medkit", "ammo"] or player_in_range != null)

func _process(delta):
	bob_time += delta * 4.5
	visual_node.position.y = sin(bob_time) * 3.0
	visual_node.queue_redraw()
	# Магніт баксів тягне гроші до гравця
	if loot_type == "money":
		for p in get_tree().get_nodes_in_group("player"):
			if p.upgrade("magnet") > 0 and global_position.distance_to(p.global_position) < 160.0:
				global_position = global_position.move_toward(p.global_position, 320.0 * delta)
	if player_in_range and loot_type in ["money", "medkit", "ammo", "ammo_pistol", "ammo_ak"]:
		collect()

func _input(event):
	if player_in_range and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E or event.keycode == KEY_E:
			collect()

func collect():
	if not player_in_range: return
	get_tree().call_group("sfx", "play", "coin")
	if loot_type == "money":
		player_in_range.money += int(round(amount * (1.0 + 0.1 * player_in_range.bonus("looting"))))
		var g = get_node_or_null("/root/Global")
		if g:
			g.money = player_in_range.money
			if g.has_method("save_game"): g.save_game()
	elif player_in_range.has_method("pickup_loot"):
		player_in_range.pickup_loot(loot_type, amount)
	queue_free()

func _on_body_entered(body):
	if body.is_in_group("player") or body.name == "Player" or body.has_method("pickup_loot"):
		player_in_range = body
		update_label()

func _on_body_exited(body):
	if body == player_in_range:
		player_in_range = null
		update_label()
func _on_loot_draw():
	var black = Color(0.05, 0.05, 0.07)
	var metal = Color(0.45, 0.5, 0.58)
	var dark_metal = Color(0.18, 0.2, 0.24)
	var wood = Color(0.75, 0.4, 0.14)
	var light_wood = Color(0.9, 0.58, 0.24)
	var steel = Color(0.88, 0.94, 1.0)
	var gold = Color(1.0, 0.82, 0.15)
	
	var glow = Color(0.2, 1.0, 0.4, 0.35) if loot_type == "money" else (Color(1.0, 0.2, 0.3, 0.35) if loot_type == "medkit" else Color(0.2, 0.85, 1.0, 0.35))
	visual_node.draw_circle(Vector2(0, 6), 18.0, glow)
	
	match loot_type:
		"money":
			visual_node.draw_rect(Rect2(-13, -6, 26, 14), Color(0.16, 0.72, 0.26))
			visual_node.draw_rect(Rect2(-13, -6, 26, 14), black, false, 1.8)
			visual_node.draw_rect(Rect2(-4, -6, 8, 14), gold)
			visual_node.draw_circle(Vector2(0, 1), 3, Color(0.1, 0.45, 0.15))
		"medkit":
			visual_node.draw_rect(Rect2(-12, -10, 24, 20), Color.WHITE)
			visual_node.draw_rect(Rect2(-12, -10, 24, 20), black, false, 1.8)
			visual_node.draw_rect(Rect2(-3, -7, 6, 14), Color(0.9, 0.15, 0.2))
			visual_node.draw_rect(Rect2(-7, -3, 14, 6), Color(0.9, 0.15, 0.2))
		"ak47":
			visual_node.draw_rect(Rect2(-24, -3, 10, 6), wood)
			visual_node.draw_rect(Rect2(-14, -4, 14, 6), dark_metal)
			var mag = PackedVector2Array([Vector2(-5, 2), Vector2(0, 2), Vector2(3, 11), Vector2(-2, 12)])
			visual_node.draw_colored_polygon(mag, Color(0.86, 0.42, 0.12))
			visual_node.draw_rect(Rect2(0, -4, 10, 5), light_wood)
			visual_node.draw_rect(Rect2(10, -3, 14, 2.5), metal)
			visual_node.draw_rect(Rect2(21, -6, 2, 3), black)
		"shotgun":
			visual_node.draw_rect(Rect2(-22, -3, 10, 6), wood)
			visual_node.draw_rect(Rect2(-12, -4, 30, 5), dark_metal)
			visual_node.draw_rect(Rect2(0, 0, 11, 4), light_wood)
		"uzi":
			visual_node.draw_rect(Rect2(-10, -5, 18, 7), dark_metal)
			visual_node.draw_rect(Rect2(-3, 2, 5, 12), metal)
			visual_node.draw_rect(Rect2(8, -4, 6, 3), metal)
		"sniper":
			visual_node.draw_rect(Rect2(-26, -3, 28, 6), Color(0.18, 0.32, 0.2))
			visual_node.draw_rect(Rect2(2, -3, 24, 3), dark_metal)
			visual_node.draw_rect(Rect2(-12, -8, 14, 3), black)
		"revolver":
			visual_node.draw_rect(Rect2(-10, 0, 6, 9), wood)
			visual_node.draw_rect(Rect2(-8, -5, 7, 6), dark_metal)
			visual_node.draw_rect(Rect2(-1, -5, 13, 4), steel)
		"pistol":
			var grip = PackedVector2Array([Vector2(-8, 0), Vector2(-1, 0), Vector2(-3, 9), Vector2(-10, 9)])
			visual_node.draw_colored_polygon(grip, dark_metal)
			visual_node.draw_rect(Rect2(-9, -5, 19, 5), metal)
			visual_node.draw_rect(Rect2(-9, -5, 19, 5), black, false, 1.5)
		"katana":
			visual_node.draw_rect(Rect2(-24, -2, 10, 4), Color(0.7, 0.1, 0.15))
			visual_node.draw_rect(Rect2(-14, -4, 2, 8), gold)
			visual_node.draw_colored_polygon(PackedVector2Array([Vector2(-12, -2), Vector2(22, -3), Vector2(25, 0), Vector2(-12, 2)]), steel)
		"knife":
			visual_node.draw_rect(Rect2(-14, -2, 8, 5), Color(0.8, 0.15, 0.15))
			visual_node.draw_rect(Rect2(-6, -4, 2, 9), dark_metal)
			var blade = PackedVector2Array([Vector2(-4, -2.5), Vector2(14, 0), Vector2(-4, 2.5)])
			visual_node.draw_colored_polygon(blade, steel)
			visual_node.draw_polyline(blade + PackedVector2Array([Vector2(-4, -2.5)]), black, 1.2)
		"bat":
			var bat = PackedVector2Array([Vector2(-20, -2), Vector2(18, -5), Vector2(20, 5), Vector2(-20, 2)])
			visual_node.draw_colored_polygon(bat, light_wood)
			visual_node.draw_polyline(bat + PackedVector2Array([Vector2(-20, -2)]), black, 1.5)
			visual_node.draw_rect(Rect2(-20, -2.5, 8, 5), dark_metal)
		"knuckles":
			visual_node.draw_rect(Rect2(-10, -5, 20, 10), gold)
			visual_node.draw_rect(Rect2(-10, -5, 20, 10), black, false, 1.8)
			visual_node.draw_circle(Vector2(-5, 0), 2.5, black)
			visual_node.draw_circle(Vector2(5, 0), 2.5, black)
		_:
			visual_node.draw_rect(Rect2(-10, -8, 20, 16), Color(0.25, 0.42, 0.22))
			visual_node.draw_rect(Rect2(-10, -8, 20, 16), black, false, 1.5)
			visual_node.draw_rect(Rect2(-8, -3, 16, 4), gold)
