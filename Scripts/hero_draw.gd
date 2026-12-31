extends RefCounted
# Один вигляд Давіда для бою, меню та велосипеда

const BLACK = Color(0.05, 0.05, 0.07)
const SKINS = [Color(0.95, 0.76, 0.62), Color(0.82, 0.58, 0.42), Color(0.36, 0.22, 0.15)]
const HAIRS = [Color(0.36, 0.21, 0.12), Color(0.92, 0.8, 0.35), Color(0.08, 0.08, 0.1), Color(0.8, 0.32, 0.12)]
const PANTS = [Color.WHITE, Color(0.15, 0.16, 0.21), Color(0.15, 0.28, 0.48), Color(0.08, 0.08, 0.1)]
const HOODIES = [Color.TRANSPARENT, Color(0.11, 0.11, 0.14), Color(0.9, 0.9, 0.95), Color(0.55, 0.15, 0.8), Color(0.85, 0.15, 0.22)]

static func make_look(data: Dictionary) -> Dictionary:
	var skin = SKINS[int(data.get("skin_idx", 0))]
	var hoodie_idx = int(data.get("hoodie_idx", 1))
	var armor = data.get("upgrades_lvl", {}).get("armor", 0) > 0
	return {
		"skin": skin,
		"hair": HAIRS[int(data.get("hair_idx", 0))],
		"pants": PANTS[int(data.get("pants_idx", 1))],
		"body": skin if hoodie_idx == 0 else HOODIES[hoodie_idx],
		"hat": int(data.get("hat_idx", 0)),
		"glasses": int(data.get("glasses_idx", 0)),
		"chain": int(data.get("chain_idx", 0)),
		"mustache": int(data.get("mustache_idx", 0)),
		"armor": armor
	}

# Округла частина тіла з чорним контуром
static func capsule(v: CanvasItem, a: Vector2, b: Vector2, r: float, col: Color):
	v.draw_line(a, b, BLACK, (r + 1.6) * 2.0)
	v.draw_circle(a, r + 1.6, BLACK)
	v.draw_circle(b, r + 1.6, BLACK)
	v.draw_line(a, b, col, r * 2.0)
	v.draw_circle(a, r, col)
	v.draw_circle(b, r, col)

static func head(v: CanvasItem, pos: Vector2, look: Dictionary, flip: float):
	v.draw_circle(pos, 12.5, BLACK)
	v.draw_circle(pos, 11.0, look["skin"])
	if look["hat"] == 2: # балаклава
		v.draw_circle(pos, 11.0, Color(0.1, 0.1, 0.13))
		v.draw_rect(Rect2(pos.x - 8 + flip * 2.0, pos.y - 3, 16, 6), look["skin"])
	elif look["hat"] == 1: # кепка
		capsule(v, pos + Vector2(-5, -9), pos + Vector2(5, -9), 4.0, Color(0.85, 0.15, 0.2))
		capsule(v, pos + Vector2(flip * 6.0, -7), pos + Vector2(flip * 15.0, -7), 1.5, Color(0.85, 0.15, 0.2))
	else:
		capsule(v, pos + Vector2(-6, -8), pos + Vector2(6, -8), 4.5, look["hair"])
		v.draw_circle(pos + Vector2(-flip * 8.0, -3), 4.0, look["hair"])
	for ex in [-3.0, 4.0]:
		var eye = pos + Vector2(ex + flip * 2.0, 0)
		v.draw_circle(eye, 2.6, Color.WHITE)
		v.draw_circle(eye + Vector2(flip * 0.8, 0), 1.4, BLACK)
	if look["glasses"] > 0:
		var gl_col = Color(0.06, 0.06, 0.08) if look["glasses"] == 1 else Color(1.0, 0.15, 0.25)
		v.draw_rect(Rect2(pos.x - 8 + flip * 2.0, pos.y - 3, 17, 5), gl_col)
	if look["mustache"] > 0:
		v.draw_rect(Rect2(pos.x - 5 + flip * 2.0, pos.y + 5, 11, 3 if look["mustache"] == 1 else 6), Color(0.15, 0.1, 0.08))

# Давід на повний зріст (без рук)
static func body(v: CanvasItem, look: Dictionary, body_col: Color, step: float, y: float, flip: float):
	v.draw_rect(Rect2(-13, 24, 26, 5), Color(0, 0, 0, 0.35))
	capsule(v, Vector2(-6, 10 + y), Vector2(-6 + step, 21), 3.5, look["pants"])
	capsule(v, Vector2(6, 10 + y), Vector2(6 - step, 21), 3.5, look["pants"])
	capsule(v, Vector2(-7 + step, 24), Vector2(-4 + step + flip * 2.0, 24), 2.5, Color.WHITE)
	capsule(v, Vector2(5 - step, 24), Vector2(8 - step + flip * 2.0, 24), 2.5, Color.WHITE)
	capsule(v, Vector2(-4, -2 + y), Vector2(4, -2 + y), 9.0, body_col)
	v.draw_rect(Rect2(-12, 7 + y, 24, 4), look["pants"])
	if look["armor"]:
		capsule(v, Vector2(-4, y), Vector2(4, y), 6.0, Color(0.2, 0.45, 0.25))
		v.draw_rect(Rect2(-6, 1 + y, 5, 5), Color(0.14, 0.3, 0.17))
		v.draw_rect(Rect2(1, 1 + y, 5, 5), Color(0.14, 0.3, 0.17))
	if look["chain"] > 0:
		var chain_col = Color(0.85, 0.88, 0.95) if look["chain"] == 1 else Color(1.0, 0.84, 0.15)
		v.draw_polyline(PackedVector2Array([Vector2(-6, -10 + y), Vector2(0, -3 + y), Vector2(6, -10 + y)]), chain_col, 2.0)
	head(v, Vector2(0, -19 + y), look, flip)
