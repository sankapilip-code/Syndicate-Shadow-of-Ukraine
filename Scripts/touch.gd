extends CanvasLayer
# Керування пальцями. Лівий палець веде героя, правий цілиться й стріляє, решта дій на кнопках.
# Кнопки надсилають ті самі натискання клавіш, що й клавіатура, тож гра про телефон майже не знає.

const Gun = preload("res://Scripts/gun_draw.gd")
const STICK = 90.0        # на стільки пікселів відводять палець до упору
const FIRE_FROM = 0.35    # з якого відхилення правого джойстика герой стріляє
const ASSIST = 0.22       # радіан: приціл липне до ворога, якщо цілишся майже в нього

var world = null
var move_id = -1
var aim_id = -1
var move_from = Vector2.ZERO
var move_to = Vector2.ZERO
var aim_from = Vector2.ZERO
var aim_to = Vector2.ZERO
var aim = Vector2.RIGHT
var reach = 300.0         # як далеко від героя точка прицілу (для гранат)
var firing = false
var block = false
var held = {}             # палець -> кнопка, яку тримає
var pad: Control = null

# Кнопки: [значок, клавіша, відступ від правого нижнього кута, радіус]
const BUTTONS = [
	["dash", KEY_SPACE, Vector2(-92, -250), 38.0],
	["frag", KEY_Q, Vector2(-200, -222), 34.0],
	["flash", KEY_G, Vector2(-284, -160), 34.0],
	["reload", KEY_R, Vector2(-308, -70), 34.0],
	["use", KEY_E, Vector2(-272, -294), 32.0],
	["block", KEY_NONE, Vector2(-174, -318), 32.0]]
# Ці з'являються, лише коли потрібні. Додатне x - відлік від лівого краю
const EXTRA = [
	["ult", KEY_V, Vector2(-84, -350), 32.0],
	["wall", KEY_B, Vector2(56, -322), 30.0],
	["turret", KEY_T, Vector2(134, -322), 30.0],
	["ping", KEY_X, Vector2(56, -398), 28.0],
	["say", KEY_C, Vector2(134, -398), 28.0]]

func buttons() -> Array:
	var p = hero()
	return BUTTONS + EXTRA.filter(func(b):
		if b[0] == "ult": return p != null and p.charge >= 100.0
		if b[0] in ["wall", "turret"]: return world.extras.can_build()
		return world.crew != null)

static func enabled() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or ipad() or "--touch" in OS.get_cmdline_user_args()

# Safari на iPad називає себе комп'ютером Mac. Маків із сенсорним екраном не буває
static func ipad() -> bool:
	return OS.has_feature("web_macos") and DisplayServer.is_touchscreen_available()

func _ready():
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	pad = Control.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(draw_pad)
	add_child(pad)

func hero():
	return world.get_node_or_null("Player")

# Під час паузи, вибору чи на екрані результату кнопки гри не працюють
func usable() -> bool:
	var p = hero()
	return p != null and get_tree().get_nodes_in_group("perks").is_empty() and not get_tree().paused and not p.frozen and not world.is_dead and not world.level_finished

# Розмір кнопок, який гравець обрав в опціях
func scale_k() -> float:
	return world.get_node("/root/Global").settings["touch_size"] / 100.0

# Більші кнопки відсуваються від кута, щоб не налізти одна на одну. Менші лишаються на місці
func center(b: Array) -> Vector2:
	var k = maxf(1.0, scale_k())
	if b[2].x > 0: return Vector2(b[2].x * k, pad.size.y + b[2].y * k)
	return pad.size + b[2] * k

func radius(b: Array) -> float:
	return b[3] * scale_k()

func pause_center() -> Vector2:
	return Vector2(pad.size.x * 0.5 + 250, 38)

# Три комірки зброї внизу по центру (як у hud.gd)
func slot_rect(i: int) -> Rect2:
	return Rect2(pad.size.x * 0.5 - 203 + i * 138, pad.size.y - 86, 130, 80)

func key(code: Key, down: bool):
	var e = InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed: press(event.index, event.position)
		else: release(event.index)
	elif event is InputEventScreenDrag:
		if event.index == move_id: move_to = event.position
		elif event.index == aim_id: aim_to = event.position

func press(id: int, at: Vector2):
	if not usable(): return
	if at.distance_to(pause_center()) < 30.0 * scale_k():
		release_all()
		key(KEY_ESCAPE, true)
		key(KEY_ESCAPE, false)
		return
	for i in range(3):
		if slot_rect(i).has_point(at):
			var code = [KEY_1, KEY_2, KEY_3][i]
			key(code, true)
			key(code, false)
			return
	for b in buttons():
		if at.distance_to(center(b)) < radius(b) + 8.0:
			held[id] = b[0]
			if b[0] == "block": block = true
			else: key(b[1], true)
			return
	if at.x < pad.size.x * 0.45:
		if move_id < 0:
			move_id = id
			move_from = at
			move_to = at
	elif aim_id < 0:
		aim_id = id
		aim_from = at
		aim_to = at

func release(id: int):
	if held.has(id):
		var name_ = held[id]
		held.erase(id)
		if name_ == "block": block = false
		for b in BUTTONS + EXTRA:
			if b[0] == name_ and b[1] != KEY_NONE: key(b[1], false)
	if id == move_id:
		move_id = -1
		walk(Vector2.ZERO)
	if id == aim_id: aim_id = -1

func release_all():
	for id in held.keys(): release(id)
	release(move_id)
	release(aim_id)
	firing = false

func walk(v: Vector2):
	for pair in [["ui_left", -v.x], ["ui_right", v.x], ["ui_up", -v.y], ["ui_down", v.y]]:
		if pair[1] > 0.0: Input.action_press(pair[0], pair[1])
		else: Input.action_release(pair[0])

func _process(_delta):
	if not usable():
		if move_id >= 0 or aim_id >= 0 or not held.is_empty(): release_all()
		pad.visible = false
		return
	pad.visible = true
	var step = Vector2.ZERO
	if move_id >= 0:
		step = ((move_to - move_from) / (STICK * scale_k())).limit_length(1.0)
		if step.length() < 0.2: step = Vector2.ZERO
		walk(step)
	var p = hero()
	var drag = (aim_to - aim_from) / (STICK * scale_k()) if aim_id >= 0 else Vector2.ZERO
	firing = drag.length() > FIRE_FROM
	reach = 300.0
	if drag.length() > 0.15:
		aim = drag.normalized()
		var foe = best_foe(p, aim, ASSIST)
		if foe:
			aim = p.global_position.direction_to(foe.global_position)
			reach = p.global_position.distance_to(foe.global_position)
		else: reach = clampf(drag.length(), 0.3, 1.0) * world.THROW_RANGE
	else: # палець не цілиться: герой сам дивиться на найближчого ворога або куди йде
		var foe = best_foe(p, Vector2.ZERO, TAU)
		if foe:
			aim = p.global_position.direction_to(foe.global_position)
			reach = p.global_position.distance_to(foe.global_position)
		elif step != Vector2.ZERO: aim = step.normalized()
	pad.queue_redraw()

# Найближчий видимий ворог; якщо задано напрямок, то лише поруч із ним
func best_foe(p, dir: Vector2, spread: float):
	var best = null
	var score = INF
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_dead: continue
		var far: float = p.global_position.distance_to(e.global_position)
		if far > (650.0 if dir != Vector2.ZERO else 430.0): continue
		var off = absf(dir.angle_to(p.global_position.direction_to(e.global_position))) if dir != Vector2.ZERO else 0.0
		if off > spread or not world.wall_hit(p.global_position, e.global_position).is_empty(): continue
		var s = far + off * 900.0
		if s < score:
			score = s
			best = e
	return best

func aim_point() -> Vector2:
	var p = hero()
	return p.global_position + aim * reach

func draw_pad():
	var ink = Color(0.04, 0.04, 0.07, 0.55)
	var edge = Color(0.85, 0.9, 1.0, 0.55)
	var k = scale_k()
	var stick = STICK * k
	for s in [[move_id, move_from, move_to, Vector2(150 * k, pad.size.y - 150 * k)], [aim_id, aim_from, aim_to, Vector2.ZERO]]:
		if s[0] < 0 and s[3] == Vector2.ZERO: continue # правий джойстик з'являється під пальцем
		var from: Vector2 = s[1] if s[0] >= 0 else s[3]
		var knob: Vector2 = from + ((s[2] - from).limit_length(stick) if s[0] >= 0 else Vector2.ZERO)
		pad.draw_circle(from, stick * 0.75, Color(ink, 0.3))
		pad.draw_arc(from, stick * 0.75, 0, TAU, 40, Color(edge, 0.35), 2.0)
		pad.draw_circle(knob, 30.0 * k, Color(1.0, 0.35, 0.35, 0.55) if s[0] == aim_id and firing else Color(edge, 0.4))
	var p = hero()
	for b in buttons():
		var c = center(b)
		var down = b[0] in held.values()
		pad.draw_circle(c, radius(b), Color(0.3, 0.4, 0.7, 0.8) if down else ink)
		pad.draw_arc(c, radius(b), 0, TAU, 32, edge, 2.0)
		icon(b[0], c, k)
		if b[0] == "dash" and p and p.dash_cd > 0: # перезарядка: затемнення, дуга і секунди
			pad.draw_circle(c, radius(b), Color(0, 0, 0, 0.6))
			pad.draw_arc(c, radius(b), -PI / 2, -PI / 2 + TAU * (1.0 - p.dash_cd / p.DASH_COOLDOWN), 32, Color.WHITE, 4.0)
			pad.draw_string(ThemeDB.fallback_font, c + Vector2(-20, 8) * k, "%.1f" % p.dash_cd, HORIZONTAL_ALIGNMENT_CENTER, 40 * k, int(22 * k), Color.WHITE)
	var c = pause_center()
	pad.draw_circle(c, 24.0 * k, ink)
	pad.draw_arc(c, 24.0 * k, 0, TAU, 28, edge, 2.0)
	for x in [-7.0, 3.0]: pad.draw_rect(Rect2(c + Vector2(x, -9) * k, Vector2(4, 18) * k), Color.WHITE)

func icon(id: String, c: Vector2, k: float):
	var w = Color.WHITE
	pad.draw_set_transform(c, 0.0, Vector2(k, k))
	match id:
		"ult":
			pad.draw_circle(Vector2.ZERO, 24.0, Color(1.0, 0.8, 0.2, 0.5))
			pad.draw_colored_polygon(PackedVector2Array([Vector2(3, -19), Vector2(-10, 3), Vector2(-1, 3), Vector2(-4, 19), Vector2(10, -4), Vector2(1, -4)]), w)
		"wall":
			for row in range(3): pad.draw_rect(Rect2(-15, -13 + row * 10, 30, 7), Color(0.75, 0.55, 0.3))
		"turret":
			pad.draw_circle(Vector2(0, 5), 10.0, Color(0.45, 0.85, 0.95))
			pad.draw_line(Vector2(0, 5), Vector2(13, -13), w, 5.0)
		"ping":
			pad.draw_colored_polygon(PackedVector2Array([Vector2(-11, -12), Vector2(11, -12), Vector2(0, 8)]), Color(1.0, 0.85, 0.2))
			pad.draw_circle(Vector2(0, 14), 3.0, w)
		"say":
			pad.draw_rect(Rect2(-14, -12, 28, 19), w)
			pad.draw_colored_polygon(PackedVector2Array([Vector2(-6, 6), Vector2(4, 6), Vector2(-9, 15)]), w)
		"dash":
			for x in [-12.0, 4.0]: pad.draw_polyline(PackedVector2Array([Vector2(x, -12), Vector2(x + 11, 0), Vector2(x, 12)]), w, 4.0)
		"reload":
			pad.draw_arc(Vector2.ZERO, 13.0, -0.4, 4.6, 20, w, 4.0)
			pad.draw_colored_polygon(PackedVector2Array([Vector2(6, -16), Vector2(20, -7), Vector2(6, -2)]), w)
		"frag", "flash":
			var left = world.frag_ammo if id == "frag" else world.flashbang_ammo
			pad.draw_string(ThemeDB.fallback_font, Vector2(6, 22), str(left), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, w if left > 0 else Color(0.6, 0.6, 0.65))
			pad.draw_set_transform(c + Vector2(-4, -3) * k, 0.0, Vector2(1.5, 1.5) * k)
			Gun.grenade(pad, id)
		"use":
			pad.draw_string(ThemeDB.fallback_font, Vector2(-20, 8), "E", HORIZONTAL_ALIGNMENT_CENTER, 40, 22, w)
		"block":
			pad.draw_colored_polygon(PackedVector2Array([Vector2(-12, -13), Vector2(12, -13), Vector2(12, 2), Vector2(0, 15), Vector2(-12, 2)]), Color(0.5, 0.8, 1.0))
	pad.draw_set_transform(Vector2.ZERO)

# Подзвонили чи згорнули гру: наодинці ставимо паузу, а «затиснуті» пальці відпускаємо
func _notification(what):
	if what != NOTIFICATION_APPLICATION_PAUSED and what != NOTIFICATION_APPLICATION_FOCUS_OUT: return
	if pad == null or not is_inside_tree(): return
	var pause_now = usable() and not world.crew
	release_all()
	if pause_now:
		key(KEY_ESCAPE, true)
		key(KEY_ESCAPE, false)

func _exit_tree():
	walk(Vector2.ZERO)
