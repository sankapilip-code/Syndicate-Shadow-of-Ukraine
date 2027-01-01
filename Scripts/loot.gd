extends Area2D

const Loc = preload("res://Scripts/loc.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
@export var loot_type: String = "money"
@export var amount: int = 25

const AUTO = ["money", "medkit", "ammo", "ammo_pistol", "ammo_ak", "frag", "flash"] # піднімає без клавіші

var player_in_range = null
var flying: Node2D = null # після хвилі здобич сама летить до гравця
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
	
	visual_node = make_sprite(get_parent().bank, loot_type)
	visual_node.z_index = 20
	add_child(visual_node)
	
	label_node = Label.new()
	label_node.position = Vector2(-65, -50)
	label_node.size = Vector2(130, 22)
	label_node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_node.add_theme_font_size_override("font_size", 13)
	label_node.add_theme_color_override("font_outline_color", Color.BLACK)
	label_node.add_theme_constant_override("outline_size", 4)
	add_child(label_node)
	update_label()

# Кожен вид предмета малюється один раз на спільний аркуш (sprite_bank.gd)
static func make_sprite(bank, kind: String) -> Node2D:
	return bank.sprite("loot " + kind, Vector2(116, 84), Vector2(58, 42), func(v): draw_loot(v, kind))

func update_label():
	match loot_type:
		"money": label_node.text = "$" + str(amount)
		"medkit": label_node.text = Loc.t("medkit") + " +25 HP"
		"ammo", "ammo_pistol", "ammo_ak": label_node.text = Loc.t("ammo")
		"frag", "flash": label_node.text = Loc.t("loot_" + loot_type)
		_: label_node.text = Loc.t("w_" + loot_type) + " [E]"
	label_node.visible = false

# Крізь стіну чи зачинені двері нічого не підняти. Після хвилі припаси летять самі
func reachable() -> bool:
	return flying != null or not get_parent().has_method("wall_hit") or get_parent().wall_hit(global_position, player_in_range.global_position).is_empty()

# З купи зброї підписуємо й беремо лише найближчу
func is_nearest() -> bool:
	if not player_in_range or loot_type in AUTO or not reachable(): return false
	var at: Vector2 = player_in_range.global_position
	var mine = global_position.distance_squared_to(at)
	for l in get_tree().get_nodes_in_group("loot"):
		if l != self and not l.is_queued_for_deletion() and not l.loot_type in AUTO and l.player_in_range == player_in_range and l.global_position.distance_squared_to(at) < mine: return false
	return true

func _process(delta):
	bob_time += delta * 4.5
	visual_node.position.y = sin(bob_time) * 3.0
	# Магніт баксів тягне гроші до гравця
	if loot_type == "money":
		for p in get_tree().get_nodes_in_group("player"):
			if p.upgrade("magnet") > 0 and global_position.distance_to(p.global_position) < 160.0 and get_parent().wall_hit(global_position, p.global_position).is_empty():
				global_position = global_position.move_toward(p.global_position, 320.0 * delta)
	label_node.visible = is_nearest() # підписи лише в зброї під ногами, решту видно з малюнка
	if flying:
		if not is_instance_valid(flying): flying = null
		else:
			global_position = global_position.move_toward(flying.global_position, 900.0 * delta)
			if global_position.distance_to(flying.global_position) < 24.0: player_in_range = flying
	if player_in_range and loot_type in AUTO and reachable():
		collect()

func _input(event):
	if player_in_range and event is InputEventKey and event.pressed and not event.echo:
		if (event.physical_keycode == KEY_E or event.keycode == KEY_E) and is_nearest():
			get_viewport().set_input_as_handled() # одне натискання - одна дія
			collect()

func collect():
	if not player_in_range or player_in_range.hp <= 0: return
	if not flying or randf() < 0.15: get_tree().call_group("sfx", "play", "coin") # не торохтимо купою
	if loot_type == "money":
		player_in_range.money += int(round(amount * (1.0 + 0.1 * player_in_range.bonus("looting"))))
		var g = get_node_or_null("/root/Global")
		if g:
			g.money = player_in_range.money
			if not flying and g.has_method("save_game"): g.save_game() # десятки записів за мить гальмували б гру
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
static func draw_loot(v: CanvasItem, loot_type: String):
	var black = Color(0.05, 0.05, 0.07)
	var gold = Color(1.0, 0.82, 0.15)
	var glow = Color(0.2, 1.0, 0.4) if loot_type == "money" else (Color(1.0, 0.2, 0.3) if loot_type == "medkit" else (Color(1.0, 0.75, 0.2) if Gun.CENTER.has(loot_type) else Color(0.2, 0.85, 1.0)))
	# Тінь і світіння
	v.draw_set_transform(Vector2(2, 13), 0.0, Vector2(1.0, 0.42))
	v.draw_circle(Vector2.ZERO, 25.0, Color(0, 0, 0, 0.38))
	v.draw_set_transform(Vector2(0, 5))
	for i in range(3): v.draw_circle(Vector2.ZERO, 27.0 - i * 7.0, Color(glow, 0.06))
	v.draw_arc(Vector2.ZERO, 27.0, 0, TAU, 32, Color(glow, 0.22), 1.2)
	v.draw_set_transform(Vector2.ZERO)

	if Gun.CENTER.has(loot_type):
		var k = 1.75 if loot_type == "knuckles" else 1.08
		var turn = -0.32
		v.draw_set_transform(Vector2(3, 5) - (Gun.CENTER[loot_type] * k).rotated(turn), turn, Vector2(k, k))
		v.draw_line(Vector2(18, 1), Vector2(18, 1) + (Gun.CENTER[loot_type] - Vector2(18, 1)) * 2.0, Color(0, 0, 0, 0.35), 7.0)
		v.draw_set_transform(-(Gun.CENTER[loot_type] * k).rotated(turn), turn, Vector2(k, k))
		Gun.weapon(v, loot_type)
		v.draw_set_transform(Vector2.ZERO)
		return
	match loot_type:
		"frag", "flash":
			for p in ([Vector2(-9, 2), Vector2(10, 4)] if loot_type == "frag" else [Vector2.ZERO]):
				v.draw_set_transform(p, 0.25 if p.x > 0 else -0.15, Vector2(1.7, 1.7) if loot_type == "flash" else Vector2(1.4, 1.4))
				Gun.grenade(v, loot_type)
			v.draw_set_transform(Vector2.ZERO)
		"money": # три пачки доларів із банківською стрічкою
			for i in range(3):
				var o = Vector2([-3.0, 4.0, 0.0][i], 6.0 - i * 7.0)
				Gun.part(v, o.x - 19, o.y - 6, 38, 12, Color(0.13, 0.5, 0.22))
				for k in range(3): v.draw_line(o + Vector2(-18, 1.5 + k * 1.8), o + Vector2(18, 1.5 + k * 1.8), Color(0.72, 0.9, 0.72, 0.55), 0.8)
				v.draw_rect(Rect2(o + Vector2(-16, -4.6), Vector2(32, 4.6)), Color(0.5, 0.82, 0.5), false, 0.9)
				v.draw_rect(Rect2(o + Vector2(-5, -6), Vector2(10, 12)), Color(0.95, 0.9, 0.72))
				v.draw_line(o + Vector2(-5, -6), o + Vector2(-5, 6), Color(0.6, 0.5, 0.3), 1.0)
				v.draw_line(o + Vector2(5, -6), o + Vector2(5, 6), Color(0.6, 0.5, 0.3), 1.0)
			v.draw_string(ThemeDB.fallback_font, Vector2(-4, -4), "$", HORIZONTAL_ALIGNMENT_CENTER, 8, 11, Color(0.08, 0.38, 0.14))
			for p in [Vector2(-20, 13), Vector2(22, 11)]: # монети поруч
				v.draw_circle(p, 4.6, black)
				v.draw_circle(p, 3.7, gold)
				v.draw_arc(p, 2.4, 0, TAU, 10, gold.darkened(0.35), 0.9)
		"medkit": # валіза з ручкою, засувками й хрестом
			v.draw_polyline(PackedVector2Array([Vector2(-7, -14), Vector2(-7, -20), Vector2(7, -20), Vector2(7, -14)]), black, 5.0)
			v.draw_polyline(PackedVector2Array([Vector2(-7, -14), Vector2(-7, -20), Vector2(7, -20), Vector2(7, -14)]), Color(0.45, 0.47, 0.52), 2.4)
			Gun.part(v, -20, -14, 40, 28, Color(0.93, 0.94, 0.96))
			v.draw_rect(Rect2(-20, 8, 40, 6), Color(0.76, 0.78, 0.84))
			v.draw_line(Vector2(-20, -5), Vector2(20, -5), Color(0.55, 0.57, 0.63), 1.2)
			for x in [-14, 10]: Gun.part(v, x, -7.5, 4.5, 5, Color(0.65, 0.68, 0.75))
			for c in [Vector2(-18, -12), Vector2(18, -12), Vector2(-18, 12), Vector2(18, 12)]: v.draw_circle(c, 1.2, Color(0.5, 0.52, 0.58))
			v.draw_circle(Vector2(0, 1), 9.5, Color.WHITE)
			v.draw_arc(Vector2(0, 1), 9.5, 0, TAU, 24, Color(0.9, 0.15, 0.2), 1.4)
			v.draw_rect(Rect2(-2.4, -5.5, 4.8, 13), Color(0.9, 0.12, 0.18))
			v.draw_rect(Rect2(-6.5, -1.4, 13, 4.8), Color(0.9, 0.12, 0.18))
			v.draw_line(Vector2(-15, 4), Vector2(-11, 11), Color(0.6, 0.62, 0.68), 0.9)
		_: # армійський ящик, набитий набоями
			for i in range(8):
				var x = -15.5 + i * 4.4
				v.draw_line(Vector2(x, -19), Vector2(x, -6), black, 4.2)
				v.draw_line(Vector2(x, -13), Vector2(x, -6), gold.darkened(0.1), 2.8)
				v.draw_line(Vector2(x - 0.7, -13), Vector2(x - 0.7, -6), Color(1.0, 0.95, 0.65), 0.8)
				v.draw_line(Vector2(x, -18), Vector2(x, -13.4), Color(0.78, 0.42, 0.2), 2.2)
			Gun.part(v, -20, -8, 40, 23, Color(0.27, 0.36, 0.19))
			v.draw_rect(Rect2(-20, 10, 40, 5), Color(0.18, 0.25, 0.12))
			for y in [-3.0, 11.5]: v.draw_line(Vector2(-20, y), Vector2(20, y), Color(0.16, 0.22, 0.1), 1.1)
			for x in [-17, 13]: Gun.part(v, x, -8, 4, 7, Color(0.55, 0.57, 0.5))
			v.draw_rect(Rect2(-10, -0.5, 20, 9), Color(0.85, 0.78, 0.4))
			v.draw_string(ThemeDB.fallback_font, Vector2(-10, 7), "7.62", HORIZONTAL_ALIGNMENT_CENTER, 20, 8, Color(0.15, 0.17, 0.1))
			v.draw_line(Vector2(-18, 4), Vector2(-14, 9), Color(0.45, 0.55, 0.35), 0.9)