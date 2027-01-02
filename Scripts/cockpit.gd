extends Control
# Їзда від першої особи. Фізика дороги лишається в drive.gd, тут тільки інша картинка:
# кожна точка дороги (x - уперед, y - вбік) проєктується на екран з очей водія.

const Cars = preload("res://Scripts/cars.gd")
const Season = preload("res://Scripts/season.gd")
const Loc = preload("res://Scripts/loc.gd")

const INK = Color(0.045, 0.045, 0.07)
const AMBER = Color(1.0, 0.78, 0.25)
const EYE = 62.0     # висота очей над асфальтом
const NEAR = 34.0    # ближче нічого не малюємо
const FAR = 3400.0
const SIGN_X = 600.0 # перший знак; ялинка праворуч стоїть одразу за ним, а не перед

var d: Node2D = null # поїздка (drive.gd)
var w = 844.0
var h = 390.0
var focus = 460.0
var hor = 150.0
var eye = EYE
var head = 0.0       # куди дивиться ніс машини: вигин дороги під колесами
var jolt = Vector2.ZERO
var wheel = 0.0
var booms = []       # [місце на дорозі, час]
var hints = []       # [текст, колір, час]
var haze = Color.WHITE
var sky_top = Color.BLACK
var sky_low = Color.BLACK

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func boom(at: Vector2):
	booms.append([at, d.clock])

func hint(txt: String, col: Color):
	hints.append([txt, col, d.clock])
	if hints.size() > 3: hints.pop_front()

func setup():
	w = maxf(size.x, 320.0)
	h = maxf(size.y, 240.0)
	focus = maxf(w * 0.5, h * 0.9)
	hor = h * 0.4
	eye = EYE + d.height * 0.5
	head = tan(d.slope(d.pos.x))

# Відстань уперед і вбік відносно водія
func rel(x: float, y: float) -> Vector2:
	var depth = x - d.pos.x
	return Vector2(depth, y - d.pos.y - head * depth)

func at(depth: float, side: float, up: float = 0.0) -> Vector2:
	var k = focus / maxf(depth, NEAR)
	return Vector2(w * 0.5 + side * k, hor + (eye - up) * k) + jolt

# Точка на дорозі під курсором: туди стріляє гармата на даху
func aim_world(mouse: Vector2) -> Vector2:
	setup()
	var depth = 1100.0
	if mouse.y > hor + 6.0: depth = clampf(focus * (eye - 22.0) / (mouse.y - hor), 120.0, 1400.0)
	var side = (mouse.x - w * 0.5) * depth / focus
	return Vector2(d.pos.x + depth, d.pos.y + head * depth + side)

# Далеке тьмяніє в серпанку, уночі ще й темніє
func tone(col: Color, depth: float) -> Color:
	if d.night:
		var dark = 0.62 * clampf((depth - 260.0) / 900.0, 0.0, 1.0) + 0.14
		col = col.lerp(Color(0.015, 0.02, 0.07, col.a), dark)
	return col.lerp(Color(haze, col.a), clampf((depth - 900.0) / (FAR - 900.0), 0.0, 1.0) * 0.85)

# Чотирикутники, вужчі за піксель, не малюємо: їх не вдається поділити на трикутники
func poly(pts: PackedVector2Array, col: Color):
	var area = 0.0
	for i in range(pts.size()): area += pts[i].cross(pts[(i + 1) % pts.size()])
	if absf(area) <= 3.0: return
	# Чотирикутник малюється напряму: без поділу на трикутники це в рази дешевше
	if pts.size() == 4: draw_primitive(pts, PackedColorArray([col, col, col, col]), PackedVector2Array())
	else: draw_colored_polygon(pts, col)

# Смуга вздовж дороги між двома відстанями; lane - зсув від середини дороги
func strip(x0: float, x1: float, lane0: float, lane1: float, col: Color, up: float = 0.0):
	var a = rel(x0, d.center(x0))
	var b = rel(x1, d.center(x1))
	poly(PackedVector2Array([at(a.x, a.y + lane0, up), at(b.x, b.y + lane0, up), at(b.x, b.y + lane1, up), at(a.x, a.y + lane1, up)]), tone(col, a.x))

func _draw():
	if d == null: return
	setup()
	jolt = Vector2(randf_range(-6, 6), randf_range(-4, 4)) if d.safe > 0.5 and g_shake() else Vector2.ZERO
	if d.height <= 0.0 and d.speed > 300.0: jolt.y += sin(d.clock * 31.0) * (1.6 if absf(d.my_lane()) > d.HALF else 0.5)
	draw_sky()
	draw_road()
	draw_things()
	draw_weather()
	draw_booms()
	draw_hood()
	draw_wipers()
	draw_cabin()
	draw_mirror()
	draw_hints()
	if d.race and not d.touchy and not d.over: draw_sight()

func g_shake() -> bool:
	return d.g.settings["shake"]

func draw_sky():
	if d.night:
		sky_top = Color(0.01, 0.015, 0.06); sky_low = Color(0.09, 0.07, 0.17)
	elif d.rain:
		sky_top = Color(0.2, 0.23, 0.3); sky_low = Color(0.42, 0.46, 0.52)
	elif d.snow:
		sky_top = Color(0.44, 0.54, 0.7); sky_low = Color(0.82, 0.86, 0.92)
	elif d.season == "autumn":
		sky_top = Color(0.36, 0.42, 0.62); sky_low = Color(0.94, 0.7, 0.48)
	else:
		sky_top = Color(0.22, 0.46, 0.82); sky_low = Color(0.74, 0.86, 0.96)
	haze = sky_low
	var line = hor + jolt.y + 1.0
	draw_polygon(PackedVector2Array([Vector2(-10, -10), Vector2(w + 10, -10), Vector2(w + 10, line), Vector2(-10, line)]), PackedColorArray([sky_top, sky_top, sky_low, sky_low]))
	var turn = head * focus * 1.6 # на поворотах далечінь пливе вбік
	if d.night:
		for i in range(70):
			draw_rect(Rect2(fposmod(i * 131.7 - turn * 0.3, w), fposmod(i * 67.3, hor * 0.8), 2, 2), Color(1, 1, 1, 0.35 + 0.4 * sin(d.clock + i)))
		draw_circle(Vector2(fposmod(w * 0.74 - turn * 0.3, w), hor * 0.34), h * 0.035, Color(0.93, 0.94, 0.86))
	elif not d.rain:
		var sun = Vector2(fposmod(w * 0.72 - turn * 0.3, w), hor * 0.4)
		draw_circle(sun, h * 0.07, Color(1.0, 0.93, 0.7, 0.25))
		draw_circle(sun, h * 0.04, Color(1.0, 0.95, 0.75))
	# Пагорби і місто на обрії
	var far_col = sky_low.lerp(d.ground.darkened(0.25), 0.55)
	var hills = PackedVector2Array([Vector2(-10, line)])
	for i in range(13):
		var x = i * w / 12.0
		var u = (x + turn) / w
		hills.append(Vector2(x, line - h * (0.05 + 0.03 * sin(u * 7.0) + 0.018 * sin(u * 17.0 + 2.0))))
	hills.append(Vector2(w + 10, line))
	draw_colored_polygon(hills, far_col)
	var step = 34.0
	for i in range(int(w / step) + 2):
		var x = i * step - fposmod(turn * 1.3, step)
		var k = hash(i + int(floor(turn * 1.3 / step)))
		if k % 3 == 0: continue
		var tall = h * (0.025 + (k % 7) * 0.008)
		draw_rect(Rect2(x, line - tall, step - 8.0, tall), far_col.darkened(0.14))
		if d.night and k % 2: draw_rect(Rect2(x + 6, line - tall + 5, 4, 4), Color(1.0, 0.85, 0.45, 0.8))

func draw_road():
	var ground: Color = d.ground
	var line = hor + jolt.y
	draw_rect(Rect2(-10, line, w + 20, h - line + 10), tone(ground, FAR))
	# Шматки по 110 вздовж світу: смуги асфальту й трави біжать назустріч
	var first = int(floor((d.pos.x + NEAR) / 110.0))
	var i = first + int(FAR / 110.0)
	var asphalt = Color(0.17, 0.175, 0.2) if not d.rain else Color(0.12, 0.13, 0.17)
	var verge = Color(0.42, 0.4, 0.36) if not d.snow else Color(0.75, 0.8, 0.85)
	while i >= first:
		var x0 = maxf(i * 110.0, d.pos.x + NEAR)
		var x1 = (i + 1) * 110.0
		if x1 > x0 + 0.5:
			var alt = posmod(i, 2) == 0
			var a = rel(x0, d.center(x0))
			if x0 - d.pos.x < 1900.0:
				strip(x0, x1, -1400.0, 1400.0, ground.lightened(0.05) if alt else ground.darkened(0.05))
			strip(x0, x1, -d.HALF - 24.0, d.HALF + 24.0, verge)
			strip(x0, x1, -d.HALF, d.HALF, asphalt.lightened(0.02) if alt else asphalt)
			if a.x < 2400.0:
				for s in [-1.0, 1.0]: strip(x0, x1, s * (d.HALF - 12.0), s * (d.HALF - 7.0), Color(0.92, 0.92, 0.88))
				for s in [-1.0, 1.0]: strip(x0, x1, s * 3.0, s * 7.0, Color(0.95, 0.75, 0.2))
				var dash0 = maxf(i * 110.0, x0)
				if i * 110.0 + 55.0 > dash0 + 0.5:
					for lane in [-90.0, 90.0]: strip(dash0, i * 110.0 + 55.0, lane - 2.5, lane + 2.5, Color(0.9, 0.9, 0.85))
				# відбійники зі стовпчиками
				for s in [-1.0, 1.0]:
					var b = rel(x1, d.center(x1))
					var p0 = at(a.x, a.y + s * d.EDGE, 20.0)
					var p1 = at(b.x, b.y + s * d.EDGE, 20.0)
					draw_line(p0, p1, tone(Color(0.66, 0.69, 0.74), a.x), maxf(1.0, 6.0 * focus / maxf(a.x, 90.0)))
					draw_line(at(a.x, a.y + s * d.EDGE), p0, tone(Color(0.3, 0.31, 0.35), a.x), maxf(1.0, 5.0 * focus / maxf(a.x, 90.0)))
		i -= 1
	for m in d.marks:
		var r = rel(m.x, m.y)
		if r.x > NEAR and r.x < 500.0: draw_circle(at(r.x, r.y), 4.5 * focus / r.x * 0.6, Color(0.03, 0.03, 0.04, 0.4))

# Усе на дорозі й обабіч, від дальнього до ближнього
func draw_things():
	var list = [] # [відстань, вид, дані, зсув убік]
	for t in d.things:
		var r = rel(t["x"], d.center(t["x"]) + t["lane"])
		if r.x > NEAR and r.x < FAR: list.append([r.x, "thing", t, r.y])
	var from = int(d.pos.x / 150.0)
	for i in range(from, from + int(FAR * 0.62 / 150.0)):
		for s in [-1.0, 1.0]:
			var k = hash(i * 31 + int(s))
			var kind = (k / 7) % 9
			var x = i * 150.0 + k % 80
			var off = s * (330.0 + (k / 100) % 560)
			if not d.race and absf(x - d.length) < 420.0 and s < 0: continue
			if kind == 7: off = s * (d.EDGE + 22.0)
			if s > 0 and fposmod(SIGN_X - x, 2400.0) < 700.0 and off < 620.0: continue # не затуляти знак
			var r = rel(x, d.center(x) + off)
			if r.x > 60.0 and absf(r.y) * focus / r.x < w: list.append([r.x, "side", [kind, k, s], r.y])
		if d.holidays and posmod(i, 4) == 1:
			var s = -1.0 if posmod(i, 8) == 1 else 1.0
			var r = rel(i * 150.0, d.center(i * 150.0) + s * 300.0)
			if r.x > 60.0: list.append([r.x, "fir", null, r.y])
	for b in d.bullets:
		var r = rel(b["pos"].x, b["pos"].y)
		if r.x > NEAR and r.x < FAR: list.append([r.x, "bullet", b, r.y])
	if not d.race:
		var r = rel(d.length, d.center(d.length))
		if r.x > NEAR and r.x < FAR:
			list.append([r.x, "finish", null, r.y])
			list.append([r.x + 60.0, "home", null, r.y - d.EDGE - 220.0])
	# Дорожні знаки кожні 2400 і арки кожні 7000
	for i in range(int(d.pos.x / 2400.0), int((d.pos.x + FAR) / 2400.0) + 1):
		var x = i * 2400.0 + SIGN_X
		if not d.race and x > d.length - 600.0: continue
		var r = rel(x, d.center(x) + d.EDGE + 70.0)
		if r.x > 60.0 and r.x < FAR: list.append([r.x, "sign", x, r.y])
	for i in range(int(d.pos.x / 7000.0), int((d.pos.x + FAR) / 7000.0) + 1):
		var x = i * 7000.0 + 4200.0
		if not d.race and x > d.length - 900.0: continue
		var r = rel(x, d.center(x))
		if r.x > NEAR and r.x < FAR: list.append([r.x, "arch", null, r.y])
	list.sort_custom(func(a, b): return a[0] > b[0])
	for o in list:
		var depth: float = o[0]
		var side: float = o[3]
		match o[1]:
			"thing": draw_thing(o[2], depth, side)
			"side": draw_side(o[2][0], o[2][1], o[2][2], depth, side)
			"fir":
				if d.firs.size() > 1:
					var k = focus / depth
					draw_texture_rect(d.firs[int(d.clock_lights()) % 2], Rect2(at(depth, side) - Vector2(55, 136) * k, Vector2(110, 143) * k), false, tone(Color.WHITE, depth))
			"bullet":
				var k = focus / depth
				var p = at(depth, side, 30.0)
				var col = Color(1.0, 0.9, 0.4) if o[2]["mine"] else Color(1.0, 0.35, 0.25)
				draw_circle(p, clampf(5.0 * k, 2.0, 12.0), Color(col, 0.45))
				draw_circle(p, clampf(2.5 * k, 1.0, 6.0), col)
			"finish": draw_finish(depth, side)
			"home": draw_house(depth, side, Color(0.5, 0.16, 0.14), 420.0, 150.0, 0)
			"sign": draw_sign(o[2], depth, side)
			"arch": draw_arch(depth, side)

# Коробка, що стоїть на дорозі: ближня стінка, видимий бік і верх
func box(depth: float, side: float, half: float, long: float, up0: float, up1: float, col: Color, inner: float = 1.0):
	var d0 = maxf(depth - long, NEAR)
	var d1 = maxf(depth + long, NEAR + 1.0)
	if side < -half:
		poly(PackedVector2Array([at(d0, side + half, up0), at(d1, side + half * inner, up0), at(d1, side + half * inner, up1), at(d0, side + half, up1)]), tone(col.darkened(0.3), depth))
	elif side > half:
		poly(PackedVector2Array([at(d0, side - half, up0), at(d1, side - half * inner, up0), at(d1, side - half * inner, up1), at(d0, side - half, up1)]), tone(col.darkened(0.3), depth))
	if eye > up1:
		poly(PackedVector2Array([at(d0, side - half, up1), at(d1, side - half * inner, up1), at(d1, side + half * inner, up1), at(d0, side + half, up1)]), tone(col.lightened(0.14), depth))
	poly(PackedVector2Array([at(d0, side - half, up0), at(d0, side + half, up0), at(d0, side + half, up1), at(d0, side - half, up1)]), tone(col, depth))

func rect3(depth: float, side: float, from: float, to: float, up0: float, up1: float, col: Color):
	poly(PackedVector2Array([at(depth, side + from, up0), at(depth, side + to, up0), at(depth, side + to, up1), at(depth, side + from, up1)]), col)

func disc(depth: float, side: float, up: float, radius: float, col: Color):
	var r = radius * focus / maxf(depth, NEAR)
	if r > 0.7: draw_circle(at(depth, side, up), r, col)

func draw_car(t: Dictionary, depth: float, side: float):
	var id: String = t["id"]
	var half = Cars.half_size(id)
	var body: String = Cars.LIST[Cars.index(id)]["body"]
	var col: Color = Color.WHITE if t.get("flash", 0.0) > d.clock else t["col"]
	var front = t["kind"] == "traffic" and (t["v"] < 0.0 or t.get("back", false))
	if front: t["back"] = true
	var tall = 1.0 if body in ["van", "suv", "pickup"] else (0.72 if body in ["sport", "hyper", "muscle"] else 0.86)
	var wide = half.y + 3.0
	poly(PackedVector2Array([at(depth - half.x, side - wide - 6), at(depth + half.x, side - wide - 4), at(depth + half.x, side + wide + 4), at(depth - half.x, side + wide + 6)]), Color(0, 0, 0, 0.35))
	var near = maxf(depth - half.x * 0.8, NEAR)
	for s in [-1.0, 1.0]: rect3(near, side, s * wide * 0.55, s * wide * 1.02, 0.0, 14.0, tone(INK, depth))
	box(depth, side, wide, half.x * 0.9, 8.0, 34.0, col)
	# Кабіна: скло темне, дах кольору машини
	var roof = 34.0 + 22.0 * tall
	var shift = half.x * (0.15 if body != "van" else 0.0) * (1.0 if front else -1.0)
	var long = half.x * (0.78 if body == "van" else (0.28 if body == "pickup" else 0.45))
	if body == "pickup": shift = half.x * 0.3 * (1.0 if front else 1.0)
	box(depth + shift, side, wide * 0.86, long, 34.0, roof, col.darkened(0.08), 0.94)
	rect3(maxf(depth + shift - long, NEAR), side, -wide * 0.72, wide * 0.72, 37.0, roof - 5.0, tone(Color(0.1, 0.16, 0.26), depth))
	var face = maxf(depth - half.x * 0.9, NEAR)
	for s in [-1.0, 1.0]:
		var lamp = Color(1.0, 0.96, 0.72) if front else Color(0.95, 0.12, 0.1)
		rect3(face, side, s * wide * 0.52, s * wide * 0.92, 21.0, 29.0, lamp.lerp(haze, clampf((depth - 1500.0) / 2400.0, 0.0, 0.7)))
		if d.night: disc(face, side + s * wide * 0.72, 25.0, 17.0, Color(lamp, 0.22))
	rect3(face, side, -wide * 0.25, wide * 0.25, 13.0, 19.0, tone(Color(0.86, 0.88, 0.9), depth))
	if t["kind"] == "gang":
		disc(depth, side, roof + 9.0, 10.0, tone(INK, depth))
		disc(depth, side, roof + 9.0, 7.0, tone(Color(0.85, 0.65, 0.5), depth))
		rect3(depth, side, -6.0, 18.0, roof + 2.0, roof + 7.0, tone(Color(0.25, 0.27, 0.32), depth))
		var p = at(depth, side, roof + 30.0)
		var len_ = clampf(68.0 * focus / depth, 26.0, 90.0)
		draw_rect(Rect2(p - Vector2(len_ * 0.5, 4), Vector2(len_, 7)), INK)
		draw_rect(Rect2(p - Vector2(len_ * 0.5 - 2, 2), Vector2((len_ - 4) * maxf(0.0, t["hp"] / t["max"]), 3)), Color(1.0, 0.25, 0.25))
	elif t["hit"] and t["v"] < 90.0:
		for i in range(3):
			var k = fposmod(d.clock + i * 0.33, 1.0)
			disc(depth, side + sin(i * 3.0) * 12.0, 40.0 + k * 60.0, 10.0 + k * 20.0, Color(0.3, 0.3, 0.32, 0.5 * (1.0 - k)))

func draw_thing(t: Dictionary, depth: float, side: float):
	var bob = sin(d.clock * 5.0 + t["x"]) * 3.0
	match t["kind"]:
		"traffic", "gang":
			# хто порівнявся з нами, той плавно виїжджає за край скла
			if depth > 60.0: draw_car(t, depth, side + signf(side) * maxf(0.0, 150.0 - depth) * 1.6)
		"coin":
			var up = 74.0 if t["air"] else 22.0
			var k = focus / depth
			var spin = absf(cos(d.clock * 4.0 + t["x"] * 0.01)) * 0.75 + 0.25
			disc(depth, side, 0.0, 6.0, Color(0, 0, 0, 0.25))
			draw_set_transform(at(depth, side, up + bob), 0.0, Vector2(spin, 1.0) * k)
			draw_circle(Vector2.ZERO, 14, tone(Color(0.45, 0.28, 0.03), depth))
			draw_circle(Vector2.ZERO, 11.5, tone(Color(1.0, 0.8, 0.2), depth))
			draw_circle(Vector2(-2, -2), 6, tone(Color(1.0, 0.94, 0.6), depth))
			draw_set_transform(Vector2.ZERO)
		"nitro", "repair":
			var col = Color(0.2, 0.8, 1.0) if t["kind"] == "nitro" else Color(0.3, 0.95, 0.45)
			disc(depth, side, 28.0 + bob, 36.0, Color(col, 0.2))
			if t["kind"] == "nitro":
				box(depth, side, 11.0, 9.0, 10.0 + bob, 44.0 + bob, col.darkened(0.15))
				rect3(maxf(depth - 9.0, NEAR), side, -6.0, 6.0, 44.0 + bob, 50.0 + bob, tone(Color(0.75, 0.78, 0.84), depth))
				rect3(maxf(depth - 9.0, NEAR), side, -3.0, 3.0, 16.0 + bob, 38.0 + bob, Color.WHITE)
			else:
				box(depth, side, 20.0, 12.0, 10.0 + bob, 40.0 + bob, Color(0.85, 0.2, 0.18))
				rect3(maxf(depth - 12.0, NEAR), side, -3.0, 3.0, 15.0 + bob, 35.0 + bob, Color.WHITE)
				rect3(maxf(depth - 12.0, NEAR), side, -10.0, 10.0, 22.0 + bob, 28.0 + bob, Color.WHITE)
		"oil":
			var pts = PackedVector2Array()
			for i in range(14):
				var a = i * TAU / 14.0
				pts.append(at(depth + cos(a) * 42.0, side + sin(a) * 40.0))
			poly(pts, Color(0.03, 0.03, 0.05, 0.9))
			disc(depth + 8.0, side - 10.0, 0.0, 5.0, Color(0.55, 0.35, 0.8, 0.6))
		"ramp":
			var d0 = maxf(depth - 55.0, NEAR)
			var d1 = maxf(depth + 55.0, NEAR + 1.0)
			poly(PackedVector2Array([at(d0, side - 40), at(d0, side + 40), at(d1, side + 44, 24.0), at(d1, side - 44, 24.0)]), tone(Color(0.62, 0.42, 0.2), depth))
			for i in range(2):
				var k = 0.22 + i * 0.34
				var x0 = lerpf(d0, d1, k)
				var x1 = lerpf(d0, d1, k + 0.18)
				poly(PackedVector2Array([at(x0, side - 22, 24.0 * k), at(x1, side, 24.0 * (k + 0.18)), at(x0, side + 22, 24.0 * k), at(lerpf(d0, d1, k + 0.07), side, 24.0 * (k + 0.07))]), tone(AMBER, depth))
			rect3(d1, side, -44.0, 44.0, 20.0, 27.0, tone(Color(0.85, 0.2, 0.15), depth))
		"block":
			for s in [-30.0, 30.0]: rect3(depth, side + s, -3.0, 3.0, 0.0, 14.0, tone(INK, depth))
			for i in range(6): rect3(depth, side, -36.0 + i * 12.0, -24.0 + i * 12.0, 12.0, 34.0, tone(Color(0.95, 0.35, 0.12) if i % 2 == 0 else Color.WHITE, depth * 0.6))
			if fposmod(d.clock, 0.8) < 0.4:
				disc(depth, side, 42.0, 22.0, Color(1.0, 0.65, 0.1, 0.25))
				disc(depth, side, 42.0, 7.0, Color(1.0, 0.65, 0.1))

func draw_house(depth: float, side: float, roof: Color, width: float, tall: float, seed_: int):
	var half = width * 0.5
	var wall = Color(0.8, 0.74, 0.62) if seed_ % 2 == 0 else Color(0.68, 0.7, 0.76)
	box(depth, side, half, 55.0, 0.0, tall, wall)
	var face = maxf(depth - 55.0, NEAR)
	var ridge = at(face, side, tall + tall * 0.55)
	poly(PackedVector2Array([at(face, side - half - 12, tall), ridge, at(face, side + half + 12, tall)]), tone(Color.WHITE if d.snow else roof, depth))
	var lit = Color(1.0, 0.85, 0.45) if d.night else Color(0.2, 0.3, 0.45)
	var n = int(width / 90.0)
	for i in range(n):
		var x = -half + width * (i + 0.5) / n
		if i == n / 2: rect3(face, side + x, -14.0, 14.0, 0.0, tall * 0.62, tone(Color(0.35, 0.2, 0.12), depth))
		else: rect3(face, side + x, -18.0, 18.0, tall * 0.34, tall * 0.72, tone(lit, depth * (0.3 if d.night else 1.0)))
	if d.holidays:
		for k in range(int(width / 18.0)):
			disc(face, side - half + k * 18.0 + 6.0, tall - (4.0 if k % 2 else 9.0), 4.0, Season.LIGHTS[(k + int(d.clock_lights())) % 4])

func draw_side(kind: int, k: int, s: float, depth: float, side: float):
	match kind:
		0, 1, 2, 3:
			var leaf = Color(0.78, 0.85, 0.9) if d.snow else Color(0.13, 0.33, 0.15).lerp(d.ground, 0.2)
			if not d.snow and d.season == "autumn": leaf = [Color(0.8, 0.45, 0.1), Color(0.68, 0.22, 0.1), Color(0.78, 0.65, 0.16), Color(0.3, 0.36, 0.14)][k % 4]
			elif not d.snow and d.season == "spring" and k % 3 == 0: leaf = Color(0.92, 0.68, 0.76)
			rect3(depth, side, -8.0, 8.0, 0.0, 60.0, tone(Color(0.3, 0.2, 0.12), depth))
			disc(depth, side, 92.0, 48.0, tone(leaf.darkened(0.35), depth))
			disc(depth, side - 8.0, 106.0, 36.0, tone(leaf.darkened(0.12), depth))
			disc(depth, side - 18.0, 118.0, 18.0, tone(leaf.lightened(0.1), depth))
			if d.holidays and k % 3 == 0:
				for i in range(9): disc(depth, side + cos(i * 2.4) * (10.0 + i * 3.6), 92.0 + sin(i * 2.4) * (10.0 + i * 3.6), 3.5, Season.LIGHTS[(i + int(d.clock_lights())) % 4])
		4, 5:
			var bush = Color(0.7, 0.78, 0.84) if d.snow else (Color(0.55, 0.36, 0.12) if d.season == "autumn" else Color(0.16, 0.38, 0.16))
			disc(depth, side, 14.0, 24.0, tone(bush.darkened(0.3), depth))
			disc(depth, side + 24.0, 10.0, 18.0, tone(bush.darkened(0.15), depth))
		6: draw_house(depth, side + s * 110.0, [Color(0.5, 0.2, 0.15), Color(0.28, 0.32, 0.4), Color(0.42, 0.3, 0.18)][k % 3], 190.0, 90.0, k)
		7:
			rect3(depth, side, -3.5, 3.5, 0.0, 170.0, tone(Color(0.25, 0.26, 0.3), depth))
			rect3(depth, side - s * 22.0, -24.0, 24.0, 166.0, 172.0, tone(Color(0.25, 0.26, 0.3), depth))
			if d.night: disc(depth, side - s * 42.0, 162.0, 44.0, Color(1.0, 0.85, 0.5, 0.14))
			disc(depth, side - s * 42.0, 162.0, 9.0, Color(1.0, 0.92, 0.65))

# Текст на щиті, що росте разом зі щитом
func label(depth: float, side: float, up: float, txt: String, px: float, width: float, col: Color):
	var k = focus / depth
	if px * k < 4.0: return
	draw_set_transform(at(depth, side, up), 0.0, Vector2(k, k))
	var f = ThemeDB.fallback_font
	var size_ = int(px)
	while size_ > 8 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > width: size_ -= 1
	draw_string(f, Vector2(-width * 0.5, size_ * 0.36), txt, HORIZONTAL_ALIGNMENT_CENTER, width, size_, col)
	draw_set_transform(Vector2.ZERO)

# До будинку - скільки лишилося, у гонці - скільки вже проїхано
func draw_sign(x: float, depth: float, side: float):
	var km = (x if d.race else d.length - x) / d.KM
	for s in [-40.0, 40.0]: rect3(depth, side + s, -4.0, 4.0, 0.0, 70.0, tone(Color(0.3, 0.31, 0.35), depth))
	rect3(depth, side, -68.0, 68.0, 66.0, 138.0, tone(Color(0.92, 0.94, 0.96), depth))
	rect3(depth, side, -64.0, 64.0, 70.0, 134.0, tone(Color(0.07, 0.27, 0.62), depth))
	label(depth, side, 117.0, "ЗВЯГЕЛЬ", 24.0, 118.0, tone(Color.WHITE, depth))
	label(depth, side, 88.0, ("%.1f " % km) + ("км" if Loc.lang == "ua" else "km"), 24.0, 118.0, tone(AMBER, depth))
	if d.snow: rect3(depth, side, -70.0, 70.0, 136.0, 143.0, tone(Color(0.95, 0.97, 1.0), depth))

# Арка над дорогою: на свята з гірляндою й привітанням, інакше звичайний міст
func draw_arch(depth: float, side: float):
	var half = d.HALF + 60.0
	var concrete = tone(Color(0.5, 0.52, 0.56), depth)
	for s in [-1.0, 1.0]: rect3(depth, side + s * half, -14.0, 14.0, 0.0, 232.0, concrete)
	rect3(depth, side, -half - 14.0, half + 14.0, 190.0, 232.0, Color(tone(Color(0.6, 0.12, 0.14) if d.holidays else Color(0.38, 0.4, 0.45), depth)))
	label(depth, side, 211.0, Loc.t("say1").to_upper() if d.holidays else "ЗВЯГЕЛЬ", 30.0, half * 1.15, tone(Color.WHITE, depth * 0.5))
	if d.holidays:
		for i in range(24):
			var u = i / 23.0
			disc(depth, side - half + u * half * 2.0, 186.0 - sin(fposmod(u * 4.0, 1.0) * PI) * 22.0, 5.0, Season.LIGHTS[(i + int(d.clock_lights())) % 4])

# Двірники: у дощ махають без упину, у сніг - раз на кілька секунд
func draw_wipers():
	if not d.g.settings["weather"] or not (d.rain or d.snow): return
	var sweep = 0.0
	if d.rain: sweep = 0.5 - 0.5 * cos(d.clock * 4.2)
	else:
		var t = fposmod(d.clock, 4.0)
		if t < 1.1: sweep = sin(t / 1.1 * PI)
	for x in [0.2, 0.6]:
		var base = Vector2(w * x, h * 0.9)
		var tip = base + Vector2.from_angle(lerpf(-0.06, -1.45, sweep)) * h * 0.46
		draw_line(base, tip, Color(0.06, 0.06, 0.08), 4.0)
		draw_line(base.lerp(tip, 0.3), tip, Color(0.16, 0.17, 0.2), 8.0)
		draw_circle(base, 7.0, Color(0.1, 0.1, 0.13))

func draw_finish(depth: float, side: float):
	var n = 12
	var step = d.HALF * 2.0 / n
	for i in range(n):
		for c in range(2):
			var d0 = maxf(depth + c * 30.0, NEAR)
			var y = side - d.HALF + i * step
			poly(PackedVector2Array([at(d0, y), at(d0 + 30.0, y), at(d0 + 30.0, y + step), at(d0, y + step)]), Color.WHITE if (i + c) % 2 else INK)
	for s in [-1.0, 1.0]: rect3(depth, side + s * (d.HALF + 26.0), -6.0, 6.0, 0.0, 170.0, tone(Color(0.75, 0.78, 0.84), depth))
	for i in range(n * 2):
		rect3(depth, side - d.HALF - 20.0 + i * (d.HALF * 2.0 + 40.0) / (n * 2), 0.0, (d.HALF * 2.0 + 40.0) / (n * 2), 140.0 if i % 2 else 155.0, 155.0 if i % 2 else 170.0, Color.WHITE if depth < 2400.0 else haze)

func draw_booms():
	for i in range(booms.size() - 1, -1, -1):
		var age = d.clock - booms[i][1]
		if age > 0.6:
			booms.remove_at(i)
			continue
		var r = rel(booms[i][0].x, booms[i][0].y)
		if r.x < -100.0 or r.x > FAR: continue
		var depth = maxf(r.x, 140.0)
		for k in range(7):
			var a = k * 0.9
			disc(depth, r.y + cos(a) * age * 120.0, 30.0 + absf(sin(a)) * age * 130.0, 24.0 * (1.0 - age), Color(1.0, 0.5 + 0.06 * k, 0.1, 1.0 - age))
	if d.safe > 0.5: draw_rect(Rect2(0, 0, w, h), Color(1.0, 0.1, 0.1, (d.safe - 0.5) * 0.9))

func draw_weather():
	if d.night: # фари
		for i in range(3):
			var wide = 70.0 + i * 45.0
			draw_colored_polygon(PackedVector2Array([at(70, -30), at(640, -wide), at(640, wide), at(70, 30)]), Color(1.0, 0.94, 0.7, 0.05))
	if not d.g.settings["weather"]: return
	var area = Rect2(0, 0, w, h * 0.82)
	if d.snow or not d.rain: Season.fall(self, "winter" if d.snow else Season.current(), area, d.clock, 90, Rect2(), 0.0, d.pos.x * 0.2)
	if not d.rain: return
	var pts = PackedVector2Array()
	for i in range(130):
		var y = fposmod(i * 97.0 + d.clock * 1100.0 * (1.0 + (i % 5) * 0.1), area.size.y)
		var x = fposmod(i * 173.0, w)
		var p = Vector2(x, y)
		pts.append(p)
		pts.append(p + (p - Vector2(w * 0.5, hor)).normalized() * (10.0 + d.speed * 0.03) + Vector2(0, 14))
	draw_multiline(pts, Color(0.75, 0.86, 1.0, 0.4), 1.4)

# Капот кольору своєї машини; на стрибку піднімається
func draw_hood():
	var col: Color = Cars.paint(d.car_id, d.conf)
	if d.hp <= 0.0: col = Color(0.12, 0.11, 0.11)
	elif d.safe > 0.0 and fposmod(d.safe, 0.16) > 0.08: col = col.lightened(0.45)
	if d.night: col = col.darkened(0.35)
	var lean = clampf(d.side_speed / 900.0, -0.06, 0.06) * w
	var top = h * 0.75 - d.height * 0.12 + jolt.y
	var body: String = Cars.LIST[Cars.index(d.car_id)]["body"]
	if body == "van": top += h * 0.045
	var mid = w * 0.5 - lean
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.08, h), Vector2(w * 0.24, top + h * 0.06), Vector2(mid - w * 0.14, top), Vector2(mid + w * 0.14, top), Vector2(w * 0.76, top + h * 0.06), Vector2(w * 0.92, h)]), col)
	draw_polyline(PackedVector2Array([Vector2(w * 0.08, h), Vector2(w * 0.24, top + h * 0.06), Vector2(mid - w * 0.14, top), Vector2(mid + w * 0.14, top), Vector2(w * 0.76, top + h * 0.06), Vector2(w * 0.92, h)]), col.lightened(0.35), 2.5)
	for s in [-1.0, 1.0]:
		draw_line(Vector2(mid + s * w * 0.05, top + 3), Vector2(w * 0.5 + s * w * 0.13, h), col.darkened(0.25), 3.0)
	if body in ["muscle", "sport", "hyper"]: # повітрозабірник
		draw_colored_polygon(PackedVector2Array([Vector2(mid - w * 0.045, top + h * 0.035), Vector2(mid + w * 0.045, top + h * 0.035), Vector2(mid + w * 0.06, top + h * 0.09), Vector2(mid - w * 0.06, top + h * 0.09)]), col.darkened(0.45))
	if d.boosting:
		for s in [-1.0, 1.0]:
			for i in range(5):
				var y = h * (0.45 + i * 0.09)
				var x = w * 0.5 + s * w * (0.34 + i * 0.03)
				draw_line(Vector2(x, y), Vector2(x + s * randf_range(30.0, 90.0), y + randf_range(8.0, 26.0)), Color(0.5, 0.85, 1.0, 0.7), 2.5)
	if d.race: # гармата на капоті дивиться за прицілом
		var base = Vector2(mid, top + h * 0.075)
		var to = (get_viewport().get_mouse_position() - base).normalized() if not d.touchy else Vector2.UP
		if to.y > -0.25: to = Vector2(signf(to.x) * 0.97, -0.25)
		var guns = 1 + int(d.conf.get("gun", 0) >= 3)
		for i in range(guns):
			var o = to.orthogonal() * (i * 9.0 - (guns - 1) * 4.5)
			draw_line(base + o, base + o + to * h * 0.1, Color(0.55, 0.6, 0.67), 5.0)
		draw_circle(base, h * 0.032, INK)
		draw_circle(base, h * 0.022, Color(0.3, 0.32, 0.38))
		if d.shot_wait > d.stat["rate"] - 0.05:
			draw_circle(base + to * h * 0.125, h * 0.03, Color(1.0, 0.85, 0.3, 0.9))
	if d.hp > 0.0 and d.hp < d.stat["hp"] * 0.35:
		for i in range(5):
			var t = fposmod(d.clock * 1.3 + i * 0.2, 1.0)
			draw_circle(Vector2(mid + sin(i * 4.0) * w * 0.07, top + h * 0.07 - t * h * 0.35), h * (0.02 + t * 0.07), Color(0.2, 0.2, 0.22, 0.55 * (1.0 - t)))

# Дзеркало: бандити й зустрічні позаду. Праворуч у дзеркалі те, що праворуч від машини
func draw_mirror():
	var box_ = Rect2(w - 300, 14, 252, 74)
	draw_rect(box_.grow(5), INK)
	draw_rect(box_, sky_low.darkened(0.25))
	var mid = box_.position.y + 24.0
	draw_rect(Rect2(box_.position.x, mid, box_.size.x, box_.end.y - mid), d.ground.darkened(0.25))
	var cx = box_.get_center().x
	var k_of = func(back: float): return 120.0 / (back + 120.0)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 8, mid), Vector2(cx + 8, mid), Vector2(minf(cx + 150, box_.end.x), box_.end.y), Vector2(maxf(cx - 150, box_.position.x), box_.end.y)]), Color(0.17, 0.175, 0.2))
	var behind = d.things.filter(func(t): return t["kind"] in ["traffic", "gang"] and t["x"] < d.pos.x - 20.0)
	behind.sort_custom(func(a, b): return a["x"] < b["x"])
	var danger = 0
	for t in behind:
		var back = d.pos.x - t["x"]
		if back > 1500.0: continue
		var k = k_of.call(back)
		var side = d.center(t["x"]) + t["lane"] - d.pos.y + head * back
		var p = Vector2(cx + side * k * 0.85, mid + 44.0 * k)
		var wide = clampf(52.0 * k, 5.0, 46.0)
		if p.x < box_.position.x + wide * 0.5 or p.x > box_.end.x - wide * 0.5: continue
		draw_rect(Rect2(p - Vector2(wide * 0.5, wide * 0.6), Vector2(wide, wide * 0.6)), t["col"])
		for s in [-0.32, 0.32]: draw_circle(p + Vector2(wide * s, -wide * 0.18), maxf(1.0, wide * 0.08), Color(1.0, 0.95, 0.7))
		if t["kind"] == "gang":
			draw_rect(Rect2(p - Vector2(wide * 0.5, wide * 0.6), Vector2(wide, wide * 0.6)), Color(1.0, 0.25, 0.25), false, 2.0)
			danger += 1
	draw_rect(box_, Color(0.75, 0.78, 0.84) if danger == 0 or fposmod(d.clock, 0.5) > 0.25 else Color(1.0, 0.25, 0.25), false, 2.0)
	# Хто порівнявся збоку, того не видно ні спереду, ні в дзеркалі: стрілка біля краю
	for t in d.things:
		if t["kind"] != "gang" or t.has("dead"): continue
		var dx = t["x"] - d.pos.x
		if dx < -250.0 or dx > 160.0: continue
		var side = signf(t["lane"] - d.my_lane())
		if side == 0.0: side = 1.0
		var p = Vector2(w * 0.5 + side * (w * 0.5 - 68.0), h * 0.5)
		draw_colored_polygon(PackedVector2Array([p + Vector2(side * 18, 0), p + Vector2(-side * 10, -20), p + Vector2(-side * 10, 20)]), Color(1.0, 0.25, 0.25, 0.9))

# Стійки лобового скла, панель і кермо
func draw_cabin():
	var dark = Color(0.05, 0.05, 0.075)
	for s in [-1.0, 1.0]:
		var edge = w * 0.5 + s * w * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(edge, -5), Vector2(edge - s * w * 0.012, -5), Vector2(edge - s * w * 0.05, h), Vector2(edge, h)]), dark)
	var top = h * 0.9
	draw_colored_polygon(PackedVector2Array([Vector2(-5, h + 5), Vector2(-5, top + h * 0.03), Vector2(w * 0.3, top), Vector2(w * 0.7, top), Vector2(w + 5, top + h * 0.03), Vector2(w + 5, h + 5)]), dark)
	draw_polyline(PackedVector2Array([Vector2(0, top + h * 0.03), Vector2(w * 0.3, top), Vector2(w * 0.7, top), Vector2(w, top + h * 0.03)]), Color(0.3, 0.32, 0.4), 2.0)
	var turn = clampf(d.side_speed / maxf(d.stat["grip"], 1.0), -1.0, 1.0)
	wheel = lerpf(wheel, turn * 1.25, 0.25)
	var c = Vector2(w * 0.5, h * 1.055)
	var r = h * 0.2
	draw_arc(c, r, 0, TAU, 48, Color(0.02, 0.02, 0.03), r * 0.2)
	draw_arc(c, r * 1.02, PI, TAU, 32, Color(0.24, 0.25, 0.3), 2.0)
	for a in [PI, 0.0, PI * 0.5]: draw_line(c, c + Vector2.from_angle(a + wheel) * r, Color(0.09, 0.09, 0.12), r * 0.13)
	draw_circle(c + Vector2.from_angle(-PI * 0.5 + wheel) * r, r * 0.07, AMBER)
	draw_circle(c, r * 0.3, Color(0.12, 0.12, 0.16))
	# руки на кермі
	for a in [PI * 1.17, PI * 1.83]:
		var p = c + Vector2.from_angle(a + wheel) * r
		draw_line(p, p + Vector2(signf(cos(a)) * r * 0.55, r * 0.9), Color(0.11, 0.11, 0.14), r * 0.24)
		draw_circle(p, r * 0.13, Color(0.85, 0.65, 0.5))

func draw_hints():
	var f = ThemeDB.fallback_font
	for i in range(hints.size() - 1, -1, -1):
		var age = d.clock - hints[i][2]
		if age > 1.2:
			hints.remove_at(i)
			continue
		var p = Vector2(0, h * 0.6 - age * 34.0 - (hints.size() - 1 - i) * 24.0)
		var col: Color = hints[i][1]
		draw_string_outline(f, p, hints[i][0], HORIZONTAL_ALIGNMENT_CENTER, w, 22, 6, Color(0, 0, 0, 0.8 * (1.2 - age)))
		draw_string(f, p, hints[i][0], HORIZONTAL_ALIGNMENT_CENTER, w, 22, Color(col, minf(1.0, (1.2 - age) * 2.0)))

func draw_sight():
	var m = get_viewport().get_mouse_position()
	draw_arc(m, 13, 0, TAU, 28, Color(1.0, 0.35, 0.3), 2.0)
	for i in range(4):
		var v = Vector2.from_angle(i * PI * 0.5)
		draw_line(m + v * 8, m + v * 19, Color(1.0, 0.35, 0.3), 2.0)
