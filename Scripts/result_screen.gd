extends Control
# Екран після рівня: смерть (череп, кров) або перемога (Давід, проміння, монети)

const Season = preload("res://Scripts/season.gd")
const Loc = preload("res://Scripts/loc.gd")
const Hero = preload("res://Scripts/hero_draw.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const INK = Color(0.03, 0.01, 0.03)
const GOLD = Color(1.0, 0.8, 0.22)
const RED = Color(1.0, 0.16, 0.28)

const SHADER = "shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float k = 0.0;
uniform vec3 tint = vec3(1.0);
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, g * tint, k);
	c *= 1.0 - k * (0.5 + 0.45 * smoothstep(0.2, 0.75, distance(UV, vec2(0.5))));
	COLOR = vec4(c, 1.0);
}"

var world = null
var win = false
var online = false
var crew = null # у кімнаті наступний рівень запускає господар
var title = ""
var subtitle = ""
var story = ""
var guns: Array = []     # зброя, підібрана на рівні
var hero_gun = "pistol"
var killed = 0
var total = 1
var seconds = 0
var earned = 0
var streak = 0

var t = 0.0
var accent = RED
var fade: ShaderMaterial = null
var buttons: Array = []
var drips: Array = []
var bits: Array = []

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	accent = GOLD if win else RED
	var back = ColorRect.new()
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.show_behind_parent = true
	fade = ShaderMaterial.new()
	fade.shader = Shader.new()
	fade.shader.code = SHADER
	fade.set_shader_parameter("tint", Vector3(1.0, 0.82, 0.5) if win else Vector3(1.0, 0.28, 0.32))
	back.material = fade
	add_child(back)
	for i in range(34): drips.append([(i + randf()) / 34.0, randf_range(12, 95), randf_range(3, 8), randf_range(0.0, 1.2)])
	for i in range(60): bits.append([randf(), randf(), randf_range(0.05, 0.16), randf_range(0.0, TAU), randf_range(1.5, 4.0)])
	if win:
		if not online or crew.is_host(): add_button(Loc.t("again" if world and world.waves else "next_level"), GOLD, func(): leave(""))
		add_button(Loc.t("lobby_btn"), Color(0.25, 0.8, 1.0), func(): leave("res://Scenes/menu.tscn"))
	else:
		if not online or crew.is_host(): add_button(Loc.t("retry"), RED, func(): leave(""))
		add_button(Loc.t("lobby_btn"), Color(0.25, 0.8, 1.0), func(): leave("res://Scenes/menu.tscn"))

func leave(scene: String):
	if scene == "" and online:
		if crew.is_host():
			var w = crew.world.waves
			# В аренах номер рівня це лише карта, тож на наступний не переходимо
			var lvl = crew.world.current_level if w else mini(20, crew.world.current_level + int(win))
			crew.net.start_level(lvl, w != null, w.mode if w else "")
		return
	get_tree().paused = false
	var g = get_node("/root/Global")
	if scene == "" and win and not (world and world.waves): g.drive_to_level()
	elif scene == "": g.open_level()
	else: get_tree().change_scene_to_file(scene)

func add_button(label: String, col: Color, action: Callable):
	var b = Button.new()
	b.text = label
	b.size = Vector2(500, 54)
	b.disabled = true # щоб випадковий постріл не натиснув кнопку
	b.modulate.a = 0.0
	Loc.fit(b, 470, 21)
	for state in ["normal", "disabled", "hover", "pressed"]:
		var hot = state in ["hover", "pressed"]
		var sb = StyleBoxFlat.new()
		sb.bg_color = col if hot else Color(col.darkened(0.72), 0.95)
		sb.border_color = col.lightened(0.4) if hot else col
		sb.set_border_width_all(2)
		sb.border_width_left = 9
		sb.set_corner_radius_all(4)
		sb.skew = Vector2(0.22, 0)
		sb.shadow_color = Color(col, 0.45 if hot else 0.18)
		sb.shadow_size = 14 if hot else 5
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.pressed.connect(action)
	add_child(b)
	buttons.append(b)

func _unhandled_key_input(event):
	if win and t > 1.0 and event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]: leave("")

# Плавний вихід значення: 0 до моменту from, 1 після from + time
func ease_in(from: float, time: float) -> float:
	return 1.0 - pow(1.0 - clampf((t - from) / time, 0.0, 1.0), 3.0)

# Салют за перемогу на Новий рік: кілька вибухів по колу, кожен зі своїм ритмом
func draw_fireworks():
	for i in range(5):
		var life = t * 0.7 + i * 0.43
		var run = fposmod(life, 1.6)
		var seed_n = i * 31 + int(life / 1.6) * 7
		if run > 1.0: continue
		var at = Vector2(size.x * (0.08 + fposmod(seed_n * 0.197, 0.84)), size.y * (0.08 + fposmod(seed_n * 0.331, 0.3)))
		var col: Color = [Color(1.0, 0.35, 0.35), Color(1.0, 0.82, 0.25), Color(0.35, 0.85, 1.0), Color(0.55, 1.0, 0.5), Color(0.9, 0.5, 1.0)][seed_n % 5]
		var out = 1.0 - pow(1.0 - run, 3.0)
		var pts = PackedVector2Array()
		for j in range(28):
			var d = Vector2.from_angle(j * 2.399963) * (120.0 if j % 3 else 74.0)
			var p = at + d * out + Vector2(0, 60.0 * run * run)
			pts.append_array([p - d * 0.1 * (1.0 - run), p])
		draw_multiline(pts, Color(col, 1.0 - run * run), 3.0)

func right_x() -> float: return size.x * 0.5 - 30.0

func _process(delta):
	t += delta
	fade.set_shader_parameter("k", ease_in(0.0, 0.6))
	for i in range(buttons.size()):
		var k = ease_in(0.75 + i * 0.12, 0.35)
		buttons[i].modulate.a = k
		buttons[i].position = Vector2(right_x() + 10 + (1.0 - k) * 90.0, size.y * 0.5 + 150 + i * 66)
		if k >= 1.0: buttons[i].disabled = false
	queue_redraw()

func text(pos: Vector2, value: String, px: int, col: Color, width: float, align = HORIZONTAL_ALIGNMENT_LEFT, edge: int = 6):
	var font = ThemeDB.fallback_font
	while px > 9 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width: px -= 1
	if edge > 0: draw_string_outline(font, pos, value, align, width, px, edge, Color(INK, col.a))
	draw_string(font, pos, value, align, width, px, col)

func _draw():
	var mid = size * 0.5
	var art = Vector2(mid.x - 295, mid.y + 10)
	if win: draw_rays(art)
	else: draw_blood()
	draw_bits()
	if win and Season.holidays(): draw_fireworks()
	# Темна скісна смуга під текстом
	var x = right_x() - 26 + (1.0 - ease_in(0.1, 0.4)) * size.x * 0.6
	draw_colored_polygon(PackedVector2Array([Vector2(x + 70, 0), Vector2(size.x + 900, 0), Vector2(size.x + 900, size.y), Vector2(x - 70, size.y)]), Color(0.03, 0.02, 0.06, 0.8))
	draw_line(Vector2(x + 70, 0), Vector2(x - 70, size.y), accent, 5.0, true)
	draw_line(Vector2(x + 56, 0), Vector2(x - 84, size.y), Color(accent, 0.35), 2.0, true)
	if win: draw_hero(art)
	else: draw_skull(art)
	draw_info(mid)

# Хто як бився: найкращому зірка (вбивства й допомога рахуються, падіння віднімаються)
func draw_team(x: float, y: float):
	var a = ease_in(0.7, 0.3)
	var ids = crew.net.players.keys()
	var worth = func(id):
		var s = crew.scores.get(id, [0, 0, 0])
		return s[0] + s[2] * 3 - s[1] * 2
	ids.sort_custom(func(p, q): return worth.call(p) > worth.call(q))
	var cols = [x + 270, x + 350, x + 430]
	for i in range(3): text(Vector2(cols[i] - 40, y + 12), Loc.t(["sum_kills", "sum_downs", "sum_revives"][i]), 12, Color(0.68, 0.68, 0.78, a), 80, HORIZONTAL_ALIGNMENT_CENTER, 0)
	for row in range(ids.size()):
		var id = ids[row]
		var s = crew.scores.get(id, [0, 0, 0])
		var ly = y + 20 + row * 22
		draw_rect(Rect2(x, ly, 498, 20), Color(0.1, 0.08, 0.15, 0.92 * a))
		var name_ = crew.net.players[id]["nick"]
		if row == 0: name_ = "★ " + name_ + "  —  " + Loc.t("sum_best")
		text(Vector2(x + 10, ly + 15), name_, 14, Color(GOLD if row == 0 else Color.WHITE, a), 230, HORIZONTAL_ALIGNMENT_LEFT, 0)
		for i in range(3): text(Vector2(cols[i] - 40, ly + 15), str(s[i]), 15, Color(1, 1, 1, a), 80, HORIZONTAL_ALIGNMENT_CENTER, 0)

# --- Текст і цифри ---
func draw_info(mid: Vector2):
	var x = right_x() + 12
	var w = 500.0
	var y = mid.y - 262
	text(Vector2(x + 16, y + 18), subtitle, 18, Color(0.85, 0.85, 0.92, ease_in(0.35, 0.3)), w)
	# Заголовок влітає великим і стає на місце
	var k = ease_in(0.15, 0.28)
	if k > 0.0:
		var jolt = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 7.0 * clampf(1.0 - (t - 0.4) * 3.0, 0.0, 1.0) if t > 0.4 else Vector2.ZERO
		var zoom = lerpf(2.6, 1.0, k)
		draw_set_transform(Vector2(x + w * 0.5, y + 66) + jolt, -0.03, Vector2(zoom, zoom))
		text(Vector2(-w * 0.5 + 5, 25), title, 66, Color(accent.darkened(0.65), k), w, HORIZONTAL_ALIGNMENT_CENTER, 0)
		text(Vector2(-w * 0.5, 20), title, 66, Color(accent.lightened(0.12), k), w, HORIZONTAL_ALIGNMENT_CENTER, 14)
		draw_set_transform(Vector2.ZERO)
	y += 122
	# Чотири картки з результатом
	var count = ease_in(0.6, 0.9)
	var cards = [
		[Loc.t("enemies"), "%d / %d" % [roundi(killed * count), total], RED],
		[Loc.t("res_time"), "%d:%02d" % [int(seconds * count) / 60, int(seconds * count) % 60], Color(0.35, 0.8, 1.0)],
		[Loc.t("earned"), "+$%d" % roundi(earned * count), Color(0.35, 0.95, 0.5)],
		[Loc.t("res_streak"), "x%d" % roundi(streak * count), Color(1.0, 0.65, 0.2)]]
	for i in range(4):
		var a = ease_in(0.4 + i * 0.08, 0.3)
		var p = Vector2(x + (i % 2) * 253 + (1.0 - a) * 60, y + (i / 2) * 68)
		draw_rect(Rect2(p, Vector2(245, 60)), Color(0.1, 0.08, 0.15, 0.92 * a))
		draw_rect(Rect2(p, Vector2(5, 60)), Color(cards[i][2], a))
		text(p + Vector2(16, 20), cards[i][0], 13, Color(0.68, 0.68, 0.78, a), 218, HORIZONTAL_ALIGNMENT_LEFT, 0)
		text(p + Vector2(16, 49), cards[i][1], 26, Color(cards[i][2].lightened(0.25), a), 218)
	y += 144
	# Скільки рівня зачищено
	draw_rect(Rect2(x, y, 498, 12), Color(0.02, 0.02, 0.05, 0.9))
	draw_rect(Rect2(x + 2, y + 2, 494 * count * killed / maxi(1, total), 8), accent)
	for i in range(1, total): draw_line(Vector2(x + 498.0 * i / total, y), Vector2(x + 498.0 * i / total, y + 12), INK, 1.5)
	y += 24
	if online and crew and crew.net.players.size() > 1: return draw_team(x, y)
	if not guns.is_empty():
		var a = ease_in(0.7, 0.3)
		text(Vector2(x, y + 28), Loc.t("res_guns" if win else "res_lost"), 15, Color(GOLD if win else Color(0.75, 0.6, 0.65), a), 190)
		for i in range(mini(4, guns.size())):
			var c = Vector2(x + 236 + i * 76, y + 23)
			draw_rect(Rect2(c - Vector2(35, 21), Vector2(70, 42)), Color(accent.darkened(0.75), 0.9 * a))
			draw_rect(Rect2(c - Vector2(35, 21), Vector2(70, 42)), Color(accent, a), false, 1.5)
			var s = 0.72
			draw_set_transform(c - Gun.CENTER[guns[i]] * s, 0.0, Vector2(s, s))
			Gun.weapon(self, guns[i])
			draw_set_transform(Vector2.ZERO)
			if not win: draw_line(c + Vector2(-30, 17), c + Vector2(30, -17), Color(RED, a), 3.0, true)
		y += 50
	if story != "":
		var line = 0
		for part in story.split("\n"):
			text(Vector2(x, y + 18 + line * 22), part, 15, Color(0.85, 0.83, 0.75, ease_in(0.7, 0.3)), 498)
			line += 1

# --- Смерть ---
func draw_blood():
	for d in drips:
		var k = clampf((t - d[3] * 0.5) / 1.6, 0.0, 1.0)
		var len_ = d[1] * (1.0 - pow(1.0 - k, 3.0)) + sin(t * 0.7 + d[3] * 9.0) * 2.0
		var x = d[0] * size.x
		if len_ < 1.0: continue
		draw_rect(Rect2(x - d[2], -2, d[2] * 2.0, len_), Color(0.55, 0.02, 0.07))
		draw_circle(Vector2(x, len_), d[2] * 1.25, Color(0.55, 0.02, 0.07))
		draw_circle(Vector2(x - d[2] * 0.4, len_ - 1), d[2] * 0.35, Color(1.0, 0.45, 0.5, 0.8))
	draw_rect(Rect2(0, 0, size.x, 9 * ease_in(0.0, 0.5)), Color(0.55, 0.02, 0.07))

func draw_skull(at: Vector2):
	var k = ease_in(0.05, 0.4)
	var z = lerpf(4.6, 2.75, k)
	var base = Transform2D(sin(t * 0.9) * 0.025, Vector2(z, z), 0.0, at + Vector2(0, sin(t * 1.4) * 5.0))
	var bone = Color(0.93, 0.9, 0.8)
	var shade = Color(0.66, 0.6, 0.54)
	# Пляма крові та сяйво позаду
	draw_set_transform_matrix(base)
	for i in range(5): draw_circle(Vector2.ZERO, 92 - i * 12, Color(RED, 0.05 * k))
	for i in range(13):
		var dir = Vector2.from_angle(i * TAU / 13.0 + 0.3)
		var far = 60.0 + (i * 37 % 29)
		var side = dir.orthogonal() * (11.0 + i % 3 * 3)
		draw_colored_polygon(PackedVector2Array([dir * 38 + side, dir * (far + 26) * maxf(k, 0.1), dir * 38 - side]), Color(0.42, 0.02, 0.06))
		draw_circle(dir.rotated(0.09) * (far + 34) * k, 1.6 + i % 3 * 1.3, Color(0.42, 0.02, 0.06))
	draw_circle(Vector2(0, -2), 58 * k, Color(0.42, 0.02, 0.06))
	# Схрещена зброя
	for s in [-1.0, 1.0]:
		var id = "bat" if s < 0 else "ak47"
		draw_set_transform_matrix(base * Transform2D(-PI * 0.25 if s > 0 else -PI * 0.75, Vector2(2.2, 2.2 * s), 0.0, Vector2(0, 4)) * Transform2D(0.0, -Gun.CENTER[id]))
		Gun.weapon(self, id)
	draw_set_transform_matrix(base)
	# Щелепа ледь рухається, ніби череп сміється
	var jaw = 3.0 + absf(sin(t * 3.2)) * 4.0 * clampf(sin(t * 0.8) + 0.4, 0.0, 1.0)
	outlined([Vector2(-21, 20 + jaw), Vector2(21, 20 + jaw), Vector2(19, 38 + jaw), Vector2(11, 45 + jaw), Vector2(-11, 45 + jaw), Vector2(-19, 38 + jaw)], shade.lightened(0.15))
	draw_rect(Rect2(-15, 19, 30, 10 + jaw), INK)
	for i in range(6): tooth(Vector2(-14.5 + i * 5, 24 + jaw), 7.0, bone)
	# Череп
	var top = []
	for i in range(25):
		var a = PI * 0.86 + i / 24.0 * PI * 1.28
		top.append(Vector2(cos(a) * 41, sin(a) * 39 - 9))
	outlined(top + [Vector2(31, 12), Vector2(21, 17), Vector2(20, 26), Vector2(-20, 26), Vector2(-21, 17), Vector2(-31, 12)], bone)
	draw_arc(Vector2(3, -9), 34, -1.2, 1.0, 20, shade, 5.0)
	draw_arc(Vector2(-6, -12), 28, PI * 1.05, PI * 1.45, 14, Color(1, 1, 0.96), 4.0)
	for s in [-1.0, 1.0]:
		draw_line(Vector2(s * 31, 11), Vector2(s * 20, 17), shade, 2.5)
		# Очниці: злі, з палаючими зіницями
		outlined([Vector2(s * 6, -4), Vector2(s * 25, -13), Vector2(s * 30, -3), Vector2(s * 26, 8), Vector2(s * 14, 11), Vector2(s * 6, 5)], INK)
		var glow = 0.65 + 0.35 * sin(t * 4.0)
		var eye = Vector2(s * 17, 0)
		draw_circle(eye, 8.5, Color(RED, 0.22 * glow))
		draw_circle(eye, 5.0, Color(RED, 0.55 * glow))
		draw_circle(eye, 2.4, Color(1.0, 0.85, 0.6, glow))
	outlined([Vector2(0, 6), Vector2(-5, 16), Vector2(-1, 14), Vector2(1, 14), Vector2(5, 16)], INK)
	for i in range(7): tooth(Vector2(-17.5 + i * 5, 21), 8.0, GOLD if i == 4 else bone)
	# Тріщина й дірка від кулі
	draw_polyline(PackedVector2Array([Vector2(13, -29), Vector2(8, -22), Vector2(12, -17), Vector2(6, -10)]), INK, 1.4)
	draw_polyline(PackedVector2Array([Vector2(16, -33), Vector2(24, -37)]), INK, 1.2)
	draw_circle(Vector2(14, -31), 5.2, shade)
	draw_circle(Vector2(14, -31), 3.8, INK)
	draw_line(Vector2(14, -28), Vector2(14, -20 + minf(10.0, t * 3.0)), Color(0.6, 0.03, 0.08), 2.2)
	draw_set_transform(Vector2.ZERO)

func tooth(p: Vector2, h: float, col: Color):
	draw_rect(Rect2(p, Vector2(4.6, h)), INK)
	draw_rect(Rect2(p + Vector2(0.6, 0.4), Vector2(3.5, h - 1.2)), col)
	draw_rect(Rect2(p + Vector2(0.6, h - 2.4), Vector2(3.5, 1.4)), col.darkened(0.22))

func outlined(pts: Array, col: Color):
	var p = PackedVector2Array(pts)
	draw_colored_polygon(p, col)
	draw_polyline(p + PackedVector2Array([p[0], p[1]]), INK, 2.2)

# --- Перемога ---
func draw_rays(at: Vector2):
	var k = ease_in(0.0, 0.7)
	for i in range(16):
		var a = i * TAU / 16.0 + t * 0.12
		draw_colored_polygon(PackedVector2Array([at, at + Vector2.from_angle(a) * 1500 * k, at + Vector2.from_angle(a + TAU / 32.0) * 1500 * k + Vector2(1, 1)]), Color(1.0, 0.72, 0.2, 0.13))
	for i in range(6): draw_circle(at, (260 - i * 34) * k, Color(1.0, 0.75, 0.25, 0.06))

func draw_hero(at: Vector2):
	var k = ease_in(0.05, 0.4)
	var z = lerpf(9.0, 5.7, k)
	var g = get_node_or_null("/root/Global")
	var look = Hero.make_look(g.menu_data if g else {})
	look["armor"] = g != null and g.has_armor
	var y = sin(t * 2.4) * 0.5
	# Купа грошей під ногами
	for i in range(26):
		var p = at + Vector2(-190 + (i * 71 % 380), 172 + (i * 29 % 46) + (1.0 - k) * 200.0)
		if i % 3 == 0: Gun.part(self, p.x, p.y, 58, 20, Color(0.22, 0.62, 0.34)); Gun.part(self, p.x + 23, p.y, 12, 20, Color(0.95, 0.9, 0.7))
		else: coin(p, 11, 1.0)
	draw_set_transform(at + Vector2(0, 20), 0.0, Vector2(z, z))
	Hero.body(self, look, look["body"], Vector3.ZERO, y, 1.0)
	draw_set_transform(at + Vector2(36, 26 + y * z), -0.92 + sin(t * 2.4) * 0.03, Vector2(z, z))
	Gun.weapon(self, hero_gun)
	Gun.hands(self, hero_gun, look["body"].darkened(0.12), look["skin"])
	draw_set_transform(Vector2.ZERO)

func coin(p: Vector2, r: float, turn: float):
	var w = maxf(0.18, absf(turn))
	draw_set_transform(p, 0.0, Vector2(w, 1.0))
	draw_circle(Vector2.ZERO, r + 1.6, INK)
	draw_circle(Vector2.ZERO, r, GOLD)
	draw_circle(Vector2.ZERO, r * 0.72, GOLD.darkened(0.2))
	draw_line(Vector2(-r * 0.3, -r * 0.42), Vector2(-r * 0.3, r * 0.42), Color(1.0, 0.95, 0.65), r * 0.22)
	draw_set_transform(Vector2.ZERO)

# Монети падають після перемоги, іскри летять угору після смерті
func draw_bits():
	for b in bits:
		var x = b[0] * size.x + sin(t * 1.3 + b[3]) * 14.0
		if win: coin(Vector2(x, fposmod(b[1] + t * b[2] * 2.2, 1.15) * size.y - 40), 5.0 + b[4] * 1.5, cos(t * 5.0 + b[3]))
		else:
			var up = fposmod(b[1] - t * b[2], 1.0)
			draw_circle(Vector2(x, up * size.y), b[4] * 0.7, Color(1.0, 0.35 + b[0] * 0.3, 0.15, up * 0.8))
