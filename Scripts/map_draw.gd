extends Node2D
# Нерухома частина карти: земля, дорога, підлога, меблі, стіни, дерева.
# Малюється один раз у текстуру (map_view.gd), тому деталей може бути багато без втрати FPS.

const INK = Color(0.04, 0.04, 0.06)

var world = null
var rng = RandomNumberGenerator.new()

func _draw():
	rng.seed = world.current_level * 104729 # однакова карта після кожного перемальовування
	draw_ground()
	draw_street()
	for r in world.rooms: draw_room(r)
	for r in world.rooms: draw_clutter(r)
	for f in world.furniture: draw_furniture(f)
	draw_walls()
	draw_yard()

func is_snow() -> bool:
	return world.current_level == 7

func house() -> Rect2:
	var area: Rect2 = world.rooms[0]["rect"]
	for r in world.rooms: area = area.merge(r["rect"])
	return area

# --- Вулиця ---
func draw_ground():
	var ground: Color = world.theme_info["ground"]
	draw_rect(Rect2(-2400, -1900, 7000, 3800), ground)
	for i in range(90):
		var p = Vector2(rng.randf_range(-1700, 3600), rng.randf_range(-1300, 1300))
		var col = ground.lightened(0.06) if i % 2 == 0 else ground.darkened(0.1)
		for k in range(3):
			draw_circle(p + Vector2(rng.randf_range(-50, 50), rng.randf_range(-30, 30)), rng.randf_range(30, 75), Color(col, 0.35))
	for i in range(700):
		var g = Vector2(rng.randf_range(-1300, 3200), rng.randf_range(-1000, 1000))
		draw_line(g, g + Vector2(-3, -7), ground.lightened(0.18), 2.0)
		draw_line(g, g + Vector2(3, -6), ground.darkened(0.25), 2.0)
		if i % 6 == 0: # каміння
			draw_circle(g + Vector2(12, 4), rng.randf_range(2.5, 5.5), Color(0.45, 0.45, 0.47))
			draw_circle(g + Vector2(11, 3), 1.8, Color(0.62, 0.62, 0.64))
		elif i % 7 == 0 and not is_snow() and ground.g > ground.r: # квіти там, де є трава
			var petal = [Color(1.0, 0.85, 0.25), Color(0.95, 0.4, 0.55), Color(0.9, 0.9, 1.0)][i % 3]
			for a in range(5): draw_circle(g + Vector2.from_angle(a * TAU / 5.0) * 3.2, 2.1, petal)
			draw_circle(g, 1.8, Color(0.95, 0.6, 0.1))

func draw_street():
	var asphalt = Color(0.16, 0.17, 0.19)
	var curb = Color(0.5, 0.5, 0.52)
	draw_rect(Rect2(-2400, 434, 1946, 102), curb)
	draw_rect(Rect2(-556, -41, 102, 577), curb)
	draw_rect(Rect2(-2400, 440, 1940, 90), asphalt)
	draw_rect(Rect2(-550, -35, 90, 565), asphalt)
	for i in range(260): # зернистість асфальту
		var p = Vector2(rng.randf_range(-1400, -465), rng.randf_range(444, 526))
		if i % 3 == 0: p = Vector2(rng.randf_range(-545, -465), rng.randf_range(-30, 520))
		draw_circle(p, rng.randf_range(0.8, 1.8), Color(0.3, 0.31, 0.33, 0.6))
	for x in range(-1400, -580, 60): draw_rect(Rect2(x, 483, 32, 4), Color(0.9, 0.88, 0.75, 0.8))
	for y in range(20, 420, 60): draw_rect(Rect2(-507, y, 4, 32), Color(0.9, 0.88, 0.75, 0.8))
	# Люк, тріщини й калюжа
	draw_circle(Vector2(-690, 462), 13, Color(0.1, 0.1, 0.11))
	draw_arc(Vector2(-690, 462), 10, 0, TAU, 20, Color(0.35, 0.35, 0.37), 2.0)
	draw_polyline(PackedVector2Array([Vector2(-820, 446), Vector2(-808, 470), Vector2(-822, 492), Vector2(-806, 524)]), Color(0.06, 0.06, 0.07), 2.0)
	draw_circle(Vector2(-486, 260), 17, Color(0.3, 0.42, 0.55, 0.45))
	draw_circle(Vector2(-476, 272), 11, Color(0.3, 0.42, 0.55, 0.45))
	# Доріжка з плитки до дверей
	draw_rect(Rect2(-460, -35, 200, 70), Color(0.30, 0.30, 0.33))
	for x in range(-460, -262, 25):
		for y in range(-35, 34, 23):
			draw_rect(Rect2(x + 1, y + 1, 23, 21), Color(0.40, 0.40, 0.43).darkened(rng.randf() * 0.25))
	for lamp in [Vector2(-575, -80), Vector2(-575, 395), Vector2(-960, 415)]: draw_lamp_post(lamp)

func draw_lamp_post(p: Vector2):
	for k in range(5): draw_circle(p, 110 - k * 20, Color(1.0, 0.85, 0.45, 0.035))
	draw_circle(p + Vector2(3, 4), 8, Color(0, 0, 0, 0.35))
	draw_circle(p, 7, Color(0.2, 0.2, 0.23))
	draw_line(p, p + Vector2(24, 0), Color(0.2, 0.2, 0.23), 4.0)
	draw_circle(p + Vector2(26, 0), 7, Color(1.0, 0.92, 0.6))

func draw_yard():
	var h = house().grow(20)
	# Паркан навколо двору, відкритий з боку дороги
	var wood = Color(0.36, 0.24, 0.14)
	for y in [h.position.y - 210, h.end.y + 210]:
		draw_line(Vector2(h.position.x - 60, y), Vector2(h.end.x + 230, y), wood.darkened(0.3), 4.0)
		for x in range(int(h.position.x) - 60, int(h.end.x) + 230, 22):
			draw_rect(Rect2(x, y - 9, 13, 18), wood)
			draw_rect(Rect2(x, y - 9, 13, 18), INK, false, 1.0)
	for i in range(14):
		var top = i % 2 == 0
		var p = Vector2(rng.randf_range(h.position.x, h.end.x), h.position.y - rng.randf_range(60, 170) if top else h.end.y + rng.randf_range(60, 170))
		draw_bush(p)
	draw_edges()
	draw_car(Vector2(-1010, 392), Color(0.55, 0.13, 0.13))
	draw_car(Vector2(-1290, 578), Color(0.16, 0.3, 0.5))
	draw_trash(Vector2(h.position.x - 30, h.end.y + 40))
	for t in world.trees: draw_tree(t)

# Край карти: бетонні блоки, а на дорозі смугасті загорожі
func draw_edges():
	var a: Rect2 = world.arena
	draw_rect(Rect2(-2400, -1900, a.position.x + 2400, 3800), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(a.end.x, -1900, 2400, 3800), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(a.position.x, -1900, a.size.x, a.position.y + 1900), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(a.position.x, a.end.y, a.size.x, 1900), Color(0, 0, 0, 0.45))
	var n = ceili(a.size.x / 92.0)
	for i in range(n):
		for y in [a.position.y - 24, a.end.y]: draw_block(Rect2(a.position.x + i * a.size.x / n, y, a.size.x / n - 4, 24), false)
	n = ceili(a.size.y / 86.0)
	for i in range(n):
		var y = a.position.y + i * a.size.y / n
		var on_road = y + 80 > 434 and y < 536
		draw_block(Rect2(a.position.x - 24, y, 24, a.size.y / n - 4), on_road)
		draw_block(Rect2(a.end.x, y, 24, a.size.y / n - 4), false)

func draw_block(r: Rect2, striped: bool):
	var grey = Color(0.55, 0.55, 0.54).darkened(rng.randf() * 0.18)
	draw_rect(Rect2(r.position + Vector2(5, 7), r.size), Color(0, 0, 0, 0.35))
	draw_rect(r, Color(0.92, 0.9, 0.86) if striped else grey)
	if striped:
		for k in range(0, int(r.size.y), 22): draw_rect(Rect2(r.position.x, r.position.y + k, r.size.x, minf(11, r.size.y - k)), Color(0.85, 0.14, 0.12))
	draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(r.size.x - 6, 4) if r.size.x > r.size.y else Vector2(4, r.size.y - 6)), Color(1, 1, 1, 0.25))
	for i in range(5): draw_circle(r.position + Vector2(rng.randf_range(4, r.size.x - 4), rng.randf_range(4, r.size.y - 4)), rng.randf_range(0.8, 2.0), Color(0, 0, 0, 0.22))
	draw_rect(r, INK, false, 2.0)

func draw_bush(p: Vector2):
	var col = Color(0.75, 0.82, 0.88) if is_snow() else Color(0.12, 0.32, 0.14)
	draw_circle(p + Vector2(4, 6), 20, Color(0, 0, 0, 0.3))
	for o in [Vector2(-11, 3), Vector2(11, 3), Vector2(0, -6)]:
		draw_circle(p + o, 14, col.darkened(0.25))
		draw_circle(p + o - Vector2(3, 3), 9, col)

func draw_tree(t: Vector2):
	var col = Color(0.78, 0.85, 0.9) if is_snow() else Color(0.12, 0.31, 0.14)
	draw_circle(t + Vector2(8, 10), 46, Color(0, 0, 0, 0.35))
	draw_circle(t, 12, Color(0.3, 0.19, 0.1))
	for a in range(7):
		draw_circle(t + Vector2.from_angle(a * TAU / 7.0) * 25, 20, col.darkened(0.3))
	draw_circle(t, 32, col.darkened(0.15))
	for a in range(6):
		draw_circle(t + Vector2.from_angle(a * TAU / 6.0 + 0.4) * 17 - Vector2(5, 5), 12, col)
	draw_circle(t - Vector2(9, 10), 12, col.lightened(0.15))

func draw_car(p: Vector2, col: Color):
	var r = Rect2(p - Vector2(78, 34), Vector2(156, 68))
	draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.35))
	for w in [Vector2(20, -4), Vector2(112, -4), Vector2(20, 60), Vector2(112, 60)]: draw_rect(Rect2(r.position + w, Vector2(26, 12)), INK)
	draw_rect(r, col)
	draw_rect(r, INK, false, 2.5)
	draw_rect(Rect2(p + Vector2(-38, -28), Vector2(72, 56)), col.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([p + Vector2(34, -26), p + Vector2(50, -30), p + Vector2(50, 30), p + Vector2(34, 26)]), Color(0.55, 0.75, 0.85))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-38, -26), p + Vector2(-52, -30), p + Vector2(-52, 30), p + Vector2(-38, 26)]), Color(0.4, 0.58, 0.68))
	for y in [-26, 18]:
		draw_rect(Rect2(p + Vector2(72, y), Vector2(6, 9)), Color(1.0, 0.95, 0.65))
		draw_rect(Rect2(p + Vector2(-78, y), Vector2(5, 9)), Color(0.9, 0.12, 0.12))

func draw_trash(p: Vector2):
	draw_rect(Rect2(p + Vector2(4, 5), Vector2(58, 34)), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(p, Vector2(58, 34)), Color(0.16, 0.36, 0.22))
	draw_rect(Rect2(p, Vector2(58, 34)), INK, false, 2.0)
	draw_line(p + Vector2(29, 0), p + Vector2(29, 34), INK, 2.0)
	draw_circle(p + Vector2(74, 24), 11, Color(0.09, 0.09, 0.1))
	draw_circle(p + Vector2(88, 14), 9, Color(0.12, 0.12, 0.13))

# --- Кімнати ---
func draw_room(r: Dictionary):
	var rect: Rect2 = r["rect"]
	var col: Color = r["col"]
	draw_rect(rect, col)
	match r["floor"]:
		"wood":
			var row = 0
			for y in range(int(rect.position.y), int(rect.end.y), 20):
				var x = rect.position.x - (row % 3) * 45.0
				while x < rect.end.x:
					var plank = Rect2(x, y, 130, 20).intersection(rect)
					draw_rect(plank, col.lightened(rng.randf() * 0.07) if rng.randf() < 0.5 else col.darkened(rng.randf() * 0.12))
					draw_rect(plank, Color(0.1, 0.06, 0.03, 0.55), false, 1.0)
					draw_line(plank.position + Vector2(12, 7), plank.position + Vector2(minf(plank.size.x, 80), 7), Color(0.1, 0.06, 0.03, 0.18), 1.0)
					draw_line(plank.position + Vector2(minf(plank.size.x, 34), 13), plank.position + Vector2(minf(plank.size.x, 118), 13), Color(0.1, 0.06, 0.03, 0.15), 1.0)
					draw_line(plank.position + Vector2(1, 1.5), plank.position + Vector2(plank.size.x - 1, 1.5), Color(1.0, 0.85, 0.65, 0.09), 1.0)
					if plank.size.x > 60 and plank.size.y > 14:
						for n in [5.0, plank.size.x - 5.0]: # цвяхи по краях дошки
							for ny in [5.0, 15.0]: draw_circle(plank.position + Vector2(n, ny), 1.1, Color(0.06, 0.04, 0.03, 0.6))
						if rng.randf() < 0.22: # сучок
							var knot = plank.position + Vector2(rng.randf_range(24, plank.size.x - 24), 10)
							draw_set_transform(knot, 0.0, Vector2(1.7, 1.0))
							draw_circle(Vector2.ZERO, 3.2, Color(0.1, 0.05, 0.02, 0.45))
							draw_arc(Vector2.ZERO, 5.0, 0, TAU, 14, Color(0.1, 0.05, 0.02, 0.3), 1.0)
							draw_set_transform(Vector2.ZERO)
					x += 130
				row += 1
		"tile", "tile_k":
			for x in range(int(rect.position.x), int(rect.end.x), 30):
				for y in range(int(rect.position.y), int(rect.end.y), 30):
					var tile = Rect2(x, y, 30, 30).intersection(rect)
					if int(x / 30.0 + y / 30.0) % 2 == 0: draw_rect(tile, col.darkened(0.14))
					draw_rect(tile, Color(0.12, 0.14, 0.17, 0.45), false, 1.0)
					draw_line(tile.position + Vector2(2, 2), tile.position + Vector2(tile.size.x - 3, 2), Color(1, 1, 1, 0.13), 1.2)
					draw_line(tile.position + Vector2(2, 2), tile.position + Vector2(2, tile.size.y - 3), Color(1, 1, 1, 0.1), 1.2)
					if rng.randf() < 0.18 and tile.size.x > 24 and tile.size.y > 24: # відблиск
						draw_line(tile.position + Vector2(7, 17), tile.position + Vector2(17, 7), Color(1, 1, 1, 0.12), 2.5)
					if rng.randf() < 0.025: # розбита плитка
						draw_line(tile.position, tile.get_center() + Vector2(6, -3), INK, 1.2)
						draw_line(tile.get_center() + Vector2(6, -3), tile.end, INK, 1.2)
		"carpet":
			for x in range(int(rect.position.x) + 20, int(rect.end.x), 40):
				for y in range(int(rect.position.y) + 20, int(rect.end.y), 40):
					var s = 5.0
					draw_colored_polygon(PackedVector2Array([Vector2(x, y - s), Vector2(x + s, y), Vector2(x, y + s), Vector2(x - s, y)]), Color(col.lightened(0.2), 0.45))
			for i in range(int(rect.get_area() / 900.0)): # ворсинки
				var h = rect.position + Vector2(rng.randf() * (rect.size.x - 6), rng.randf() * (rect.size.y - 6))
				draw_line(h, h + Vector2(rng.randf_range(-3, 3), 5), Color(col.lightened(0.3) if i % 2 else col.darkened(0.3), 0.4), 1.2)
			draw_rect(rect.grow(-16), Color(col.lightened(0.25), 0.5), false, 2.0)
		"dance":
			var neon = [Color(0.95, 0.2, 0.6), Color(0.2, 0.7, 1.0), Color(0.6, 0.25, 0.95), Color(0.2, 0.95, 0.6)]
			for x in range(int(rect.position.x), int(rect.end.x), 44):
				for y in range(int(rect.position.y), int(rect.end.y), 44):
					var cell = Rect2(x, y, 44, 44).intersection(rect)
					draw_rect(cell, Color(neon[rng.randi() % 4], rng.randf_range(0.05, 0.28)))
					draw_rect(cell, Color(0, 0, 0, 0.45), false, 1.5)
		_:
			for x in range(int(rect.position.x), int(rect.end.x), 110): draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), Color(0, 0, 0, 0.22), 2.0)
			for y in range(int(rect.position.y), int(rect.end.y), 110): draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(0, 0, 0, 0.22), 2.0)
			for i in range(int(rect.get_area() / 700.0)): # зерно бетону
				var h = rect.position + Vector2(rng.randf() * rect.size.x, rng.randf() * rect.size.y)
				draw_rect(Rect2(h, Vector2.ONE * rng.randf_range(1.0, 2.6)), Color(1, 1, 1, 0.1) if i % 2 else Color(0, 0, 0, 0.2))
			for i in range(4): # розводи
				var h = rect.position + Vector2(rng.randf_range(50, rect.size.x - 50), rng.randf_range(50, rect.size.y - 50))
				for k in range(3): draw_circle(h + Vector2(k * 13 - 13, (k * 7) % 11), rng.randf_range(10, 24), Color(0, 0, 0, 0.06))
			for i in range(3):
				var c = rect.position + Vector2(rng.randf_range(40, rect.size.x - 40), rng.randf_range(40, rect.size.y - 40))
				draw_polyline(PackedVector2Array([c, c + Vector2(14, 9), c + Vector2(20, 26), c + Vector2(37, 31)]), Color(0, 0, 0, 0.35), 1.5)
	# Світло від лампи посередині й тінь біля стін
	var mid = rect.get_center()
	for k in range(6): draw_circle(mid, minf(rect.size.x, rect.size.y) * (0.47 - k * 0.065), Color(1.0, 0.92, 0.7, 0.028))
	for k in range(4): draw_rect(rect.grow(-3.0 - k * 6.0), Color(0, 0, 0, 0.13 - k * 0.03), false, 6.0)

# Дрібниці на підлозі: вони не заважають ходити
func draw_clutter(r: Dictionary):
	var rect: Rect2 = r["rect"].grow(-45)
	for i in range(10):
		var p = Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		draw_set_transform(p, rng.randf() * TAU, Vector2(1.35, 1.35))
		draw_litter(rng.randi() % 13)
		draw_set_transform(Vector2.ZERO)

func draw_litter(kind: int):
	var shade = Color(0, 0, 0, 0.28)
	match kind:
		0: # папери з текстом
			for k in range(3):
				var o = Vector2(k * 7 - 9, k * 4 - 6)
				draw_rect(Rect2(o + Vector2(1.5, 2), Vector2(10, 13)), shade)
				draw_rect(Rect2(o, Vector2(10, 13)), Color(0.92, 0.9, 0.82).darkened(k * 0.08))
				for n in range(4): draw_line(o + Vector2(1.5, 2.5 + n * 2.6), o + Vector2(8.5 - n % 2 * 2, 2.5 + n * 2.6), Color(0.35, 0.35, 0.42, 0.7), 0.7)
		1: # пляшка з етикеткою
			draw_rect(Rect2(-8, -1.5, 19, 7), shade)
			draw_rect(Rect2(-9, -3.6, 13, 7.2), Color(0.12, 0.42, 0.2))
			draw_colored_polygon(PackedVector2Array([Vector2(4, -3.6), Vector2(7, -1.6), Vector2(7, 1.6), Vector2(4, 3.6)]), Color(0.12, 0.42, 0.2))
			draw_rect(Rect2(7, -1.6, 5, 3.2), Color(0.16, 0.52, 0.26))
			draw_rect(Rect2(-6, -3.6, 7, 7.2), Color(0.93, 0.88, 0.7))
			draw_rect(Rect2(-5, -1.2, 5, 2.4), Color(0.75, 0.15, 0.15))
			draw_line(Vector2(-8.5, -2.4), Vector2(4, -2.4), Color(0.7, 1.0, 0.75, 0.6), 0.9)
		2: # гільзи
			for k in range(7):
				var o = Vector2(k * 5 - 16, (k * 5) % 11 - 5)
				draw_rect(Rect2(o + Vector2(0.8, 1.2), Vector2(6, 2.4)), shade)
				draw_rect(Rect2(o, Vector2(6, 2.4)), Color(0.85, 0.66, 0.22))
				draw_line(o + Vector2(0, 0.6), o + Vector2(6, 0.6), Color(1.0, 0.92, 0.6), 0.7)
				draw_rect(Rect2(o, Vector2(1, 2.4)), Color(0.5, 0.36, 0.1))
		3: # масна пляма
			draw_circle(Vector2.ZERO, 13, Color(0, 0, 0, 0.17)); draw_circle(Vector2(10, 5), 8, Color(0, 0, 0, 0.17)); draw_circle(Vector2(-12, 7), 4, Color(0, 0, 0, 0.17))
			draw_arc(Vector2(-2, -2), 9, PI, PI * 1.5, 10, Color(1, 1, 1, 0.1), 1.6)
		4: # недопалки й попіл
			draw_circle(Vector2(0, 0), 6, Color(0.55, 0.55, 0.55, 0.25))
			for k in range(4):
				var o = Vector2(k * 6 - 11, (k * 4) % 7 - 3)
				draw_rect(Rect2(o, Vector2(5, 1.8)), Color(0.95, 0.93, 0.88))
				draw_rect(Rect2(o, Vector2(2, 1.8)), Color(0.88, 0.55, 0.22))
		5: # бите скло
			for k in range(8):
				var o = Vector2.from_angle(k * 2.4) * (3.0 + k * 1.7)
				var tri = PackedVector2Array([o + Vector2(-2.5, 1.5), o + Vector2(1, -3.5), o + Vector2(3, 2)])
				draw_colored_polygon(tri, Color(0.65, 0.88, 0.97, 0.6))
				draw_line(tri[0], tri[1], Color(1, 1, 1, 0.8), 0.7)
		6: # бляшанка
			draw_rect(Rect2(-5, -2, 12, 7.5), shade)
			draw_rect(Rect2(-6, -3.8, 12, 7.6), Color(0.8, 0.14, 0.16))
			draw_line(Vector2(-6, -2.2), Vector2(6, -2.2), Color(1, 0.6, 0.6, 0.8), 1.0)
			draw_line(Vector2(-3, 2.5), Vector2(4, -0.5), Color.WHITE, 1.4)
			for x in [-6.0, 4.8]: draw_rect(Rect2(x, -3.8, 1.4, 7.6), Color(0.82, 0.84, 0.88))
		7: # коробка з-під піци
			draw_rect(Rect2(-12, -10, 27, 25), shade)
			draw_rect(Rect2(-14, -13, 27, 25), Color(0.72, 0.54, 0.33))
			draw_rect(Rect2(-12, -11, 23, 21), Color(0.84, 0.68, 0.45))
			draw_colored_polygon(PackedVector2Array([Vector2(-8, -8), Vector2(7, -5), Vector2(-3, 7)]), Color(0.97, 0.76, 0.28))
			draw_line(Vector2(-8, -8), Vector2(7, -5), Color(0.65, 0.35, 0.12), 2.6)
			for o in [Vector2(-4, -4), Vector2(2, -3), Vector2(-3, 2)]: draw_circle(o, 1.7, Color(0.78, 0.15, 0.1))
		8: # газета
			draw_rect(Rect2(-12, -7, 27, 19), shade)
			draw_rect(Rect2(-14, -9, 27, 19), Color(0.8, 0.79, 0.74))
			draw_line(Vector2(-0.5, -9), Vector2(-0.5, 10), Color(0.5, 0.5, 0.48), 1.0)
			draw_rect(Rect2(-12, -7, 10, 2.6), INK)
			draw_rect(Rect2(1.5, -7, 9.5, 7), Color(0.45, 0.46, 0.48))
			for n in range(5): draw_line(Vector2(-12, -2 + n * 2.2), Vector2(-2.5, -2 + n * 2.2), Color(0.3, 0.3, 0.32, 0.8), 0.7)
			for n in range(3): draw_line(Vector2(1.5, 2.5 + n * 2.2), Vector2(11, 2.5 + n * 2.2), Color(0.3, 0.3, 0.32, 0.8), 0.7)
		9: # гральні карти
			for k in range(4):
				var o = Vector2(k * 6 - 13, (k * 5) % 8 - 7)
				draw_rect(Rect2(o + Vector2(1, 1.5), Vector2(8, 11)), shade)
				draw_rect(Rect2(o, Vector2(8, 11)), Color(0.97, 0.97, 0.95) if k % 3 else Color(0.7, 0.12, 0.16))
				draw_rect(Rect2(o, Vector2(8, 11)), INK, false, 0.6)
				if k % 3: draw_colored_polygon(PackedVector2Array([o + Vector2(4, 2.5), o + Vector2(6.2, 5.5), o + Vector2(4, 8.5), o + Vector2(1.8, 5.5)]), Color(0.85, 0.1, 0.15) if k == 1 else INK)
		10: # гайковий ключ і гайки
			draw_line(Vector2(-10, 2), Vector2(9, 2), shade, 5.0)
			draw_line(Vector2(-10, 0), Vector2(9, 0), INK, 5.4)
			draw_line(Vector2(-10, 0), Vector2(9, 0), Color(0.62, 0.65, 0.7), 3.4)
			draw_arc(Vector2(12, 0), 4.2, 0.7, TAU - 0.7, 12, Color(0.62, 0.65, 0.7), 3.0)
			draw_arc(Vector2(-12, 0), 3.4, 0, TAU, 12, Color(0.62, 0.65, 0.7), 2.4)
			for o in [Vector2(-3, 8), Vector2(6, 9)]: draw_arc(o, 2.2, 0, TAU, 6, Color(0.75, 0.6, 0.3), 1.8)
		11: # цегла й уламки
			draw_rect(Rect2(-9, -3, 21, 11), shade)
			draw_rect(Rect2(-11, -6, 20, 10), Color(0.6, 0.27, 0.19))
			draw_line(Vector2(-11, -5), Vector2(9, -5), Color(0.8, 0.45, 0.35), 1.6)
			for k in range(3): draw_circle(Vector2(-5 + k * 5, 0), 1.5, Color(0.32, 0.13, 0.1))
			for k in range(6): draw_rect(Rect2(Vector2.from_angle(k * 1.9) * (12 + k), Vector2(3, 2.4)), Color(0.55, 0.25, 0.18))
		_: # стара кров із бризками
			var blood = Color(0.38, 0.03, 0.05, 0.6)
			draw_circle(Vector2.ZERO, 9, blood); draw_circle(Vector2(7, 4), 6, blood)
			for k in range(7): draw_circle(Vector2.from_angle(k * 0.9) * (12 + (k * 5) % 9), 1.0 + k % 3 * 0.7, blood)

func draw_walls():
	var col: Color = world.theme_info["wall"]
	for w in world.walls: draw_rect(Rect2(w.position + Vector2(6, 8), w.size), Color(0, 0, 0, 0.32))
	for w in world.walls:
		draw_rect(w, col)
		var step = 26
		if w.size.x > w.size.y: # цегляні шви й світла верхня грань
			for x in range(int(w.position.x) + step, int(w.end.x), step): draw_line(Vector2(x, w.position.y + 5), Vector2(x, w.end.y), col.darkened(0.35), 1.2)
		else:
			for y in range(int(w.position.y) + step, int(w.end.y), step): draw_line(Vector2(w.position.x + 5, y), Vector2(w.end.x, y), col.darkened(0.35), 1.2)
		draw_line(w.position + Vector2(0, 2), Vector2(w.end.x, w.position.y + 2), col.lightened(0.35), 4.0)
		draw_line(w.position + Vector2(2, 0), Vector2(w.position.x + 2, w.end.y), col.lightened(0.22), 4.0)
		draw_rect(w, INK, false, 1.5)
	# Вікна в зовнішніх стінах
	if world.current_level in [13, 15]: return
	var h = house()
	for r in world.rooms:
		var rect: Rect2 = r["rect"]
		for part in [0.27, 0.73]:
			var x = rect.position.x + rect.size.x * part - 34
			if rect.position.y <= h.position.y + 1: draw_window(Rect2(x, h.position.y - 18, 68, 18), true)
			if rect.end.y >= h.end.y - 1: draw_window(Rect2(x, h.end.y + 2, 68, 18), false)

func draw_window(r: Rect2, top: bool):
	draw_rect(r, Color(0.55, 0.78, 0.92))
	draw_line(r.position + Vector2(8, r.size.y - 3), r.position + Vector2(22, 3), Color(1, 1, 1, 0.7), 2.5)
	draw_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y), Color.WHITE, 3.0)
	draw_rect(r, Color.WHITE, false, 2.5)
	# Смуга місячного світла на підлозі
	var y = r.end.y if top else r.position.y
	var d = 85.0 if top else -85.0
	draw_colored_polygon(PackedVector2Array([Vector2(r.position.x, y), Vector2(r.end.x, y), Vector2(r.end.x + 26, y + d), Vector2(r.position.x + 26, y + d)]), Color(0.7, 0.85, 1.0, 0.07))

# --- Меблі ---
func draw_furniture(f: Dictionary):
	var r: Rect2 = f["rect"]
	var kind: String = f["kind"]
	var col: Color = f["col"]
	if kind == "rug":
		draw_rect(r, col)
		draw_rect(r.grow(-7), col.lightened(0.3), false, 3.0)
		draw_rect(r.grow(-20), col.darkened(0.25))
		var m = r.get_center()
		draw_colored_polygon(PackedVector2Array([m + Vector2(-38, 0), m + Vector2(0, -24), m + Vector2(38, 0), m + Vector2(0, 24)]), col.lightened(0.22))
		draw_colored_polygon(PackedVector2Array([m + Vector2(-18, 0), m + Vector2(0, -12), m + Vector2(18, 0), m + Vector2(0, 12)]), Color(0.9, 0.75, 0.4, 0.8))
		for y in range(int(r.position.y) + 4, int(r.end.y), 8): # бахрома
			draw_line(Vector2(r.position.x - 6, y), Vector2(r.position.x, y), col.lightened(0.4), 1.5)
			draw_line(Vector2(r.end.x, y), Vector2(r.end.x + 6, y), col.lightened(0.4), 1.5)
		return
	draw_rect(Rect2(r.position + Vector2(5, 7), r.size), Color(0, 0, 0, 0.32))
	draw_rect(r, col)
	draw_line(r.position + Vector2(1, 2), Vector2(r.end.x - 1, r.position.y + 2), col.lightened(0.3), 3.0)
	draw_details(r, kind, col)
	draw_rect(r, INK, false, 2.0)

func draw_details(r: Rect2, kind: String, col: Color):
	var c = r.get_center()
	var p = r.position
	var dark = col.darkened(0.35)
	var light = col.lightened(0.3)
	match kind:
		"sofa":
			draw_rect(Rect2(p, Vector2(r.size.x, 15)), dark)
			draw_rect(Rect2(p, Vector2(12, r.size.y)), dark)
			draw_rect(Rect2(r.end.x - 12, p.y, 12, r.size.y), dark)
			for k in range(2):
				var seat = Rect2(p.x + 14 + k * (r.size.x - 28) * 0.5, p.y + 17, (r.size.x - 28) * 0.5 - 2, r.size.y - 20)
				draw_rect(seat, col.lightened(0.1))
				draw_rect(seat, dark, false, 1.5)
			draw_rect(Rect2(p.x + 18, p.y + 9, 22, 20), Color(0.9, 0.65, 0.2))
			draw_line(p + Vector2(18, 9), p + Vector2(40, 29), Color(0.6, 0.4, 0.1), 1.5)
		"bed", "ward_bed":
			var blanket = Color(0.55, 0.14, 0.18) if kind == "bed" else Color(0.45, 0.72, 0.78)
			draw_rect(Rect2(p + Vector2(4, 4), r.size - Vector2(8, 8)), Color(0.93, 0.93, 0.95))
			draw_rect(Rect2(p + Vector2(10, 9), Vector2(r.size.x - 20, 21)), Color.WHITE)
			draw_rect(Rect2(p + Vector2(10, 9), Vector2(r.size.x - 20, 21)), Color(0.65, 0.65, 0.7), false, 1.5)
			draw_rect(Rect2(p + Vector2(3, 42), r.size - Vector2(6, 45)), blanket)
			draw_rect(Rect2(p + Vector2(3, 42), Vector2(r.size.x - 6, 9)), blanket.lightened(0.3))
			for k in range(3): draw_line(p + Vector2(10 + k * 24, 56), p + Vector2(16 + k * 24, r.size.y - 6), blanket.darkened(0.25), 1.5)
			if kind == "ward_bed": # червоний хрест
				draw_rect(Rect2(c + Vector2(-3, 10), Vector2(6, 18)), Color(0.85, 0.15, 0.2))
				draw_rect(Rect2(c + Vector2(-9, 16), Vector2(18, 6)), Color(0.85, 0.15, 0.2))
		"tv":
			draw_rect(r.grow(-5), Color(0.18, 0.42, 0.7))
			draw_rect(Rect2(p + Vector2(8, 7), Vector2(r.size.x * 0.4, r.size.y - 14)), Color(0.45, 0.8, 1.0))
			draw_circle(Vector2(r.end.x - 9, r.end.y - 5), 2, Color(1.0, 0.2, 0.2))
			for k in range(3): draw_circle(Vector2(c.x, r.end.y + 6), 34 - k * 9, Color(0.4, 0.75, 1.0, 0.05))
		"stove":
			draw_rect(Rect2(p + Vector2(5, 5), Vector2(80, r.size.y - 10)), Color(0.13, 0.13, 0.15))
			for k in range(2):
				var b = Vector2(p.x + 25 + k * 40, c.y)
				draw_arc(b, 13, 0, TAU, 20, Color(0.85, 0.3, 0.12) if k == 0 else Color(0.4, 0.4, 0.43), 2.5)
				draw_arc(b, 7, 0, TAU, 14, Color(0.4, 0.4, 0.43), 2.0)
			draw_circle(Vector2(p.x + 65, c.y), 10, Color(0.62, 0.64, 0.68)) # каструля
			draw_circle(Vector2(p.x + 65, c.y), 7, Color(0.75, 0.3, 0.12))
			draw_rect(Rect2(p + Vector2(91, 8), Vector2(32, r.size.y - 16)), Color(0.75, 0.8, 0.85)) # мийка
			draw_rect(Rect2(p + Vector2(95, 12), Vector2(24, r.size.y - 24)), Color(0.4, 0.55, 0.65))
		"fridge":
			draw_line(Vector2(p.x, p.y + 32), Vector2(r.end.x, p.y + 32), dark, 3.0)
			draw_line(p + Vector2(8, 10), p + Vector2(8, 26), dark, 3.0)
			draw_line(p + Vector2(8, 40), p + Vector2(8, 66), dark, 3.0)
			draw_rect(Rect2(p + Vector2(24, 42), Vector2(13, 15)), Color(1.0, 0.9, 0.4))
			draw_circle(p + Vector2(36, 16), 3.5, Color(0.9, 0.25, 0.3))
		"wardrobe":
			draw_rect(r.grow(-5), light, false, 1.5)
			draw_line(Vector2(c.x, p.y), Vector2(c.x, r.end.y), dark, 3.0)
			for k in range(4): draw_line(Vector2(p.x + 9, p.y + 10 + k * 7), Vector2(r.end.x - 9, p.y + 10 + k * 7), Color(dark, 0.3), 1.0)
			draw_circle(c + Vector2(-8, 0), 3, Color(0.9, 0.75, 0.3)); draw_circle(c + Vector2(8, 0), 3, Color(0.9, 0.75, 0.3))
		"shelf":
			var books = [Color(0.7, 0.2, 0.2), Color(0.2, 0.4, 0.7), Color(0.25, 0.55, 0.3), Color(0.8, 0.65, 0.25), Color(0.5, 0.3, 0.6)]
			var x = p.x + 6
			var k = 0
			while x < r.end.x - 12:
				var bw = 6 + (k * 5) % 5
				draw_rect(Rect2(x, p.y + 6, bw, r.size.y - 12), books[k % 5])
				draw_rect(Rect2(x, p.y + 6, bw, r.size.y - 12), INK, false, 1.0)
				x += bw + 1
				k += 1
		"crate":
			for k in range(1, 4): draw_line(Vector2(p.x, p.y + r.size.y * k / 4.0), Vector2(r.end.x, p.y + r.size.y * k / 4.0), dark, 1.5)
			draw_line(p, r.end, dark, 5.0)
			draw_rect(r.grow(-3), light, false, 4.0)
			for corner in [p + Vector2(6, 6), Vector2(r.end.x - 6, p.y + 6), Vector2(p.x + 6, r.end.y - 6), r.end - Vector2(6, 6)]: draw_circle(corner, 2, INK)
		"barrel":
			draw_circle(c, 19, INK); draw_circle(c, 17.5, light); draw_circle(c, 14, col)
			draw_arc(c, 9, 0, TAU, 18, dark, 1.5)
			draw_circle(c + Vector2(7, -6), 3, INK)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5, 6), c + Vector2(0, -3), c + Vector2(5, 6)]), Color(1.0, 0.85, 0.2))
		"table":
			draw_rect(r.grow(-6), light)
			for k in range(1, 3): draw_line(Vector2(p.x + 6, p.y + r.size.y * k / 3.0), Vector2(r.end.x - 6, p.y + r.size.y * k / 3.0), col, 1.5)
			draw_circle(c, 11, Color(0.95, 0.95, 0.97)); draw_circle(c, 7, Color(0.85, 0.6, 0.3))
			draw_circle(c + Vector2(17, -7), 4.5, Color(0.8, 0.25, 0.25)); draw_circle(c + Vector2(17, -7), 2.8, Color(0.25, 0.13, 0.06))
		"desk":
			draw_rect(r.grow(-6), light)
			var s = c + Vector2(0, -6)
			draw_rect(Rect2(s - Vector2(18, 9), Vector2(36, 12)), INK)
			draw_rect(Rect2(s - Vector2(15, 7), Vector2(30, 8)), Color(0.3, 0.75, 0.95))
			draw_rect(Rect2(s + Vector2(-14, 7), Vector2(28, 8)), Color(0.2, 0.2, 0.23))
			draw_rect(Rect2(p + Vector2(11, 12), Vector2(15, 20)), Color(0.93, 0.92, 0.86))
			for k in range(3): draw_line(p + Vector2(14, 17 + k * 4), p + Vector2(23, 17 + k * 4), Color(0.4, 0.4, 0.45), 1.0)
			draw_circle(Vector2(r.end.x - 16, p.y + 16), 7, Color(0.2, 0.55, 0.3)) # лампа
			draw_circle(Vector2(r.end.x - 16, p.y + 16), 3, Color(1.0, 0.95, 0.6))
		"plant":
			draw_rect(r, Color(0.45, 0.24, 0.13)); draw_circle(c, 15, Color(0.2, 0.12, 0.07))
			for a in range(8):
				var d = Vector2.from_angle(a * TAU / 8.0)
				draw_colored_polygon(PackedVector2Array([c, c + d.rotated(0.3) * 14, c + d * 25, c + d.rotated(-0.3) * 14]), col.lightened(0.12 if a % 2 == 0 else 0.0))
		"safe":
			draw_rect(r.grow(-6), dark); draw_rect(r.grow(-6), light, false, 2.0)
			draw_circle(c, 13, Color(0.75, 0.77, 0.8)); draw_circle(c, 5, Color(1.0, 0.8, 0.2))
			for a in range(4): draw_line(c, c + Vector2.from_angle(a * PI / 2.0 + 0.4) * 16, INK, 2.5)
		"bath":
			draw_rect(r.grow(-7), Color(0.75, 0.85, 0.9)); draw_rect(r.grow(-11), Color(0.42, 0.72, 0.92))
			for k in range(6): draw_circle(p + Vector2(22 + k * 14, 24 + (k * 11) % 18), 4 + k % 3, Color(1, 1, 1, 0.75))
			draw_circle(Vector2(r.end.x - 9, c.y), 4, Color(0.7, 0.72, 0.76))
		"toilet":
			draw_rect(Rect2(p + Vector2(4, 3), Vector2(r.size.x - 8, 13)), Color(0.85, 0.87, 0.92))
			draw_circle(c + Vector2(0, 7), 15, INK); draw_circle(c + Vector2(0, 7), 13.5, Color.WHITE); draw_circle(c + Vector2(0, 7), 8.5, Color(0.5, 0.75, 0.88))
		"sink":
			draw_circle(c, 15, Color(0.7, 0.74, 0.8)); draw_circle(c, 12, Color(0.55, 0.75, 0.86)); draw_circle(c, 2.5, INK)
			draw_line(Vector2(c.x, r.end.y - 3), Vector2(c.x, c.y + 7), Color(0.6, 0.62, 0.66), 4.0)
		"pillar":
			draw_rect(r.grow(-6), light); draw_rect(r.grow(-12), col)
			draw_line(p, p + Vector2(12, 12), dark, 2.0); draw_line(r.end, r.end - Vector2(12, 12), dark, 2.0)
		"speaker":
			for k in range(2):
				var s = Vector2(c.x, p.y + r.size.y * (0.28 + k * 0.44))
				draw_circle(s, 13, INK); draw_circle(s, 10, Color(0.3, 0.3, 0.34)); draw_circle(s, 4, Color(0.95, 0.2, 0.6))
		"bar":
			draw_rect(r.grow(-5), light)
			for k in range(int(r.size.x / 17.0) - 1):
				var b = p + Vector2(15 + k * 17, 15)
				draw_circle(b, 5, [Color(0.2, 0.65, 0.35), Color(0.75, 0.35, 0.12), Color(0.3, 0.55, 0.9), Color(0.85, 0.8, 0.5)][k % 4])
				draw_circle(b, 2, Color(1, 1, 1, 0.7))
			draw_line(Vector2(p.x, r.end.y - 6), Vector2(r.end.x, r.end.y - 6), Color(0.95, 0.2, 0.6), 3.0)
		"slots":
			for k in range(int(r.size.x / 40.0)):
				var s = Rect2(p + Vector2(4 + k * 40, 5), Vector2(32, r.size.y - 10))
				draw_rect(s, Color(0.7, 0.1, 0.15)); draw_rect(s, Color(1.0, 0.82, 0.2), false, 2.0)
				draw_rect(Rect2(s.position + Vector2(5, 7), Vector2(22, 12)), Color.WHITE)
				for d in range(3): draw_rect(Rect2(s.position + Vector2(6 + d * 7, 9), Vector2(5, 8)), [Color(0.9, 0.2, 0.2), Color(0.2, 0.6, 0.3), Color(0.9, 0.7, 0.1)][(d + k) % 3])
		"roulette":
			draw_rect(r.grow(-6), Color(0.08, 0.42, 0.2)); draw_rect(r.grow(-6), Color(0.9, 0.75, 0.3), false, 2.0)
			var w = p + Vector2(38, r.size.y * 0.5)
			draw_circle(w, 25, Color(0.4, 0.22, 0.1))
			for a in range(16): draw_line(w, w + Vector2.from_angle(a * TAU / 16.0) * 21, Color(0.8, 0.1, 0.12) if a % 2 == 0 else INK, 6.0)
			draw_circle(w, 9, Color(0.9, 0.75, 0.3))
			for k in range(10): draw_rect(Rect2(p + Vector2(74 + (k % 5) * 14, 18 + int(k / 5.0) * 22), Vector2(12, 18)), Color(0.75, 0.1, 0.12) if k % 2 == 0 else INK)
		"bench":
			draw_rect(r.grow(-4), light)
			draw_line(p + Vector2(14, 14), p + Vector2(40, 24), Color(0.7, 0.72, 0.76), 5.0); draw_circle(p + Vector2(14, 14), 6, Color(0.7, 0.72, 0.76))
			draw_rect(Rect2(p + Vector2(54, 10), Vector2(26, 16)), Color(0.8, 0.15, 0.15)); draw_rect(Rect2(p + Vector2(62, 6), Vector2(10, 5)), INK)
			draw_line(p + Vector2(92, 26), p + Vector2(112, 12), Color(0.95, 0.75, 0.15), 5.0)
		"tires":
			for o in [Vector2(-12, -10), Vector2(12, -8), Vector2(0, 11)]:
				draw_circle(c + o, 16, INK); draw_circle(c + o, 13, Color(0.17, 0.17, 0.19)); draw_circle(c + o, 6, col)
