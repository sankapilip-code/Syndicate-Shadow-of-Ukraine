extends RefCounted
# Усі машини гри: характеристики, прокачка та малюнки (збоку для гаража, зверху для дороги)

const Loc = preload("res://Scripts/loc.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const INK = Color(0.045, 0.045, 0.07)
const GOLD = Color(1.0, 0.8, 0.22)
const MAX_LVL = 5
# Машини тимчасово прибрано з гри. true повертає їзду, гараж, гонку та багажник
const ON = false

# speed - найбільша швидкість, accel - розгін, grip - керованість, hp - міцність
const LIST = [
	{"id": "zhuk", "name": ["Іржавий Жук", "Rusty Zhuk"], "body": "sedan", "price": 0, "speed": 600.0, "accel": 230.0, "grip": 260.0, "hp": 100, "col": Color(0.43, 0.25, 0.16)},
	{"id": "volyn", "name": ["Волинь", "Volyn"], "body": "hatch", "price": 300, "speed": 660.0, "accel": 270.0, "grip": 300.0, "hp": 105, "col": Color(0.2, 0.42, 0.6)},
	{"id": "taksi", "name": ["Таксі «Шеф»", "Taxi Chief"], "body": "sedan", "price": 600, "speed": 720.0, "accel": 310.0, "grip": 310.0, "hp": 115, "col": Color(0.95, 0.72, 0.1)},
	{"id": "furgon", "name": ["Фургон «Пиріжок»", "Pyrizhok Van"], "body": "van", "price": 900, "speed": 650.0, "accel": 255.0, "grip": 265.0, "hp": 185, "col": Color(0.86, 0.87, 0.84)},
	{"id": "bizon", "name": ["Пікап «Бізон»", "Bizon Pickup"], "body": "pickup", "price": 1300, "speed": 740.0, "accel": 310.0, "grip": 300.0, "hp": 170, "col": Color(0.55, 0.16, 0.12)},
	{"id": "kozak", "name": ["Джип «Козак»", "Kozak 4x4"], "body": "suv", "price": 1800, "speed": 790.0, "accel": 340.0, "grip": 330.0, "hp": 210, "col": Color(0.22, 0.32, 0.2)},
	{"id": "shershen", "name": ["Шершень V8", "Shershen V8"], "body": "muscle", "price": 2500, "speed": 910.0, "accel": 440.0, "grip": 320.0, "hp": 135, "col": Color(0.92, 0.45, 0.08)},
	{"id": "strila", "name": ["Стріла RS", "Strila RS"], "body": "sport", "price": 3500, "speed": 990.0, "accel": 490.0, "grip": 410.0, "hp": 115, "col": Color(0.78, 0.07, 0.14)},
	{"id": "tryzub", "name": ["Тризуб GT", "Tryzub GT"], "body": "sport", "price": 5500, "speed": 1090.0, "accel": 570.0, "grip": 450.0, "hp": 140, "col": Color(0.08, 0.3, 0.75)},
	{"id": "zoloto", "name": ["Золотий Вихор", "Golden Vykhor"], "body": "hyper", "price": 9000, "speed": 1210.0, "accel": 650.0, "grip": 490.0, "hp": 165, "col": Color(0.98, 0.78, 0.2)}
]
const PARTS = ["engine", "turbo", "tires", "armor", "nitro", "gun"]
# Перший колір - заводський
const PAINTS = [Color.TRANSPARENT, Color(0.12, 0.13, 0.17), Color(0.9, 0.91, 0.94), Color(0.78, 0.07, 0.14), Color(0.1, 0.35, 0.85), Color(0.1, 0.6, 0.3), Color(0.5, 0.15, 0.75), Color(0.95, 0.35, 0.65), Color(0.1, 0.75, 0.8)]

static func index(id: String) -> int:
	for i in range(LIST.size()):
		if LIST[i]["id"] == id: return i
	return 0

static func car_name(id: String) -> String:
	return LIST[index(id)]["name"][0 if Loc.lang == "ua" else 1]

static func new_conf() -> Dictionary:
	return {"engine": 0, "turbo": 0, "tires": 0, "armor": 0, "nitro": 0, "gun": 0, "paint": 0}

# Збереження зі старих версій: один лічильник тюнінгу перетворюємо на куплені машини
static func from_old_level(level: int) -> Dictionary:
	var cars = {}
	for i in range(clampi(level, 0, 5) + 1): cars[LIST[i]["id"]] = new_conf()
	if level >= 5: cars["zoloto"] = new_conf()
	return cars

static func part_price(id: String, part_lvl: int) -> int:
	return int((50 + LIST[index(id)]["price"] * 0.05) * (part_lvl + 1) / 10.0) * 10

static func stats(id: String, conf: Dictionary) -> Dictionary:
	var c = LIST[index(id)]
	return {
		"speed": c["speed"] * (1.0 + 0.05 * conf.get("engine", 0)),
		"accel": c["accel"] * (1.0 + 0.12 * conf.get("turbo", 0)),
		"grip": c["grip"] * (1.0 + 0.07 * conf.get("tires", 0)),
		"slide": 3.6 + c["grip"] / 160.0 + 0.7 * conf.get("tires", 0),
		"hp": int(c["hp"] * (1.0 + 0.18 * conf.get("armor", 0))),
		"nitro": 100.0 + 25.0 * conf.get("nitro", 0),
		"damage": 12 + 5 * conf.get("gun", 0),
		"rate": 0.2 - 0.018 * conf.get("gun", 0)
	}

static func paint(id: String, conf: Dictionary) -> Color:
	var i = clampi(conf.get("paint", 0), 0, PAINTS.size() - 1)
	return LIST[index(id)]["col"] if i == 0 else PAINTS[i]

static func moved(pts: Array, o: Vector2) -> PackedVector2Array:
	var out = PackedVector2Array()
	for p in pts: out.append(p + o)
	return out

# --- Вигляд збоку. o - лівий нижній кут, довжина близько 286 ---
const HULLS = {
	"sedan": [Vector2(0, -14), Vector2(1, -44), Vector2(12, -52), Vector2(62, -56), Vector2(100, -86), Vector2(172, -86), Vector2(212, -56), Vector2(266, -46), Vector2(284, -34), Vector2(286, -14)],
	"hatch": [Vector2(6, -14), Vector2(4, -48), Vector2(14, -62), Vector2(40, -92), Vector2(162, -92), Vector2(202, -58), Vector2(262, -48), Vector2(280, -34), Vector2(282, -14)],
	"van": [Vector2(0, -14), Vector2(0, -98), Vector2(10, -108), Vector2(190, -108), Vector2(232, -62), Vector2(274, -52), Vector2(286, -36), Vector2(286, -14)],
	"pickup": [Vector2(0, -16), Vector2(0, -54), Vector2(112, -54), Vector2(124, -94), Vector2(186, -94), Vector2(214, -60), Vector2(270, -54), Vector2(284, -42), Vector2(286, -16)],
	"suv": [Vector2(0, -18), Vector2(0, -62), Vector2(12, -98), Vector2(24, -103), Vector2(184, -103), Vector2(214, -66), Vector2(272, -60), Vector2(285, -46), Vector2(286, -18)],
	"muscle": [Vector2(0, -14), Vector2(0, -46), Vector2(8, -56), Vector2(60, -57), Vector2(102, -80), Vector2(150, -80), Vector2(184, -57), Vector2(262, -54), Vector2(284, -44), Vector2(286, -14)],
	"sport": [Vector2(0, -13), Vector2(2, -42), Vector2(16, -52), Vector2(70, -54), Vector2(116, -76), Vector2(158, -76), Vector2(214, -46), Vector2(268, -34), Vector2(286, -22), Vector2(288, -13)],
	"hyper": [Vector2(0, -12), Vector2(0, -42), Vector2(24, -52), Vector2(92, -62), Vector2(132, -70), Vector2(166, -67), Vector2(226, -40), Vector2(276, -25), Vector2(291, -14), Vector2(290, -12)]
}
const GLASS = {
	"sedan": [[Vector2(74, -57), Vector2(103, -81), Vector2(134, -81), Vector2(134, -57)], [Vector2(140, -57), Vector2(140, -81), Vector2(169, -81), Vector2(199, -57)]],
	"hatch": [[Vector2(30, -62), Vector2(46, -86), Vector2(98, -86), Vector2(98, -62)], [Vector2(104, -62), Vector2(104, -86), Vector2(159, -86), Vector2(188, -62)]],
	"van": [[Vector2(152, -66), Vector2(152, -100), Vector2(186, -100), Vector2(217, -66)]],
	"pickup": [[Vector2(124, -62), Vector2(131, -88), Vector2(154, -88), Vector2(154, -62)], [Vector2(160, -62), Vector2(160, -88), Vector2(183, -88), Vector2(203, -62)]],
	"suv": [[Vector2(16, -68), Vector2(24, -96), Vector2(76, -96), Vector2(76, -68)], [Vector2(83, -68), Vector2(83, -96), Vector2(132, -96), Vector2(132, -68)], [Vector2(139, -68), Vector2(139, -96), Vector2(180, -96), Vector2(202, -68)]],
	"muscle": [[Vector2(78, -58), Vector2(106, -75), Vector2(128, -75), Vector2(128, -58)], [Vector2(134, -58), Vector2(134, -75), Vector2(148, -75), Vector2(172, -58)]],
	"sport": [[Vector2(88, -55), Vector2(119, -71), Vector2(140, -71), Vector2(140, -53)], [Vector2(146, -53), Vector2(146, -71), Vector2(157, -71), Vector2(196, -49)]],
	"hyper": [[Vector2(100, -58), Vector2(134, -66), Vector2(164, -63), Vector2(208, -43), Vector2(150, -46)]]
}

static func side(v: CanvasItem, o: Vector2, id: String, conf: Dictionary):
	var body: String = LIST[index(id)]["body"]
	var col = paint(id, conf)
	var fast = body in ["sport", "hyper", "muscle"]
	v.draw_set_transform(o + Vector2(142, 6), 0.0, Vector2(158, 11))
	v.draw_circle(Vector2.ZERO, 1.0, Color(0, 0, 0, 0.5))
	if conf.get("nitro", 0) > 0: # неон під днищем
		for i in range(4):
			v.draw_set_transform(o + Vector2(142, 6), 0.0, Vector2(136 + i * 12, 6 + i * 4))
			v.draw_circle(Vector2.ZERO, 1.0, Color(0.2, 0.9, 1.0, 0.05 + 0.02 * conf["nitro"]))
	v.draw_set_transform(Vector2.ZERO)
	if conf.get("engine", 0) >= 2 and body in ["sedan", "hatch", "sport", "hyper", "muscle"]: # спойлер
		v.draw_line(o + Vector2(20, -50), o + Vector2(15, -72), INK, 5.0)
		Gun.part(v, o.x - 6, o.y - 77, 48, 6, INK if col != INK else GOLD)
	if conf.get("turbo", 0) > 0: # вихлоп
		for i in range(1 + int(conf["turbo"] >= 3)): Gun.part(v, o.x - 10, o.y - 19 - i * 8, 16, 5, Color(0.7, 0.73, 0.8))
	var hull = moved(HULLS[body], o)
	Gun.shape(v, hull, col)
	if body == "pickup":
		v.draw_rect(Rect2(o + Vector2(6, -52), Vector2(104, 7)), INK)
	v.draw_polyline(hull + PackedVector2Array([hull[0]]), INK, 2.6)
	for pts in GLASS[body]:
		var g = moved(pts, o)
		Gun.shape(v, g, Color(0.09, 0.13, 0.19) if fast else Color(0.35, 0.47, 0.55))
		v.draw_line(g[0].lerp(g[1], 0.2) + Vector2(12, -2), g[0].lerp(g[1], 0.85) + Vector2(12, 2), Color(1, 1, 1, 0.28), 3.0)
		if conf.get("armor", 0) >= 2: # ґрати на вікнах
			for k in range(3): v.draw_line(g[0].lerp(g[1], 0.25 + k * 0.25), g[-1].lerp(g[-2], 0.25 + k * 0.25), Color(0.55, 0.58, 0.64), 2.0)
	v.draw_line(o + Vector2(10, -46), o + Vector2(262, -40), col.lightened(0.35), 2.2)
	v.draw_line(o + Vector2(3, -22), o + Vector2(284, -22), col.darkened(0.35), 3.0)
	for x in ([137, 208] if body in ["van", "sport", "hyper", "muscle"] else [80, 137, 206]):
		v.draw_line(o + Vector2(x, -54 if body != "hyper" else -44), o + Vector2(x, -18), col.darkened(0.45), 1.6)
	for x in [118, 182]: Gun.part(v, o.x + x, o.y - 42, 12, 2.6, Color(0.7, 0.73, 0.8))
	match id:
		"zhuk": # іржа й тріщина
			for r in [[36, -36, 13], [92, -30, 9], [156, -28, 14], [232, -40, 11]]:
				v.draw_set_transform(o + Vector2(r[0], r[1]), 0.0, Vector2(r[2], r[2] * 0.55))
				v.draw_circle(Vector2.ZERO, 1.0, Color(0.6, 0.31, 0.12))
			v.draw_set_transform(Vector2.ZERO)
			v.draw_line(o + Vector2(148, -78), o + Vector2(162, -62), Color(0.9, 0.95, 1.0, 0.7), 1.4)
		"taksi":
			Gun.part(v, o.x + 118, o.y - 97, 36, 10, Color(1.0, 0.95, 0.7))
			for i in range(24):
				v.draw_rect(Rect2(o + Vector2(14 + i * 10, -37 + (i % 2) * 5), Vector2(10, 5)), INK)
		"furgon":
			v.draw_circle(o + Vector2(76, -66), 20, Color(0.93, 0.62, 0.25))
			v.draw_arc(o + Vector2(76, -66), 20, 0, TAU, 24, Color(0.6, 0.32, 0.1), 3.0)
			for i in range(3): v.draw_line(o + Vector2(64 + i * 10, -76), o + Vector2(68 + i * 10, -56), Color(0.6, 0.32, 0.1), 2.5)
		"kozak":
			Gun.part(v, o.x - 9, o.y - 82, 10, 38, INK)
			Gun.part(v, o.x + 40, o.y - 112, 120, 6, Color(0.3, 0.32, 0.36))
			for i in range(4): v.draw_circle(o + Vector2(108 + i * 14, -114), 5, Color(1.0, 0.93, 0.7))
		"shershen":
			for y in [-51, -30]: v.draw_line(o + Vector2(6, y), o + Vector2(280, y + 4), INK, 5.0)
			Gun.part(v, o.x + 206, o.y - 66, 34, 10, Color(0.6, 0.63, 0.7))
		"strila": v.draw_colored_polygon(moved([Vector2(20, -40), Vector2(210, -36), Vector2(250, -30), Vector2(20, -33)], o), Color.WHITE)
		"tryzub":
			for y in [-39, -33]: v.draw_line(o + Vector2(10, y), o + Vector2(262, y + 5), GOLD, 3.0)
		"zoloto":
			v.draw_colored_polygon(moved([Vector2(30, -20), Vector2(110, -42), Vector2(200, -34), Vector2(150, -20)], o), INK)
			for i in range(4): v.draw_line(o + Vector2(20 + i * 9, -48), o + Vector2(32 + i * 9, -38), INK, 3.0)
	if conf.get("armor", 0) > 0: # сталеві листи й таран
		Gun.part(v, o.x + 84, o.y - 34, 108, 14, Color(0.4, 0.43, 0.48))
		for i in range(5): v.draw_circle(o + Vector2(91 + i * 24, -27), 1.8, INK)
		if conf["armor"] >= 3: Gun.shape(v, moved([Vector2(280, -36), Vector2(306, -16), Vector2(304, -8), Vector2(280, -10)], o), Color(0.45, 0.48, 0.54))
	if conf.get("gun", 0) > 0: # кулемет на даху
		var top = 999.0
		for p in HULLS[body]: top = minf(top, p.y)
		Gun.part(v, o.x + 134, o.y + top - 7, 16, 8, Color(0.3, 0.32, 0.37))
		Gun.part(v, o.x + 128, o.y + top - 15, 30, 9, Color(0.2, 0.22, 0.26))
		for i in range(1 + int(conf["gun"] >= 3)): Gun.part(v, o.x + 158, o.y + top - 14 + i * 5, 34, 3, Color(0.5, 0.55, 0.62))
	v.draw_rect(Rect2(o + Vector2(1, -40), Vector2(7, 10)), Color(1.0, 0.16, 0.14))
	var nose = -31.0 if body in ["sport", "hyper"] else -44.0
	if id != "zhuk":
		v.draw_colored_polygon(moved([Vector2(284, nose), Vector2(284, nose + 8), Vector2(440, 26), Vector2(440, nose - 12)], o), Color(0.85, 0.93, 1.0, 0.1))
	Gun.part(v, o.x + 262, o.y + nose, 18, 7, Color(1.0, 0.95, 0.75) if id != "zhuk" else Color(0.5, 0.48, 0.42))
	var tires: int = conf.get("tires", 0)
	var rim = GOLD if tires >= 4 or id == "zoloto" else (Color(0.85, 0.89, 0.96) if tires > 0 or fast else Color(0.42, 0.43, 0.47))
	var big = 29.0 if body in ["suv", "pickup"] else 25.0
	for x in [58, 228]:
		var c = o + Vector2(x, 11 - big)
		v.draw_circle(c, big, INK)
		v.draw_circle(c, big - 4, Color(0.13, 0.13, 0.15))
		v.draw_circle(c, big - 10, rim.darkened(0.5))
		for i in range(5): v.draw_line(c, c + Vector2.from_angle(i * TAU / 5.0 + 0.3) * (big - 11), rim, 4.0)
		v.draw_arc(c, big - 10, 0, TAU, 24, rim, 2.4)
		v.draw_circle(c, 3.6, rim.lightened(0.3))

# --- Вигляд зверху: центр у нулі, ніс дивиться праворуч ---
static func half_size(id: String) -> Vector2:
	match LIST[index(id)]["body"]:
		"van", "suv", "pickup": return Vector2(72, 31)
		"sport", "hyper": return Vector2(70, 28)
		"hatch": return Vector2(62, 28)
	return Vector2(69, 29)

static func top(v: CanvasItem, id: String, col: Color, conf: Dictionary = {}, brake: bool = false):
	var body: String = LIST[index(id)]["body"]
	var h = half_size(id)
	var cut = 16.0 if body in ["sport", "hyper"] else 8.0
	for x in [-h.x * 0.62, h.x * 0.58]:
		for s in [-1.0, 1.0]: v.draw_rect(Rect2(x - 13, s * (h.y - 1) - 5, 26, 10), INK)
	var hull = PackedVector2Array([Vector2(-h.x, -h.y + 6), Vector2(-h.x + 6, -h.y), Vector2(h.x - cut - 8, -h.y), Vector2(h.x, -h.y + cut), Vector2(h.x, h.y - cut), Vector2(h.x - cut - 8, h.y), Vector2(-h.x + 6, h.y), Vector2(-h.x, h.y - 6)])
	v.draw_colored_polygon(hull, col)
	v.draw_polyline(hull + PackedVector2Array([hull[0]]), INK, 2.6)
	v.draw_line(Vector2(-h.x + 8, -h.y + 4), Vector2(h.x - cut - 8, -h.y + 4), col.lightened(0.35), 2.2)
	v.draw_line(Vector2(-h.x + 8, h.y - 4), Vector2(h.x - cut - 8, h.y - 4), col.darkened(0.35), 2.4)
	# Кабіна: [задній край, передній край]
	var cab = {"sedan": [-36, 22], "hatch": [-50, 20], "van": [-64, 34], "pickup": [-14, 28], "suv": [-60, 26], "muscle": [-38, 12], "sport": [-36, 14], "hyper": [-34, 20]}[body]
	var gw = h.y - 5
	var glass = Color(0.13, 0.2, 0.28) if body in ["sport", "hyper", "muscle"] else Color(0.5, 0.68, 0.78)
	v.draw_colored_polygon(PackedVector2Array([Vector2(cab[1] - 14, -gw + 3), Vector2(cab[1], -gw), Vector2(cab[1], gw), Vector2(cab[1] - 14, gw - 3)]), glass)
	if body != "van": v.draw_colored_polygon(PackedVector2Array([Vector2(cab[0], -gw), Vector2(cab[0] + 10, -gw + 3), Vector2(cab[0] + 10, gw - 3), Vector2(cab[0], gw)]), glass.darkened(0.2))
	var roof = Rect2(cab[0] + (10 if body != "van" else 0), -gw + 3, cab[1] - cab[0] - (24 if body != "van" else 14), gw * 2 - 6)
	v.draw_rect(roof, col.darkened(0.15))
	v.draw_rect(roof, INK, false, 1.4)
	v.draw_line(Vector2(h.x - 26, -gw + 8), Vector2(h.x - 8, -gw + 11), col.darkened(0.3), 1.6)
	v.draw_line(Vector2(h.x - 26, gw - 8), Vector2(h.x - 8, gw - 11), col.darkened(0.3), 1.6)
	if body == "pickup":
		v.draw_rect(Rect2(-h.x + 5, -h.y + 6, h.x - 22, h.y * 2 - 12), INK)
		for i in range(4): v.draw_line(Vector2(-h.x + 9 + i * 12, -h.y + 8), Vector2(-h.x + 9 + i * 12, h.y - 8), Color(0.2, 0.2, 0.24), 3.0)
	match id:
		"taksi":
			v.draw_rect(Rect2(-14, -9, 12, 18), Color(1.0, 0.97, 0.8))
			for i in range(10): v.draw_rect(Rect2(-h.x + 10 + i * 11, h.y - 8 - (i % 2) * 4, 11, 4), INK)
		"zhuk":
			for p in [Vector2(48, 10), Vector2(-52, -12), Vector2(-20, 6)]: v.draw_circle(p, 7, Color(0.6, 0.31, 0.12))
		"shershen", "tryzub":
			for s in [-7.0, 7.0]: v.draw_line(Vector2(-h.x + 3, s), Vector2(h.x - 3, s), INK if id == "shershen" else GOLD, 5.0)
		"strila": v.draw_line(Vector2(-h.x + 3, 0), Vector2(h.x - 3, 0), Color.WHITE, 8.0)
		"kozak":
			for i in range(4): v.draw_circle(Vector2(10, -15 + i * 10), 3.4, Color(1.0, 0.95, 0.7))
			v.draw_circle(Vector2(-h.x, 0), 13, INK)
		"zoloto": v.draw_colored_polygon(PackedVector2Array([Vector2(-h.x + 4, -9), Vector2(-38, -4), Vector2(-38, 4), Vector2(-h.x + 4, 9)]), INK)
	if conf.get("engine", 0) >= 2: Gun.part(v, -h.x - 2, -h.y + 1, 8, h.y * 2 - 2, INK)
	if conf.get("armor", 0) > 0:
		for s in [-1.0, 1.0]: v.draw_line(Vector2(-34, s * h.y), Vector2(30, s * h.y), Color(0.55, 0.58, 0.64), 5.0)
		if conf["armor"] >= 3: Gun.shape(v, PackedVector2Array([Vector2(h.x - 2, -h.y + 4), Vector2(h.x + 13, 0), Vector2(h.x - 2, h.y - 4)]), Color(0.5, 0.53, 0.6))
	for s in [-1.0, 1.0]:
		v.draw_rect(Rect2(h.x - 7, s * (h.y - 12) - 4, 7, 8), Color(1.0, 0.96, 0.72))
		v.draw_rect(Rect2(-h.x, s * (h.y - 10) - 5, 5, 10), Color(1.0, 0.2, 0.15) if brake else Color(0.62, 0.08, 0.08))
		if brake: v.draw_circle(Vector2(-h.x, s * (h.y - 10)), 12, Color(1.0, 0.15, 0.1, 0.3))
