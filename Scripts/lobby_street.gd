extends Node2D
# Вулиця довкола сховища: кав'ярня, бар, зупинка, сніговик, плакати. Малюється один раз
# і лежить позаду картинки сховища; рухоме (пара, гірлянди) домальовує lobby_life.gd

const Gun = preload("res://Scripts/gun_draw.gd")
const Loc = preload("res://Scripts/loc.gd")
const INK = Color(0.045, 0.045, 0.07)
const SNOW = Color(0.9, 0.93, 1.0)
const WARM = Color(1.0, 0.76, 0.38)

const KIOSK = Rect2(-612, -188, 190, 162)
const BAR = Rect2(742, -262, 236, 236)
const SNOWMAN = Vector2(-352, 20)
const POSTERS = Rect2(-754, -118, 98, 68) # два плакати «розшук»: по них можна натиснути

var winter = true

func _draw():
	_kiosk()
	_stop()
	_bar()
	_small_things()
	if winter:
		_drifts()
		_snowman()

func _text(at: Vector2, txt: String, wide: float, px: int, col: Color):
	var f = ThemeDB.fallback_font
	while px > 7 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide: px -= 1
	draw_string(f, at, txt, HORIZONTAL_ALIGNMENT_CENTER, wide, px, col)

func _bricks(b: Rect2, base: Color, line: Color):
	draw_rect(b, base)
	var pts = PackedVector2Array()
	var rows = int(b.size.y / 14.0)
	for row in range(rows):
		var y = b.position.y + row * 14.0
		pts.append_array([Vector2(b.position.x, y), Vector2(b.end.x, y)])
		var x = b.position.x + (16.0 if row % 2 else 32.0)
		while x < b.end.x:
			pts.append_array([Vector2(x, y), Vector2(x, y + 14.0)])
			x += 32.0
	draw_multiline(pts, line, 1.5)

func _roof(b: Rect2):
	draw_rect(Rect2(b.position.x - 8, b.position.y - 12, b.size.x + 16, 14), Color(0.11, 0.11, 0.14))
	if winter: snow_cap(self, b.position.x - 9, b.end.x + 9, b.position.y - 10)

# Шапка снігу одним шматком: горбистий верх, тінь знизу та бурульки
static func snow_cap(v: CanvasItem, from: float, to: float, y: float):
	var top = PackedVector2Array([Vector2(from, y + 3)])
	var count = int((to - from) / 6.0)
	for i in range(count + 1):
		var x = lerpf(from, to, float(i) / count)
		var edge = minf(1.0, minf(x - from, to - x) / 14.0)
		top.append(Vector2(x, y - edge * (8.0 + sin(x * 0.11) * 2.6 + sin(x * 0.047) * 2.0)))
	top.append(Vector2(to, y + 3))
	v.draw_colored_polygon(top, Color(0.9, 0.93, 1.0))
	v.draw_line(Vector2(from + 2, y + 2), Vector2(to - 2, y + 2), Color(0.68, 0.74, 0.92), 2.5)
	var x = from + 7.0
	var i = 0
	while x < to - 5.0:
		var long = 5.0 + (i * 7) % 11
		v.draw_colored_polygon(PackedVector2Array([Vector2(x - 2.2, y + 3), Vector2(x + 2.2, y + 3), Vector2(x, y + 3 + long)]), Color(0.75, 0.86, 1.0, 0.85))
		x += 13.0 + (i * 11) % 17
		i += 1

# Людина по пояс: плечі, шия, голова з волоссям, світло по краю й, якщо треба, кухоль
func person(at: Vector2, k: float, coat: Color, hair: Color, mug: bool, apron: bool = false):
	var skin = Color(0.72, 0.5, 0.38)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-14, 18) * k, at + Vector2(-12, 3) * k, at + Vector2(-5, -2) * k, at + Vector2(5, -2) * k, at + Vector2(12, 3) * k, at + Vector2(14, 18) * k]), coat)
	draw_polyline(PackedVector2Array([at + Vector2(-12, 3) * k, at + Vector2(-5, -2) * k]), coat.lightened(0.35), 1.2)
	draw_rect(Rect2(at + Vector2(-3, -6) * k, Vector2(6, 7) * k), skin.darkened(0.15))
	draw_circle(at + Vector2(0, -12) * k, 7.4 * k, skin)
	draw_arc(at + Vector2(0, -13) * k, 6.2 * k, PI * 0.9, PI * 2.1, 10, hair, 4.2 * k)
	for s in [-2.6, 2.6]: draw_rect(Rect2(at + Vector2(s - 0.8, -13) * k, Vector2(1.6, 2.0) * k), INK)
	draw_line(at + Vector2(-2, -8) * k, at + Vector2(2, -8) * k, skin.darkened(0.45), 1.0)
	if apron:
		draw_colored_polygon(PackedVector2Array([at + Vector2(-7, 5) * k, at + Vector2(7, 5) * k, at + Vector2(9, 18) * k, at + Vector2(-9, 18) * k]), Color(0.9, 0.88, 0.8))
	if mug:
		draw_rect(Rect2(at + Vector2(8, 5) * k, Vector2(7, 9) * k), Color(0.92, 0.75, 0.3))
		draw_rect(Rect2(at + Vector2(8, 3) * k, Vector2(7, 3) * k), Color.WHITE)
		draw_circle(at + Vector2(9, 13) * k, 2.6 * k, skin)

# Кав'ярня з теплим вікном і смугастим дашком
func _kiosk():
	var b = KIOSK
	_bricks(b, Color(0.13, 0.2, 0.22), Color(0.08, 0.13, 0.15))
	_roof(b)
	draw_rect(Rect2(b.position.x + 20, b.position.y + 10, b.size.x - 40, 30), INK)
	draw_rect(Rect2(b.position.x + 23, b.position.y + 13, b.size.x - 46, 24), Color(0.4, 0.24, 0.12))
	_text(b.position + Vector2(24, 31), "КАВА 24/7", b.size.x - 48, 18, Color(1.0, 0.92, 0.72))
	var win = Rect2(b.position.x + 18, b.position.y + 74, 104, 56)
	draw_rect(win.grow(4), INK)
	draw_rect(win, WARM.darkened(0.12))
	draw_rect(Rect2(win.position, Vector2(win.size.x, 18)), Color(1.0, 0.86, 0.55))
	# Полиця з банками й бариста за стійкою
	draw_line(win.position + Vector2(6, 27), win.position + Vector2(40, 27), Color(0.45, 0.3, 0.17), 2.5)
	for i in range(4): draw_rect(Rect2(win.position + Vector2(8 + i * 8, 18), Vector2(6, 9)), [Color(0.6, 0.2, 0.15), Color(0.2, 0.4, 0.3), Color(0.75, 0.6, 0.3), Color(0.3, 0.3, 0.45)][i])
	person(Vector2(win.position.x + 70, win.end.y - 24), 1.25, Color(0.24, 0.3, 0.34), Color(0.18, 0.1, 0.06), false, true)
	for i in range(3): # чашки на стійці
		var c = Vector2(win.position.x + 12 + i * 16, win.end.y - 3)
		draw_rect(Rect2(c + Vector2(0, -9), Vector2(9, 9)), SNOW)
		draw_arc(c + Vector2(10, -5), 3.0, -PI * 0.5, PI * 0.5, 6, SNOW, 1.5)
	draw_rect(Rect2(win.position.x - 6, win.end.y, win.size.x + 12, 7), Color(0.45, 0.3, 0.17))
	# Дашок
	for i in range(8):
		var x = win.position.x - 8 + i * 15.0
		var col = Color(0.82, 0.16, 0.2) if i % 2 == 0 else Color(0.95, 0.92, 0.86)
		draw_colored_polygon(PackedVector2Array([Vector2(x, win.position.y - 22), Vector2(x + 15, win.position.y - 22), Vector2(x + 18, win.position.y - 2), Vector2(x - 1, win.position.y - 2)]), col)
		draw_circle(Vector2(x + 8.5, win.position.y - 2), 7.5, col)
	var door = Rect2(b.end.x - 52, b.end.y - 100, 40, 100)
	draw_rect(door.grow(3), INK)
	draw_rect(door, Color(0.22, 0.13, 0.09))
	draw_rect(Rect2(door.position + Vector2(7, 9), Vector2(26, 34)), WARM.darkened(0.3))
	draw_circle(door.position + Vector2(8, 58), 2.6, Color(1.0, 0.85, 0.4))
	draw_rect(Rect2(door.position + Vector2(5, 20), Vector2(30, 12)), SNOW)
	_text(door.position + Vector2(5, 29), "OPEN", 30, 9, Color(0.8, 0.15, 0.15))

# Зупинка з лавкою
func _stop():
	var x = -300.0
	draw_line(Vector2(x - 118, -26), Vector2(x - 118, -142), INK, 7.0)
	draw_line(Vector2(x - 118, -26), Vector2(x - 118, -142), Color(0.35, 0.38, 0.45), 3.0)
	draw_circle(Vector2(x - 118, -150), 17.0, INK)
	draw_circle(Vector2(x - 118, -150), 14.5, Color(0.16, 0.45, 0.85))
	_text(Vector2(x - 130, -144), "A", 24, 17, Color.WHITE)
	# Лавка
	for y in [-48, -37]:
		Gun.part(self, x - 100, y, 88, 8, Color(0.5, 0.31, 0.16))
	Gun.part(self, x - 100, -22, 88, 8, Color(0.55, 0.35, 0.18))
	for dx in [-92, -24]:
		draw_line(Vector2(x + dx, -40), Vector2(x + dx, 2), INK, 5.0)
	if winter: draw_rect(Rect2(x - 100, -52, 88, 5), SNOW)

# Бар з неоновою вивіскою та вікнами, за якими гості
func _bar():
	var b = BAR
	_bricks(b, Color(0.17, 0.12, 0.22), Color(0.1, 0.07, 0.14))
	_roof(b)
	for i in range(3): # вікна другого поверху
		var w = Rect2(b.position.x + 20 + i * 72, b.position.y + 24, 48, 52)
		draw_rect(w.grow(3), INK)
		draw_rect(w, WARM.darkened(0.2) if i != 1 else Color(0.2, 0.3, 0.46))
		draw_line(w.position + Vector2(24, 0), w.position + Vector2(24, 52), INK, 2.5)
		draw_line(w.position + Vector2(0, 24), w.position + Vector2(48, 24), INK, 2.5)
		# фіранки по боках, а в одному вікні хтось визирає
		for s in [0.0, 1.0]:
			var x = w.position.x + s * 48.0
			var in_ = 10.0 - s * 20.0
			draw_colored_polygon(PackedVector2Array([Vector2(x, w.position.y), Vector2(x + in_, w.position.y), Vector2(x + in_ * 0.35, w.position.y + 30), Vector2(x + in_ * 0.8, w.end.y), Vector2(x, w.end.y)]), Color(0.55, 0.16, 0.2, 0.85))
		if i == 2: person(w.position + Vector2(17, 35), 0.95, Color(0.16, 0.2, 0.36), Color(0.35, 0.2, 0.1), false)
		draw_rect(Rect2(w.position + Vector2(-5, 52), Vector2(58, 5)), Color(0.3, 0.3, 0.36))
		if winter: draw_rect(Rect2(w.position + Vector2(-5, 49), Vector2(58, 4)), SNOW)
	draw_rect(Rect2(b.position.x + 24, b.position.y + 96, b.size.x - 48, 38), INK)
	draw_rect(Rect2(b.position.x + 28, b.position.y + 100, b.size.x - 56, 30), Color(1.0, 0.25, 0.65), false, 2.5)
	_text(b.position + Vector2(30, 123), "БАР «У КУМА»", b.size.x - 60, 20, Color(1.0, 0.7, 0.88))
	var win = Rect2(b.position.x + 18, b.position.y + 152, 110, 58)
	draw_rect(win.grow(4), INK)
	draw_rect(win, Color(0.5, 0.26, 0.5))
	for i in range(2): # лампи над столом
		var lamp = win.position + Vector2(32 + i * 46, 10)
		draw_line(lamp - Vector2(0, 10), lamp, INK, 1.5)
		draw_colored_polygon(PackedVector2Array([lamp + Vector2(-7, 5), lamp + Vector2(-3, -1), lamp + Vector2(3, -1), lamp + Vector2(7, 5)]), Color(0.2, 0.14, 0.2))
		draw_circle(lamp + Vector2(0, 7), 9.0, Color(1.0, 0.85, 0.5, 0.18))
	var coats = [Color(0.2, 0.28, 0.5), Color(0.5, 0.2, 0.18), Color(0.18, 0.36, 0.24)]
	var hairs = [Color(0.15, 0.09, 0.05), Color(0.8, 0.62, 0.25), Color(0.4, 0.4, 0.44)]
	for i in range(3): person(win.position + Vector2(20 + i * 35, 34), 1.05, coats[i], hairs[i], i != 1)
	draw_rect(Rect2(win.position + Vector2(0, 50), Vector2(110, 8)), Color(0.3, 0.17, 0.12))
	var door = Rect2(b.end.x - 72, b.end.y - 96, 48, 96) # нижче вивіски
	draw_rect(door.grow(4), INK)
	draw_rect(door, Color(0.28, 0.09, 0.11))
	draw_arc(door.position + Vector2(24, 30), 13.0, 0, TAU, 20, Color(0.8, 0.66, 0.3), 2.5)
	draw_circle(door.position + Vector2(24, 30), 10.5, WARM.darkened(0.25))
	draw_circle(door.position + Vector2(9, 64), 3.0, Color(1.0, 0.85, 0.4))

func _small_things():
	# Водостоки, кондиціонер і ліхтарики над дверима
	for x in [KIOSK.position.x + 6, BAR.end.x - 8]:
		var top = KIOSK.position.y if x < 0 else BAR.position.y
		draw_line(Vector2(x, top), Vector2(x, -28), INK, 7.0)
		draw_line(Vector2(x - 1, top), Vector2(x - 1, -28), Color(0.36, 0.4, 0.48), 3.0)
		for y in range(int(top) + 24, -40, 58): draw_rect(Rect2(x - 5, y, 10, 4), Color(0.25, 0.28, 0.34))
	var box = Rect2(BAR.position.x + 133, BAR.position.y + 150, 26, 24)
	Gun.part(self, box.position.x, box.position.y, box.size.x, box.size.y, Color(0.6, 0.62, 0.68))
	draw_circle(box.position + Vector2(13, 12), 8.5, Color(0.2, 0.22, 0.28))
	for i in range(3): draw_line(box.position + Vector2(13, 12), box.position + Vector2(13, 12) + Vector2.from_angle(i * TAU / 3.0) * 8.0, Color(0.5, 0.53, 0.6), 2.0)
	for at in [Vector2(KIOSK.end.x - 32, KIOSK.end.y - 111), Vector2(BAR.end.x - 48, BAR.end.y - 100)]:
		draw_rect(Rect2(at - Vector2(5, 4), Vector2(10, 7)), Color(0.2, 0.21, 0.26))
		draw_circle(at + Vector2(0, 5), 3.5, Color(1.0, 0.9, 0.6))
		draw_circle(at + Vector2(0, 8), 14.0, Color(1.0, 0.85, 0.5, 0.1))
	# Смітники й коробки за баром
	for i in range(2):
		var x = 1000.0 + i * 38.0
		Gun.part(self, x, -66, 30, 44, Color(0.2, 0.3, 0.26))
		Gun.part(self, x - 3, -72, 36, 8, Color(0.28, 0.4, 0.34))
		if winter: draw_rect(Rect2(x - 2, -76, 34, 5), SNOW)
	Gun.part(self, 1082, -54, 40, 30, Color(0.52, 0.38, 0.2))
	Gun.part(self, 1090, -76, 28, 22, Color(0.46, 0.33, 0.18))
	# Плакати «розшук» між зупинкою та кав'ярнею
	for i in range(2):
		var p = Vector2(-700.0 - i * 54.0, -118.0 + i * 6.0)
		draw_rect(Rect2(p, Vector2(44, 62)), Color(0.86, 0.8, 0.62))
		_text(p + Vector2(2, 12), "РОЗШУК", 40, 10, Color(0.6, 0.1, 0.1))
		draw_circle(p + Vector2(22, 31), 10.0, Color(0.35, 0.28, 0.22))
		draw_rect(Rect2(p + Vector2(11, 38), Vector2(22, 9)), Color(0.35, 0.28, 0.22))
		_text(p + Vector2(2, 58), "$%d" % (5000 - i * 4000), 40, 10, INK)
	# Гідрант
	var h = Vector2(-476, 18)
	Gun.part(self, h.x - 9, h.y - 30, 18, 30, Color(0.78, 0.18, 0.16))
	draw_circle(h + Vector2(0, -31), 9.0, Color(0.78, 0.18, 0.16))
	Gun.part(self, h.x - 15, h.y - 22, 30, 8, Color(0.62, 0.12, 0.12))
	if winter: draw_circle(h + Vector2(0, -38), 5.0, SNOW)

func _drifts():
	for i in range(44):
		var x = -760.0 + i * 45.0 + (i * 13) % 19
		if (x > 70.0 and x < 370.0) or x > 1050.0: continue # далі картинка вулиці обрізана
		draw_set_transform(Vector2(x, -22 + (i % 3) * 2), 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, 14.0 + (i * 7) % 16, Color(0.8, 0.85, 0.96))
	draw_set_transform(Vector2.ZERO)

func _snowman():
	var at = SNOWMAN
	draw_set_transform(at + Vector2(0, 2), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, 30.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)
	for c in [[-20.0, 22.0], [-52.0, 16.0], [-77.0, 11.0]]:
		draw_circle(at + Vector2(0, c[0]), c[1] + 1.5, INK)
		draw_circle(at + Vector2(0, c[0]), c[1], SNOW)
		draw_arc(at + Vector2(0, c[0]), c[1] - 3.0, 0.2, 1.7, 10, Color(0.7, 0.76, 0.92), 3.0)
	# Шарф, відро, ніс-морквина, ґудзики та руки-гілки
	draw_rect(Rect2(at + Vector2(-13, -68), Vector2(26, 7)), Color(0.05, 0.38, 0.82))
	draw_rect(Rect2(at + Vector2(5, -63), Vector2(8, 19)), Color(1.0, 0.84, 0.08))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-9, -86), at + Vector2(-7, -99), at + Vector2(7, -99), at + Vector2(9, -86)]), Color(0.45, 0.48, 0.55))
	for dx in [-4, 4]: draw_circle(at + Vector2(dx, -80), 1.9, INK)
	draw_colored_polygon(PackedVector2Array([at + Vector2(1, -76), at + Vector2(16, -73), at + Vector2(1, -72)]), Color(1.0, 0.55, 0.1))
	for y in [-58, -50, -42]: draw_circle(at + Vector2(0, y), 2.0, INK)
	for s in [-1.0, 1.0]:
		var hand = at + Vector2(s * 36, -66)
		draw_line(at + Vector2(s * 14, -55), hand, Color(0.35, 0.22, 0.12), 2.5)
		draw_line(hand, hand + Vector2(s * 7, -6), Color(0.35, 0.22, 0.12), 1.8)
		draw_line(hand, hand + Vector2(s * 9, 2), Color(0.35, 0.22, 0.12), 1.8)
