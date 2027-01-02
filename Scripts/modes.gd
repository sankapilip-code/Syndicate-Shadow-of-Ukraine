extends Control
# Екран вибору режиму: п'ять великих карток. Малюється кодом, як і все в грі.

signal picked(id: String)

const Loc = preload("res://Scripts/loc.gd")
const Hero = preload("res://Scripts/hero_draw.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const INK = Color(0.045, 0.045, 0.07)
const LIST = [
	["story", Color(1.0, 0.71, 0.2)],
	["waves", Color(0.72, 0.42, 1.0)],
	["bosses", Color(1.0, 0.25, 0.3)],
	["guns", Color(0.36, 0.95, 0.52)],
	["night", Color(0.5, 0.55, 1.0)],
	["defend", Color(0.95, 0.65, 0.35)],
	["online", Color(0.42, 0.82, 0.95)]]
const CARD = Vector2(146, 372)
const GAP = 8.0

var records = {} # режим -> рядок під описом
var look = {}
var blocked = {} # режим -> чому зараз не можна

# Велика кнопка в меню: скісна, з бігучим відблиском і значками режимів
class Door extends Button:
	var t = 0.0
	func _ready():
		for state in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(state, StyleBoxEmpty.new())
	func _process(delta):
		t += delta
		queue_redraw()
	func _draw():
		var hot = is_hovered()
		var w = size.x
		var h = size.y
		var lean = 14.0
		var shape = PackedVector2Array([Vector2(lean, 0), Vector2(w, 0), Vector2(w - lean, h), Vector2(0, h)])
		draw_colored_polygon(PackedVector2Array([shape[0] + Vector2(6, 6), shape[1] + Vector2(6, 6), shape[2] + Vector2(6, 6), shape[3] + Vector2(6, 6)]), Color(0, 0, 0, 0.45))
		var a = Color(0.42, 0.14, 0.78) if not hot else Color(0.56, 0.22, 0.95)
		var b = Color(0.08, 0.34, 0.55) if not hot else Color(0.1, 0.5, 0.75)
		draw_polygon(shape, PackedColorArray([a, b, b, a]))
		# Відблиск пробігає раз на кілька секунд
		var x = fposmod(t * 260.0, w * 2.4) - 80.0
		if x < w - 60.0 and x > 0.0: draw_colored_polygon(PackedVector2Array([Vector2(x + lean, 0), Vector2(x + 46 + lean, 0), Vector2(x + 46, h), Vector2(x, h)]), Color(1, 1, 1, 0.16))
		draw_polyline(shape + PackedVector2Array([shape[0]]), Color(0.75, 0.9, 1.0) if hot else Color(0.6, 0.55, 1.0), 2.5, true)
		var font = ThemeDB.fallback_font
		var label = Loc.t("modes_btn")
		var px = 26
		while px > 14 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 210: px -= 1
		draw_string_outline(font, Vector2(26, h * 0.5 + px * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, INK)
		draw_string(font, Vector2(26, h * 0.5 + px * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
		var colors = LIST.map(func(m): return m[1])
		for i in range(LIST.size()):
			var at = Vector2(w - 160 + i * 21, h * 0.5 + sin(t * 3.0 + i * 0.7) * (4.0 if hot else 2.0))
			var d = PackedVector2Array([at + Vector2(0, -10), at + Vector2(9, 0), at + Vector2(0, 10), at + Vector2(-9, 0)])
			draw_colored_polygon(d, colors[i])
			draw_polyline(d + PackedVector2Array([d[0]]), INK, 2.0, true)

class Card extends Button:
	var owner_ = null
	var id = ""
	var tint = Color.WHITE
	var t = 0.0
	var lift = 0.0
	var born = 0.0
	var base = Vector2.ZERO
	func _ready():
		for state in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(state, StyleBoxEmpty.new())
		modulate.a = 0.0
	func _process(delta):
		t += delta
		lift = move_toward(lift, 1.0 if is_hovered() else 0.0, delta * 8.0)
		var k = clampf((t - born) * 5.0, 0.0, 1.0) # картки випливають по черзі
		k = 1.0 - (1.0 - k) * (1.0 - k)
		modulate.a = k
		position = base + Vector2(0, (1.0 - k) * 40.0 - lift * 10.0)
		queue_redraw()
	func _draw():
		var w = size.x
		var h = size.y
		var r = Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(Vector2(6, 8 + lift * 6), size), Color(0, 0, 0, 0.45))
		var top = tint.darkened(0.55 - lift * 0.15)
		var low = Color(0.05, 0.055, 0.09)
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([top, top, low, low]))
		# Скісні смуги у шапці
		for i in range(7):
			var x = i * 38.0 - 40.0 + fposmod(t * 10.0, 38.0)
			var stripe = PackedVector2Array([Vector2(x + 40, 0), Vector2(x + 56, 0), Vector2(x + 16, 168), Vector2(x, 168)])
			for part in Geometry2D.intersect_polygons(stripe, PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, 168), Vector2(0, 168)])):
				draw_colored_polygon(part, Color(1, 1, 1, 0.035))
		for i in range(4): draw_circle(Vector2(w * 0.5, 92), 66.0 - i * 13.0, Color(tint, 0.05 + lift * 0.03))
		owner_.icon(self, id, Vector2(w * 0.5, 92), t, lift)
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(0, 168, w, 3), tint)
		var font = ThemeDB.fallback_font
		var title = Loc.t("endless" if id == "waves" else "tab_online" if id == "online" else "m_" + id).to_upper()
		var lines = [title]
		if font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > w - 20 and " " in title:
			var cut = title.find(" ")
			lines = [title.left(cut), title.substr(cut + 1)]
		var y = 204.0
		for line in lines:
			var px = 22
			while px > 11 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 20: px -= 1
			draw_string_outline(font, Vector2(10, y), line, HORIZONTAL_ALIGNMENT_CENTER, w - 20, px, 6, INK)
			draw_string(font, Vector2(10, y), line, HORIZONTAL_ALIGNMENT_CENTER, w - 20, px, Color.WHITE)
			y += 25.0
		draw_multiline_string(font, Vector2(10, y + 6), Loc.t("md_" + id), HORIZONTAL_ALIGNMENT_CENTER, w - 20, 12, 7, Color(0.78, 0.8, 0.88))
		var note: String = owner_.blocked.get(id, owner_.records.get(id, ""))
		if note != "":
			var px = 14
			while px > 9 and font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 16: px -= 1
			draw_string(font, Vector2(8, h - 16), note, HORIZONTAL_ALIGNMENT_CENTER, w - 16, px, Color(1.0, 0.5, 0.45) if owner_.blocked.has(id) else tint.lightened(0.2))
		draw_rect(r, tint if lift > 0.0 else Color(tint, 0.55), false, 2.0 + lift * 2.0)

func _ready():
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade = ColorRect.new()
	shade.color = Color(0.015, 0.015, 0.035, 0.93)
	shade.position = Vector2(-1000, -1000)
	shade.size = Vector2(3200, 2700)
	add_child(shade)
	var head = Label.new()
	head.text = Loc.t("modes_title")
	head.position = Vector2(48, 56)
	head.size = Vector2(1056, 50)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 36)
	head.add_theme_color_override("font_color", Color(1.0, 0.95, 0.88))
	add_child(head)
	for i in range(LIST.size()):
		var c = Card.new()
		c.owner_ = self
		c.id = LIST[i][0]
		c.tint = LIST[i][1]
		c.born = i * 0.05
		c.size = CARD
		c.base = Vector2(41 + i * (CARD.x + GAP), 138)
		c.position = c.base
		c.pressed.connect(func(): picked.emit(c.id))
		add_child(c)
	var back = Button.new()
	back.text = Loc.t("back")
	back.position = Vector2(456, 548)
	back.size = Vector2(240, 44)
	back.pressed.connect(queue_free)
	add_child(back)

# Значок режиму в шапці картки
func icon(c: CanvasItem, id: String, at: Vector2, t: float, lift: float):
	var k = (1.0 + lift * 0.08) * 0.82
	match id:
		"night":
			c.draw_set_transform(at, 0.0, Vector2(k, k))
			c.draw_circle(Vector2(-22, -34), 20.0, Color(0.95, 0.93, 0.75))
			c.draw_circle(Vector2(-13, -40), 17.0, Color(0.12, 0.13, 0.28))
			var sway = sin(t * 1.5) * 0.25
			c.draw_colored_polygon(PackedVector2Array([Vector2(-34, 34), Vector2(-34, 34) + Vector2.from_angle(-0.45 + sway) * 96.0, Vector2(-34, 34) + Vector2.from_angle(0.15 + sway) * 96.0]), Color(1.0, 0.95, 0.6, 0.4))
			c.draw_circle(Vector2(-34, 34), 12.0, Color(0.75, 0.78, 0.85))
		"defend":
			c.draw_set_transform(at, 0.0, Vector2(k, k))
			c.draw_colored_polygon(PackedVector2Array([Vector2(-42, -10), Vector2(0, -50), Vector2(42, -10)]), Color(0.75, 0.3, 0.25))
			c.draw_rect(Rect2(-32, -10, 64, 44), Color(0.9, 0.82, 0.65))
			c.draw_rect(Rect2(-9, 8, 18, 26), Color(0.35, 0.22, 0.12))
			for i in range(3): c.draw_rect(Rect2(-56, 36 + i * 12, 112, 8), Color(0.6, 0.42, 0.22))
		"story":
			c.draw_set_transform(at + Vector2(-8, 2), 0.0, Vector2(2.4, 2.4) * k)
			Hero.body(c, look, look["body"], Vector3.ZERO, sin(t * 2.4) * 0.5, 1.0)
			c.draw_set_transform(at + Vector2(8, 6), -0.6, Vector2(2.4, 2.4) * k)
			Gun.weapon(c, "pistol")
		"waves":
			var pts = PackedVector2Array()
			for i in range(49):
				var a = TAU * i / 48.0
				var d = 1.0 + sin(a) * sin(a)
				pts.append(at + Vector2(cos(a) / d * 74.0, sin(a) * cos(a) / d * 88.0) * k)
			c.draw_polyline(pts, INK, 20.0, true)
			c.draw_polyline(pts, Color(0.72, 0.42, 1.0), 12.0, true)
			for j in range(2): c.draw_circle(pts[int(fposmod(t * 14.0 + j * 24, 48.0))], 7.0, Color.WHITE)
		"bosses": skull(c, at, k, t)
		"guns":
			var ids = ["ak47", "shotgun", "uzi", "sniper"]
			for i in range(3):
				var id_ = ids[(int(t * 1.2) + i) % ids.size()]
				var big = 2.0 * k
				var pos = at + Vector2(0, -38 + i * 38)
				c.draw_set_transform(pos - Gun.CENTER[id_] * big, 0.0, Vector2(big, big))
				Gun.weapon(c, id_)
		"online":
			for s in [-1.0, 1.0]:
				c.draw_set_transform(at + Vector2(s * 36, 2), 0.0, Vector2(2.2, 2.2) * k)
				var other = look if s < 0 else Hero.make_look({"hoodie_idx": 3, "hair_idx": 1, "hat_idx": 0})
				Hero.body(c, other, other["body"], Vector3.ZERO, sin(t * 2.4 + s) * 0.5, -s)
			c.draw_set_transform(Vector2.ZERO)
			for i in range(3): c.draw_circle(at + Vector2(-12 + i * 12, -52), 4.0, Color(0.42, 0.82, 0.95, 0.35 + 0.65 * maxf(0.0, sin(t * 4.0 - i))))

func skull(c: CanvasItem, at: Vector2, k: float, t: float):
	var bone = Color(0.93, 0.9, 0.8)
	c.draw_set_transform(at + Vector2(0, sin(t * 1.8) * 3.0), 0.0, Vector2(k, k) * 1.15)
	# Корона
	var crown = PackedVector2Array([Vector2(-32, -36), Vector2(-36, -62), Vector2(-18, -48), Vector2(0, -66), Vector2(18, -48), Vector2(36, -62), Vector2(32, -36)])
	c.draw_colored_polygon(crown, Color(1.0, 0.82, 0.22))
	c.draw_polyline(crown + PackedVector2Array([crown[0]]), INK, 2.5, true)
	c.draw_circle(Vector2(0, -6), 34, INK)
	c.draw_circle(Vector2(0, -6), 31, bone)
	c.draw_rect(Rect2(-20, 12, 40, 28), INK)
	c.draw_rect(Rect2(-17, 12, 34, 25), bone)
	for s in [-1.0, 1.0]:
		c.draw_circle(Vector2(s * 13, -4), 9.5, INK)
		c.draw_circle(Vector2(s * 13, -4), 3.5, Color(1.0, 0.2, 0.25, 0.7 + 0.3 * sin(t * 4.0)))
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, 6), Vector2(-5, 16), Vector2(5, 16)]), INK)
	for i in range(4): c.draw_line(Vector2(-12 + i * 8, 24), Vector2(-12 + i * 8, 37), INK, 2.5)
