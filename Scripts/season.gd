extends RefCounted
# Пора року за датою на пристрої: взимку сніг і ялинка, навесні пелюстки, восени листя

const LEAVES = [Color(0.95, 0.6, 0.15), Color(0.8, 0.3, 0.12), Color(0.92, 0.78, 0.25)]
const LIGHTS = [Color(1.0, 0.25, 0.25), Color(0.3, 0.9, 1.0), Color(1.0, 0.85, 0.3), Color(0.5, 1.0, 0.45)]

static func current() -> String:
	for a in OS.get_cmdline_user_args(): # для перевірки: --season=autumn
		if a.begins_with("--season="): return a.get_slice("=", 1)
	var m = Time.get_date_dict_from_system()["month"]
	return "winter" if m == 12 or m <= 2 else ("spring" if m <= 5 else ("summer" if m <= 8 else "autumn"))

# Новорічні свята: вороги в шапках Санти, салюти після перемоги
static func holidays() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--season="): return a.get_slice("=", 1) == "winter"
	var d = Time.get_date_dict_from_system()
	return (d["month"] == 12 and d["day"] >= 15) or (d["month"] == 1 and d["day"] <= 14)

# Сніжинки, листя чи пелюстки над ділянкою. skip - дах, під який вони не залітають.
# wind зсуває все разом з камерою чи машиною, щоб не "їхало" за екраном
static func fall(v: CanvasItem, season: String, area: Rect2, t: float, count: int, skip: Rect2 = Rect2(), wind: float = 0.0, scroll: float = 0.0):
	if season == "summer": return
	var speed = {"winter": 55.0, "autumn": 70.0, "spring": 45.0}.get(season, 55.0)
	for i in range(count):
		var y = fposmod(i * 97.0 + t * speed * (1.0 + (i % 5) * 0.15) + scroll, area.size.y)
		var x = fposmod(i * 173.0 - wind + sin(t * (0.8 + (i % 3) * 0.3) + i) * 28.0 - y * 0.18, area.size.x)
		var p = area.position + Vector2(x, y)
		if skip.has_point(p): continue
		if season == "winter":
			v.draw_rect(Rect2(p, Vector2.ONE * (2.5 + (i % 3))), Color(1, 1, 1, 0.8)) # квадратики малюються гуртом, кола - по одному
		else:
			var col: Color = LEAVES[i % 3] if season == "autumn" else Color(1.0, 0.75, 0.85)
			var turn = Vector2.from_angle(t * 2.0 + i)
			var big = 6.0 if season == "autumn" else 3.5
			v.draw_colored_polygon(PackedVector2Array([p + turn * big, p + turn.orthogonal() * big * 0.45, p - turn * big, p - turn.orthogonal() * big * 0.45]), col)

# Ялинка з гірляндою, низом у точці at
static func fir(v: CanvasItem, at: Vector2, k: float, t: float):
	v.draw_rect(Rect2(at + Vector2(-7, -10) * k, Vector2(14, 14) * k), Color(0.32, 0.2, 0.1))
	for i in range(4):
		var w = (58.0 - i * 11.0) * k
		var y = at.y - (10.0 + i * 27.0) * k
		var tip = Vector2(at.x, y - 44.0 * k)
		v.draw_colored_polygon(PackedVector2Array([Vector2(at.x - w, y), tip, Vector2(at.x + w, y)]), Color(0.08, 0.36, 0.2).lightened(i * 0.04))
		v.draw_line(Vector2(at.x - w, y), Vector2(at.x + w, y), Color(0.92, 0.96, 1.0), 3.0 * k)
		for j in range(4):
			var bulb = Vector2(at.x - w * 0.7 + j * w * 0.47, y - (8.0 + (j % 2) * 7.0) * k)
			var on = fmod(t * 2.0 + i + j, 3.0) < 2.0
			v.draw_circle(bulb, 3.4 * k, LIGHTS[(i + j) % 4] if on else LIGHTS[(i + j) % 4].darkened(0.55))
	var top = at + Vector2(0, -138) * k
	var star = PackedVector2Array()
	for i in range(10): star.append(top + Vector2.from_angle(i * TAU / 10.0 - PI * 0.5) * (13.0 if i % 2 == 0 else 5.5) * k)
	v.draw_colored_polygon(star, Color(1.0, 0.85, 0.25))
