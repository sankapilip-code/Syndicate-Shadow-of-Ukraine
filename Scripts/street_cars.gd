extends RefCounted
# Припарковані машини на вулиці, вигляд зверху. Ніс дивиться праворуч, центр у нулі.
# Малюються один раз у текстуру карти, тому деталей може бути багато.

const INK = Color(0.04, 0.04, 0.06)
const HALF = Vector2(80, 34)
const KINDS = ["sedan", "taxi", "police", "van", "pickup", "muscle", "wreck", "sport"]
const COLORS = [Color(0.58, 0.12, 0.13), Color(0.14, 0.3, 0.52), Color(0.16, 0.36, 0.24), Color(0.5, 0.52, 0.56), Color(0.62, 0.42, 0.16), Color(0.3, 0.2, 0.42), Color(0.8, 0.79, 0.74), Color(0.13, 0.14, 0.18)]
# Кабіна: зад заднього скла, початок даху, кінець даху, перед лобового скла
const CABS = {
	"sedan": [-50, -36, 6, 26], "taxi": [-50, -36, 6, 26], "police": [-50, -36, 6, 26], "wreck": [-50, -36, 6, 26],
	"van": [-76, -74, 26, 44], "pickup": [-20, -14, 14, 32], "muscle": [-48, -30, -2, 18], "sport": [-44, -26, 2, 26]
}

# Місця біля дороги й біля входу. Для кожного рівня свій набір, однаковий при повторі
static func layout(level: int) -> Array:
	var rng = RandomNumberGenerator.new()
	rng.seed = level * 6151
	var kinds = KINDS.duplicate()
	for i in range(kinds.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var tmp = kinds[i]; kinds[i] = kinds[j]; kinds[j] = tmp
	var out = []
	var spots = [[-628, 178, -PI / 2], [-634, -232, PI / 2], [-1090, 388, 0.0], [-1290, 580, PI], [-800, 582, 0.0]]
	for i in range(spots.size()):
		out.append({"pos": Vector2(spots[i][0], spots[i][1]), "rot": spots[i][2] + rng.randf_range(-0.035, 0.035), "kind": kinds[i], "col": COLORS[rng.randi() % COLORS.size()]})
	return out

static func box(car: Dictionary) -> Rect2:
	var h = HALF if absf(cos(car["rot"])) > 0.5 else Vector2(HALF.y, HALF.x)
	return Rect2(car["pos"] - h, h * 2.0)

# Заокруглений контур кузова
static func hull(grow: float, sharp: float) -> PackedVector2Array:
	var pts = PackedVector2Array()
	var h = HALF + Vector2(grow, grow)
	for i in range(44):
		var a = TAU * i / 44.0
		var p = Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.32) * h.x, signf(sin(a)) * pow(absf(sin(a)), 0.4) * h.y)
		var front = clampf((p.x - h.x * 0.45) / (h.x * 0.55), 0.0, 1.0)
		var rear = clampf((-p.x - h.x * 0.7) / (h.x * 0.3), 0.0, 1.0)
		p.y *= 1.0 - sharp * front * front - 0.06 * rear
		pts.append(p)
	return pts

static func ring(v: CanvasItem, pts: PackedVector2Array, col: Color, w: float):
	v.draw_polyline(pts + PackedVector2Array([pts[0]]), col, w, true)

static func quad(v: CanvasItem, a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color, edge: float = 1.6):
	var pts = PackedVector2Array([a, b, c, d])
	v.draw_colored_polygon(pts, col)
	if edge > 0.0: ring(v, pts, INK, edge)

static func draw(v: CanvasItem, car: Dictionary, rng: RandomNumberGenerator, snow: bool):
	var kind: String = car["kind"]
	var col: Color = car["col"]
	match kind:
		"taxi": col = Color(0.96, 0.72, 0.1)
		"police": col = Color(0.92, 0.93, 0.96)
		"wreck": col = Color(0.42, 0.33, 0.27)
		"van": col = col.lerp(Color(0.85, 0.85, 0.82), 0.55)
	var wreck = kind == "wreck"
	var sharp = 0.3 if kind == "sport" else (0.06 if kind in ["van", "pickup"] else 0.15)
	var body = hull(0, sharp)
	# Тінь падає в один бік, хоч як повернута машина
	v.draw_set_transform(car["pos"] + Vector2(8, 10), car["rot"])
	v.draw_colored_polygon(hull(2, sharp), Color(0, 0, 0, 0.38))
	v.draw_set_transform(car["pos"], car["rot"])
	if wreck: # масло й уламки скла під машиною
		for p in [[Vector2(50, 30), 17], [Vector2(66, 40), 9], [Vector2(34, 40), 8]]: v.draw_circle(p[0], p[1], Color(0.03, 0.03, 0.05, 0.75))
	elif not snow: v.draw_circle(Vector2(44, 6), 30, Color(0.02, 0.02, 0.03, 0.4))
	draw_wheels(v, wreck)
	# Кузов: від темних країв до світлої середини, ніби блищить метал
	v.draw_colored_polygon(body, col.darkened(0.42))
	for i in range(5): v.draw_colored_polygon(hull(-2.5 - i * 3.0, sharp), col.darkened(0.3 - i * 0.08))
	draw_panels(v, kind, col)
	draw_paint(v, kind, col, rng)
	draw_cabin(v, kind, col, rng)
	draw_lights(v, kind, sharp)
	ring(v, body, INK, 2.8)
	# Дзеркала
	for s in [-1.0, 1.0]:
		if wreck and s > 0: continue
		var mx = float(CABS[kind][3]) - 9.0
		v.draw_line(Vector2(mx, s * 31), Vector2(mx - 2, s * 38), INK, 5.0)
		v.draw_circle(Vector2(mx - 2, s * 38.5), 4.8, INK)
		v.draw_circle(Vector2(mx - 2, s * 38.5), 3.2, col.lightened(0.1))
	draw_extras(v, kind, col, rng)
	draw_dirt(v, rng, wreck, snow)
	v.draw_set_transform(Vector2.ZERO)

static func draw_wheels(v: CanvasItem, wreck: bool):
	for x in [-51.0, 49.0]:
		for s in [-1.0, 1.0]:
			var c = Vector2(x, s * 32.0)
			if wreck and x > 0 and s < 0: # колеса немає, стоїть на цеглі
				for k in range(3): v.draw_rect(Rect2(c + Vector2(-12 + k * 8, -6), Vector2(7, 11)), Color(0.6, 0.26, 0.17))
				continue
			v.draw_rect(Rect2(c - Vector2(16, 7), Vector2(32, 14)), INK)
			v.draw_rect(Rect2(c - Vector2(14.5, 5.5), Vector2(29, 11)), Color(0.15, 0.15, 0.17))
			for k in range(8): v.draw_line(c + Vector2(-13 + k * 3.7, -5), c + Vector2(-11 + k * 3.7, 5), Color(0.27, 0.27, 0.3), 1.2)

# Стики кузова, капот, багажник, ручки
static func draw_panels(v: CanvasItem, kind: String, col: Color):
	var cab = CABS[kind]
	var seam = col.darkened(0.55)
	var shine = col.lightened(0.38)
	for s in [-1.0, 1.0]:
		v.draw_line(Vector2(-70, s * 29), Vector2(58, s * 29), seam, 1.2)
		v.draw_line(Vector2(-66, s * 27.4), Vector2(54, s * 27.4), Color(shine, 0.55), 1.2)
		var doors = [cab[1] + 2, (cab[1] + cab[2]) / 2.0, cab[2] + 5] if kind in ["sedan", "taxi", "police", "wreck"] else [cab[2] - 26, cab[2] + 5]
		for x in doors: v.draw_line(Vector2(x, s * 33), Vector2(x, s * 26), seam, 1.6)
		for i in range(doors.size() - 1):
			v.draw_line(Vector2(doors[i] + 4, s * 31), Vector2(doors[i] + 11, s * 31), INK, 2.8)
			v.draw_line(Vector2(doors[i] + 4.6, s * 31), Vector2(doors[i] + 10.4, s * 31), Color(0.75, 0.78, 0.84), 1.3)
	# Капот
	var h0 = cab[3] + 4.0
	v.draw_polyline(PackedVector2Array([Vector2(h0, -25), Vector2(68, -20), Vector2(70, 0), Vector2(68, 20), Vector2(h0, 25)]), seam, 1.5)
	for s in [-1.0, 1.0]:
		v.draw_line(Vector2(h0 + 3, s * 13), Vector2(66, s * 9), Color(shine, 0.8), 1.6)
		v.draw_line(Vector2(h0 + 3, s * 14.6), Vector2(66, s * 10.6), seam, 1.3)
	for i in range(4): v.draw_line(Vector2(h0 + 2.5, -9 + i * 6), Vector2(h0 + 2.5, -5 + i * 6), INK, 1.5) # повітрозабірник
	if kind != "van" and kind != "pickup":
		v.draw_polyline(PackedVector2Array([Vector2(cab[0] - 4, -24), Vector2(-74, -23), Vector2(-74, 23), Vector2(cab[0] - 4, 24)]), seam, 1.5)
		v.draw_line(Vector2(-70, -9), Vector2(-70, 9), Color(0.75, 0.78, 0.84), 1.8)

static func draw_paint(v: CanvasItem, kind: String, col: Color, rng: RandomNumberGenerator):
	match kind:
		"taxi":
			for s in [-1.0, 1.0]:
				for i in range(22):
					v.draw_rect(Rect2(-60 + i * 5, s * 24.5 - 2.5 + (i % 2) * 2.5, 5, 2.5), INK)
		"police":
			for s in [-1.0, 1.0]:
				quad(v, Vector2(-66, s * 21), Vector2(62, s * 21), Vector2(56, s * 28), Vector2(-66, s * 28), Color(0.1, 0.25, 0.65), 0.0)
				v.draw_line(Vector2(-66, s * 24.5), Vector2(58, s * 24.5), Color(1.0, 0.85, 0.2), 1.8)
		"muscle":
			for s in [-6.0, 6.0]: v.draw_rect(Rect2(-76, s - 3.5, 153, 7), Color(0.95, 0.95, 0.92) if col.v < 0.75 else INK)
		"sport":
			quad(v, Vector2(26, -5), Vector2(78, -2), Vector2(78, 2), Vector2(26, 5), GOLD_COL, 0.0)
			quad(v, Vector2(-76, -5), Vector2(-44, -5), Vector2(-44, 5), Vector2(-76, 5), GOLD_COL, 0.0)
		"wreck":
			for i in range(26): # іржа з рваними краями
				var p = Vector2(rng.randf_range(-70, 68), rng.randf_range(-27, 27))
				var r = rng.randf_range(2.5, 8.0)
				v.draw_circle(p, r, Color(0.5, 0.24, 0.1, 0.85))
				v.draw_circle(p + Vector2(1, 1), r * 0.6, Color(0.66, 0.35, 0.14, 0.8))
				v.draw_circle(p - Vector2(1, 1), r * 0.28, Color(0.2, 0.1, 0.07))

const GOLD_COL = Color(1.0, 0.8, 0.22)

static func draw_cabin(v: CanvasItem, kind: String, col: Color, rng: RandomNumberGenerator):
	var c = CABS[kind]
	var glass = Color(0.13, 0.2, 0.27)
	var wide = 25.0
	var roof = 21.0
	v.draw_colored_polygon(PackedVector2Array([Vector2(c[0], -wide), Vector2(c[3], -wide), Vector2(c[3] + 4, 0), Vector2(c[3], wide), Vector2(c[0], wide)]), INK)
	# Салон видно крізь скло: сидіння, кермо, панель
	quad(v, Vector2(c[2], -roof), Vector2(c[3] - 1.5, -wide + 2.5), Vector2(c[3] - 1.5, wide - 2.5), Vector2(c[2], roof), glass, 0.0)
	v.draw_rect(Rect2(c[3] - 7, -19, 4, 38), Color(0.07, 0.08, 0.1))
	v.draw_arc(Vector2(c[2] + (c[3] - c[2]) * 0.45, -11), 5.0, 0, TAU, 16, Color(0.4, 0.42, 0.47), 1.7)
	for y in [-11.0, 11.0]: v.draw_rect(Rect2(c[2] - 1, y - 6, 5, 12), Color(0.36, 0.25, 0.2))
	# Відблиски на лобовому склі
	quad(v, Vector2(c[2] + 3, 2), Vector2(c[3] - 3, -4), Vector2(c[3] - 3, 3), Vector2(c[2] + 3, 9), Color(0.7, 0.88, 1.0, 0.3), 0.0)
	quad(v, Vector2(c[2] + 3, 12), Vector2(c[3] - 3, 6), Vector2(c[3] - 3, 8.5), Vector2(c[2] + 3, 14.5), Color(0.7, 0.88, 1.0, 0.3), 0.0)
	for y in [-16.0, 4.0]: v.draw_line(Vector2(c[3] - 1, y), Vector2(c[2] + 5, y + 11), INK, 1.5) # двірники
	if c[1] - c[0] > 3: # заднє скло з нитками обігріву
		quad(v, Vector2(c[0] + 1.5, -wide + 3), Vector2(c[1], -roof), Vector2(c[1], roof), Vector2(c[0] + 1.5, wide - 3), glass.darkened(0.15), 0.0)
		for i in range(3): v.draw_line(Vector2(c[0] + 4 + i * 3.4, -18), Vector2(c[0] + 4 + i * 3.4, 18), Color(0.55, 0.35, 0.25, 0.6), 0.8)
	for s in [-1.0, 1.0]: # бічні вікна
		v.draw_line(Vector2(c[1] + 2, s * 23), Vector2(c[2] - 1, s * 23), Color(0.3, 0.43, 0.52), 2.6)
		v.draw_line(Vector2((c[1] + c[2]) / 2.0, s * 25), Vector2((c[1] + c[2]) / 2.0, s * 20), INK, 2.4)
	var r = Rect2(c[1], -roof, c[2] - c[1], roof * 2.0)
	v.draw_rect(r, col.darkened(0.12))
	for i in range(4): v.draw_rect(r.grow(-2.5 - i * 2.5), col.lightened(0.02 + i * 0.045))
	v.draw_line(r.position + Vector2(4, 4), Vector2(r.end.x - 4, r.position.y + 4), Color(1, 1, 1, 0.4), 2.0)
	v.draw_rect(r, INK, false, 1.6)
	if kind == "wreck": # розбите лобове скло
		var hit = Vector2(c[2] + 10, 8)
		v.draw_circle(hit, 3.2, Color(0.02, 0.02, 0.03))
		for i in range(9):
			var d = Vector2.from_angle(i * TAU / 9.0 + rng.randf() * 0.4)
			v.draw_line(hit + d * 3, hit + d * rng.randf_range(6, 9), Color(0.85, 0.95, 1.0, 0.85), 0.9)
		v.draw_arc(hit, 5.6, 0, TAU, 9, Color(0.85, 0.95, 1.0, 0.7), 0.8)

static func draw_lights(v: CanvasItem, kind: String, sharp: float):
	var fy = 34.0 * (1.0 - sharp) - 8.0
	# Решітка радіатора, бампери й номери
	v.draw_rect(Rect2(74, -fy + 6, 5, fy * 2 - 12), Color(0.09, 0.09, 0.11))
	for i in range(int((fy * 2 - 14) / 4)): v.draw_line(Vector2(74.5, -fy + 8.5 + i * 4), Vector2(78.5, -fy + 8.5 + i * 4), Color(0.6, 0.63, 0.7), 1.1)
	for x in [78.0, -80.0]:
		v.draw_rect(Rect2(x, -8, 3, 16), INK)
		v.draw_rect(Rect2(x + 0.6, -7, 2, 14), Color(0.95, 0.95, 0.95))
		v.draw_rect(Rect2(x + 0.6, -7, 2, 2.5), Color(0.15, 0.35, 0.8))
	for s in [-1.0, 1.0]:
		var c = Vector2(71, s * fy)
		var dead = kind == "wreck" and s > 0
		v.draw_circle(c, 6.4, INK)
		v.draw_circle(c, 5.0, Color(0.25, 0.25, 0.27) if dead else Color(0.93, 0.92, 0.78))
		if not dead:
			v.draw_arc(c, 3.2, 0, TAU, 12, Color(0.65, 0.68, 0.72), 1.1)
			v.draw_circle(c + Vector2(1.2, -1.4), 1.7, Color.WHITE)
		v.draw_rect(Rect2(60, s * (fy + 3.5) - 1.8, 7, 3.6), Color(1.0, 0.55, 0.1)) # поворотник
		v.draw_rect(Rect2(-78, s * 21 - 7, 6, 14), INK)
		v.draw_rect(Rect2(-77, s * 21 - 6, 4, 12), Color(0.75, 0.08, 0.08))
		v.draw_rect(Rect2(-77, s * 21 - 1.5, 4, 3), Color(1.0, 0.85, 0.75))
		v.draw_line(Vector2(-76.6, s * 21 - 5), Vector2(-76.6, s * 21 + 5), Color(1.0, 0.5, 0.45), 1.0)

static func draw_extras(v: CanvasItem, kind: String, col: Color, rng: RandomNumberGenerator):
	var font = ThemeDB.fallback_font
	match kind:
		"taxi":
			v.draw_rect(Rect2(-24, -15, 14, 30), INK)
			v.draw_rect(Rect2(-22.5, -13.5, 11, 27), Color(1.0, 0.95, 0.65))
			for i in range(6): v.draw_rect(Rect2(-22.5 + (i % 2) * 5.5, -13.5 + i * 4.5, 5.5, 4.5), INK)
		"police":
			v.draw_rect(Rect2(-20, -19, 12, 38), INK)
			for s in [-1.0, 1.0]:
				var lamp = Color(1.0, 0.15, 0.2) if s < 0 else Color(0.15, 0.45, 1.0)
				v.draw_rect(Rect2(-18.5, s * 10.5 - 7, 9, 14), lamp)
				v.draw_rect(Rect2(-17, s * 10.5 - 5, 3, 10), lamp.lightened(0.6))
				for k in range(3): v.draw_circle(Vector2(-14, s * 11), 14 + k * 7, Color(lamp, 0.06))
			v.draw_string(font, Vector2(31, 4), "102", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.1, 0.25, 0.65))
		"van":
			for i in range(7): v.draw_line(Vector2(-68 + i * 13, -18), Vector2(-68 + i * 13, 18), col.darkened(0.22), 1.6)
			for s in [-1.0, 1.0]: v.draw_line(Vector2(-72, s * 15), Vector2(20, s * 15), Color(0.3, 0.31, 0.35), 2.6) # багажник на даху
			for x in [-60, -26, 8]: v.draw_line(Vector2(x, -17), Vector2(x, 17), Color(0.3, 0.31, 0.35), 2.6)
			v.draw_rect(Rect2(-58, -12, 30, 20), INK)
			v.draw_rect(Rect2(-56.5, -10.5, 27, 17), Color(0.62, 0.43, 0.24))
			for x in [-50, -42, -35]: v.draw_line(Vector2(x, -10), Vector2(x, 6), Color(0.42, 0.28, 0.15), 1.3)
			v.draw_line(Vector2(-58, -2), Vector2(-28, -2), Color(0.85, 0.75, 0.4), 1.6)
			v.draw_circle(Vector2(-8, 2), 9.5, INK)
			v.draw_circle(Vector2(-8, 2), 8.3, Color(0.17, 0.17, 0.19))
			v.draw_circle(Vector2(-8, 2), 4.0, Color(0.6, 0.62, 0.68))
		"pickup":
			v.draw_rect(Rect2(-75, -27, 52, 54), INK)
			v.draw_rect(Rect2(-72, -24, 46, 48), Color(0.24, 0.24, 0.27))
			for i in range(8): v.draw_line(Vector2(-71, -21 + i * 6), Vector2(-27, -21 + i * 6), Color(0.33, 0.33, 0.37), 1.8)
			for k in [[-68, -21, 20], [-45, 1, 17]]:
				v.draw_rect(Rect2(k[0], k[1], k[2], k[2]), INK)
				v.draw_rect(Rect2(k[0] + 1.5, k[1] + 1.5, k[2] - 3, k[2] - 3), Color(0.66, 0.44, 0.22))
				v.draw_rect(Rect2(k[0] + 4, k[1] + 4, k[2] - 8, k[2] - 8), Color(0.5, 0.32, 0.15), false, 1.6)
				v.draw_line(Vector2(k[0] + 2, k[1] + 2), Vector2(k[0] + k[2] - 2, k[1] + k[2] - 2), Color(0.5, 0.32, 0.15), 1.8)
			for p in [Vector2(-60, 13), Vector2(-37, -14)]: # бочки
				v.draw_circle(p, 9, INK)
				v.draw_circle(p, 7.6, Color(0.18, 0.4, 0.55))
				v.draw_arc(p, 5.4, 0, TAU, 18, Color(0.4, 0.62, 0.75), 1.2)
				v.draw_circle(p + Vector2(3, -2), 1.5, INK)
		"muscle":
			v.draw_rect(Rect2(34, -9, 22, 18), INK) # повітрозабірник двигуна
			v.draw_rect(Rect2(36, -7, 18, 14), Color(0.55, 0.58, 0.64))
			for i in range(4): v.draw_line(Vector2(39 + i * 4, -6), Vector2(39 + i * 4, 6), INK, 1.4)
			v.draw_rect(Rect2(-77, -29, 7, 58), INK)
			v.draw_rect(Rect2(-75.5, -27.5, 4, 55), col.darkened(0.2))
		"sport":
			v.draw_rect(Rect2(-80, -32, 9, 64), INK) # антикрило
			v.draw_rect(Rect2(-78.5, -30.5, 6, 61), Color(0.2, 0.2, 0.24))
			v.draw_line(Vector2(-77, -29), Vector2(-77, 29), Color(0.5, 0.52, 0.58), 1.2)
			for s in [-1.0, 1.0]:
				for i in range(3): v.draw_line(Vector2(38 + i * 5, s * 15), Vector2(44 + i * 5, s * 20), INK, 2.0)
				v.draw_circle(Vector2(-82, s * 10), 3.0, Color(0.6, 0.62, 0.68))
				v.draw_circle(Vector2(-82, s * 10), 1.7, INK)
		"sedan":
			v.draw_line(Vector2(-40, 16), Vector2(-62, 19), Color(0.12, 0.12, 0.14), 1.6) # антена
			v.draw_circle(Vector2(-40, 16), 2.2, INK)
			v.draw_rect(Rect2(-22, -10, 17, 20), Color(0.1, 0.13, 0.17)) # люк
			v.draw_line(Vector2(-19, 6), Vector2(-9, -6), Color(0.7, 0.88, 1.0, 0.4), 3.0)
		"wreck":
			# Відкритий капот: видно двигун
			quad(v, Vector2(32, -21), Vector2(66, -17), Vector2(66, 17), Vector2(32, 21), Color(0.1, 0.1, 0.11))
			v.draw_rect(Rect2(39, -9, 19, 18), Color(0.36, 0.37, 0.4))
			v.draw_rect(Rect2(41, -4, 15, 8), Color(0.55, 0.2, 0.15))
			for i in range(4): v.draw_circle(Vector2(43 + i * 4, 0), 1.3, INK)
			v.draw_rect(Rect2(36, 11, 12, 7), Color(0.16, 0.16, 0.2))
			v.draw_circle(Vector2(39, 14), 1.4, Color(0.9, 0.2, 0.2))
			v.draw_circle(Vector2(45, 14), 1.4, Color(0.3, 0.5, 0.9))
			v.draw_polyline(PackedVector2Array([Vector2(45, 11), Vector2(52, 12), Vector2(58, 4), Vector2(62, 8)]), Color(0.8, 0.15, 0.12), 1.4)
			for i in range(5): # дірки від куль
				var p = Vector2(-66 + i * 9, rng.randf_range(-20, 20)) if i < 2 else Vector2(-30 + i * 6, rng.randf_range(-17, 17))
				v.draw_circle(p, 2.7, Color(0.65, 0.66, 0.7))
				v.draw_circle(p, 1.7, INK)

# Пил, подряпини, а взимку сніг на даху
static func draw_dirt(v: CanvasItem, rng: RandomNumberGenerator, wreck: bool, snow: bool):
	for i in range(70):
		var p = Vector2(rng.randf_range(-74, 72), rng.randf_range(-29, 29))
		v.draw_circle(p, rng.randf_range(0.5, 1.2), Color(0, 0, 0, 0.16) if i % 3 else Color(1, 1, 1, 0.14))
	for i in range(9 if wreck else 4):
		var p = Vector2(rng.randf_range(-66, 56), rng.randf_range(-26, 26))
		v.draw_line(p, p + Vector2(rng.randf_range(5, 13), rng.randf_range(-3, 3)), Color(0.8, 0.8, 0.82, 0.4), 0.8)
	for s in [-1.0, 1.0]: # бруд біля коліс
		for i in range(12): v.draw_circle(Vector2(-51 + (i % 2) * 100 + rng.randf_range(-19, 12), s * rng.randf_range(27, 32)), rng.randf_range(1.0, 2.8), Color(0.3, 0.23, 0.15, 0.35))
	if snow:
		for i in range(22): v.draw_circle(Vector2(rng.randf_range(-66, 12), rng.randf_range(-17, 17)), rng.randf_range(4, 9), Color(0.93, 0.96, 1.0, 0.92))
	elif not wreck and rng.randf() < 0.6: # осіннє листя
		for i in range(5):
			var p = Vector2(rng.randf_range(-60, 60), rng.randf_range(-22, 22))
			v.draw_colored_polygon(PackedVector2Array([p + Vector2(-3.4, 0), p + Vector2(0, -2), p + Vector2(3.4, 0), p + Vector2(0, 2)]), Color(0.75, 0.42, 0.1) if i % 2 else Color(0.8, 0.65, 0.15))
