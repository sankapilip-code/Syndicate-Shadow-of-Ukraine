extends Node2D
# Іскри, цифри урону та тряска камери

var parts = []
var texts = []
var shake_power = 0.0
var was_busy = false

func _ready():
	add_to_group("fx")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 100

func burst(pos: Vector2, col: Color, count: int):
	for i in range(count):
		var vel = Vector2.from_angle(randf() * TAU) * randf_range(60.0, 260.0)
		parts.append({"pos": pos, "vel": vel, "life": randf_range(0.2, 0.5), "col": col, "size": randf_range(1.5, 4.0)})

func number(pos: Vector2, value: String, col: Color):
	if not get_node("/root/Global").settings["numbers"]: return
	# У гонці камера повернута: написи повертаються разом із нею, щоб читатися прямо
	var turn = view_turn()
	texts.append({"pos": pos + Vector2(randf_range(-14, 14), -34).rotated(turn), "text": value, "col": col, "life": 0.7})

func view_turn() -> float:
	var cam = get_viewport().get_camera_2d()
	return cam.rotation if cam and not cam.ignore_rotation else 0.0

func shake(power: float):
	if not get_node("/root/Global").settings["shake"]: return
	shake_power = maxf(shake_power, power)

func _process(delta):
	for i in range(parts.size() - 1, -1, -1):
		var p = parts[i]
		p["pos"] += p["vel"] * delta
		p["vel"] *= 0.9
		p["life"] -= delta
		if p["life"] <= 0: parts.remove_at(i)
	for i in range(texts.size() - 1, -1, -1):
		texts[i]["pos"] += Vector2(0, -40).rotated(view_turn()) * delta
		texts[i]["life"] -= delta
		if texts[i]["life"] <= 0: texts.remove_at(i)
	var cam = get_viewport().get_camera_2d()
	if cam:
		shake_power = move_toward(shake_power, 0.0, delta * 30.0)
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_power
	# Перемальовуємо, лише поки щось летить, і ще раз, щоб прибрати останнє
	var busy = not parts.is_empty() or not texts.is_empty()
	if busy or was_busy: queue_redraw()
	was_busy = busy

func _draw():
	for p in parts:
		draw_circle(p["pos"], p["size"], p["col"])
	var font = ThemeDB.fallback_font
	var turn = view_turn()
	for t in texts:
		draw_set_transform(t["pos"], turn)
		draw_string_outline(font, Vector2.ZERO, t["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color.BLACK)
		draw_string(font, Vector2.ZERO, t["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, t["col"])
	draw_set_transform(Vector2.ZERO)
