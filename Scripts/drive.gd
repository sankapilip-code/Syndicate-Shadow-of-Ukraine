extends Node2D
# Поїздка: шлях до будинку перед рівнем або вільна гонка без фінішу.
# Дорога йде праворуч і плавно вигинається, усі позиції на ній рахуються від її середини.

const Cars = preload("res://Scripts/cars.gd")
const Quests = preload("res://Scripts/quests.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const Loc = preload("res://Scripts/loc.gd")
const Levels = preload("res://Scripts/levels.gd")
const Season = preload("res://Scripts/season.gd")
const Sfx = preload("res://Scripts/sfx.gd")
const Fx = preload("res://Scripts/fx.gd")
const Pause = preload("res://Scripts/pause.gd")
const Touch = preload("res://Scripts/touch.gd")
const Cockpit = preload("res://Scripts/cockpit.gd")

const INK = Color(0.045, 0.045, 0.07)
const AMBER = Color(1.0, 0.78, 0.25)
const LANES = [-135.0, -45.0, 45.0, 135.0] # дві верхні - зустрічні
const HALF = 190.0
const EDGE = 262.0 # відбійник
const KM = 900.0 # стільки пікселів у «кілометрі»

var g: Node = null
var race = false
const UP = PI * 0.5 # поворот камери; на стільки ж повертаємо те, що має стояти на екрані прямо
var level = 1
var length = 0.0
var car_id = "zhuk"
var conf = {}
var stat = {}

var pos = Vector2(0, 45)
var speed = 0.0
var side_speed = 0.0
var hp = 100.0
var nitro = 50.0
var height = 0.0
var climb = 0.0
var slick = 0.0 # секунди ковзання на олії
var safe = 0.0 # невразливість після удару
var shot_wait = 0.0
var hold_fire = false # палець чи мишка ще на кнопці виду
var braking = false
var fingers = {} # палець -> місце на екрані: кермо зліва, гальмо й нітро справа
var touchy = false
var boosting = false
var over = false

var things = []
var bullets = []
var marks = []
var next_x = 1100.0
var next_gang = 5.0
var gangs_left = 0
var earned = 0
var coins = 0
var kills = 0
var near = 0
var combo = 0
var combo_time = 0.0
var clock = 0.0
var trip = 0.0

var ground = Color(0.12, 0.25, 0.12)
var season = "summer"
var holidays = false # новорічні гірлянди вздовж дороги
var firs: Array[Texture2D] = [] # ялинка, намальована заздалегідь: два кадри вогників
var snow = false
var rain = false
var night = false
var cam: Camera2D = null
var hud: Control = null
var hud_layer: CanvasLayer = null
var cockpit: Control = null # вид з кабіни; null - дорога зверху
var engine: AudioStreamPlayer = null

func _ready():
	g = get_node("/root/Global")
	race = g.race_mode
	touchy = Touch.enabled()
	level = randi_range(1, 14) if race else g.current_level
	length = 0.0 if race else 26000.0 + 900.0 * level
	car_id = str(g.menu_data.get("car_id", "zhuk"))
	conf = g.menu_data.get("cars", {}).get(car_id, Cars.new_conf())
	stat = Cars.stats(car_id, conf)
	hp = stat["hp"]
	nitro = stat["nitro"] * 0.5
	gangs_left = 9999 if race else 0 # дорогою на місце спокійно, стрілянина лише у гонці
	ground = Levels.info(level)["ground"]
	season = Season.current()
	holidays = Season.holidays()
	if holidays: bake_firs()
	snow = level == 7 or season == "winter"
	if snow: ground = ground.lerp(Color(0.78, 0.83, 0.9), 0.75)
	elif season == "autumn": ground = ground.lerp(Color(0.42, 0.3, 0.1), 0.35)
	rain = level % 4 == 2 and not snow
	night = level % 3 == 0
	cam = Camera2D.new()
	# Дорога в розрахунках іде вздовж x, а камера повернута: вперед - це вгору екрана, смуги - вліво і вправо
	cam.ignore_rotation = false
	cam.rotation = UP
	add_child(cam)
	cam.make_current()
	add_child(Sfx.new())
	add_child(Fx.new())
	add_child(Pause.new())
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 15
	add_child(hud_layer)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_on_hud_draw)
	hud_layer.add_child(hud)
	engine = AudioStreamPlayer.new()
	engine.stream = make_engine()
	engine.volume_db = -14.0
	add_child(engine)
	engine.play()
	set_view(g.settings["fpv"])
	move_camera(1.0)

# Від першої особи чи зверху. Кабіна лежить під усіма іншими шарами й закриває собою плоску дорогу
func set_view(first: bool):
	if first and cockpit == null:
		var layer = CanvasLayer.new()
		layer.layer = 1
		add_child(layer)
		cockpit = Cockpit.new()
		cockpit.d = self
		layer.add_child(cockpit)
	elif not first and cockpit:
		cockpit.get_parent().queue_free()
		cockpit = null
	queue_redraw()

# Кнопка виду під лівою панеллю
func view_button() -> Rect2:
	return Rect2(14, 134, 112, 34)

func switch_view():
	g.settings["fpv"] = cockpit == null
	g.save_game()

func relocalize():
	hud.queue_redraw()

# Гул двигуна: коротка петля, висота тону залежить від швидкості
static func make_engine() -> AudioStreamWAV:
	var rate = 22050
	var count = rate / 5 # 0.2 с, для 55 і 110 Гц це ціле число коливань
	var data = PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t = float(i) / rate
		var saw = fposmod(t * 55.0, 1.0) * 2.0 - 1.0
		var v = saw * 0.35 + sin(TAU * 110.0 * t) * 0.3 + sin(TAU * 55.0 * t) * 0.3
		data.encode_s16(i * 2, int(v * 20000.0))
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	return wav

func center(x: float) -> float:
	return 200.0 * sin(x / 2100.0) + 70.0 * sin(x / 900.0)

func slope(x: float) -> float:
	return atan(200.0 / 2100.0 * cos(x / 2100.0) + 70.0 / 900.0 * cos(x / 900.0))

func road_pos(t: Dictionary) -> Vector2:
	return Vector2(t["x"], center(t["x"]) + t["lane"])

func my_lane() -> float:
	return pos.y - center(pos.x)

func held(a: int, b: int) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)

func sound(id: String, loud: float = 1.0):
	get_tree().call_group("sfx", "play", id, loud)

func hint(at: Vector2, txt: String, col: Color):
	if cockpit: return cockpit.hint(txt, col)
	get_tree().call_group("fx", "number", at, txt, col)

func _process(delta):
	delta = minf(delta, 0.05)
	clock += delta
	engine.pitch_scale = 0.75 + speed / 650.0 + (0.35 if boosting else 0.0)
	if not over:
		trip += delta
		drive(delta)
		spawn(delta)
	else:
		speed = move_toward(speed, 0.0, 700.0 * delta)
		pos.x += speed * delta
	move_things(delta)
	move_bullets(delta)
	if combo_time > 0:
		combo_time -= delta
		if combo_time <= 0: combo = 0
	move_camera(minf(1.0, delta * 7.0))
	if g.settings["fpv"] != (cockpit != null): set_view(g.settings["fpv"]) # перемкнули в паузі чи кнопкою
	if cockpit: cockpit.queue_redraw()
	else: queue_redraw()
	hud.queue_redraw()
	if not over and not race and pos.x >= length: finish(true)

func move_camera(part: float):
	var view = get_viewport_rect().size
	var zoom = 0.68 - 0.14 * clampf(speed / 1200.0, 0.0, 1.0)
	cam.zoom = cam.zoom.lerp(Vector2(zoom, zoom), part)
	var goal = Vector2(pos.x + view.y * 0.26 / zoom, lerpf(center(pos.x + 300.0), pos.y, 0.25))
	# По x тримаємося машини щокадру, інакше на великій швидкості вона втече з екрана
	cam.position = Vector2(goal.x, lerpf(cam.position.y, goal.y, part))

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_C: switch_view()
	if not touchy and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and view_button().has_point(event.position):
		hold_fire = true
		switch_view()
		get_viewport().set_input_as_handled()
	if event is InputEventScreenTouch:
		if event.pressed and view_button().has_point(event.position):
			if touchy: switch_view()
		elif event.pressed: fingers[event.index] = event.position
		else: fingers.erase(event.index)
	elif event is InputEventScreenDrag: fingers[event.index] = event.position

# Чи тримає якийсь палець цю чверть екрана
func touched(right: bool, low: bool) -> bool:
	var view = get_viewport_rect().size
	return fingers.values().any(func(at): return (at.x > view.x * 0.5) == right and (at.y > view.y * 0.62) == low and at.y > view.y * 0.25)

# Ліва половина екрана кермує: її лівий край повертає вліво, ближчий до середини - вправо
func turning(right: bool) -> bool:
	var view = get_viewport_rect().size
	return fingers.values().any(func(at): return at.x < view.x * 0.5 and (at.x > view.x * 0.25) == right and at.y > view.y * 0.25)

func drive(delta: float):
	var steer = float(held(KEY_D, KEY_RIGHT)) - float(held(KEY_A, KEY_LEFT))
	var gas = held(KEY_W, KEY_UP)
	braking = held(KEY_S, KEY_DOWN)
	var nitro_held = Input.is_physical_key_pressed(KEY_SPACE)
	if touchy: # на телефоні газ сам, пальцями лише кермувати
		steer = clampf(steer + float(turning(true)) - float(turning(false)), -1.0, 1.0)
		braking = braking or touched(true, false)
		nitro_held = nitro_held or touched(true, true)
		gas = not braking
	var was_boosting = boosting
	boosting = nitro_held and nitro > 0.0 and speed > 60.0
	if boosting and not was_boosting: sound("nitro")
	var top: float = stat["speed"]
	var push: float = stat["accel"]
	if boosting:
		top *= 1.4
		push *= 2.4
		nitro = maxf(0.0, nitro - 30.0 * delta)
	var off_road = absf(my_lane()) > HALF and height <= 0.0
	if off_road:
		top *= 0.45
		if randf() < delta * 30.0: get_tree().call_group("fx", "burst", pos + Vector2(-60, randf_range(-20, 20)), ground.lightened(0.2), 2)
	if height <= 0.0:
		if braking: speed = maxf(0.0, speed - 950.0 * delta)
		elif (gas or boosting) and speed < top: speed = minf(top, speed + push * delta)
		else: speed = maxf(0.0, speed - 110.0 * delta)
		if speed > top: speed = move_toward(speed, top, 900.0 * delta)
		var hold: float = stat["slide"] * (0.45 if snow else (0.7 if rain else 1.0))
		if slick > 0.0:
			slick -= delta
			hold = 0.6
			steer += sin(clock * 11.0) * 0.7
		side_speed = lerpf(side_speed, steer * stat["grip"] * clampf(speed / 260.0, 0.0, 1.0), 1.0 - exp(-hold * delta))
		if speed > 200.0 and (absf(side_speed - steer * stat["grip"]) > stat["grip"] * 0.75 or braking): add_marks()
	else:
		climb -= 900.0 * delta
		height += climb * delta
		if height <= 0.0:
			height = 0.0
			get_tree().call_group("fx", "shake", 6.0)
			sound("land")
	var before = center(pos.x)
	pos.x += speed * delta
	# Машина частково тримається вигину дороги сама
	pos.y += side_speed * delta + (center(pos.x) - before) * 0.7
	var lane = my_lane()
	if absf(lane) > EDGE - 26.0:
		pos.y = center(pos.x) + signf(lane) * (EDGE - 26.0)
		if absf(side_speed) > 120.0:
			sound("clink")
			get_tree().call_group("fx", "burst", pos + Vector2(0, signf(lane) * 26.0), Color(1.0, 0.8, 0.3), 6)
		side_speed = 0.0
	Quests.add(g, "km", speed * delta / KM)
	safe = maxf(0.0, safe - delta)
	shot_wait -= delta
	var mouse = get_viewport().get_mouse_position()
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): hold_fire = false
	elif race and shot_wait <= 0.0 and not hold_fire and not view_button().has_point(mouse):
		fire(cockpit.aim_world(mouse) if cockpit else get_global_mouse_position())

func fire(at: Vector2):
	shot_wait = stat["rate"]
	var from = pos - Vector2(0, height)
	var dir = (at - from).normalized()
	if dir == Vector2.ZERO: dir = Vector2.RIGHT
	bullets.append({"pos": from + dir * 40.0, "vel": dir.rotated(randf_range(-0.03, 0.03)) * 1500.0 + Vector2(speed, 0), "mine": true, "life": 0.7, "dmg": stat["damage"]})
	sound("shot_uzi" if conf.get("gun", 0) > 0 else "shot_pistol", 0.7)

func add_marks():
	var a = Vector2.from_angle(car_angle())
	for s in [-20.0, 20.0]: marks.append(pos - a * 40.0 + a.orthogonal() * s)
	if marks.size() > 240: marks = marks.slice(marks.size() - 240)

func car_angle() -> float:
	return slope(pos.x) + clampf(side_speed / maxf(speed, 260.0), -0.5, 0.5)

# --- Що трапляється на дорозі ---
func spawn(delta: float):
	var hard = clampf(level / 15.0 + (pos.x / 60000.0 if race else 0.0), 0.0, 2.0)
	if not race: hard *= 0.35 # дорога на місце має бути спокійною й на пізніх рівнях
	while next_x < pos.x + (3200.0 if cockpit else 2100.0) and (race or next_x < length - 900.0):
		add_pattern(next_x, hard)
		next_x += randf_range(430.0, 640.0) - hard * 90.0
	next_gang -= delta
	if next_gang <= 0.0 and gangs_left > 0 and speed > 150.0:
		var alive = things.filter(func(t): return t["kind"] == "gang").size()
		if alive < 1 + int(hard * 2.0):
			gangs_left -= 1
			things.append({"kind": "gang", "x": pos.x - 1000.0, "lane": LANES.pick_random(), "v": speed + 250.0, "hp": 50.0 + hard * 70.0, "max": 50.0 + hard * 70.0,
				"id": ["bizon", "kozak", "zhuk", "shershen"].pick_random(), "col": [Color(0.12, 0.12, 0.15), Color(0.3, 0.06, 0.1), Color(0.16, 0.2, 0.14)].pick_random(),
				"fire": 1.6, "side": 1.0 if randf() < 0.5 else -1.0, "plan": 2.0, "ram": false})
		next_gang = randf_range(5.0, 9.0) - hard * 2.0

func add_pattern(x: float, hard: float):
	var roll = randf()
	var lane = LANES.pick_random()
	if roll < 0.27:
		var to = LANES.pick_random()
		for i in range(6): things.append({"kind": "coin", "x": x + i * 62.0, "lane": lerpf(lane, to, i / 5.0), "air": false})
	elif roll < 0.63:
		var oncoming = randf() < 0.5
		add_traffic(x, LANES[randi_range(0, 1)] if oncoming else LANES[randi_range(2, 3)], oncoming)
		if randf() < 0.25 + hard * 0.3: add_traffic(x + randf_range(230, 420), LANES[randi_range(2, 3)] if oncoming else LANES[randi_range(0, 1)], not oncoming)
	elif roll < 0.75:
		things.append({"kind": "block", "x": x, "lane": lane})
		if randf() < hard * 0.5: things.append({"kind": "block", "x": x + 30.0, "lane": LANES[(LANES.find(lane) + 2) % 4]})
	elif roll < 0.82: things.append({"kind": "oil", "x": x, "lane": lane})
	elif roll < 0.91: # трамплін, за ним перешкода й монети в повітрі
		things.append({"kind": "ramp", "x": x, "lane": lane})
		things.append({"kind": "block", "x": x + 300.0, "lane": lane})
		for i in range(4): things.append({"kind": "coin", "x": x + 170.0 + i * 75.0, "lane": lane, "air": true})
	elif roll < 0.96: things.append({"kind": "nitro", "x": x, "lane": lane})
	else: things.append({"kind": "repair", "x": x, "lane": lane})

func add_traffic(x: float, lane: float, oncoming: bool):
	things.append({"kind": "traffic", "x": x, "lane": lane, "home": lane, "v": randf_range(-340.0, -240.0) if oncoming else randf_range(170.0, 290.0),
		"id": ["volyn", "zhuk", "taksi", "furgon", "bizon", "kozak"].pick_random(), "col": Cars.PAINTS[randi_range(1, Cars.PAINTS.size() - 1)].lerp(Color(0.5, 0.5, 0.5), 0.25),
		"spin": 0.0, "hit": false, "passed": false})

func solid_ahead(t: Dictionary) -> bool:
	for o in things:
		if o == t or not o["kind"] in ["block", "traffic"] or absf(o["lane"] - t["lane"]) > 50.0: continue
		var gap = (o["x"] - t["x"]) * signf(t["v"])
		if gap > 0.0 and gap < 330.0 and (o["kind"] == "block" or o["v"] * signf(t["v"]) < absf(t["v"]) - 5.0): return true
	return false

func move_things(delta: float):
	var mine = Cars.half_size(car_id)
	for i in range(things.size() - 1, -1, -1):
		if i >= things.size(): continue
		var t = things[i]
		if t.has("dead") or t["x"] < pos.x - 1500.0:
			things.remove_at(i)
			continue
		if t["kind"] == "gang":
			move_gang(t, delta)
			continue
		if t["kind"] == "traffic": move_traffic(t, delta)
		if over: continue
		var gap = Vector2(absf(t["x"] - pos.x), absf(t["lane"] - my_lane()))
		if gap.x > 400.0: continue
		match t["kind"]:
			"coin":
				if gap.x < 80.0 and gap.y < 46.0 and (height > 8.0) == t["air"]:
					t["dead"] = true
					coins += 1
					earned += 2
					Quests.add(g, "coin")
					sound("coin", 0.5)
			"nitro", "repair":
				if gap.x < 85.0 and gap.y < 54.0 and height < 20.0:
					t["dead"] = true
					sound("ding")
					if t["kind"] == "nitro":
						nitro = minf(stat["nitro"], nitro + 45.0)
						hint(pos, Loc.t("p_nitro"), Color(0.4, 0.9, 1.0))
					else:
						hp = minf(stat["hp"], hp + stat["hp"] * 0.3)
						hint(pos, "+30%", Color(0.4, 1.0, 0.5))
			"ramp":
				if gap.x < 60.0 and gap.y < 48.0 and height <= 0.0 and speed > 220.0:
					height = 1.0
					climb = 390.0
					sound("jump")
					hint(pos, Loc.t("jump") + " +$5", AMBER)
					earned += 5
					Quests.add(g, "jump")
			"oil":
				if gap.x < 60.0 and gap.y < 48.0 and height <= 0.0 and slick <= 0.0:
					slick = 1.1
					sound("slide")
			"block":
				if gap.x < mine.x + 14.0 and gap.y < mine.y + 34.0 and height < 22.0:
					t["dead"] = true
					get_tree().call_group("fx", "burst", road_pos(t), Color(1.0, 0.5, 0.15), 22)
					crash(14.0 + speed * 0.014, 0.5)
			"traffic": meet_traffic(t, gap, mine)

func move_traffic(t: Dictionary, delta: float):
	t["x"] += t["v"] * delta
	if t["hit"]:
		t["v"] = move_toward(t["v"], 0.0, 500.0 * delta)
		t["lane"] += t["push"] * delta
		t["push"] = move_toward(t["push"], 0.0, 400.0 * delta)
		t["spin"] += t["push"] * delta * 0.012
		return
	if absf(t["lane"] - t["home"]) < 6.0 and solid_ahead(t):
		var i = LANES.find(t["home"])
		t["home"] = LANES[[1, 0, 3, 2][i]]
	t["lane"] = move_toward(t["lane"], t["home"], 170.0 * delta)

func meet_traffic(t: Dictionary, gap: Vector2, mine: Vector2):
	if t["hit"]: return
	var size = Cars.half_size(t["id"])
	var closing = speed - t["v"]
	if gap.x < mine.x + size.x - 8.0 and gap.y < mine.y + size.y - 6.0 and height < 34.0:
		t["hit"] = true
		t["push"] = signf(t["lane"] - my_lane()) * 260.0
		t["v"] = t["v"] * 0.3 + speed * 0.5
		get_tree().call_group("fx", "burst", (road_pos(t) + pos) * 0.5, Color(1.0, 0.75, 0.3), 26)
		crash(6.0 + absf(closing) * 0.026, 0.55)
	elif not t["passed"] and t["x"] < pos.x:
		t["passed"] = true
		# Близький обгін: проїхали впритул на швидкості
		if closing > 260.0 and gap.y < mine.y + size.y + 34.0 and height <= 0.0:
			near += 1
			bump_combo()
			earned += 2 * mini(combo, 8)
			Quests.add(g, "near")
			nitro = minf(stat["nitro"], nitro + 6.0)
			hint(pos + Vector2(40, 0), "%s x%d  +$%d" % [Loc.t("near"), combo, 2 * mini(combo, 8)], AMBER)
			sound("ding", 0.6)

func bump_combo():
	combo += 1
	combo_time = 4.0

func crash(dmg: float, keep: float):
	speed *= keep
	combo = 0
	if safe > 0.0: return
	safe = 0.7
	sound("crash")
	get_tree().call_group("fx", "shake", 13.0)
	hurt(dmg)

func hurt(dmg: float):
	if over: return
	hp -= dmg * [0.7, 1.0, 1.3, 1.6][g.settings["difficulty"]]
	if hp <= 0.0:
		hp = 0.0
		boom(pos)
		finish(false)

func boom(at: Vector2):
	sound("boom")
	if cockpit: cockpit.boom(at)
	get_tree().call_group("fx", "shake", 14.0)
	get_tree().call_group("fx", "burst", at, Color(1.0, 0.6, 0.15), 45)
	get_tree().call_group("fx", "burst", at, Color(0.3, 0.3, 0.32), 30)

# Бандити наздоганяють, стріляють і таранять. Їх можна заманити в перешкоду
func move_gang(t: Dictionary, delta: float):
	t["plan"] -= delta
	if t["plan"] <= 0.0:
		t["ram"] = not t["ram"] and randf() < 0.55
		t["plan"] = 0.9 if t["ram"] else randf_range(1.6, 3.0)
		if not t["ram"] and randf() < 0.5: t["side"] *= -1.0
	var goal_x = pos.x + (20.0 if t["ram"] else (330.0 if cockpit else 0.0) + sin(clock * 0.8 + t["max"]) * 130.0)
	var want = clampf(speed + (goal_x - t["x"]) * 1.3, 0.0, speed + 420.0) if not over else 500.0
	t["v"] = lerpf(t["v"], want, minf(1.0, delta * 2.5))
	t["x"] += t["v"] * delta
	var goal_lane = clampf(my_lane() + (0.0 if t["ram"] else t["side"] * 105.0), -HALF + 20.0, HALF - 20.0)
	# Край дороги заважає стояти збоку - переходимо на інший бік
	if not t["ram"] and absf(goal_lane - my_lane()) < 70.0: t["side"] *= -1.0
	t["lane"] = move_toward(t["lane"], goal_lane, delta * (300.0 if t["ram"] else 170.0))
	for o in things:
		if not o["kind"] in ["block", "traffic"] or o.has("dead") or o.get("hit", false): continue
		if absf(o["x"] - t["x"]) < 105.0 and absf(o["lane"] - t["lane"]) < 48.0:
			if o["kind"] == "block": o["dead"] = true
			else:
				o["hit"] = true
				o["push"] = 220.0 * (1.0 if o["lane"] > t["lane"] else -1.0)
			sound("crash", 0.6)
			hit_gang(t, 45.0)
			t["v"] *= 0.6
			if t.has("dead"): return
	for o in things:
		if o != t and o["kind"] == "gang" and absf(o["x"] - t["x"]) < 140.0 and absf(o["lane"] - t["lane"]) < 60.0:
			t["lane"] += (1.0 if t["lane"] >= o["lane"] else -1.0) * 120.0 * delta
	if over: return
	var off = Vector2(t["x"] - pos.x, t["lane"] - my_lane())
	if absf(off.x) < 134.0 and absf(off.y) < 56.0 and height < 20.0:
		var dir = 1.0 if off.y >= 0.0 else -1.0
		# Хто б'є боком сильніше, той і виграє
		var hit = absf(side_speed) if signf(side_speed) == dir else 0.0
		t["lane"] = my_lane() + dir * 62.0
		if safe <= 0.0:
			sound("crash", 0.8)
			get_tree().call_group("fx", "burst", pos + off * 0.5, Color(1.0, 0.8, 0.35), 16)
			get_tree().call_group("fx", "shake", 7.0)
			hit_gang(t, 8.0 + hit * 0.13 * (1.0 + 0.2 * conf.get("armor", 0)))
			safe = 0.5
			if hit < 60.0:
				side_speed = -dir * 190.0
				hurt(7.0 + level * 0.3)
			t["ram"] = false
			t["plan"] = 1.4
	t["fire"] -= delta
	if t["fire"] <= 0.0 and absf(off.x) < 620.0:
		t["fire"] = randf_range(0.7, 1.3) - minf(0.35, level * 0.025)
		var from = road_pos(t)
		var dir2 = (pos - from).normalized().rotated(randf_range(-0.16, 0.16))
		bullets.append({"pos": from + dir2 * 45.0, "vel": dir2 * 950.0 + Vector2(t["v"], 0), "mine": false, "life": 0.9, "dmg": (3.0 + level * 0.25) * (0.6 if cockpit else 1.0)})
		sound("shot_pistol", 0.35)

func hit_gang(t: Dictionary, dmg: float):
	if t.has("dead"): return
	t["hp"] -= dmg
	t["flash"] = clock + 0.08
	if t["hp"] > 0.0: return
	t["dead"] = true
	kills += 1
	bump_combo()
	var pay = 12 + 3 * mini(combo, 6)
	earned += pay
	Quests.add(g, "gang")
	boom(road_pos(t))
	hint(road_pos(t), "+$%d" % pay, Color(0.4, 1.0, 0.5))

func move_bullets(delta: float):
	for i in range(bullets.size() - 1, -1, -1):
		var b = bullets[i]
		var from: Vector2 = b["pos"]
		b["pos"] += b["vel"] * delta
		b["life"] -= delta
		var gone = b["life"] <= 0.0
		if b["mine"]:
			for t in things:
				if t["kind"] == "gang" and not t.has("dead") and touches(from, b["pos"], road_pos(t), t["v"] * delta):
					hit_gang(t, b["dmg"])
					get_tree().call_group("fx", "burst", b["pos"], Color(1.0, 0.85, 0.4), 4)
					gone = true
					break
		elif not over and height < 25.0 and touches(from, b["pos"], pos, speed * delta):
			hurt(b["dmg"])
			sound("hit", 0.7)
			get_tree().call_group("fx", "burst", b["pos"], Color(1.0, 0.7, 0.3), 5)
			gone = true
		if gone: bullets.remove_at(i)

# Чи зачепила куля машину. Рух самої машини за кадр віднімаємо
func touches(from: Vector2, to: Vector2, at: Vector2, shift: float) -> bool:
	var start = from + Vector2(shift, 0) - at
	var end = to - at
	for k in range(4):
		var p = start.lerp(end, k / 3.0)
		if absf(p.x) < 70.0 and absf(p.y) < 32.0: return true
	return false

# --- Кінець поїздки ---
func finish(won: bool):
	over = true
	boosting = false
	engine.stop()
	var bonus = 0
	if won:
		sound("win")
		bonus = 25 + level * 4 + int(30.0 * hp / stat["hp"])
		earned += bonus
	var best = false
	if race:
		var km = pos.x / KM
		best = km > float(g.menu_data.get("race_best", 0.0))
		if best: g.menu_data["race_best"] = km
	await get_tree().create_timer(0.9, false).timeout
	show_result(won, bonus, best)

func take_money(part: float):
	g.money += int(earned * part)
	g.save_game()

func go(path: String):
	get_tree().paused = false
	get_tree().change_scene_to_file(path)

func show_result(won: bool, bonus: int, best: bool):
	var panel = PanelContainer.new()
	panel.name = "Result"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var col = Color(0.3, 0.95, 0.5) if won or race else Color(1.0, 0.25, 0.3)
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.045, 0.075, 0.97)
	sb.border_color = col
	sb.border_width_top = 8
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", sb)
	hud_layer.add_child(panel)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	add_line(box, Loc.t("race_end" if race else ("drive_win" if won else "drive_dead")), 30, col)
	var km = "%.1f" % (pos.x / KM)
	if race: add_line(box, Loc.t("distance") + ": " + km + (("   " + Loc.t("record")) if best else ""), 20, AMBER)
	add_line(box, "%s: %d     %s: %d     %s: %d" % [Loc.t("coins"), coins, Loc.t("near"), near, Loc.t("gangs"), kills], 16, Color(0.82, 0.85, 0.92))
	if bonus > 0: add_line(box, "%s: +$%d" % [Loc.t("bonus"), bonus], 16, Color(0.82, 0.85, 0.92))
	add_line(box, "%s: $%d" % [Loc.t("earned"), earned if won or race else int(earned * 0.5)], 24, Color(0.36, 0.95, 0.52))
	if race:
		add_button(box, Loc.t("race_again"), func(): take_money(1.0); go("res://Scenes/drive.tscn"))
		add_button(box, Loc.t("to_menu"), func(): take_money(1.0); go("res://Scenes/menu.tscn"))
	elif won:
		add_button(box, Loc.t("enter_house"), func(): g.on_foot = false; take_money(1.0); go("res://Scenes/world.tscn"))
	else:
		add_button(box, Loc.t("drive_retry"), func(): go("res://Scenes/drive.tscn"))
		add_button(box, Loc.t("walk"), func(): g.on_foot = true; take_money(0.5); go("res://Scenes/world.tscn"))

func add_line(box: VBoxContainer, txt: String, px: int, col: Color):
	var l = Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	box.add_child(l)

func add_button(box: VBoxContainer, txt: String, cb: Callable):
	var b = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(420, 50)
	Loc.fit(b, 420, 20)
	b.pressed.connect(cb)
	box.add_child(b)

# --- Малювання ---
func _draw():
	if cockpit: return
	var view = get_viewport_rect().size / cam.zoom
	var from = cam.position.x - view.y * 0.5 - 120.0
	var to = cam.position.x + view.y * 0.5 + 120.0
	draw_rect(Rect2(from, cam.position.y - view.x * 0.6, to - from, view.x * 1.2), ground)
	for i in range(int(from / 90.0), int(to / 90.0) + 1): # трава
		for k in range(3):
			var h = hash(i * 7 + k)
			var p = Vector2(i * 90.0 + h % 90, center(i * 90.0) + (300.0 + (h / 90) % 760) * (1.0 if h % 2 else -1.0))
			draw_circle(p, 22 + h % 26, Color(ground.lightened(0.07) if h % 3 else ground.darkened(0.12), 0.5))
	var line = PackedVector2Array()
	var x = floorf(from / 60.0) * 60.0
	while x <= to + 60.0:
		line.append(Vector2(x, center(x)))
		x += 60.0
	draw_polyline(line, Color(0.42, 0.4, 0.36) if not snow else Color(0.75, 0.8, 0.85), HALF * 2.0 + 44.0)
	draw_polyline(line, Color(0.17, 0.175, 0.2) if not rain else Color(0.12, 0.13, 0.17), HALF * 2.0)
	draw_edge(line, HALF - 10.0, Color(0.92, 0.92, 0.88, 0.85), 4.0)
	draw_edge(line, -HALF + 10.0, Color(0.92, 0.92, 0.88, 0.85), 4.0)
	draw_edge(line, 4.0, Color(0.95, 0.75, 0.2), 3.0)
	draw_edge(line, -4.0, Color(0.95, 0.75, 0.2), 3.0)
	for i in range(int(from / 110.0), int(to / 110.0) + 1):
		for lane in [-90.0, 90.0]: draw_line(road_at(i * 110.0, lane), road_at(i * 110.0 + 55.0, lane), Color(0.9, 0.9, 0.85, 0.7), 4.0)
		for s in [-1.0, 1.0]: draw_circle(road_at(i * 110.0, s * EDGE), 5.0, Color(0.3, 0.31, 0.35))
	draw_edge(line, EDGE, Color(0.62, 0.65, 0.7), 6.0)
	draw_edge(line, -EDGE, Color(0.62, 0.65, 0.7), 6.0)
	for m in marks:
		if m.x > from: draw_circle(m, 4.5, Color(0.03, 0.03, 0.04, 0.45))
	if not race: draw_finish()
	for t in things:
		if t["x"] < from - 60.0 or t["x"] > to + 60.0 or t["kind"] in ["traffic", "gang"]: continue
		draw_item(t)
	for t in things:
		if t["kind"] in ["traffic", "gang"] and t["x"] > from - 80.0 and t["x"] < to + 80.0: draw_other_car(t)
	draw_my_car()
	for i in range(int(from / 150.0) - 1, int(to / 150.0) + 2): draw_scenery(i)
	for b in bullets:
		var tail = (b["vel"] - Vector2(speed, 0)).normalized() * 20.0
		draw_line(b["pos"] - tail, b["pos"], Color(1.0, 0.9, 0.4) if b["mine"] else Color(1.0, 0.4, 0.3), 4.0)
	draw_weather(from, to, view)

func road_at(x: float, lane: float) -> Vector2:
	return Vector2(x, center(x) + lane)

func draw_edge(line: PackedVector2Array, lane: float, col: Color, w: float):
	draw_set_transform(Vector2(0, lane))
	draw_polyline(line, col, w)
	draw_set_transform(Vector2.ZERO)

# Ялинка складається з двох десятків фігур, а кадр перемальовується щоразу, тому
# малюємо її один раз у картинку і далі ставимо готову
func bake_firs():
	for i in range(2):
		var view = SubViewport.new()
		view.size = Vector2i(160, 208)
		view.transparent_bg = true
		view.disable_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		var tree = Node2D.new()
		tree.scale = Vector2(2, 2)
		tree.draw.connect(func(): Season.fir(tree, Vector2(40, 98), 0.62, i * 0.5))
		view.add_child(tree)
		add_child(view)
		firs.append(view.get_texture())

# Лампочки перемикаються двічі на секунду
func clock_lights() -> float:
	return Time.get_ticks_msec() / 500.0

func draw_scenery(i: int):
	if holidays and posmod(i, 4) == 1: # ялинки з гірляндами біля самої дороги
		var side = -1.0 if posmod(i, 8) == 1 else 1.0
		var spot = road_at(i * 150.0, side * 262.0)
		if race or absf(spot.x - length) > 420.0 or side > 0:
			draw_set_transform(spot, UP)
			draw_texture_rect(firs[int(clock_lights()) % 2], Rect2(-40, -64, 80, 104), false)
			draw_set_transform(Vector2.ZERO)
	for s in [-1.0, 1.0]:
		var h = hash(i * 31 + int(s))
		var p = road_at(i * 150.0 + h % 80, s * (330.0 + (h / 100) % 560))
		if not race and absf(p.x - length) < 420.0 and s < 0: continue
		match (h / 7) % 9:
			0, 1, 2, 3: # дерево
				var leaf = Color(0.78, 0.85, 0.9) if snow else Color(0.13, 0.33, 0.15).lerp(ground, 0.2)
				if not snow and season == "autumn": leaf = [Color(0.8, 0.45, 0.1), Color(0.68, 0.22, 0.1), Color(0.78, 0.65, 0.16), Color(0.3, 0.36, 0.14)][h % 4]
				elif not snow and season == "spring" and h % 3 == 0: leaf = Color(0.92, 0.68, 0.76) # квітуче дерево
				draw_circle(p + Vector2(9, 12), 44, Color(0, 0, 0, 0.3))
				draw_circle(p, 42, leaf.darkened(0.35))
				draw_circle(p - Vector2(4, 5), 34, leaf.darkened(0.12))
				draw_circle(p - Vector2(12, 12), 18, leaf.lightened(0.1))
				if holidays and h % 3 == 0:
					for k in range(9): draw_rect(Rect2(p + Vector2.from_angle(k * 2.4) * (8.0 + k * 3.4) - Vector2(3, 3), Vector2(6, 6)), Season.LIGHTS[(k + int(clock_lights())) % 4])
			4, 5:
				var bush = Color(0.7, 0.78, 0.84) if snow else (Color(0.55, 0.36, 0.12) if season == "autumn" else Color(0.16, 0.38, 0.16))
				draw_circle(p, 20, bush.darkened(0.3))
				draw_circle(p + Vector2(18, 6), 16, bush.darkened(0.15))
			6: # хата
				var q = p + Vector2(0, s * 90.0)
				var roof = [Color(0.5, 0.2, 0.15), Color(0.28, 0.32, 0.4), Color(0.42, 0.3, 0.18)][h % 3]
				draw_rect(Rect2(q - Vector2(74, 50), Vector2(164, 116)), Color(0, 0, 0, 0.3))
				draw_rect(Rect2(q - Vector2(80, 58), Vector2(160, 58)), roof.lightened(0.1))
				draw_rect(Rect2(q - Vector2(80, 0), Vector2(160, 58)), roof.darkened(0.2))
				draw_rect(Rect2(q - Vector2(80, 58), Vector2(160, 116)), INK, false, 3.0)
				draw_rect(Rect2(q + Vector2(30, -44), Vector2(20, 24)), Color(0.4, 0.4, 0.43))
				if holidays: # гірлянда по краю даху
					for k in range(11):
						var at = q + Vector2(-78.0 + k * 15.6, 58.0 if k % 2 else 61.0)
						draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), Season.LIGHTS[(k + int(clock_lights())) % 4])
			7: # ліхтар
				var lamp = road_at(p.x, s * (EDGE + 16.0))
				draw_line(lamp, lamp - Vector2(0, s * 46.0), Color(0.25, 0.26, 0.3), 5.0)
				draw_circle(lamp - Vector2(0, s * 48.0), 8, Color(1.0, 0.92, 0.65))
				draw_circle(lamp - Vector2(0, s * 60.0), 90, Color(1.0, 0.85, 0.5, 0.09))

func draw_finish():
	if absf(length - cam.position.x) > 2200.0: return
	for k in range(int(HALF * 2.0 / 20.0)):
		for c in range(2): draw_rect(Rect2(length + c * 20.0, center(length) - HALF + k * 20.0, 20, 20), Color.WHITE if (k + c) % 2 else INK)
	var q = Vector2(length + 60.0, center(length) - EDGE - 190.0)
	draw_rect(Rect2(q - Vector2(200, 120), Vector2(420, 270)), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(q - Vector2(210, 135), Vector2(420, 135)), Color(0.45, 0.15, 0.14))
	draw_rect(Rect2(q - Vector2(210, 0), Vector2(420, 135)), Color(0.33, 0.1, 0.1))
	draw_rect(Rect2(q - Vector2(210, 135), Vector2(420, 270)), INK, false, 5.0)
	draw_line(q - Vector2(210, 0), q + Vector2(210, 0), INK, 4.0)

func draw_item(t: Dictionary):
	var p = road_pos(t)
	var bob = sin(clock * 5.0 + t["x"]) * 3.0
	match t["kind"]:
		"coin":
			if t["air"]:
				draw_circle(p, 7, Color(0, 0, 0, 0.3))
				p.x += 34.0
			var w = absf(cos(clock * 4.0 + t["x"] * 0.01)) * 0.75 + 0.25
			draw_set_transform(p + Vector2(bob, 0), UP, Vector2(w, 1.0))
			draw_circle(Vector2.ZERO, 14, Color(0.45, 0.28, 0.03))
			draw_circle(Vector2.ZERO, 11.5, Color(1.0, 0.8, 0.2))
			draw_circle(Vector2(-2, -2), 6, Color(1.0, 0.94, 0.6))
			draw_set_transform(Vector2.ZERO)
		"nitro", "repair":
			var col = Color(0.2, 0.8, 1.0) if t["kind"] == "nitro" else Color(0.3, 0.95, 0.45)
			draw_circle(p, 34 + bob, Color(col, 0.2))
			draw_set_transform(p + Vector2(bob, 0), UP)
			if t["kind"] == "nitro":
				Gun.part(self, -10, -14, 20, 32, col.darkened(0.15))
				Gun.part(self, -5, -22, 10, 7, Color(0.75, 0.78, 0.84))
				draw_colored_polygon(PackedVector2Array([Vector2(3, -9), Vector2(-6, 4), Vector2(0, 4), Vector2(-3, 14), Vector2(6, 0), Vector2(0, 0)]), Color.WHITE)
			else:
				Gun.part(self, -19, -10, 38, 25, Color(0.85, 0.2, 0.18))
				Gun.part(self, -7, -16, 14, 6, Color(0.3, 0.3, 0.34))
				draw_rect(Rect2(-3, -5, 6, 16), Color.WHITE)
				draw_rect(Rect2(-8, 0, 16, 6), Color.WHITE)
			draw_set_transform(Vector2.ZERO)
		"oil":
			draw_set_transform(p, 0.0, Vector2(1.0, 0.7))
			draw_circle(Vector2.ZERO, 44, Color(0.03, 0.03, 0.05, 0.9))
			draw_circle(Vector2(34, 16), 20, Color(0.03, 0.03, 0.05, 0.9))
			draw_arc(Vector2(-6, -6), 26, PI, PI * 1.6, 12, Color(0.55, 0.35, 0.8, 0.6), 5.0)
			draw_arc(Vector2(-6, -6), 19, PI, PI * 1.6, 12, Color(0.3, 0.7, 0.8, 0.5), 4.0)
			draw_set_transform(Vector2.ZERO)
		"ramp":
			var a = slope(t["x"])
			draw_set_transform(p, a)
			draw_rect(Rect2(-52, -40, 112, 88), Color(0, 0, 0, 0.35))
			draw_colored_polygon(PackedVector2Array([Vector2(-58, -36), Vector2(54, -44), Vector2(54, 44), Vector2(-58, 36)]), Color(0.62, 0.42, 0.2))
			for i in range(4): draw_line(Vector2(-40 + i * 26, -37 - i * 2), Vector2(-40 + i * 26, 37 + i * 2), Color(0.4, 0.25, 0.1), 3.0)
			for i in range(2): draw_polyline(PackedVector2Array([Vector2(-30 + i * 34, -20), Vector2(-6 + i * 34, 0), Vector2(-30 + i * 34, 20)]), AMBER, 7.0)
			draw_rect(Rect2(50, -44, 6, 88), Color(0.85, 0.2, 0.15))
			draw_set_transform(Vector2.ZERO)
		"block":
			draw_rect(Rect2(p + Vector2(-8, -30), Vector2(26, 72)), Color(0, 0, 0, 0.35))
			draw_rect(Rect2(p + Vector2(-13, -37), Vector2(26, 74)), INK)
			for i in range(6): draw_rect(Rect2(p + Vector2(-10, -34 + i * 11.4), Vector2(20, 11)), Color(0.95, 0.35, 0.12) if i % 2 == 0 else Color.WHITE)
			if fposmod(clock, 0.8) < 0.4: draw_circle(p + Vector2(0, -37), 9, Color(1.0, 0.65, 0.1))

func draw_other_car(t: Dictionary):
	var a = slope(t["x"]) + t.get("spin", 0.0)
	if t["kind"] == "traffic" and t["v"] < 0.0 and not t["hit"] or t.get("back", false):
		a += PI
		t["back"] = true
	var p = road_pos(t)
	draw_set_transform(p + Vector2(-9, 7), a)
	draw_rect(Rect2(-68, -28, 136, 56), Color(0, 0, 0, 0.35))
	draw_set_transform(p, a)
	Cars.top(self, t["id"], Color.WHITE if t.get("flash", 0.0) > clock else t["col"])
	if t["kind"] == "gang":
		draw_circle(Vector2(-4, 0), 11, INK) # стрілець у люку
		draw_circle(Vector2(-4, 0), 8, Color(0.85, 0.65, 0.5))
		draw_set_transform(p, UP)
		draw_rect(Rect2(-36, -54, 72, 7), INK)
		draw_rect(Rect2(-34, -52, 68.0 * maxf(0.0, t["hp"] / t["max"]), 3), Color(1.0, 0.25, 0.25))
	elif t["hit"] and t["v"] < 90.0:
		draw_circle(Vector2(50, 0), 16 + sin(clock * 6.0) * 4.0, Color(0.3, 0.3, 0.32, 0.5))
	draw_set_transform(Vector2.ZERO)

func draw_my_car():
	var a = car_angle()
	var h = Cars.half_size(car_id)
	var lift = Vector2(height * 0.6, 0) # підстрибуємо вгору екрана
	draw_set_transform(pos + Vector2(-9 - height * 0.4, 7 + height * 0.3), a)
	draw_rect(Rect2(-h, h * 2.0), Color(0, 0, 0, 0.35))
	draw_set_transform(pos + lift, a, Vector2.ONE * (1.0 + height * 0.004))
	if conf.get("nitro", 0) > 0 and night:
		draw_circle(Vector2.ZERO, 78, Color(0.2, 0.9, 1.0, 0.13))
	if boosting:
		for s in [-12.0, 12.0]:
			var long = randf_range(38.0, 70.0)
			draw_colored_polygon(PackedVector2Array([Vector2(-h.x, s - 7), Vector2(-h.x - long, s), Vector2(-h.x, s + 7)]), Color(0.25, 0.7, 1.0, 0.9))
			draw_colored_polygon(PackedVector2Array([Vector2(-h.x, s - 4), Vector2(-h.x - long * 0.55, s), Vector2(-h.x, s + 4)]), Color.WHITE)
	if hp <= 0.0:
		Cars.top(self, car_id, Color(0.12, 0.11, 0.11), conf)
		for i in range(5): draw_circle(Vector2(-30 + i * 15, sin(clock * 9.0 + i) * 8.0), 12 + sin(clock * 13.0 + i * 2.0) * 5.0, Color(1.0, 0.5 + 0.08 * i, 0.1, 0.8))
	else:
		var blink = safe > 0.0 and fposmod(safe, 0.16) > 0.08
		Cars.top(self, car_id, Cars.paint(car_id, conf).lightened(0.45) if blink else Cars.paint(car_id, conf), conf, braking)
		if race:
			# Зброя на даху дивиться туди, куди цілить гравець
			var aim = (get_global_mouse_position() - pos).angle() - a
			draw_set_transform(pos + lift, a + aim)
			draw_circle(Vector2.ZERO, 11, INK)
			Gun.part(self, -6, -5, 20, 10, Color(0.3, 0.32, 0.38))
			for i in range(1 + int(conf.get("gun", 0) >= 3)): Gun.part(self, 14, -3 + i * 5, 24, 3, Color(0.55, 0.6, 0.67))
			if shot_wait > stat["rate"] - 0.05:
				draw_circle(Vector2(44, 0), 10, Color(1.0, 0.85, 0.3, 0.9))
	draw_set_transform(Vector2.ZERO)
	if hp > 0.0 and hp < stat["hp"] * 0.35: # підбитий двигун димить
		for i in range(4):
			var t = fposmod(clock * 1.6 + i * 0.25, 1.0)
			draw_circle(pos + lift + Vector2(45 - t * 170.0, sin(i * 4.0) * 8.0), 8 + t * 22.0, Color(0.2, 0.2, 0.22, 0.5 * (1.0 - t)))

func draw_weather(from: float, to: float, view: Vector2):
	var area = Rect2(from, cam.position.y - view.x * 0.6, to - from, view.x * 1.2)
	if night:
		draw_rect(area, Color(0.01, 0.015, 0.07, 0.42))
		draw_set_transform(pos, car_angle())
		for i in range(3):
			var w = 60.0 + i * 45.0
			draw_colored_polygon(PackedVector2Array([Vector2(66, -20), Vector2(620, -w), Vector2(620, w), Vector2(66, 20)]), Color(1.0, 0.94, 0.7, 0.07))
		draw_set_transform(Vector2.ZERO)
	# Сніг, листя й дощ падають униз екрана, тож малюємо їх у повернутих разом із камерою координатах
	var sky = Rect2(-view * 0.6, view * 1.2)
	draw_set_transform(cam.position, UP)
	if not g.settings["weather"]:
		draw_set_transform(Vector2.ZERO)
		return
	if snow or not rain: Season.fall(self, "winter" if snow else Season.current(), sky, clock, 90, Rect2(), 0.0, pos.x * 0.5)
	if not rain:
		draw_set_transform(Vector2.ZERO)
		return
	var pts = PackedVector2Array()
	for i in range(130):
		var y = fposmod(i * 97.0 + clock * 1100.0 * (1.0 + (i % 5) * 0.1) + pos.x, sky.size.y)
		var x = fposmod(i * 173.0 - y * 0.2, sky.size.x)
		var p = sky.position + Vector2(x, y)
		pts.append(p)
		pts.append(p + Vector2(-6.0, 26.0 + speed * 0.02))
	draw_multiline(pts, Color(0.7, 0.83, 1.0, 0.35), 1.6)
	draw_set_transform(Vector2.ZERO)

func bar(at: Vector2, size: Vector2, part: float, col: Color):
	hud.draw_rect(Rect2(at - Vector2(2, 2), size + Vector2(4, 4)), Color(0, 0, 0, 0.7))
	hud.draw_rect(Rect2(at, Vector2(size.x * clampf(part, 0.0, 1.0), size.y)), col)

func say(at: Vector2, txt: String, px: int, col: Color, width: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT):
	var f = ThemeDB.fallback_font
	while width > 0.0 and px > 10 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width: px -= 1
	hud.draw_string_outline(f, at, txt, align, width, px, 6, Color(0, 0, 0, 0.85))
	hud.draw_string(f, at, txt, align, width, px, col)

func _on_hud_draw():
	var w = hud.size.x
	var h = hud.size.y
	hud.draw_rect(Rect2(14, 14, 300, 112), Color(0.03, 0.03, 0.06, 0.82))
	hud.draw_rect(Rect2(14, 14, 5, 112), Color(0.88, 0.13, 0.2))
	say(Vector2(32, 38), Cars.car_name(car_id), 17, AMBER, 270)
	bar(Vector2(32, 50), Vector2(266, 16), hp / stat["hp"], Color(0.95, 0.25, 0.3) if hp < stat["hp"] * 0.35 else Color(0.25, 0.85, 0.45))
	say(Vector2(32, 64), "%d / %d" % [ceili(hp), stat["hp"]], 13, Color.WHITE, 266, HORIZONTAL_ALIGNMENT_CENTER)
	bar(Vector2(32, 76), Vector2(266, 10), nitro / stat["nitro"], Color(0.25, 0.8, 1.0))
	say(Vector2(32, 114), "$%d" % earned, 22, Color(0.36, 0.95, 0.52))
	if race: say(Vector2(150, 112), "%s: %d" % [Loc.t("gangs"), kills], 14, Color(1.0, 0.55, 0.5), 150, HORIZONTAL_ALIGNMENT_RIGHT)
	# Шлях до будинку або пройдена відстань
	var mid = Vector2(maxf(334.0, w * 0.5 - 210.0), 26)
	if race:
		say(mid + Vector2(0, 14), "%.1f" % (pos.x / KM), 34, Color.WHITE, 420, HORIZONTAL_ALIGNMENT_CENTER)
		say(mid + Vector2(0, 36), "%s: %.1f" % [Loc.t("record"), float(g.menu_data.get("race_best", 0.0))], 14, AMBER, 420, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		bar(mid, Vector2(420, 10), pos.x / length, AMBER)
		hud.draw_circle(mid + Vector2(420.0 * clampf(pos.x / length, 0.0, 1.0), 5), 9, Color.WHITE)
		var home = mid + Vector2(420, 5)
		hud.draw_colored_polygon(PackedVector2Array([home + Vector2(4, -2), home + Vector2(18, -16), home + Vector2(32, -2)]), Color(0.88, 0.2, 0.2))
		hud.draw_rect(Rect2(home + Vector2(8, -2), Vector2(20, 13)), Color(0.9, 0.85, 0.75))
	if combo > 1: say(mid + Vector2(0, 72), "%s x%d" % [Loc.t("combo"), combo], 26 + mini(combo, 8), Color(1.0, 0.6, 0.2), 420, HORIZONTAL_ALIGNMENT_CENTER)
	# Спідометр
	var c = Vector2(w - 104, h - 84)
	hud.draw_circle(c, 78, Color(0.03, 0.03, 0.06, 0.85))
	hud.draw_arc(c, 68, PI * 0.8, PI * 2.2, 40, Color(0.25, 0.26, 0.33), 9.0)
	var part = clampf(speed / 1700.0, 0.0, 1.0)
	hud.draw_arc(c, 68, PI * 0.8, PI * (0.8 + 1.4 * part), 40, Color(0.25, 0.8, 1.0) if boosting else Color(0.88, 0.2, 0.2), 9.0)
	hud.draw_line(c, c + Vector2.from_angle(PI * (0.8 + 1.4 * part)) * 54, Color.WHITE, 3.5)
	say(c + Vector2(-60, 44), "%d" % int(speed * 0.2), 30, Color.WHITE, 120, HORIZONTAL_ALIGNMENT_CENTER)
	if not over:
		var vb = view_button()
		hud.draw_rect(vb, Color(0.03, 0.03, 0.06, 0.75))
		hud.draw_rect(vb, Color(AMBER, 0.8), false, 2.0)
		say(vb.position + Vector2(6, 22), Loc.t("view_top" if cockpit else "view_cab") + ("" if touchy else "  [C]"), 14, Color.WHITE, vb.size.x - 12, HORIZONTAL_ALIGNMENT_CENTER)
	if touchy and not over:
		var view = hud.size
		for z in [[Vector2(view.x * 0.12, view.y * 0.8), "left"], [Vector2(view.x * 0.37, view.y * 0.8), "right"], [Vector2(view.x - 64, view.y * 0.45), "stop"], [Vector2(view.x - 252, view.y * 0.8), "N2O"]]:
			hud.draw_circle(z[0], 38, Color(0.03, 0.03, 0.06, 0.55))
			hud.draw_arc(z[0], 38, 0, TAU, 32, Color(AMBER, 0.8), 2.0)
			# значки малюємо самі: у шрифті браузера трикутників немає
			var ic: Vector2 = z[0]
			match z[1]:
				"left": hud.draw_colored_polygon(PackedVector2Array([ic + Vector2(-16, 0), ic + Vector2(12, -16), ic + Vector2(12, 16)]), Color.WHITE)
				"right": hud.draw_colored_polygon(PackedVector2Array([ic + Vector2(16, 0), ic + Vector2(-12, 16), ic + Vector2(-12, -16)]), Color.WHITE)
				"stop": hud.draw_rect(Rect2(ic - Vector2(13, 13), Vector2(26, 26)), Color.WHITE)
				_: say(ic + Vector2(-38, 8), z[1], 22, Color.WHITE, 76, HORIZONTAL_ALIGNMENT_CENTER)
	if clock < 9.0 and not over and not touchy:
		var r = Rect2((w - 700) * 0.5, h - 70, 700, 44)
		if w < 1180.0: r = Rect2(100, h - 70, w - 306, 44)
		if cockpit: r.position = Vector2(maxf(140.0, r.position.x), h * 0.23) # внизу кермо
		hud.draw_rect(r, Color(0.03, 0.03, 0.06, 0.85))
		hud.draw_rect(Rect2(r.position, Vector2(5, 44)), AMBER)
		say(r.position + Vector2(14, 28), Loc.t("drive_hint" if race else "drive_hint_calm"), 16, Color.WHITE, r.size.x - 28, HORIZONTAL_ALIGNMENT_CENTER)
