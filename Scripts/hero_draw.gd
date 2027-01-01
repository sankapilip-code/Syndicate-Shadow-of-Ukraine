extends RefCounted
# Один вигляд Давіда для бою, меню та велосипеда

const BLACK = Color(0.05, 0.05, 0.07)
const SKINS = [Color(0.95, 0.76, 0.62), Color(0.82, 0.58, 0.42), Color(0.36, 0.22, 0.15)]
const HAIRS = [Color(0.36, 0.21, 0.12), Color(0.92, 0.8, 0.35), Color(0.08, 0.08, 0.1), Color(0.8, 0.32, 0.12), Color(0.88, 0.89, 0.93), Color(0.16, 0.45, 0.9)]
const PANTS = [Color.WHITE, Color(0.15, 0.16, 0.21), Color(0.15, 0.28, 0.48), Color(0.08, 0.08, 0.1), Color(0.5, 0.45, 0.3), Color(0.62, 0.1, 0.14)]
# 0 - торс, 1-3 - худі, 4 - бомбер, 5 - шкірянка, 6 - вишиванка, 7 - камуфляж, 8 - синьо-жовта форма, 9 - костюм, 10 - золота куртка
const HOODIES = [Color.TRANSPARENT, Color(0.11, 0.11, 0.14), Color(0.9, 0.9, 0.95), Color(0.55, 0.15, 0.8), Color(0.85, 0.15, 0.22),
	Color(0.27, 0.16, 0.1), Color(0.94, 0.92, 0.86), Color(0.34, 0.39, 0.23), Color(0.08, 0.34, 0.74), Color(0.14, 0.15, 0.22), Color(0.93, 0.7, 0.18),
	Color(0.95, 0.96, 0.98), Color(0.14, 0.14, 0.17), Color(0.9, 0.92, 0.96), Color(1.0, 0.82, 0.1)] # 11-14 футболки
const TEE_FROM = 11

# Праве крило вуса (ліве — дзеркальне) та борода по щелепі
const WING: PackedVector2Array = [Vector2(0, -0.5), Vector2(1.0, -1.1), Vector2(2.2, -1.2), Vector2(3.4, -0.7), Vector2(4.4, -0.4), Vector2(5.2, -0.9), Vector2(5.7, -1.6), Vector2(5.6, -0.2), Vector2(4.8, 0.9), Vector2(3.4, 1.4), Vector2(2.0, 1.4), Vector2(0, 0.6)]
static var BEARD: PackedVector2Array = beard_shape()

static func beard_shape() -> PackedVector2Array:
	var jaw = PackedVector2Array()
	for i in range(13): jaw.append(Vector2.from_angle(lerpf(PI * 0.06, PI * 0.94, i / 12.0)) * 11.0)
	jaw.append_array([Vector2(-9.0, 2.6), Vector2(-7.0, 5.8), Vector2(-4.5, 7.8), Vector2(0, 8.4), Vector2(4.5, 7.8), Vector2(7.0, 5.8), Vector2(9.0, 2.6)])
	return jaw

static func make_look(data: Dictionary) -> Dictionary:
	var skin = SKINS[int(data.get("skin_idx", 0))]
	var hoodie_idx = int(data.get("hoodie_idx", 1))
	var armor = data.get("upgrades_lvl", {}).get("armor", 0) > 0 and not data.get("armor_off", false)
	return {
		"skin": skin,
		"hair": HAIRS[int(data.get("hair_idx", 0))],
		"pants": PANTS[int(data.get("pants_idx", 1))],
		"body": skin if hoodie_idx == 0 else HOODIES[hoodie_idx],
		"bare": hoodie_idx == 0,
		"bomber": hoodie_idx == 4,
		"top": hoodie_idx,
		"tee": hoodie_idx >= TEE_FROM,
		"legs": int(data.get("legs_idx", 0)), # 0 штани, 1 шорти, 2 у трусах
		"hat": int(data.get("hat_idx", 0)),
		"glasses": int(data.get("glasses_idx", 0)),
		"chain": int(data.get("chain_idx", 0)),
		"mustache": int(data.get("mustache_idx", 0)),
		"armor": armor
	}

# Колір рукавів: у футболці й без верху руки голі
static func sleeve(look: Dictionary) -> Color:
	if look["bare"] or look.get("tee", false): return look["skin"]
	return look["body"].lightened(0.07)

static func thigh_col(look: Dictionary) -> Color:
	return look["skin"] if look.get("legs", 0) == 2 else look["pants"]

static func shin_col(look: Dictionary) -> Color:
	return look["skin"] if look.get("legs", 0) > 0 else look["pants"]

# Округла частина тіла з чорним контуром
static func capsule(v: CanvasItem, a: Vector2, b: Vector2, r: float, col: Color):
	v.draw_line(a, b, BLACK, (r + 1.6) * 2.0)
	v.draw_circle(a, r + 1.6, BLACK)
	v.draw_circle(b, r + 1.6, BLACK)
	v.draw_line(a, b, col, r * 2.0)
	v.draw_circle(a, r, col)
	v.draw_circle(b, r, col)

# Голова без волосся: вухо, тінь на щоці, ніс, очі, брови. angry - злий погляд ворогів
static func face(v: CanvasItem, pos: Vector2, skin: Color, brow: Color, flip: float, angry: bool = false):
	v.draw_circle(pos + Vector2(-flip * 10.5, 1.5), 4.0, BLACK)
	v.draw_circle(pos + Vector2(-flip * 10.5, 1.5), 2.7, skin.darkened(0.12))
	v.draw_circle(pos, 12.5, BLACK)
	v.draw_circle(pos, 11.0, skin)
	v.draw_arc(pos + Vector2(-flip * 10.5, 1.5), 1.5, 0, TAU, 8, skin.darkened(0.35), 0.8) # вухо всередині
	v.draw_arc(pos, 9.4, PI * 0.15, PI * 0.85, 12, skin.darkened(0.16), 2.6)
	for ex in [-6.0, 7.0]: v.draw_circle(pos + Vector2(ex + flip * 1.2, 3.4), 1.8, Color(0.9, 0.3, 0.25, 0.2)) # рум'янець
	eyes(v, pos, skin, brow, flip, angry)
	v.draw_line(pos + Vector2(flip * 2.6, 1.6), pos + Vector2(flip * 4.4, 3.6), skin.darkened(0.3), 1.3)

static func eyes(v: CanvasItem, pos: Vector2, skin: Color, brow: Color, flip: float, angry: bool = false):
	for ex in [-3.2, 4.2]:
		var eye = pos + Vector2(ex + flip * 2.0, -0.4)
		v.draw_circle(eye, 2.7, Color.WHITE)
		v.draw_circle(eye + Vector2(flip * 0.8, 0.2), 1.5, Color(0.2, 0.13, 0.08))
		v.draw_circle(eye + Vector2(flip * 0.8 - 0.5, -0.4), 0.5, Color.WHITE)
		v.draw_arc(eye, 2.8, PI * 1.05, PI * 1.95, 8, skin.darkened(0.5), 0.9) # повіка
		var tilt = (1.6 if ex < 0 else -1.6) if angry else 0.0
		v.draw_line(eye + Vector2(-2.8, -3.6 - tilt), eye + Vector2(2.8, -3.6 + tilt), brow, 1.7)

static func head(v: CanvasItem, pos: Vector2, look: Dictionary, flip: float):
	var skin: Color = look["skin"]
	var hair: Color = look["hair"]
	var red = Color(0.85, 0.15, 0.2)
	face(v, pos, skin, hair.darkened(0.35), flip)
	if look["hat"] == 2: # балаклава
		var knit = Color(0.1, 0.1, 0.13)
		v.draw_circle(pos, 11.0, knit)
		var slit = pos + Vector2(flip * 2.5, -1.4)
		v.draw_line(slit + Vector2(-5.2, 0), slit + Vector2(5.2, 0), skin, 7.0)
		for s in [-1.0, 1.0]: v.draw_circle(slit + Vector2(s * 5.2, 0), 3.5, skin)
		eyes(v, pos, skin, hair.darkened(0.35), flip)
		for i in range(4): v.draw_line(pos + Vector2(-6 + i * 4, 4.6), pos + Vector2(-6 + i * 4, 8.6), knit.lightened(0.14), 1.0)
	elif look["hat"] == 3: # тактичний шолом
		var shell = Color(0.28, 0.33, 0.22)
		capsule(v, pos + Vector2(-6, -10), pos + Vector2(6, -10), 4.8, shell)
		v.draw_line(pos + Vector2(-11.5, -6.4), pos + Vector2(11.5, -6.4), shell.darkened(0.35), 2.2)
		v.draw_line(pos + Vector2(-9, -11.6), pos + Vector2(9, -11.6), shell.darkened(0.25), 1.2)
		v.draw_rect(Rect2(pos.x - 3 + flip * 3.0, pos.y - 15.6, 6, 3.6), Color(0.08, 0.09, 0.1)) # кріплення
		v.draw_circle(pos + Vector2(-flip * 6.0, -10), 1.4, Color(1.0, 0.8, 0.2))
		v.draw_polyline(PackedVector2Array([pos + Vector2(-10.5, -4), pos + Vector2(0, 10), pos + Vector2(10.5, -4)]), Color(0.1, 0.12, 0.09), 1.0) # ремінець
	elif look["hat"] == 4: # шапка-біні
		var wool = Color(0.16, 0.5, 0.55)
		capsule(v, pos + Vector2(-5.6, -10.6), pos + Vector2(5.6, -10.6), 4.6, wool)
		v.draw_rect(Rect2(pos.x - 11, pos.y - 9.4, 22, 3.8), wool.darkened(0.25))
		for i in range(7): v.draw_line(pos + Vector2(-9 + i * 3, -9.0), pos + Vector2(-9 + i * 3, -6.0), wool.darkened(0.45), 0.8)
		v.draw_circle(pos + Vector2(0, -16.5), 3.4, BLACK)
		v.draw_circle(pos + Vector2(0, -16.5), 2.4, Color(0.92, 0.94, 0.96))
	elif look["hat"] == 5: # козацький чуб
		v.draw_arc(pos, 9.6, PI * 1.08, PI * 1.92, 16, Color(hair, 0.35), 2.6)
		var tip = pos + Vector2(flip * 12.5, -1)
		v.draw_polyline(PackedVector2Array([pos + Vector2(-flip * 2.0, -11), pos + Vector2(flip * 4.0, -15), pos + Vector2(flip * 11.0, -11), tip, tip + Vector2(flip * 1.0, 7)]), BLACK, 5.4)
		v.draw_polyline(PackedVector2Array([pos + Vector2(-flip * 2.0, -11), pos + Vector2(flip * 4.0, -15), pos + Vector2(flip * 11.0, -11), tip, tip + Vector2(flip * 1.0, 7)]), hair, 3.2)
		v.draw_circle(pos + Vector2(-flip * 10.8, 5), 1.7, Color(1.0, 0.84, 0.15)) # сережка
	elif look["hat"] == 6: # корона
		capsule(v, pos + Vector2(-6, -9.2), pos + Vector2(6, -9.2), 3.2, hair)
		var gold = Color(1.0, 0.8, 0.2)
		var crown = PackedVector2Array([pos + Vector2(-9, -9), pos + Vector2(-10, -20), pos + Vector2(-4.5, -15), pos + Vector2(0, -22), pos + Vector2(4.5, -15), pos + Vector2(10, -20), pos + Vector2(9, -9)])
		v.draw_colored_polygon(crown, gold)
		v.draw_polyline(crown + PackedVector2Array([crown[0]]), BLACK, 1.4)
		v.draw_line(pos + Vector2(-9, -10.5), pos + Vector2(9, -10.5), gold.darkened(0.3), 2.0)
		for i in range(3): v.draw_circle(pos + Vector2(-5.5 + i * 5.5, -12.6), 1.5, [Color(0.9, 0.1, 0.2), Color(0.2, 0.7, 1.0), Color(0.9, 0.1, 0.2)][i])
	elif look["hat"] == 7: # бандана
		capsule(v, pos + Vector2(-6, -9.4), pos + Vector2(6, -9.4), 3.4, hair)
		v.draw_line(pos + Vector2(-11, -7.6), pos + Vector2(11, -7.6), BLACK, 5.4)
		v.draw_line(pos + Vector2(-10.4, -7.6), pos + Vector2(10.4, -7.6), red, 3.8)
		for i in range(5): v.draw_circle(pos + Vector2(-8 + i * 4, -7.6 + (i % 2) * 1.2 - 0.6), 0.65, Color.WHITE)
		v.draw_colored_polygon(PackedVector2Array([pos + Vector2(-flip * 10.0, -7), pos + Vector2(-flip * 18.0, -10), pos + Vector2(-flip * 15.0, -5)]), red)
		v.draw_colored_polygon(PackedVector2Array([pos + Vector2(-flip * 10.0, -5), pos + Vector2(-flip * 17.0, -1), pos + Vector2(-flip * 13.0, -2)]), red.darkened(0.2))
	elif look["hat"] == 1: # кепка
		capsule(v, pos + Vector2(-5.5, -10), pos + Vector2(5.5, -10), 3.6, red)
		capsule(v, pos + Vector2(flip * 6.0, -7.4), pos + Vector2(flip * 15.0, -6.8), 1.3, red.darkened(0.2))
		v.draw_line(pos + Vector2(0, -13), pos + Vector2(0, -7.4), red.darkened(0.3), 1.1)
		v.draw_circle(pos + Vector2(0, -13), 1.2, Color.WHITE)
		v.draw_circle(pos + Vector2(flip * 4.0, -10), 1.8, Color.WHITE)
	else:
		v.draw_circle(pos + Vector2(-flip * 8.4, -4.2), 3.0, hair)
		capsule(v, pos + Vector2(-5.8, -9.2), pos + Vector2(5.8, -9.2), 3.2, hair)
		# Чубчик і пасма
		v.draw_colored_polygon(PackedVector2Array([pos + Vector2(flip * 2.0, -10), pos + Vector2(flip * 10.5, -10), pos + Vector2(flip * 9.4, -5.4), pos + Vector2(flip * 6.0, -7.0)]), hair)
		for i in range(4): v.draw_arc(pos + Vector2(-6 + i * 4, -8.2), 3.4, PI * 1.15, PI * 1.6, 6, hair.lightened(0.22), 1.1)
		for i in range(3): v.draw_line(pos + Vector2(flip * (3.0 + i * 2.4), -10.6), pos + Vector2(flip * (4.6 + i * 1.7), -7.4), hair.darkened(0.3), 0.8)
		v.draw_line(pos + Vector2(-flip * 9.6, -3), pos + Vector2(-flip * 9.0, 0.6), hair.darkened(0.25), 1.6) # скроня
	if look["hat"] != 2:
		v.draw_line(pos + Vector2(flip * 1.0 - 1.5, 7), pos + Vector2(flip * 3.0 + 2.0, 6.6), skin.darkened(0.5), 1.4)
	if look["mustache"] > 0 and look["hat"] != 2: # під балаклавою ні вусів, ні бороди не видно
		# чорне волосся трохи світліше, щоб борода не зливалась з контуром голови
		var beard = hair.darkened(0.2) if hair.get_luminance() > 0.2 else hair.lightened(0.14)
		# Форми пораховані заздалегідь, тут їх лише зсуваємо на місце
		if look["mustache"] > 1: v.draw_colored_polygon(Transform2D(0.0, pos) * BEARD, beard)
		var lip = pos + Vector2(flip * 2.0, 5.0)
		for s in [-1.0, 1.0]: # два вуса з загнутими кінчиками
			var wing = Transform2D(Vector2(s, 0), Vector2(0, 1), lip) * WING
			v.draw_colored_polygon(wing, beard)
			v.draw_polyline(wing, Color(BLACK, 0.55), 0.35)
	if look["glasses"] == 3: # тактичні окуляри на ремені
		v.draw_line(pos + Vector2(-11, -1), pos + Vector2(11, -1), Color(0.12, 0.13, 0.1), 3.6)
		var visor = Rect2(pos.x - 8.5 + flip * 2.0, pos.y - 4.4, 17, 7.4)
		v.draw_rect(visor.grow(1.2), BLACK)
		v.draw_rect(visor, Color(1.0, 0.55, 0.1, 0.92))
		v.draw_line(visor.position + Vector2(2, 5.6), visor.position + Vector2(7, 1.2), Color(1, 1, 1, 0.7), 1.4)
		v.draw_line(visor.position + Vector2(9, 5.6), visor.position + Vector2(11.5, 3.2), Color(1, 1, 1, 0.5), 1.0)
	elif look["glasses"] == 4: # авіатори
		var gold = Color(1.0, 0.82, 0.3)
		for ex in [-3.8, 4.8]:
			var c = pos + Vector2(ex + flip * 2.0, 0.2)
			v.draw_circle(c, 4.2, gold)
			v.draw_circle(c, 3.2, Color(0.12, 0.3, 0.28))
			v.draw_line(c + Vector2(-2, 1), c + Vector2(1, -2), Color(1, 1, 1, 0.6), 1.0)
		v.draw_line(pos + Vector2(-10, -2.6), pos + Vector2(10, -2.6), gold, 1.1)
	elif look["glasses"] == 5: # пов'язка на оці
		v.draw_line(pos + Vector2(-10.5, -6), pos + Vector2(10.5, 2), BLACK, 1.6)
		var eye = pos + Vector2(4.2 + flip * 2.0, -0.4)
		v.draw_circle(eye, 3.8, BLACK)
		v.draw_circle(eye + Vector2(-0.8, -0.8), 1.0, Color(0.3, 0.3, 0.34))
	elif look["glasses"] > 0:
		var gl_col = Color(0.06, 0.06, 0.08) if look["glasses"] == 1 else Color(1.0, 0.15, 0.25)
		for ex in [-3.4, 4.4]:
			var lens = Rect2(pos.x + ex + flip * 2.0 - 3.4, pos.y - 3.2, 6.8, 5.4)
			v.draw_rect(lens.grow(0.9), BLACK)
			v.draw_rect(lens, gl_col)
			v.draw_line(lens.position + Vector2(1.2, 3.6), lens.position + Vector2(3.6, 1.0), Color(1, 1, 1, 0.65), 1.0)
		v.draw_line(pos + Vector2(-10, -1.6), pos + Vector2(10, -1.6), BLACK, 1.2)

# Кросівок із підошвою
static func shoe(v: CanvasItem, x: float, flip: float, col: Color, up: float = 0.0):
	capsule(v, Vector2(x - 1.5, 24 + up), Vector2(x + 1.5 + flip * 2.0, 24 + up), 2.5, col)
	v.draw_line(Vector2(x - 3.4, 26.2 + up), Vector2(x + 3.4 + flip * 2.0, 26.2 + up), Color(0.55, 0.57, 0.62), 1.4)
	v.draw_line(Vector2(x + flip * 0.5, 22.6 + up), Vector2(x + flip * 2.5, 23.2 + up), Color(0.9, 0.2, 0.25), 1.2)
	v.draw_line(Vector2(x - flip * 2.6, 23.4 + up), Vector2(x - flip * 0.6, 24.8 + up), col.darkened(0.3), 0.9)

# Хода. walk: x - фаза кроку, y і z - напрямок руху по екрану, помножений на силу ходи (0 - стоїть).
# Повертає коліно й стопу: нога, що йде вперед, піднімається й згинається, опорна тягнеться назад
static func leg(walk: Vector3, s: float, hip: Vector2) -> Array:
	var amount = minf(1.0, Vector2(walk.y, walk.z).length())
	var a = walk.x + (PI if s > 0 else 0.0)
	var swing = sin(a) * 7.5
	var lift = maxf(0.0, cos(a)) * 5.5 * amount
	var foot = Vector2(s * (6.0 - absf(walk.y) * 2.2) + walk.y * swing, 21.0 + walk.z * swing * 0.45 - lift)
	var knee = hip.lerp(foot, 0.52) + Vector2(walk.y * (1.2 + lift * 0.55), -lift * 0.25)
	return [knee, foot]

# Тіло підіймається, коли ноги сходяться, і ледь нахиляється в бік руху
static func bob(walk: Vector3) -> float:
	return -absf(cos(walk.x)) * 2.4 * minf(1.0, Vector2(walk.y, walk.z).length())

static func lean(walk: Vector3) -> float:
	return walk.y * 0.075 + sin(walk.x) * 0.025 * minf(1.0, Vector2(walk.y, walk.z).length())

# Давід на повний зріст (без рук)
# Стегно й гомілка для запікання (sprite_bank.gd). Нуль у суглобі, нога дивиться вниз
static func thigh(v: CanvasItem, pants: Color):
	v.draw_line(Vector2.ZERO, Vector2(0, 6), BLACK, 10.2)
	v.draw_circle(Vector2.ZERO, 5.1, BLACK)
	v.draw_line(Vector2.ZERO, Vector2(0, 6), pants, 7.0)
	v.draw_circle(Vector2.ZERO, 3.5, pants)
	v.draw_circle(Vector2(0, 6), 3.5, pants)
	v.draw_line(Vector2(-1.6, 0.5), Vector2(1.4, 3.4), pants.darkened(0.35), 0.9) # кишеня

static func shin(v: CanvasItem, pants: Color):
	capsule(v, Vector2.ZERO, Vector2(0, 5.4), 3.4, pants)
	v.draw_line(Vector2(1.8, 0), Vector2(1.8, 4.4), pants.darkened(0.3), 1.2)
	v.draw_line(Vector2(-2.4, 0), Vector2(2.0, 0.8), pants.lightened(0.15), 1.0)
	v.draw_line(Vector2(-3.2, 4.2), Vector2(3.2, 4.2), pants.lightened(0.2), 1.0) # підгин
	shoe(v, 0.0, 1.0, Color.WHITE, -15.6)

# Ставить запечену ногу в потрібну фазу ходи
static func pose_leg(upper: Node2D, lower: Node2D, walk: Vector3, s: float, up: float, sc: float, flip: float):
	var hip = Vector2(s * (6.0 - absf(walk.y) * 1.5), 10 + up)
	var bend = leg(walk, s, hip)
	var a: Vector2 = bend[0] - hip
	var b: Vector2 = bend[1] - bend[0]
	upper.transform = Transform2D(a.angle() - PI * 0.5, Vector2(sc, sc * a.length() / 6.0), 0.0, hip * sc)
	lower.transform = Transform2D((b.angle() - PI * 0.5) * 0.6, Vector2(sc * flip, sc * b.length() / 5.4), 0.0, bend[0] * sc)

static func body(v: CanvasItem, look: Dictionary, body_col: Color, walk: Vector3, y: float, flip: float):
	var pants: Color = look["pants"]
	v.draw_rect(Rect2(-13, 24, 26, 5), Color(0, 0, 0, 0.35))
	for s in [-1.0, 1.0]:
		var hip = Vector2(s * (6.0 - absf(walk.y) * 1.5), 10 + y)
		var bend = leg(walk, s, hip)
		var foot: Vector2 = bend[1]
		var up_col = thigh_col(look)
		var low_col = shin_col(look)
		capsule(v, hip, bend[0], 3.5, up_col)
		capsule(v, bend[0], foot, 3.4, low_col)
		v.draw_line(hip, bend[0], up_col, 6.0) # без контуру на коліні
		v.draw_line(bend[0] + Vector2(s * 1.8, 0), foot + Vector2(s * 1.8, -1), low_col.darkened(0.3), 1.2)
		v.draw_line(bend[0] + Vector2(-2.4, 0), bend[0] + Vector2(2.0, 0.8), pants.lightened(0.15), 1.0)
		v.draw_line(hip + Vector2(-s * 1.6, 0.5), hip + Vector2(s * 1.4, 3.4), pants.darkened(0.35), 0.9) # кишеня
		v.draw_line(foot + Vector2(-3.2, -1.2), foot + Vector2(3.2, -1.2), low_col.lightened(0.2), 1.0) # підгин чи шкарпетка
		shoe(v, foot.x, flip, Color.WHITE, foot.y - 21.0)
	torso(v, look, body_col, y, flip)

static func jacket(v: CanvasItem, top: int, body_col: Color, y: float):
	var shade = body_col.darkened(0.35)
	var light = body_col.lightened(0.2)
	if top >= TEE_FROM: # футболки: короткі рукави й круглий комір
		for s in [-1.0, 1.0]:
			capsule(v, Vector2(s * 9.0, -7 + y), Vector2(s * 11.0, -3 + y), 2.8, body_col)
		v.draw_arc(Vector2(0, -11 + y), 4.2, 0.2, PI - 0.2, 10, shade, 1.6)
	match top:
		13: # тільняшка
			for i in range(5): v.draw_line(Vector2(-10, -6 + i * 2.8 + y), Vector2(10, -6 + i * 2.8 + y), Color(0.12, 0.25, 0.55), 1.4)
		14: # футболка збірної: синій низ, номер і тризубчик
			var blue = Color(0.08, 0.34, 0.74)
			v.draw_rect(Rect2(-10, 1 + y, 20, 5), blue)
			v.draw_string(ThemeDB.fallback_font, Vector2(-6, -0.5 + y), "10", HORIZONTAL_ALIGNMENT_CENTER, 12, 8, blue)
		5: # шкірянка: вилоги, косий замок, заклепки
			for s in [-1.0, 1.0]:
				v.draw_colored_polygon(PackedVector2Array([Vector2(s * 1.0, -2 + y), Vector2(s * 7.0, -10.5 + y), Vector2(s * 2.0, -10.5 + y)]), light)
				v.draw_circle(Vector2(s * 8.6, -6 + y), 0.9, Color(0.85, 0.87, 0.92))
				v.draw_line(Vector2(s * 4.0, 2 + y), Vector2(s * 8.0, 1 + y), Color(0.75, 0.77, 0.82), 0.9)
			v.draw_line(Vector2(-1.5, -6 + y), Vector2(2.5, 7 + y), Color(0.82, 0.84, 0.9), 1.4)
			v.draw_line(Vector2(-7, -4 + y), Vector2(-4, -6 + y), Color(1, 1, 1, 0.25), 1.6)
		6: # вишиванка: червоно-чорні хрестики по грудях і коміру
			var red = Color(0.82, 0.07, 0.1)
			v.draw_line(Vector2(0, -8 + y), Vector2(0, 5 + y), shade, 0.8)
			for i in range(5):
				for s in [-1.0, 1.0]:
					var at = Vector2(s * 2.6, -7.5 + i * 2.8 + y)
					var col = red if (i + int(s > 0)) % 2 == 0 else BLACK
					v.draw_line(at + Vector2(-1.1, -1.1), at + Vector2(1.1, 1.1), col, 0.9)
					v.draw_line(at + Vector2(-1.1, 1.1), at + Vector2(1.1, -1.1), col, 0.9)
			for i in range(6): v.draw_rect(Rect2(-6 + i * 2.1, -11 + y, 1.6, 1.8), red if i % 2 == 0 else BLACK)
			for s in [-1.0, 1.0]:
				for i in range(3): v.draw_rect(Rect2(s * 9.6 - 1.0, -4 + i * 2.4 + y, 2, 1.8), red if i != 1 else BLACK)
		7: # камуфляж: плями, кишені на клапанах, прапорець
			var spots = [[-6, -5, 2.8], [4, -7, 2.2], [7, 1, 2.6], [-3, 3, 3.0], [1, -2, 1.8], [-9, 0, 1.8], [5, 5, 2.0]]
			for i in spots.size():
				v.draw_circle(Vector2(spots[i][0], spots[i][1] + y), spots[i][2], Color(0.22, 0.24, 0.13) if i % 2 else Color(0.52, 0.47, 0.3))
			for s in [-1.0, 1.0]: v.draw_rect(Rect2(s * 5.0 - 2.8, -4 + y, 5.6, 4.4), shade, false, 0.9)
			v.draw_line(Vector2(0, -10 + y), Vector2(0, 7 + y), shade, 1.2)
			v.draw_rect(Rect2(3.4, -9 + y, 4.6, 1.5), Color(0.1, 0.45, 0.9))
			v.draw_rect(Rect2(3.4, -7.5 + y, 4.6, 1.5), Color(1.0, 0.84, 0.1))
		8: # синьо-жовта форма
			var yellow = Color(1.0, 0.82, 0.1)
			v.draw_rect(Rect2(-9, 1 + y, 18, 5), yellow)
			for s in [-1.0, 1.0]:
				v.draw_line(Vector2(s * 7.0, -9.5 + y), Vector2(s * 11.0, -3 + y), yellow, 2.2)
				v.draw_line(Vector2(s * 5.0, -10 + y), Vector2(s * 9.0, -2 + y), Color.WHITE, 0.9)
			v.draw_line(Vector2(0, -10 + y), Vector2(0, 1 + y), Color.WHITE, 1.0)
		9: # костюм: сорочка, краватка, хустинка
			v.draw_colored_polygon(PackedVector2Array([Vector2(-5.5, -10.5 + y), Vector2(5.5, -10.5 + y), Vector2(0, 2 + y)]), Color(0.96, 0.97, 1.0))
			v.draw_colored_polygon(PackedVector2Array([Vector2(-1.4, -9 + y), Vector2(1.4, -9 + y), Vector2(2.0, -1 + y), Vector2(0, 2 + y), Vector2(-2.0, -1 + y)]), Color(0.78, 0.08, 0.14))
			for s in [-1.0, 1.0]: v.draw_polyline(PackedVector2Array([Vector2(s * 5.8, -10.5 + y), Vector2(s * 3.4, -5 + y), Vector2(s * 5.4, -4 + y), Vector2(0, 3 + y)]), light, 1.2)
			v.draw_circle(Vector2(0, 5 + y), 0.9, Color(0.75, 0.78, 0.85))
			v.draw_rect(Rect2(4.4, -3.6 + y, 3.6, 1.6), Color.WHITE)
		10: # золота куртка: блиск і стібки
			for i in range(3): v.draw_line(Vector2(-9, -6 + i * 4.2 + y), Vector2(9, -6 + i * 4.2 + y), shade, 0.9)
			v.draw_line(Vector2(0, -10 + y), Vector2(0, 7 + y), Color(1.0, 0.96, 0.75), 1.4)
			v.draw_line(Vector2(-8, -5 + y), Vector2(-4, -9 + y), Color(1, 1, 1, 0.8), 1.8)
			for p in [Vector2(6, -6), Vector2(-6, 2)]:
				v.draw_line(p + Vector2(-2.2, y), p + Vector2(2.2, y), Color.WHITE, 0.8)
				v.draw_line(p + Vector2(0, y - 2.2), p + Vector2(0, y + 2.2), Color.WHITE, 0.8)

static func torso(v: CanvasItem, look: Dictionary, body_col: Color, y: float, flip: float):
	var pants: Color = look["pants"]
	var shade = body_col.darkened(0.3)
	var light = body_col.lightened(0.16)
	var top: int = look.get("top", 1)
	var hoodie: bool = top >= 1 and top <= 3
	if hoodie: # капюшон за шиєю
		capsule(v, Vector2(-5, -10 + y), Vector2(5, -10 + y), 4.4, shade)
	capsule(v, Vector2(-4, -2 + y), Vector2(4, -2 + y), 9.0, body_col)
	v.draw_arc(Vector2(-flip * 4.0, -2 + y), 7.4, PI * 0.5 if flip > 0 else -PI * 0.5, PI * 1.5 if flip > 0 else PI * 0.5, 12, shade, 2.4)
	if look["bare"]:
		v.draw_line(Vector2(0, -7 + y), Vector2(0, 5 + y), shade, 1.1)
		v.draw_arc(Vector2(-4, -5 + y), 3.6, 0.3, PI - 0.3, 8, shade, 1.2)
		v.draw_arc(Vector2(4, -5 + y), 3.6, 0.3, PI - 0.3, 8, shade, 1.2)
		for i in range(2): v.draw_line(Vector2(-3.4, 1 + i * 3 + y), Vector2(3.4, 1 + i * 3 + y), shade, 1.0)
	elif look["bomber"]:
		v.draw_line(Vector2(0, -10 + y), Vector2(0, 7 + y), Color(0.85, 0.87, 0.92), 1.6)
		for s in [-1.0, 1.0]: v.draw_line(Vector2(s * 4.5, 1 + y), Vector2(s * 8.0, 3.5 + y), shade, 1.5)
		v.draw_line(Vector2(-6, -10 + y), Vector2(6, -10 + y), shade, 3.0)
	elif top >= 5:
		jacket(v, top, body_col, y)
	else:
		# Кишеня-кенгуру та шнурки
		v.draw_polyline(PackedVector2Array([Vector2(-7, 6 + y), Vector2(-4.6, 1.4 + y), Vector2(4.6, 1.4 + y), Vector2(7, 6 + y)]), light, 1.3)
		for s in [-1.0, 1.0]:
			v.draw_line(Vector2(s * 2.6, -9 + y), Vector2(s * 3.0, -3.4 + y), Color(0.92, 0.92, 0.96) if body_col.v < 0.7 else Color(0.3, 0.3, 0.36), 1.2)
	if not look["bare"]: # складки, резинка знизу та вишита емблема
		for s in [-1.0, 1.0]: v.draw_line(Vector2(s * 9.6, -3 + y), Vector2(s * 7.4, 0.4 + y), shade, 1.0)
		for i in range(7): v.draw_line(Vector2(-9 + i * 3, 4.8 + y), Vector2(-9 + i * 3, 6.8 + y), shade, 0.9)
		if not look["armor"] and (hoodie or top == 8):
			var gold = Color(1.0, 0.8, 0.25)
			v.draw_polyline(PackedVector2Array([Vector2(4.4, -5.6 + y), Vector2(4.4, -2.6 + y), Vector2(7.6, -2.6 + y), Vector2(7.6, -5.6 + y)]), gold, 0.9)
			v.draw_line(Vector2(6, -6 + y), Vector2(6, -1.6 + y), gold, 0.9)
	v.draw_rect(Rect2(-12, 7 + y, 24, 4), pants)
	v.draw_line(Vector2(-12, 7.6 + y), Vector2(12, 7.6 + y), Color(0.1, 0.08, 0.07), 2.0)
	v.draw_rect(Rect2(-2.2, 6.2 + y, 4.4, 3), Color(0.85, 0.72, 0.3))
	if look["armor"]:
		var vest = Color(0.22, 0.36, 0.2)
		capsule(v, Vector2(-4, -1 + y), Vector2(4, -1 + y), 6.6, vest)
		for s in [-1.0, 1.0]: v.draw_line(Vector2(s * 5.4, -11 + y), Vector2(s * 5.4, -5 + y), vest.darkened(0.3), 2.8)
		v.draw_line(Vector2(-9, -3 + y), Vector2(9, -3 + y), vest.darkened(0.3), 1.2)
		for i in range(3):
			v.draw_rect(Rect2(-8 + i * 5.6, -0.6 + y, 4.8, 5.6), vest.darkened(0.45))
			v.draw_rect(Rect2(-8 + i * 5.6, -0.6 + y, 4.8, 1.8), vest.lightened(0.12))
	if look["chain"] == 3: # тризуб на шнурку
		var gold = Color(1.0, 0.82, 0.2)
		v.draw_polyline(PackedVector2Array([Vector2(-5.5, -10 + y), Vector2(0, -2 + y), Vector2(5.5, -10 + y)]), BLACK, 1.4)
		v.draw_rect(Rect2(-4, -3 + y, 8, 10), BLACK)
		v.draw_rect(Rect2(-3, -2 + y, 6, 8), Color(0.08, 0.34, 0.74))
		v.draw_polyline(PackedVector2Array([Vector2(-1.8, -0.5 + y), Vector2(-1.8, 3.4 + y), Vector2(1.8, 3.4 + y), Vector2(1.8, -0.5 + y)]), gold, 0.9)
		v.draw_line(Vector2(0, -1.2 + y), Vector2(0, 5.2 + y), gold, 0.9)
	elif look["chain"] == 4: # масивний ланцюг із медальйоном
		var gold = Color(1.0, 0.84, 0.15)
		for i in range(9):
			var at = Vector2(-7.0 + i * 1.75, -10.0 + 11.0 * sin(i * PI / 8.0) + y)
			v.draw_circle(at, 2.1, gold.darkened(0.4))
			v.draw_circle(at, 1.4, gold)
		v.draw_circle(Vector2(0, 3.4 + y), 4.8, BLACK)
		v.draw_circle(Vector2(0, 3.4 + y), 3.9, gold)
		v.draw_string(ThemeDB.fallback_font, Vector2(-3, 6.6 + y), "$", HORIZONTAL_ALIGNMENT_CENTER, 6, 8, BLACK)
	elif look["chain"] > 0:
		var chain_col = Color(0.85, 0.88, 0.95) if look["chain"] == 1 else Color(1.0, 0.84, 0.15)
		v.draw_polyline(PackedVector2Array([Vector2(-6, -10 + y), Vector2(-3, -5 + y), Vector2(0, -3 + y), Vector2(3, -5 + y), Vector2(6, -10 + y)]), chain_col, 2.0)
		v.draw_circle(Vector2(0, -1 + y), 2.6, chain_col.darkened(0.25))
		v.draw_circle(Vector2(0, -1 + y), 1.5, Color.WHITE if look["chain"] == 1 else Color(1.0, 0.96, 0.7))
	head(v, Vector2(0, -19 + y), look, flip)
