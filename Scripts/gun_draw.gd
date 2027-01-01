extends RefCounted
# Уся зброя та гранати в одному місці: однаковий вигляд у руках, на підлозі, в меню та на панелі.
# Зброя лежить уздовж осі X: приклад ліворуч, дуло праворуч.

const Hero = preload("res://Scripts/hero_draw.gd")
const BLACK = Color(0.05, 0.05, 0.07)
const GUNMETAL = Color(0.2, 0.22, 0.26)
const STEEL = Color(0.5, 0.55, 0.62)
const BRIGHT = Color(0.86, 0.91, 0.97)
const WOOD = Color(0.6, 0.29, 0.1)
const WOOD_LIGHT = Color(0.82, 0.48, 0.19)
const GOLD = Color(1.0, 0.8, 0.22)

# Де у зброї дуло і де її середина (щоб малювати по центру картки чи предмета)
const TIP = {"sniper": Vector2(93, -3), "mg": Vector2(88, -3), "launcher": Vector2(74, -3), "ak47": Vector2(81, -3), "shotgun": Vector2(75, -4), "uzi": Vector2(56, -4), "pistol": Vector2(49, -5)}
const CENTER = {
	"ak47": Vector2(46, 2), "shotgun": Vector2(43, 0), "uzi": Vector2(35, 4), "pistol": Vector2(34, 1),
	"knife": Vector2(37, 0), "bat": Vector2(43, 0), "knuckles": Vector2(27, 0),
	"sniper": Vector2(50, 0), "mg": Vector2(48, 2), "launcher": Vector2(42, 0), "molotov": Vector2(40, 0)
}

# Прямокутна деталь: контур, колір і світлий верхній край
static func part(v: CanvasItem, x: float, y: float, w: float, h: float, col: Color):
	v.draw_rect(Rect2(x - 1.1, y - 1.1, w + 2.2, h + 2.2), BLACK)
	v.draw_rect(Rect2(x, y, w, h), col)
	if h >= 3.0: v.draw_rect(Rect2(x, y, w, h * 0.3), col.lightened(0.22))

static func shape(v: CanvasItem, pts: PackedVector2Array, col: Color):
	v.draw_colored_polygon(pts, col)
	v.draw_polyline(pts + PackedVector2Array([pts[0]]), BLACK, 1.3)

static func weapon(v: CanvasItem, id: String, r: float = 0.0):
	match id:
		"ak47": ak47(v, r)
		"shotgun": shotgun(v, r)
		"uzi": uzi(v, r)
		"pistol": pistol(v, r)
		"sniper": sniper(v, r)
		"mg": machine_gun(v, r)
		"launcher": launcher(v, r)
		"molotov": molotov(v, r)
		"knife": knife(v, r)
		"bat": bat(v, r)
		_: knuckles(v, r)

static func sniper(v: CanvasItem, r: float):
	var green = Color(0.27, 0.36, 0.2)
	part(v, 54 + r, -4.2, 34, 2.4, STEEL) # довгий ствол
	part(v, 87 + r, -5.2, 5, 4.4, GUNMETAL)
	v.draw_line(Vector2(89.5 + r, -5), Vector2(89.5 + r, -1), BLACK, 1.0)
	for s in [-1.0, 1.0]: v.draw_line(Vector2(66 + r, -1), Vector2(66 + s * 3.0 + r, 9), BLACK, 1.8) # сошки
	shape(v, PackedVector2Array([Vector2(9 + r, -3), Vector2(20 + r, -5), Vector2(60 + r, -5), Vector2(60 + r, 0.6), Vector2(34 + r, 2), Vector2(24 + r, 3), Vector2(13 + r, 8), Vector2(9 + r, 8)]), green)
	v.draw_line(Vector2(12 + r, -2), Vector2(58 + r, -3.4), green.lightened(0.25), 1.3)
	part(v, 13 + r, -6.4, 9, 2, green.darkened(0.2)) # щока приклада
	v.draw_line(Vector2(9.6 + r, -2), Vector2(9.6 + r, 7.4), BLACK, 2.0)
	shape(v, PackedVector2Array([Vector2(28 + r, 1), Vector2(33 + r, 1), Vector2(31 + r, 10), Vector2(26 + r, 9)]), green.darkened(0.25))
	part(v, 41 + r, 1.4, 6, 6, GUNMETAL)
	part(v, 36 + r, -6.2, 20, 3, GUNMETAL)
	v.draw_line(Vector2(37 + r, -4), Vector2(34 + r, 0.6), STEEL, 1.6) # затвор
	part(v, 35 + r, -12, 21, 3.8, Color(0.1, 0.11, 0.13)) # приціл
	part(v, 54 + r, -13, 4.4, 5.8, Color(0.1, 0.11, 0.13))
	v.draw_line(Vector2(58.4 + r, -12), Vector2(58.4 + r, -8), Color(0.35, 0.8, 1.0), 1.6)

static func machine_gun(v: CanvasItem, r: float):
	part(v, 50 + r, -4.6, 34, 3.4, STEEL)
	for i in range(6): v.draw_circle(Vector2(54 + i * 4.4 + r, -2.9), 0.9, BLACK) # кожух із дірками
	part(v, 82 + r, -5.6, 6, 5.2, GUNMETAL)
	for s in [-1.0, 1.0]: v.draw_line(Vector2(76 + r, -1), Vector2(76 + s * 3.4 + r, 10), BLACK, 2.0)
	shape(v, PackedVector2Array([Vector2(9 + r, -5), Vector2(24 + r, -5), Vector2(24 + r, 2), Vector2(9 + r, 7)]), Color(0.16, 0.17, 0.2))
	part(v, 23 + r, -8, 29, 9.6, GUNMETAL)
	part(v, 25 + r, -9.6, 18, 2.6, Color(0.27, 0.29, 0.34))
	v.draw_polyline(PackedVector2Array([Vector2(46 + r, -8), Vector2(46 + r, -12.4), Vector2(55 + r, -12.4), Vector2(55 + r, -5)]), BLACK, 2.4) # ручка
	shape(v, PackedVector2Array([Vector2(25 + r, 1), Vector2(30 + r, 1), Vector2(28.5 + r, 11), Vector2(23.5 + r, 10)]), Color(0.16, 0.17, 0.2))
	part(v, 34 + r, 4, 17, 12, Color(0.3, 0.38, 0.2)) # короб зі стрічкою
	v.draw_line(Vector2(35 + r, 10), Vector2(50 + r, 10), Color(0.18, 0.24, 0.12), 1.2)
	for i in range(5):
		v.draw_line(Vector2(36 + i * 3.0 + r, -1), Vector2(36 + i * 3.0 + r, 4), BLACK, 2.6)
		v.draw_line(Vector2(36 + i * 3.0 + r, -0.4), Vector2(36 + i * 3.0 + r, 3.4), GOLD, 1.6)

static func launcher(v: CanvasItem, r: float):
	var green = Color(0.33, 0.4, 0.22)
	shape(v, PackedVector2Array([Vector2(9 + r, -3), Vector2(26 + r, -5), Vector2(26 + r, 2), Vector2(12 + r, 7), Vector2(9 + r, 7)]), Color(0.16, 0.17, 0.2))
	part(v, 48 + r, -7.6, 23, 9.4, green)
	for i in range(3): v.draw_line(Vector2(53 + i * 5.0 + r, -7), Vector2(53 + i * 5.0 + r, 1.4), green.darkened(0.35), 1.3)
	part(v, 69 + r, -9, 4.6, 12, GUNMETAL)
	v.draw_line(Vector2(73.4 + r, -6.6), Vector2(73.4 + r, 0.8), BLACK, 2.0)
	part(v, 25 + r, -6, 10, 7, GUNMETAL)
	part(v, 34 + r, -10, 15, 14.4, GUNMETAL) # барабан
	for i in range(3): v.draw_circle(Vector2(41.5 + r, -6.4 + i * 3.8), 1.6, GOLD)
	v.draw_line(Vector2(36 + r, -9), Vector2(47 + r, -9), STEEL, 1.4)
	shape(v, PackedVector2Array([Vector2(27 + r, 1), Vector2(32 + r, 1), Vector2(30.5 + r, 11), Vector2(25.5 + r, 10)]), Color(0.16, 0.17, 0.2))
	part(v, 53 + r, 2.6, 4, 7, Color(0.16, 0.17, 0.2))
	part(v, 29 + r, -11, 2, 5, GUNMETAL)

static func molotov(v: CanvasItem, r: float):
	var glass = Color(0.2, 0.5, 0.28)
	shape(v, PackedVector2Array([Vector2(24 + r, -5), Vector2(40 + r, -5), Vector2(45 + r, -2), Vector2(51 + r, -2), Vector2(51 + r, 2), Vector2(45 + r, 2), Vector2(40 + r, 5), Vector2(24 + r, 5)]), glass)
	v.draw_rect(Rect2(25.4 + r, -1.4, 14, 5.2), Color(0.95, 0.62, 0.18, 0.85)) # бензин
	v.draw_line(Vector2(26 + r, -3.2), Vector2(39 + r, -3.2), glass.lightened(0.5), 1.3)
	v.draw_rect(Rect2(29 + r, -4.6, 7, 9.2), Color(0.92, 0.88, 0.76))
	v.draw_line(Vector2(50 + r, 0), Vector2(56 + r, -2), Color(0.85, 0.82, 0.75), 3.0)
	for f in [[57.0, 4.6, Color(0.95, 0.3, 0.08)], [58.0, 3.2, Color(1.0, 0.62, 0.15)], [58.0, 1.7, Color(1.0, 0.95, 0.6)]]: v.draw_circle(Vector2(f[0] + r, -3), f[1], f[2])

static func ak47(v: CanvasItem, r: float):
	part(v, 58 + r, -4.2, 19, 2.6, STEEL) # ствол
	part(v, 76 + r, -5, 5, 4.2, GUNMETAL) # дульне гальмо
	v.draw_line(Vector2(78.5 + r, -5), Vector2(78.5 + r, -1), BLACK, 1.0)
	part(v, 70 + r, -9, 1.6, 5, GUNMETAL) # мушка
	part(v, 45 + r, -7.6, 15, 2.4, STEEL) # газова трубка
	# Приклад
	shape(v, PackedVector2Array([Vector2(10 + r, -3), Vector2(27 + r, -5), Vector2(27 + r, 1), Vector2(12 + r, 7), Vector2(9 + r, 7)]), WOOD)
	v.draw_line(Vector2(12 + r, -0.5), Vector2(26 + r, -2.6), WOOD_LIGHT, 1.2)
	v.draw_line(Vector2(9.5 + r, -2), Vector2(9.5 + r, 6.5), GUNMETAL, 1.8)
	# Магазин із ребрами
	shape(v, PackedVector2Array([Vector2(37 + r, 1), Vector2(44 + r, 1), Vector2(46 + r, 8), Vector2(51 + r, 15), Vector2(45 + r, 18), Vector2(39.5 + r, 10)]), Color(0.78, 0.36, 0.1))
	v.draw_line(Vector2(40 + r, 6), Vector2(45 + r, 4.6), Color(0.5, 0.2, 0.06), 1.1)
	v.draw_line(Vector2(42 + r, 11), Vector2(47 + r, 9), Color(0.5, 0.2, 0.06), 1.1)
	v.draw_line(Vector2(44.5 + r, 15), Vector2(49.5 + r, 12.4), Color(0.5, 0.2, 0.06), 1.1)
	# Руків'я та спуск
	shape(v, PackedVector2Array([Vector2(28 + r, 1), Vector2(33 + r, 1), Vector2(31 + r, 11), Vector2(26 + r, 10)]), WOOD)
	v.draw_arc(Vector2(35 + r, 2), 3.0, 0, PI, 8, BLACK, 1.3)
	# Ствольна коробка
	part(v, 27 + r, -5, 19, 7, GUNMETAL)
	part(v, 28 + r, -7.4, 16, 2.6, Color(0.27, 0.29, 0.34))
	v.draw_line(Vector2(37 + r, -2.4), Vector2(44 + r, -2.4), BLACK, 1.6)
	v.draw_line(Vector2(43 + r, -3.2), Vector2(46 + r, -4.6), BRIGHT, 1.6)
	v.draw_circle(Vector2(30.5 + r, -0.6), 1.0, STEEL)
	# Цівка
	part(v, 46 + r, -4.8, 13, 6, WOOD_LIGHT)
	for i in range(3): v.draw_line(Vector2(48.5 + i * 3.6 + r, -2), Vector2(50.5 + i * 3.6 + r, -2), WOOD, 1.5)

static func shotgun(v: CanvasItem, r: float):
	part(v, 40 + r, -6.4, 35, 3, STEEL) # ствол
	part(v, 40 + r, -2.6, 29, 2.8, GUNMETAL) # трубчастий магазин
	part(v, 66 + r, -7, 3, 8, GUNMETAL)
	v.draw_circle(Vector2(73.5 + r, -7.6), 1.4, GOLD)
	shape(v, PackedVector2Array([Vector2(9 + r, -3), Vector2(25 + r, -5), Vector2(30 + r, -5), Vector2(29 + r, 2), Vector2(23 + r, 3), Vector2(12 + r, 8), Vector2(9 + r, 8)]), WOOD)
	v.draw_line(Vector2(12 + r, -0.4), Vector2(27 + r, -3), WOOD_LIGHT, 1.3)
	v.draw_line(Vector2(9.6 + r, -2), Vector2(9.6 + r, 7.5), Color(0.55, 0.12, 0.1), 2.2)
	v.draw_arc(Vector2(33 + r, 2), 3.2, 0, PI, 8, BLACK, 1.3)
	part(v, 28 + r, -6.4, 14, 8.2, GUNMETAL)
	part(v, 34 + r, -4.2, 6, 2.6, Color(0.08, 0.08, 0.1))
	# Запасні набої на боці
	for i in range(3):
		v.draw_rect(Rect2(29.5 + i * 3.2 + r, -0.6, 2.2, 4.4), Color(0.85, 0.14, 0.12))
		v.draw_rect(Rect2(29.5 + i * 3.2 + r, 2.6, 2.2, 1.4), GOLD)
	# Помпа
	part(v, 47 + r, -3.6, 15, 6.4, WOOD_LIGHT)
	for i in range(5): v.draw_line(Vector2(49.5 + i * 2.6 + r, -2.6), Vector2(49.5 + i * 2.6 + r, 2), WOOD, 1.1)

static func uzi(v: CanvasItem, r: float):
	# Складаний приклад
	v.draw_polyline(PackedVector2Array([Vector2(23 + r, -4), Vector2(12 + r, -4), Vector2(12 + r, 4), Vector2(15 + r, 4)]), BLACK, 3.6)
	v.draw_polyline(PackedVector2Array([Vector2(23 + r, -4), Vector2(12 + r, -4), Vector2(12 + r, 4), Vector2(15 + r, 4)]), STEEL, 1.6)
	part(v, 46 + r, -5.4, 4, 3.6, STEEL)
	part(v, 50 + r, -4.8, 6, 2.4, GUNMETAL)
	part(v, 32 + r, 9, 4.4, 10, STEEL) # довгий магазин
	v.draw_line(Vector2(34.2 + r, 11), Vector2(34.2 + r, 18), GOLD, 1.2)
	shape(v, PackedVector2Array([Vector2(30.5 + r, 1), Vector2(38 + r, 1), Vector2(37.6 + r, 11), Vector2(30.5 + r, 11)]), GUNMETAL)
	for i in range(3): v.draw_line(Vector2(32 + r, 4 + i * 2.4), Vector2(36.6 + r, 4 + i * 2.4), BLACK, 0.9)
	v.draw_arc(Vector2(41 + r, 2), 3.2, 0, PI, 8, BLACK, 1.3)
	part(v, 22 + r, -7, 24, 8.4, GUNMETAL)
	v.draw_line(Vector2(24 + r, -1), Vector2(44 + r, -1), Color(0.33, 0.36, 0.42), 1.2)
	part(v, 33 + r, -4.6, 7, 2.2, Color(0.08, 0.08, 0.1))
	part(v, 34 + r, -9.4, 4, 2.4, STEEL) # ручка затвора
	part(v, 24 + r, -8.8, 1.8, 2, STEEL)
	part(v, 43 + r, -8.8, 1.8, 2, STEEL)

static func pistol(v: CanvasItem, r: float):
	shape(v, PackedVector2Array([Vector2(21 + r, -1), Vector2(30 + r, -1), Vector2(28 + r, 11), Vector2(19 + r, 11)]), Color(0.14, 0.15, 0.18))
	for i in range(3): v.draw_line(Vector2(21.6 - i * 0.4 + r, 2.4 + i * 2.6), Vector2(27.6 - i * 0.4 + r, 2.4 + i * 2.6), STEEL.darkened(0.3), 1.0)
	part(v, 18.6 + r, 11, 9.6, 1.8, STEEL)
	v.draw_arc(Vector2(33 + r, 0.6), 3.4, -0.2, PI, 8, BLACK, 1.5)
	v.draw_line(Vector2(32 + r, 0), Vector2(31.4 + r, 2.8), STEEL, 1.3)
	part(v, 21 + r, -3, 24, 3, GUNMETAL) # рамка
	part(v, 20 + r, -8, 26, 5, STEEL) # затвор
	for i in range(4): v.draw_line(Vector2(22 + i * 1.8 + r, -7.2), Vector2(22 + i * 1.8 + r, -3.8), GUNMETAL, 0.9)
	part(v, 33 + r, -7.4, 5, 2, Color(0.08, 0.08, 0.1)) # вікно гільзи
	part(v, 46 + r, -7, 2.8, 2.8, GUNMETAL)
	v.draw_rect(Rect2(21 + r, -10, 2.4, 2), BLACK)
	v.draw_rect(Rect2(43 + r, -9.8, 1.8, 1.8), Color(1.0, 0.35, 0.2))
	v.draw_line(Vector2(19.6 + r, -5), Vector2(17.4 + r, -7.4), BLACK, 2.0) # курок

static func knife(v: CanvasItem, r: float):
	shape(v, PackedVector2Array([Vector2(33 + r, -3.4), Vector2(47 + r, -3.4), Vector2(56 + r, 0.6), Vector2(47 + r, 3.4), Vector2(33 + r, 3.4)]), BRIGHT)
	v.draw_colored_polygon(PackedVector2Array([Vector2(33 + r, 0.8), Vector2(54 + r, 0.8), Vector2(47 + r, 3.0), Vector2(33 + r, 3.0)]), STEEL)
	v.draw_line(Vector2(35 + r, -1.2), Vector2(46 + r, -1.2), Color(0.62, 0.68, 0.75), 1.1)
	for i in range(3): v.draw_line(Vector2(35 + i * 2.4 + r, -3.4), Vector2(36 + i * 2.4 + r, -2), BLACK, 0.9) # зубці
	part(v, 30.4 + r, -5, 2.6, 10, GOLD.darkened(0.25))
	part(v, 19 + r, -2.8, 11, 5.6, Color(0.5, 0.1, 0.1))
	for i in range(3): v.draw_circle(Vector2(21.4 + i * 3.4 + r, 0), 0.9, GOLD)

static func bat(v: CanvasItem, r: float):
	shape(v, PackedVector2Array([Vector2(18 + r, -1.8), Vector2(34 + r, -2.4), Vector2(50 + r, -5), Vector2(64 + r, -5.8), Vector2(68 + r, -3.6), Vector2(68 + r, 3.6), Vector2(64 + r, 5.8), Vector2(50 + r, 5), Vector2(34 + r, 2.4), Vector2(18 + r, 1.8)]), WOOD_LIGHT)
	v.draw_line(Vector2(37 + r, -1.4), Vector2(65 + r, -3.2), Color(0.97, 0.72, 0.4), 1.6)
	v.draw_line(Vector2(42 + r, 1.8), Vector2(66 + r, 2.6), WOOD, 1.1)
	for i in range(5): v.draw_line(Vector2(19.6 + i * 2.6 + r, -2), Vector2(21 + i * 2.6 + r, 2), GUNMETAL, 1.8) # обмотка
	part(v, 15.6 + r, -3, 2.4, 6, WOOD)
	v.draw_line(Vector2(48 + r, -4.6), Vector2(48 + r, 4.6), Color(0.75, 0.12, 0.12), 2.0)
	for p in [Vector2(56, -5), Vector2(61, 5.2), Vector2(65, -5)]: # цвяхи
		v.draw_line(p + Vector2(r, 0), p + Vector2(r + 1.5, signf(p.y) * 3.8), BRIGHT, 1.3)

static func knuckles(v: CanvasItem, r: float):
	part(v, 22 + r, -7, 3.4, 14, GOLD.darkened(0.3))
	for i in range(4):
		var c = Vector2(29 + r, -6 + i * 4.0)
		v.draw_circle(c, 3.3, BLACK)
		v.draw_circle(c, 2.4, GOLD)
		v.draw_circle(c + Vector2(0.9, -0.7), 0.9, Color(1.0, 0.96, 0.7))

# Рукави й кисті. Малюються після зброї, щоб пальці були зверху
static func hands(v: CanvasItem, id: String, sleeve: Color, skin: Color, r: float = 0.0):
	var grip = Vector2(25 + r, 4)
	match id:
		"ak47": grip = Vector2(29 + r, 5)
		"shotgun": grip = Vector2(25 + r, 2)
		"uzi": grip = Vector2(33.5 + r, 6)
		"sniper": grip = Vector2(30 + r, 5)
		"mg": grip = Vector2(27 + r, 6)
		"launcher": grip = Vector2(29 + r, 6)
		"molotov": grip = Vector2(30 + r, 1)
		"knife": grip = Vector2(24 + r, 0)
		"bat": grip = Vector2(24 + r, 0)
		"knuckles", "fists": grip = Vector2(23 + r, 0)
	var front = {"sniper": Vector2(53 + r, 2), "mg": Vector2(58 + r, 2), "launcher": Vector2(55 + r, 5), "ak47": Vector2(52 + r, 2), "shotgun": Vector2(54 + r, 3)}
	if front.has(id):
		Hero.capsule(v, Vector2(9, 5), front[id] - Vector2(6, -2), 2.6, sleeve.darkened(0.18))
		fist(v, front[id], skin)
	Hero.capsule(v, Vector2(6, 1), grip - Vector2(5, 0), 3.0, sleeve)
	v.draw_line(grip + Vector2(-4.4, -3), grip + Vector2(-4.4, 3), sleeve.darkened(0.35), 1.8)
	fist(v, grip, skin)

static func fist(v: CanvasItem, pos: Vector2, skin: Color):
	v.draw_circle(pos, 4.3, BLACK)
	v.draw_circle(pos, 3.2, skin)
	v.draw_line(pos + Vector2(0.6, -1.4), pos + Vector2(2.8, -1.4), skin.darkened(0.35), 0.9)
	v.draw_line(pos + Vector2(0.6, 0.6), pos + Vector2(2.8, 0.6), skin.darkened(0.35), 0.9)

# Спалах пострілу
static func flash(v: CanvasItem, id: String, r: float = 0.0):
	if not TIP.has(id): return
	var tip: Vector2 = TIP[id] + Vector2(r, 0)
	var big = 1.4 if id == "shotgun" else 1.0
	v.draw_circle(tip + Vector2(4, 0), 15.0 * big, Color(1.0, 0.65, 0.15, 0.22))
	v.draw_colored_polygon(PackedVector2Array([
		tip + Vector2(0, -3), tip + Vector2(7, -9) * big, tip + Vector2(8, -3) * big, tip + Vector2(20, 0) * big,
		tip + Vector2(8, 3) * big, tip + Vector2(7, 9) * big, tip + Vector2(0, 3)]), Color(1.0, 0.78, 0.2, 0.95))
	v.draw_circle(tip + Vector2(4, 0), 3.6 * big, Color(1.0, 0.98, 0.85))

# Гранати: "frag" - осколкова у ворогів, "flash" - світлошумова у Давіда. lit - блимає перед вибухом
static func grenade(v: CanvasItem, kind: String, lit: bool = false):
	if kind == "frag":
		var body = Color(0.27, 0.36, 0.17)
		v.draw_circle(Vector2(0, 1), 8.2, BLACK)
		v.draw_circle(Vector2(0, 1), 7.0, body)
		v.draw_arc(Vector2(0, 1), 5.6, PI * 1.05, PI * 1.6, 8, body.lightened(0.35), 1.6)
		for i in [-3.2, 0.0, 3.2]:
			v.draw_line(Vector2(i, -4.6), Vector2(i, 6.8), body.darkened(0.45), 1.0)
			v.draw_line(Vector2(-6, 1 + i), Vector2(6, 1 + i), body.darkened(0.45), 1.0)
	else:
		part(v, -5, -6, 10, 14, Color(0.4, 0.44, 0.48))
		v.draw_rect(Rect2(-5, -2.4, 10, 3), Color(0.25, 0.7, 1.0))
		for i in [-2.6, 0.0, 2.6]: v.draw_circle(Vector2(i, 4.4), 1.0, BLACK)
	part(v, -2.6, -10, 5.2, 3.4, STEEL) # запал
	v.draw_polyline(PackedVector2Array([Vector2(0, -10.6), Vector2(6, -9.4), Vector2(9, -2)]), BLACK, 3.2) # важіль
	v.draw_polyline(PackedVector2Array([Vector2(0, -10.6), Vector2(6, -9.4), Vector2(9, -2)]), STEEL, 1.5)
	v.draw_arc(Vector2(-6, -9), 2.8, 0, TAU, 12, GOLD, 1.3) # чека
	if lit:
		v.draw_circle(Vector2.ZERO, 13.0, Color(1.0, 0.25, 0.1, 0.35))
		v.draw_circle(Vector2(0, -8), 2.4, Color(1.0, 0.3, 0.2))
