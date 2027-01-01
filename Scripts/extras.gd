extends Node2D
# Ультимейт (уповільнення), темрява в «Нічній облаві», барикади й турелі в «Захисті хати»,
# приціл-лазер, а в кімнаті ще мітки та фрази для друзів

const Loc = preload("res://Scripts/loc.gd")
const Goals = preload("res://Scripts/goals.gd")
const BULLET_SCENE = preload("res://Scenes/bullet.tscn")
const SAY = ["say_here", "say_help", "say_thanks", "say_haha"]
const WALL = 0
const TURRET = 1
const COST = [60, 250]
const LIMIT = [6, 3] # стільки кожен гравець може мати одночасно
const WALL_HP = 300.0
const TURRET_SHOTS = 120
const TURRET_RANGE = 360.0
const OWNER = 100000
const DARK = """
shader_type canvas_item;
uniform vec2 eye;
uniform vec2 dir;
uniform vec2 area;
uniform float k;
void fragment() {
	vec2 to = UV * area - eye;
	float far = length(to) / k;
	float cone = smoothstep(0.80, 0.92, dot(normalize(to + vec2(0.001)), dir)) * (1.0 - smoothstep(380.0, 560.0, far));
	float near = 1.0 - smoothstep(60.0, 120.0, far);
	COLOR = vec4(0.0, 0.0, 0.03, 0.96 * (1.0 - max(cone, near)));
}
"""

var world = null
var builds = {} # номер -> {kind, pos, hp, mine, shots, wait, body}
var built = 0
var pings = [] # {pos, time, who}
var says = {} # id друга (0 - я) -> [фраза, час]
var menu_open = false
var dark: ColorRect = null
var screen: Control = null

func _ready():
	z_index = 59
	world.get_node("CanvasLayer").layer = 2 # темрява лягає під панель гравця
	if world.waves and world.waves.mode == "night":
		var under = CanvasLayer.new()
		under.layer = 1
		add_child(under)
		dark = ColorRect.new()
		dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dark.material = ShaderMaterial.new()
		var code = Shader.new()
		code.code = DARK
		dark.material.shader = code
		under.add_child(dark)
	var over = CanvasLayer.new()
	over.layer = 6
	add_child(over)
	screen = Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.draw.connect(draw_screen)
	over.add_child(screen)

func hero():
	return world.get_node_or_null("Player")

func defending() -> bool:
	return world.waves != null and world.waves.mode == "defend"

func can_build() -> bool:
	return defending() # будувати можна й під час хвилі

func playing() -> bool:
	var p = hero()
	return p != null and p.hp > 0 and not get_tree().paused and not world.is_dead and not world.level_finished

# --- Ультимейт ---
func slow(sec: float):
	world.slow_time = maxf(world.slow_time, sec)
	get_tree().call_group("sfx", "play", "smoke")

func use_ult():
	var p = hero()
	if not playing() or p.charge < 100.0 or world.slow_time > 0.0: return
	p.charge = 0.0
	slow(p.ULT_TIME)
	if world.crew: world.crew.send("ult", [p.ULT_TIME])
	Goals.add(get_node_or_null("/root/Global"), "ult")

# --- Барикади й турелі ---
func count(kind: int) -> int:
	return builds.values().filter(func(b): return b["mine"] and b["kind"] == kind).size()

func build(kind: int):
	var p = hero()
	if not playing() or not can_build(): return
	var dir: Vector2 = p.aim_dir()
	var pos: Vector2 = p.global_position + dir * 58.0
	var why = ""
	if count(kind) >= LIMIT[kind]: why = "build_max"
	elif p.money < COST[kind]: why = "build_money"
	elif not world.wall_hit(p.global_position, pos).is_empty() or builds.values().any(func(b): return b["pos"].distance_to(pos) < 44.0): why = "build_here"
	if why != "":
		get_tree().call_group("fx", "number", p.global_position, Loc.t(why), Color(1.0, 0.5, 0.4))
		return
	p.money -= COST[kind]
	built += 1
	var id: int = (world.crew.my_id() if world.crew else 1) * OWNER + built # у номері видно, чиє це
	var upright = absf(dir.x) > absf(dir.y)
	place(id, kind, pos, upright, true)
	if world.crew: world.crew.send("build", [id, kind, pos, upright])

func place(id: int, kind: int, pos: Vector2, upright: bool, mine: bool):
	if builds.has(id) or builds.size() >= 40 or not kind in [WALL, TURRET]: return
	var b = {"kind": kind, "pos": pos, "upright": upright, "hp": WALL_HP, "mine": mine, "shots": TURRET_SHOTS, "wait": 0.0, "angle": 0.0, "body": null}
	if kind == WALL:
		var body = StaticBody2D.new()
		body.position = pos
		body.set_meta("barricade", id)
		var col = CollisionShape2D.new()
		var shape = RectangleShape2D.new()
		shape.size = Vector2(16, 68) if upright else Vector2(68, 16)
		col.shape = shape
		body.add_child(col)
		world.add_child(body)
		b["body"] = body
	builds[id] = b
	get_tree().call_group("sfx", "play", "clink")

func remove(id: int, tell: bool = false):
	if not builds.has(id): return
	var b = builds[id]
	if b["body"]: b["body"].queue_free()
	get_tree().call_group("fx", "burst", b["pos"], Color(0.6, 0.45, 0.3), 16)
	builds.erase(id)
	queue_redraw()
	if tell and world.crew: world.crew.send("unbuild", [id])

# Друг вийшов: його барикади й турелі зникають разом з ним
func drop_from(peer: int):
	for id in builds.keys():
		if id / OWNER == peer: remove(id)
	says.erase(peer)
	pings = pings.filter(func(x): return x["who"] != peer)

# Куля ворога влучила в барикаду
func hit(id: int, dmg: int):
	if not builds.has(id) or (world.crew and not world.crew.is_host()): return
	builds[id]["hp"] -= dmg
	if builds[id]["hp"] <= 0: remove(id, true)

func run_builds(delta: float):
	var foes = get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.is_dead)
	var judge = not world.crew or world.crew.is_host()
	for id in builds.keys():
		var b = builds[id]
		if b["kind"] == WALL:
			if not judge: continue
			for e in foes: # вороги ламають те, у що вперлися
				if e.global_position.distance_to(b["pos"]) < 52.0: b["hp"] -= delta * (140.0 if e.is_boss() else 22.0)
			if b["hp"] <= 0: remove(id, true)
			continue
		b["wait"] -= delta
		var near = null
		var far = TURRET_RANGE
		for e in foes:
			var d: float = e.global_position.distance_to(b["pos"])
			if d < far and world.wall_hit(b["pos"], e.global_position).is_empty():
				far = d
				near = e
		if not near: continue
		b["angle"] = b["pos"].direction_to(near.global_position).angle()
		if not b["mine"] or b["wait"] > 0.0: continue
		b["wait"] = 0.45
		var dir = Vector2.from_angle(b["angle"])
		var shot = BULLET_SCENE.instantiate()
		shot.global_position = b["pos"] + dir * 22.0
		shot.direction = dir
		shot.damage = 14 + world.waves.wave
		world.add_child(shot)
		get_tree().call_group("sfx", "play_at", "shot_pistol", b["pos"])
		if world.crew: world.crew.send("shot", [shot.global_position, dir, shot.speed], 0, false)
		b["shots"] -= 1
		if b["shots"] <= 0: remove(id, true)

# --- Мітки та фрази ---
func ping():
	var p = hero()
	if not world.crew or not p or get_tree().paused: return
	var at: Vector2 = p.aim_point()
	add_ping(at, 0)
	world.crew.send("ping", [at])

func add_ping(at: Vector2, who: int):
	pings = pings.filter(func(x): return x["who"] != who)
	pings.append({"pos": at, "time": 5.0, "who": who})
	get_tree().call_group("sfx", "play", "ding")

func say(i: int):
	menu_open = false
	if not world.crew or i < 0 or i >= SAY.size(): return
	says[0] = [i, 3.0]
	world.crew.send("say", [i])

func heard_say(from: int, i: int):
	if i >= 0 and i < SAY.size(): says[from] = [i, 3.0]

func say_rect(i: int) -> Rect2:
	return Rect2(screen.size.x * 0.5 - 330 + i * 168, screen.size.y * 0.5 - 150, 156, 56)

func _input(event):
	# Пауза, смерть чи кінець рівня закривають вибір фрази, щоб він не ловив натискання
	if menu_open and (not playing() or world.paused_menu()): menu_open = false
	if not menu_open: return
	if event is InputEventScreenTouch and event.pressed or event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in range(SAY.size()):
			if say_rect(i).has_point(event.position):
				say(i)
				get_viewport().set_input_as_handled()
				return
	elif event is InputEventKey and event.pressed and not event.echo:
		var i = [KEY_1, KEY_2, KEY_3, KEY_4].find(event.physical_keycode)
		if i >= 0:
			say(i)
			get_viewport().set_input_as_handled()

func _unhandled_key_input(event):
	if not event.pressed or event.echo or get_tree().paused: return
	match event.physical_keycode:
		KEY_V: use_ult()
		KEY_B: build(WALL)
		KEY_T: build(TURRET)
		KEY_X: ping()
		KEY_C: menu_open = world.crew != null and not menu_open

func _process(delta):
	if menu_open and (not playing() or world.paused_menu()): menu_open = false
	screen.queue_redraw()
	if get_tree().paused and not world.crew: return
	world.slow_time = maxf(0.0, world.slow_time - delta)
	for x in pings: x["time"] -= delta
	pings = pings.filter(func(x): return x["time"] > 0.0)
	for id in says.keys():
		says[id][1] -= delta
		if says[id][1] <= 0.0: says.erase(id)
	if not world.is_dead and not world.level_finished: run_builds(delta)
	queue_redraw()
	var p = hero()
	if dark and p:
		var view = get_viewport().get_canvas_transform()
		dark.size = screen.size
		dark.visible = not world.is_dead and not world.level_finished
		dark.material.set_shader_parameter("area", screen.size)
		dark.material.set_shader_parameter("eye", view * p.global_position)
		dark.material.set_shader_parameter("dir", p.aim_dir())
		dark.material.set_shader_parameter("k", view.get_scale().x)

# Речі на землі
func _draw():
	var font = ThemeDB.fallback_font
	for b in builds.values():
		var at: Vector2 = b["pos"]
		if b["kind"] == WALL:
			var half = Vector2(8, 34) if b["upright"] else Vector2(34, 8)
			var r = Rect2(at - half, half * 2.0)
			draw_rect(r, Color(0.45, 0.3, 0.16))
			draw_rect(r, Color(0.2, 0.13, 0.07), false, 2.0)
			for i in range(3):
				var off = Vector2(0, -20 + i * 20) if b["upright"] else Vector2(-20 + i * 20, 0)
				draw_circle(at + off, 3.0, Color(0.75, 0.72, 0.65))
			if b["hp"] < WALL_HP: draw_rect(Rect2(at + Vector2(-20, -44), Vector2(40.0 * b["hp"] / WALL_HP, 3)), Color(1.0, 0.7, 0.2))
		else:
			draw_circle(at, 17.0, Color(0.14, 0.16, 0.2))
			draw_arc(at, 17.0, 0, TAU, 24, Color(0.45, 0.85, 0.95), 2.0)
			draw_line(at, at + Vector2.from_angle(b["angle"]) * 26.0, Color(0.7, 0.75, 0.8), 7.0)
			draw_circle(at, 7.0, Color(0.9, 0.3, 0.3))
			draw_rect(Rect2(at + Vector2(-16, -28), Vector2(32.0 * b["shots"] / TURRET_SHOTS, 3)), Color(0.45, 0.85, 0.95))
	var p = hero()
	if p and p.hp > 0 and p.has_mod("laser"):
		var from: Vector2 = p.global_position + p.aim_dir() * 30.0
		var to: Vector2 = p.global_position + p.aim_dir() * 420.0
		var wall = world.wall_hit(p.global_position, to)
		if not wall.is_empty(): to = wall["position"]
		draw_line(from, to, Color(1.0, 0.15, 0.15, 0.45), 1.5)
		draw_circle(to, 2.5, Color(1.0, 0.2, 0.2))
	for x in pings:
		var bob = absf(sin(x["time"] * 5.0)) * 8.0
		var at: Vector2 = x["pos"]
		draw_arc(at, 16.0, 0, TAU, 24, Color(1.0, 0.85, 0.2), 3.0)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-9, -34 - bob), at + Vector2(9, -34 - bob), at + Vector2(0, -20 - bob)]), Color(1.0, 0.85, 0.2))
	for id in says:
		var who = p if id == 0 else (world.crew.mates.get(id) if world.crew else null)
		if not who: continue
		var txt = Loc.t(SAY[says[id][0]])
		var w = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16
		var at: Vector2 = who.global_position + Vector2(-w * 0.5, -96)
		draw_rect(Rect2(at, Vector2(w, 26)), Color(1, 1, 1, 0.92))
		draw_string(font, at + Vector2(8, 19), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.08, 0.08, 0.12))

# Поверх екрана: шкала ультимейта, стрілки до міток, вибір фрази
func draw_screen():
	var p = hero()
	if not p or world.is_dead or world.level_finished: return
	var font = ThemeDB.fallback_font
	if world.slow_time > 0.0: screen.draw_rect(Rect2(Vector2.ZERO, screen.size), Color(0.3, 0.5, 1.0, 0.1))
	var bar = Rect2(20, 196, 210, 12)
	screen.draw_rect(bar, Color(0.05, 0.05, 0.1, 0.85))
	var full = p.charge >= 100.0
	var col = Color(0.5, 0.75, 1.0) if not full else Color(1.0, 0.85, 0.2)
	screen.draw_rect(Rect2(bar.position + Vector2(2, 2), Vector2((bar.size.x - 4) * p.charge / 100.0, 8)), col)
	var label = Loc.t("ult") if not full else Loc.t("ult_ready")
	screen.draw_string_outline(font, Vector2(20, 226), label, HORIZONTAL_ALIGNMENT_LEFT, 260, 13, 4, Color.BLACK)
	screen.draw_string(font, Vector2(20, 226), label, HORIZONTAL_ALIGNMENT_LEFT, 260, 13, col)
	if can_build():
		var hint = Loc.t("build_hint") % [COST[WALL], COST[TURRET]]
		screen.draw_string_outline(font, Vector2(0, screen.size.y - 108), hint, HORIZONTAL_ALIGNMENT_CENTER, screen.size.x, 16, 5, Color.BLACK)
		screen.draw_string(font, Vector2(0, screen.size.y - 108), hint, HORIZONTAL_ALIGNMENT_CENTER, screen.size.x, 16, Color(1.0, 0.85, 0.4))
	var view = get_viewport().get_canvas_transform()
	for x in pings:
		var at: Vector2 = view * x["pos"]
		if Rect2(Vector2.ZERO, screen.size).has_point(at): continue
		var edge = at.clamp(Vector2(40, 40), screen.size - Vector2(40, 40))
		var dir = (at - edge).normalized()
		screen.draw_colored_polygon(PackedVector2Array([edge + dir * 18, edge + dir.orthogonal() * 12, edge - dir.orthogonal() * 12]), Color(1.0, 0.85, 0.2))
	if menu_open:
		for i in range(SAY.size()):
			var r = say_rect(i)
			screen.draw_rect(r, Color(0.05, 0.05, 0.1, 0.95))
			screen.draw_rect(r, Color(0.45, 0.85, 0.95), false, 2.0)
			screen.draw_string(font, r.position + Vector2(0, 35), Loc.t(SAY[i]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color.WHITE)
