extends Node
# Життя навколо сховища в лобі: перехожі, машина на дорозі, кіт на даху, бочка з вогнем,
# салюти в небі та репліки Давида. Усе реагує на натискання.
# Координати ті самі, що й у сцени меню (bg_node), тож камера рухає все разом

const Cars = preload("res://Scripts/cars.gd")
const Season = preload("res://Scripts/season.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const Loc = preload("res://Scripts/loc.gd")
const Street = preload("res://Scripts/lobby_street.gd")

const CAT = Vector2(292, -316)
const BARREL = Vector2(-92, 22)
const GIFT = Vector2(205, 38)
const MAX_BURSTS = 6
const SLEIGH_TIME = 9.0
const INK_LINE = Color(0.045, 0.045, 0.07)
const SPARKS = 34
const COLORS = [Color(1.0, 0.35, 0.35), Color(1.0, 0.82, 0.25), Color(0.35, 0.85, 1.0), Color(0.55, 1.0, 0.5), Color(0.9, 0.5, 1.0), Color(1.0, 0.95, 0.9)]
const PHRASES = 8

var back: Node2D = null # позаду будинку: перехожі та салюти
var front: Node2D = null # перед будинком: кіт, бочка, репліки
var car: Node2D = null
var dot: Texture2D = null
var car_id = "zhuk"
var clock = 0.0
var season = "winter"

var bursts = [] # {"at", "t", "col", "up"}: ракета летить, потім розсипається
var next_burst = 2.0
var shooting = -1.0
var car_wait = 3.0
var honk_flash = 0.0
var cat_jump = 0.0
var flare = 0.0
var phrase = ""
var phrase_t = 0.0
var hop = 0.0
var wave = 0.0 # сніговик вітається
var gift_ready = false # подарунок дня ще не забрали
var sleigh = -1.0 # скільки секунд летить Санта; -1 - не летить
var sleigh_wait = 8.0
var holidays = false
var last_phrase = -1
var door_open = {"cafe": 0.0, "bar": 0.0} # скільки ще секунд двері відчинені
var busy = true # перехожі, машина й салюти (налаштування «Рух на вулиці»)

func setup(parent: Node, stage: Node2D):
	season = Season.current()
	holidays = Season.holidays()
	back = Node2D.new()
	back.draw.connect(_draw_back)
	parent.add_child(back)
	parent.move_child(back, stage.get_index())
	dot = make_dot()
	front = Node2D.new()
	front.draw.connect(_draw_front)
	stage.add_child(front)
	car = Node2D.new()
	car.scale = Vector2(0.72, 0.72)
	car.position = Vector2(-1700, 158) # по дорозі, щоб не затуляла тротуар з колонками й іншим
	car.visible = false
	car.draw.connect(_draw_car)
	front.add_child(car)

# Нерухоме (вулиця, сніг на даху) малюється разом зі сховищем в одну картинку й нічого не коштує щокадру
func decorate(art: Node2D):
	var street = Street.new()
	street.winter = season == "winter"
	street.show_behind_parent = true
	art.add_child(street)
	if season == "winter":
		var snow = Node2D.new()
		snow.draw.connect(_draw_snow_caps.bind(snow))
		art.add_child(snow)

# Кружечок-картинка: сотню таких відеокарта малює за раз, а кожне коло draw_circle - окремо
static func make_dot() -> Texture2D:
	var img = Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for y in range(24):
		for x in range(24):
			img.set_pixel(x, y, Color(1, 1, 1, clampf(11.5 - Vector2(x - 11.5, y - 11.5).length(), 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func glow(at: Vector2, r: float, col: Color):
	front.draw_texture_rect(dot, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

func sound(id: String, loudness: float = 1.0):
	if is_inside_tree(): get_tree().call_group("sfx", "play", id, loudness)

func update(delta: float, stage: Node2D):
	clock += delta
	back.position = stage.position
	back.scale = stage.scale
	honk_flash = maxf(0.0, honk_flash - delta)
	cat_jump = maxf(0.0, cat_jump - delta)
	flare = maxf(0.0, flare - delta)
	phrase_t = maxf(0.0, phrase_t - delta)
	hop = maxf(0.0, hop - delta)
	wave = maxf(0.0, wave - delta)
	for id in door_open: door_open[id] = maxf(0.0, door_open[id] - delta)
	var g = get_node("/root/Global")
	busy = g.settings["street"]
	# Машина проїжджає, потім пауза. Виїжджає і зникає далеко за краєм найширшого огляду
	car.visible = busy and car_wait <= 0.0
	if not busy: pass
	elif car_wait > 0.0:
		car_wait -= delta
		if car_wait <= 0.0:
			car_id = Cars.LIST[randi() % Cars.LIST.size()]["id"]
			car.position.x = -1700.0
			car.queue_redraw()
	else:
		car.position.x += delta * 210.0
		if car.position.x > 1750.0:
			car_wait = randf_range(3.0, 8.0)
			car.position.x = -1700.0
	# Взимку під Новий рік хтось у місті запускає салюти
	if season == "winter":
		if busy: next_burst -= delta
		if next_burst <= 0.0:
			next_burst = randf_range(2.5, 6.0)
			firework(Vector2(randf_range(-260, 620), randf_range(-440, -330)), false)
	elif shooting < 0.0 and randf() < delta * 0.08:
		shooting = 0.0
	if shooting >= 0.0:
		shooting += delta
		if shooting > 0.9: shooting = -1.0
	if sleigh >= 0.0:
		sleigh += delta
		if sleigh > SLEIGH_TIME: sleigh = -1.0
	elif holidays:
		sleigh_wait -= delta
		if sleigh_wait <= 0.0: santa(false)
	for i in range(bursts.size() - 1, -1, -1):
		var b = bursts[i]
		var before = b["t"]
		b["t"] += delta
		if before < b["up"] and b["t"] >= b["up"] and b["loud"]: sound("boom", 0.22)
		if b["t"] > b["up"] + 1.3: bursts.remove_at(i)

func redraw():
	back.queue_redraw()
	front.queue_redraw()

# Санта пролітає над дахами. На свята сам, а ще його можна покликати дотиком до місяця
func santa(loud: bool = true):
	sleigh_wait = randf_range(25.0, 45.0)
	if sleigh >= 0.0: return
	sleigh = 0.0
	if loud:
		sleigh = 1.6 # покликаний з'являється одразу, а не з-за краю
		sound("ding", 0.6)

func firework(at: Vector2, loud: bool = true):
	if bursts.size() >= MAX_BURSTS: return
	bursts.append({"at": at, "t": 0.0, "up": 0.55, "col": COLORS[randi() % COLORS.size()], "loud": loud})
	if loud: sound("nitro", 0.18)

func say(money: int):
	var key = "say_broke"
	if money > 0 or randf() < 0.5:
		var n = randi() % PHRASES
		if n == last_phrase: n = (n + 1) % PHRASES
		last_phrase = n
		key = "say%d" % n
	phrase = Loc.t(key)
	phrase_t = 2.6
	hop = 0.45
	sound("jump", 0.4)

# Натискання в координатах сцени. hero - де зараз стоїть Давид. Повертає true, якщо на щось натрапили
func tap(at: Vector2, hero: Vector2, money: int) -> bool:
	if Rect2(hero + Vector2(-48, -75), Vector2(96, 150)).has_point(at):
		say(money)
		return true
	if season == "winter" and Rect2(Street.SNOWMAN + Vector2(-28, -100), Vector2(56, 100)).has_point(at):
		wave = 2.0
		sound("ding", 0.5)
		return true
	if at.distance_to(CAT + Vector2(0, -8)) < 30.0:
		cat_jump = 0.7
		sound("meow", 0.6)
		return true
	if Rect2(BARREL + Vector2(-26, -70), Vector2(52, 74)).has_point(at):
		flare = 1.2
		sound("smoke", 0.5)
		return true
	for door in [["cafe", Rect2(Street.KIOSK.end.x - 52, Street.KIOSK.end.y - 100, 40, 100)], ["bar", Rect2(Street.BAR.end.x - 72, Street.BAR.end.y - 96, 48, 96)]]:
		if door[1].has_point(at):
			door_open[door[0]] = 3.5
			sound("ding", 0.7)
			return true
	if car.visible and Rect2(car.position + Vector2(0, -75), Vector2(210, 85)).has_point(at):
		honk_flash = 0.6
		sound("honk", 0.6)
		car.queue_redraw()
		return true
	if at.y < -330.0 or (at.y < -200.0 and (at.x < 60.0 or at.x > 380.0)):
		firework(at)
		return true
	return false

func _draw_car():
	Cars.side(car, Vector2.ZERO, car_id, {})
	for i in range(2): car.draw_circle(Vector2(286 + i * 12, -24), 10.0 + i * 9.0, Color(1.0, 0.95, 0.7, 0.16))

func _draw_back():
	for b in bursts:
		var col: Color = b["col"]
		var at: Vector2 = b["at"]
		if b["t"] < b["up"]:
			var k = b["t"] / b["up"]
			var p = Vector2(at.x, lerpf(-40.0, at.y, 1.0 - (1.0 - k) * (1.0 - k)))
			back.draw_line(p, p + Vector2(0, 26.0 * (1.0 - k) + 6.0), Color(1.0, 0.8, 0.5, 0.8), 2.0)
			continue
		var t = (b["t"] - b["up"]) / 1.3
		var out = 1.0 - pow(1.0 - t, 3.0)
		var fade = 1.0 - t * t
		back.draw_circle(at, 110.0 * out, Color(col, 0.05 * (1.0 - t)))
		var pts = PackedVector2Array()
		for i in range(SPARKS):
			var d = Vector2.from_angle(i * 2.399963) * (95.0 if i % 3 else 60.0)
			var p = at + d * out + Vector2(0, 55.0 * t * t)
			pts.append(p - d * 0.09 * (1.0 - t))
			pts.append(p)
		back.draw_multiline(pts, Color(col, fade), 2.4)
	if shooting >= 0.0:
		var p = Vector2(-260, -470) + Vector2(520, 170) * shooting
		back.draw_line(p, p - Vector2(56, 18) * (1.0 - shooting), Color(0.9, 0.95, 1.0, 1.0 - shooting), 2.0)
	if busy:
		for i in range(3): _walker(i)
	if sleigh >= 0.0: _sleigh()

# Чотири олені парами, сани з Сантою, за ними іскри та подарунки, що сиплються з мішка
func _sleigh():
	var head = Vector2(-620.0 + sleigh * 1900.0 / SLEIGH_TIME, -356.0 + sin(sleigh * 2.2) * 8.0)
	var dark = Color(0.07, 0.06, 0.1)
	var fur = Color(0.55, 0.36, 0.22)
	var red = Color(0.82, 0.12, 0.16)
	var gold = Color(1.0, 0.82, 0.3)
	var pts = []
	for i in range(3):
		var at = head + Vector2(-i * 46.0, sin(sleigh * 7.0 + i * 1.4) * 4.0)
		pts.append(at)
		var run = sin(sleigh * 11.0 + i * 2.0)
		for leg in [[-9.0, -1.0], [9.0, 1.0]]:
			back.draw_line(at + Vector2(leg[0], 2), at + Vector2(leg[0] + run * leg[1] * 9.0, 15), fur.darkened(0.35), 3.0)
		back.draw_line(at + Vector2(-10, 0), at + Vector2(10, 0), fur, 10.0)
		back.draw_line(at + Vector2(9, -2), at + Vector2(16, -12), fur, 5.0)
		back.draw_line(at + Vector2(15, -13), at + Vector2(22, -11), fur, 6.0)
		for s in [[-3.0, -9.0], [4.0, -10.0]]:
			back.draw_polyline(PackedVector2Array([at + Vector2(16, -15), at + Vector2(16 + s[0], -15 + s[1]), at + Vector2(16 + s[0] * 2.0, -17 + s[1])]), Color(0.75, 0.6, 0.4), 1.6)
		back.draw_rect(Rect2(at + Vector2(-3, -6), Vector2(3, 11)), red)
		if i == 0:
			glow_on(back, at + Vector2(24, -11), 7.0, Color(1.0, 0.2, 0.15, 0.4))
			glow_on(back, at + Vector2(23, -11), 2.6, Color(1.0, 0.25, 0.2))
	var sled = head + Vector2(-178, 2)
	back.draw_line(pts[2] + Vector2(-10, -2), sled + Vector2(26, -6), gold.darkened(0.2), 1.2)
	back.draw_line(pts[0] + Vector2(-10, -2), pts[2] + Vector2(-10, -2), gold.darkened(0.2), 1.2)
	# Мішок, Санта й самі сани
	back.draw_circle(sled + Vector2(-16, -20), 14.0, Color(0.42, 0.28, 0.16))
	back.draw_circle(sled + Vector2(8, -18), 10.0, red)
	back.draw_circle(sled + Vector2(9, -30), 6.5, Color(0.95, 0.75, 0.62))
	back.draw_circle(sled + Vector2(11, -25), 5.5, Color(0.96, 0.97, 1.0))
	back.draw_colored_polygon(PackedVector2Array([sled + Vector2(2, -34), sled + Vector2(15, -34), sled + Vector2(-3, -45)]), red)
	glow_on(back, sled + Vector2(-3, -45), 3.2, Color.WHITE)
	var body = PackedVector2Array([sled + Vector2(-32, -20), sled + Vector2(-20, -8), sled + Vector2(20, -9), sled + Vector2(30, -20), sled + Vector2(26, 6), sled + Vector2(-26, 6)])
	back.draw_colored_polygon(body, red.darkened(0.15))
	back.draw_polyline(body + PackedVector2Array([body[0]]), dark, 1.5)
	back.draw_line(sled + Vector2(-24, -1), sled + Vector2(24, -1), gold, 2.0)
	back.draw_polyline(PackedVector2Array([sled + Vector2(-34, 13), sled + Vector2(28, 13), sled + Vector2(38, 4), sled + Vector2(33, 1)]), gold, 2.4)
	for i in range(18): # іскри
		var k = fposmod(sleigh * 1.4 + i * 0.061, 1.0)
		glow_on(back, sled + Vector2(-34.0 - k * 130.0, 8.0 + sin(i * 2.7 + sleigh * 5.0) * 9.0 + k * 10.0), 2.6 * (1.0 - k), Color(1.0, 0.9, 0.55, 1.0 - k))
	for i in range(4): # подарунки падають
		var k = fposmod(sleigh * 0.8 + i * 0.25, 1.0)
		var at = sled + Vector2(-30.0 - k * 60.0, -10.0 + k * k * 150.0)
		var col: Color = [red, Color(0.15, 0.55, 0.25), Color(0.12, 0.4, 0.8), gold][i]
		back.draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color(col, 1.0 - k))
		back.draw_rect(Rect2(at - Vector2(1, 5), Vector2(2, 10)), Color(1, 1, 1, 1.0 - k))

func glow_on(v: CanvasItem, at: Vector2, r: float, col: Color):
	v.draw_texture_rect(dot, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

# Перехожий на далекому тротуарі: силует із пакунком
func _walker(i: int):
	var dir = 1.0 if i != 1 else -1.0
	var speed = 26.0 + i * 9.0
	var x = fposmod(i * 613.0 + clock * speed * dir, 1700.0) - 600.0
	var step = sin(clock * speed * 0.2 + i)
	var feet = Vector2(x, -27)
	var col = Color(0.075, 0.08, 0.125)
	var rim = Color(0.35, 0.4, 0.55, 0.5)
	for s in [-1.0, 1.0]:
		back.draw_line(feet + Vector2(0, -24), feet + Vector2(step * s * 8.0, -maxf(0.0, step * s) * 3.0), col, 5.0)
	back.draw_line(feet + Vector2(0, -22), feet + Vector2(dir * 2.0, -46), col, 13.0)
	back.draw_circle(feet + Vector2(dir * 3.0, -55), 8.0, col)
	back.draw_arc(feet + Vector2(dir * 3.0, -55), 8.0, -PI * 0.9, -PI * 0.2, 8, rim, 1.5)
	if season == "winter":
		back.draw_circle(feet + Vector2(dir * 3.0, -64), 3.0, Color(0.8, 0.25, 0.25))
		back.draw_line(feet + Vector2(-4, -49), feet + Vector2(9, -49), Color(0.6, 0.18, 0.2), 3.0)
	if i == 0: back.draw_rect(Rect2(feet + Vector2(dir * 7.0 - 5, -30), Vector2(11, 12)), Color(0.28, 0.16, 0.12))

func _draw_front():
	if door_open["cafe"] > 0.0: _open_door(Rect2(Street.KIOSK.end.x - 52, Street.KIOSK.end.y - 100, 40, 100), door_open["cafe"], "door_cafe")
	if door_open["bar"] > 0.0: _open_door(Rect2(Street.BAR.end.x - 72, Street.BAR.end.y - 96, 48, 96), door_open["bar"], "door_bar")
	_barrel()
	_gift()
	_cat()
	if season == "winter":
		_garland(Vector2(-55, -300), Vector2(72, -306), 22.0, 7)
		_garland(Vector2(-422, -204), Vector2(-128, -320), 4.0, 13) # вище прапора
		_garland(Vector2(362, -306), Vector2(740, -268), 54.0, 17)
	_steam()
	if wave > 0.0: front.draw_string(ThemeDB.fallback_font, Street.SNOWMAN + Vector2(-70, -108), Loc.t("say1"), HORIZONTAL_ALIGNMENT_CENTER, 140, 14, Color(0.85, 0.95, 1.0))
	if honk_flash > 0.0 and car_wait <= 0.0:
		var p = car.position + Vector2(206, -18)
		front.draw_circle(p, 24.0, Color(1.0, 0.95, 0.7, 0.35))
		front.draw_string(ThemeDB.fallback_font, car.position + Vector2(40, -78), "БІ-БІП!", HORIZONTAL_ALIGNMENT_CENTER, 130, 17, Color(1.0, 0.9, 0.5))

# Сніг на даху сховища: пухкі горбки по краю
func _draw_snow_caps(v: Node2D):
	Street.snow_cap(v, 66, 369, -310)

# Гірлянда провисає між двома точками, лампочки блимають по черзі
func _garland(a: Vector2, b: Vector2, sag: float, count: int):
	var pts = PackedVector2Array()
	for i in range(count + 1):
		var t = float(i) / count
		pts.append(a.lerp(b, t) + Vector2(0, sin(t * PI) * sag))
	front.draw_polyline(pts, Color(0.05, 0.07, 0.06), 1.6)
	for i in range(1, count):
		var col: Color = Season.LIGHTS[i % 4]
		var on = fmod(clock * 1.6 + i * 0.7, 3.0) < 2.1
		if on: glow(pts[i] + Vector2(0, 5), 7.0, Color(col, 0.18))
		glow(pts[i] + Vector2(0, 5), 3.0, col if on else col.darkened(0.55))

# Двері відчиняються: тепле світло, господар на порозі, стулка відкинута вбік і запрошення
func _open_door(d: Rect2, left: float, key: String):
	var k = clampf(minf((3.5 - left) * 4.0, left * 4.0), 0.0, 1.0)
	front.draw_rect(d, Color(0.95, 0.7, 0.35))
	front.draw_rect(Rect2(d.position, Vector2(d.size.x, d.size.y * 0.35)), Color(1.0, 0.85, 0.55))
	var man = d.position + Vector2(d.size.x * 0.62, 38)
	front.draw_colored_polygon(PackedVector2Array([man + Vector2(-13, 40), man + Vector2(-11, 10), man + Vector2(11, 10), man + Vector2(13, 40)]), Color(0.3, 0.18, 0.14))
	front.draw_rect(Rect2(man + Vector2(-8, 40), Vector2(6, d.end.y - man.y - 40)), Color(0.14, 0.1, 0.12))
	front.draw_rect(Rect2(man + Vector2(2, 40), Vector2(6, d.end.y - man.y - 40)), Color(0.14, 0.1, 0.12))
	front.draw_circle(man, 9.0, Color(0.72, 0.5, 0.38))
	front.draw_arc(man + Vector2(0, -1), 8.0, PI * 0.9, PI * 2.1, 10, Color(0.2, 0.12, 0.08), 5.0)
	for s in [-3.0, 3.0]: front.draw_rect(Rect2(man + Vector2(s - 1, -1), Vector2(2, 2.5)), INK_LINE)
	front.draw_arc(man + Vector2(0, 3), 3.5, 0.3, PI - 0.3, 8, INK_LINE, 1.2)
	var wide = d.size.x * (1.0 - 0.72 * k)
	front.draw_colored_polygon(PackedVector2Array([d.position, d.position + Vector2(wide, 5.0 * k), Vector2(d.position.x + wide, d.end.y - 3.0 * k), Vector2(d.position.x, d.end.y)]), Color(0.25, 0.13, 0.09))
	front.draw_rect(d, INK_LINE, false, 3.0)
	front.draw_colored_polygon(PackedVector2Array([Vector2(d.position.x, d.end.y), Vector2(d.end.x, d.end.y), Vector2(d.end.x + 24, d.end.y + 20), Vector2(d.position.x - 24, d.end.y + 20)]), Color(1.0, 0.8, 0.45, 0.22 * k))
	var font = ThemeDB.fallback_font
	var txt = Loc.t(key)
	var size_ = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 18.0
	var box = Rect2(d.end.x + 8, d.position.y + 30, size_, 26) # збоку від дверей, щоб не затуляти вивіску
	front.draw_rect(box.grow(2), Color(0.05, 0.05, 0.08, k))
	front.draw_rect(box, Color(0.96, 0.95, 0.9, k))
	front.draw_string(font, box.position + Vector2(9, 18), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.07, 0.07, 0.1, k))

func _steam():
	for i in range(5):
		var t = fposmod(clock * 0.45 + i * 0.2, 1.0)
		var at = Street.KIOSK.position + Vector2(36 + (i % 3) * 16, 116 - t * 40.0)
		glow(at + Vector2(sin(clock * 2.0 + i) * 4.0, 0), 2.5 + t * 4.0, Color(1, 1, 1, 0.28 * (1.0 - t)))

# Подарунок дня: поки не забрали, підстрибує й світиться
func _gift():
	var at = GIFT
	if gift_ready:
		var pulse = 0.5 + 0.5 * sin(clock * 4.0)
		glow(at + Vector2(0, -14), 30.0 + pulse * 8.0, Color(1.0, 0.85, 0.35, 0.16 + 0.1 * pulse))
		at.y -= absf(sin(clock * 3.0)) * 7.0
	var red = Color(0.82, 0.14, 0.2) if gift_ready else Color(0.35, 0.22, 0.24)
	var band = Color(1.0, 0.82, 0.25) if gift_ready else Color(0.55, 0.48, 0.3)
	front.draw_rect(Rect2(at + Vector2(-17, -27), Vector2(34, 27)), INK_LINE)
	front.draw_rect(Rect2(at + Vector2(-15, -25), Vector2(30, 23)), red)
	front.draw_rect(Rect2(at + Vector2(-3, -25), Vector2(6, 23)), band)
	if gift_ready: # кришка з бантом
		front.draw_rect(Rect2(at + Vector2(-19, -34), Vector2(38, 9)), INK_LINE)
		front.draw_rect(Rect2(at + Vector2(-17, -32), Vector2(34, 6)), red.lightened(0.12))
		for s in [-1.0, 1.0]:
			front.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -34), at + Vector2(s * 13, -45), at + Vector2(s * 11, -33)]), band)
		front.draw_rect(Rect2(at + Vector2(-3, -36), Vector2(6, 10)), band)

func _barrel():
	var b = BARREL
	var power = 1.0 + flare * 1.4
	var flick = 0.5 + 0.5 * sin(clock * 11.0) * sin(clock * 3.7)
	front.draw_circle(b + Vector2(0, -40), 46.0 * power, Color(1.0, 0.55, 0.15, 0.07 + 0.04 * flick))
	for i in range(5): # язики полум'я
		var x = -12.0 + i * 6.0
		var h = (14.0 + 12.0 * absf(sin(clock * (7.0 + i) + i * 1.7))) * power
		var base = b + Vector2(x, -36)
		front.draw_colored_polygon(PackedVector2Array([base + Vector2(-6, 0), base + Vector2(sin(clock * 9.0 + i) * 4.0, -h), base + Vector2(6, 0)]), Color(1.0, 0.45, 0.1))
		front.draw_colored_polygon(PackedVector2Array([base + Vector2(-3, 0), base + Vector2(sin(clock * 9.0 + i) * 2.0, -h * 0.55), base + Vector2(3, 0)]), Color(1.0, 0.85, 0.3))
	for i in range(6): # іскри
		var t = fposmod(clock * 0.8 + i * 0.173, 1.0)
		front.draw_rect(Rect2(b + Vector2(sin(i * 2.3 + clock) * 14.0, -44 - t * 55.0 * power), Vector2(2, 2)), Color(1.0, 0.7, 0.25, 1.0 - t))
	Gun.part(front, b.x - 17, b.y - 38, 34, 40, Color(0.24, 0.16, 0.13))
	for y in [-32, -14]: front.draw_line(b + Vector2(-17, y), b + Vector2(17, y), Color(0.48, 0.36, 0.28), 2.5)
	for i in range(3): front.draw_circle(b + Vector2(-8 + i * 8, -23), 2.6, Color(1.0, 0.55, 0.12, 0.6 + 0.4 * flick))

func _cat():
	var up = sin(cat_jump / 0.7 * PI) * 30.0 if cat_jump > 0.0 else 0.0
	var at = CAT + Vector2(0, -up - 7.0)
	var col = Color(0.035, 0.035, 0.055)
	var rim = Color(0.55, 0.62, 0.85, 0.75)
	var wag = sin(clock * 1.7) * 7.0
	front.draw_polyline(PackedVector2Array([at + Vector2(12, -4), at + Vector2(23, -8), at + Vector2(27 + wag * 0.4, -18), at + Vector2(22 + wag, -26)]), col, 4.5)
	for leg in [[-6.0, -1.0], [-1.0, 0.4], [7.0, -0.4], [12.0, 1.0]]: # чотири лапи, у стрибку розчепірені
		var hip = at + Vector2(leg[0], -4)
		var paw = at + Vector2(leg[0] + (leg[1] * 7.0 if cat_jump > 0.0 else 0.0), 7)
		front.draw_line(hip, paw, col, 4.2)
		front.draw_line(paw, paw + Vector2(-3.5, 0), col, 3.6)
		front.draw_line(hip + Vector2(1.6, 2), paw + Vector2(1.6, -1), rim, 0.9)
	front.draw_circle(at + Vector2(4, -9), 11.0, col)
	front.draw_circle(at + Vector2(-7, -21), 8.5, col)
	for s in [-1.0, 1.0]:
		front.draw_colored_polygon(PackedVector2Array([at + Vector2(-7 + s * 8, -23), at + Vector2(-7 + s * 7, -35), at + Vector2(-7 + s * 1.5, -28)]), col)
	front.draw_arc(at + Vector2(4, -9), 11.0, -PI * 0.6, PI * 0.1, 8, rim, 1.4)
	if fposmod(clock, 4.0) > 0.16: # кліпає
		for s in [-3.5, 2.0]: front.draw_rect(Rect2(at + Vector2(-8 + s, -23), Vector2(2.4, 3.2)), Color(0.7, 1.0, 0.45))
	if cat_jump > 0.0:
		front.draw_string(ThemeDB.fallback_font, at + Vector2(-40, -42), "МЯУ!", HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color(1.0, 0.9, 0.7))

# Репліка Давида в хмаринці над головою
func draw_phrase(v: CanvasItem, head: Vector2):
	if phrase_t <= 0.0: return
	var font = ThemeDB.fallback_font
	var px = 15
	var wide = minf(250.0, font.get_string_size(phrase, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 22.0)
	while px > 10 and font.get_string_size(phrase, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide - 16.0: px -= 1
	var k = minf(1.0, minf((2.6 - phrase_t) * 8.0, phrase_t * 5.0))
	var box = Rect2(head + Vector2(-wide * 0.5, -40), Vector2(wide, 30))
	v.draw_rect(box.grow(2), Color(0.05, 0.05, 0.08, k))
	v.draw_rect(box, Color(0.96, 0.95, 0.9, k))
	v.draw_colored_polygon(PackedVector2Array([head + Vector2(-7, -10), head + Vector2(8, -10), head + Vector2(2, 2)]), Color(0.96, 0.95, 0.9, k))
	v.draw_string(font, box.position + Vector2(0, 15 + px * 0.36), phrase, HORIZONTAL_ALIGNMENT_CENTER, wide, px, Color(0.07, 0.07, 0.1, k))
