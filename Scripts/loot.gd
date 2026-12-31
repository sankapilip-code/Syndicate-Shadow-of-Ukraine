extends Area2D

const Loc = preload("res://Scripts/loc.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
@export var loot_type: String = "money"
@export var amount: int = 25

var player_in_range = null
var bob_time = 0.0
var visual_node: Node2D = null
var label_node: Label = null

func _ready():
	add_to_group("loot")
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
	match loot_type:
		"money": label_node.text = "$" + str(amount)
		"medkit": label_node.text = Loc.t("medkit") + " +25 HP"
		"ammo", "ammo_pistol", "ammo_ak": label_node.text = Loc.t("ammo")
		_: label_node.text = Loc.t("w_" + loot_type) + " [E]"
	label_node.visible = (loot_type in ["money", "medkit", "ammo"] or player_in_range != null)

func _process(delta):
	bob_time += delta * 4.5
	visual_node.position.y = sin(bob_time) * 3.0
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

	var gold = Color(1.0, 0.82, 0.15)
	
	var glow = Color(0.2, 1.0, 0.4, 0.35) if loot_type == "money" else (Color(1.0, 0.2, 0.3, 0.35) if loot_type == "medkit" else Color(0.2, 0.85, 1.0, 0.35))
	visual_node.draw_circle(Vector2(0, 6), 18.0, glow)
	
	if Gun.CENTER.has(loot_type):
		visual_node.draw_set_transform(-Gun.CENTER[loot_type] * 0.72, 0.0, Vector2(0.72, 0.72))
		Gun.weapon(visual_node, loot_type)
		visual_node.draw_set_transform(Vector2.ZERO)
		return
	match loot_type:
		"money":
			for i in range(3):
				var y = 4.0 - i * 4.0
				Gun.part(visual_node, -13, y - 5, 26, 8, Color(0.16, 0.6, 0.26))
				visual_node.draw_rect(Rect2(-4, y - 5, 8, 8), Color(0.93, 0.88, 0.7))
			visual_node.draw_circle(Vector2(0, -5), 2.6, Color(0.1, 0.45, 0.15))
		"medkit":
			Gun.part(visual_node, -4, -14, 8, 4, Color(0.3, 0.3, 0.34))
			Gun.part(visual_node, -13, -10, 26, 20, Color(0.95, 0.95, 0.97))
			visual_node.draw_line(Vector2(-13, 6), Vector2(13, 6), Color(0.7, 0.72, 0.78), 2.0)
			visual_node.draw_rect(Rect2(-3, -8, 6, 13), Color(0.9, 0.15, 0.2))
			visual_node.draw_rect(Rect2(-6.5, -4.5, 13, 6), Color(0.9, 0.15, 0.2))
		_:
			for i in range(5): # кулі стирчать із коробки
				visual_node.draw_line(Vector2(-8 + i * 4, -12), Vector2(-8 + i * 4, -4), black, 3.6)
				visual_node.draw_line(Vector2(-8 + i * 4, -11), Vector2(-8 + i * 4, -4), gold, 2.0)
			Gun.part(visual_node, -12, -6, 24, 15, Color(0.25, 0.42, 0.22))
			visual_node.draw_rect(Rect2(-12, 0, 24, 3), gold.darkened(0.15))
