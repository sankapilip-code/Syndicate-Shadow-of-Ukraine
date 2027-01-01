extends Node2D
# Спільна гра на рівні. Ворогів рахує господар кімнати, решта бачить їхні копії (enemy.gd, puppet).
# Влучання рахує той, хто стріляв, а урон по собі рахує кожен сам. Тому затримка мережі не заважає ухилятися.
# Здобич у кожного своя. Усі повідомлення перевіряються за таблицею RULES.

const Hero = preload("res://Scripts/hero_draw.gd")
const Pet = preload("res://Scripts/pet.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const Loc = preload("res://Scripts/loc.gd")
const ENEMY_SCENE = preload("res://Scenes/enemy.tscn")
const LOOT_SCENE = preload("res://Scenes/loot.tscn")
const BULLET_SCENE = preload("res://Scenes/bullet.tscn")
const SEND_TIME = 0.05
const LOST_AFTER = 2500 # мс без новин: гравець вийшов із рівня
const HELP_RANGE = 62.0
const HELP_TIME = 2.5
const SNAP = 12 # чисел на одного ворога у знімку
const SNAP_PART = 22 # ворогів в одному пакеті
const ROLES = ["bandit", "tank", "runner", "guard", "dog", "shield", "medic", "brute", "hawk", "boss"]
const GUARDED = ["money", "medkit", "ammo", "frag", "flash"] # предмети, крім зброї

# Повідомлення: [чи лише від господаря, типи даних]
const RULES = {
	"here": [false, []],
	"hit": [false, [TYPE_INT, TYPE_INT]],
	"plate": [false, [TYPE_INT, TYPE_INT]],
	"barrel": [false, [TYPE_INT, TYPE_BOOL]],
	"nade": [false, [TYPE_VECTOR2, TYPE_VECTOR2]],
	"stun": [false, [TYPE_INT, TYPE_FLOAT]],
	"shot": [false, [TYPE_VECTOR2, TYPE_VECTOR2, TYPE_FLOAT]],
	"shell": [false, [TYPE_VECTOR2, TYPE_VECTOR2]],
	"bottle": [false, [TYPE_VECTOR2, TYPE_VECTOR2]],
	"flash": [false, [TYPE_VECTOR2, TYPE_VECTOR2]],
	"door": [false, [TYPE_INT, TYPE_VECTOR2]],
	"revive": [false, []],
	"spawn": [true, [TYPE_ARRAY, TYPE_INT]],
	"gone": [true, [TYPE_INT, TYPE_INT]],
	"drop": [true, [TYPE_STRING, TYPE_INT, TYPE_VECTOR2]],
	"hurt": [true, [TYPE_INT, TYPE_BOOL]],
	"dazed": [true, [TYPE_FLOAT]],
	"bullet": [true, [TYPE_VECTOR2, TYPE_VECTOR2, TYPE_FLOAT, TYPE_INT, TYPE_STRING, TYPE_INT]],
	"frag": [true, [TYPE_VECTOR2, TYPE_VECTOR2, TYPE_INT]],
	"slam": [true, [TYPE_VECTOR2, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT]],
	"wave": [true, [TYPE_INT, TYPE_INT]],
	"wave_end": [true, [TYPE_INT]],
	"sync": [true, [TYPE_INT, TYPE_BOOL, TYPE_FLOAT, TYPE_PACKED_INT32_ARRAY]],
	"over": [true, [TYPE_BOOL, TYPE_BOOL]],
	"car": [true, []],
	"race": [false, [TYPE_INT]], # гонка зброї: якою зброєю по черзі вже грає друг
	"done": [false, []],
	"won": [true, [TYPE_INT, TYPE_INT]],
	"ult": [false, [TYPE_FLOAT]],
	"ping": [false, [TYPE_VECTOR2]],
	"say": [false, [TYPE_INT]],
	"build": [false, [TYPE_INT, TYPE_INT, TYPE_VECTOR2, TYPE_BOOL]],
	"unbuild": [false, [TYPE_INT]],
	"score": [false, [TYPE_INT, TYPE_INT, TYPE_INT]]
}

var world = null
var net = null
var timer = 0.0
var shot = false
var mates = {} # id -> вузол
var ready_peers = {} # гості, у яких рівень уже завантажився
var foes = {} # номер ворога -> вузол
var next_id = 1
var last_snap = -9999
var hello_timer = 0.0
var synced = false
var race_steps = {} # id -> номер зброї друга в гонці
var mine = [0, 0, 0] # вбив, упав, підняв
var scores = {} # id -> те саме для кожного
var was_down = false

class Mate extends Node2D:
	var crew = null
	var id = 0
	var profile = {}
	var info = {}
	var hp = 100
	var velocity = Vector2.ZERO
	var steps = 0.0
	var flash = 0.0
	var swing = 0.0
	var firing = 0.0
	var help = 0.0 # наскільки його вже підняли
	func _process(delta):
		var goal: Vector2 = info["pos"]
		global_position = goal if global_position.distance_to(goal) > 260.0 else global_position.lerp(goal, 1.0 - exp(-14.0 * delta))
		hp = info["hp"]
		velocity = info["vel"]
		if velocity.length() > 20.0: steps += delta * velocity.length() * 0.055
		flash = maxf(0.0, flash - delta)
		swing = maxf(0.0, swing - delta)
		firing = maxf(0.0, firing - delta)
		queue_redraw()
	# Ворог господаря дістався друга: урон рахує його власна гра
	func take_damage(amount: int, heavy: bool = false): crew.send("hurt", [amount, heavy], id)
	func stun(sec: float): crew.send("dazed", [float(sec)], id)
	func _draw():
		var down = hp <= 0
		var flip = -1.0 if absf(info["aim"]) > PI * 0.5 else 1.0
		var power = minf(1.0, velocity.length() / 150.0)
		var head = velocity.normalized() * power
		var walk = Vector3(steps, head.x, head.y)
		var up = Hero.bob(walk)
		var dog = int(profile["look"].get("pet", 0))
		if dog > 0:
			Pet.draw(self, dog, flip, steps * 1.6, 0.0, power > 0.1, Vector2(-flip * 34.0, 10))
		var look = Hero.make_look(profile["look"])
		if down: draw_set_transform(Vector2(0, 8), 1.45, Vector2.ONE)
		Hero.body(self, look, look["body"], walk, up, flip)
		if not down:
			var turn = info["aim"] + (sin(swing * 25.0) * 1.2 if swing > 0.0 else 0.0)
			draw_set_transform(Vector2(0, up), turn, Vector2(1.0, flip))
			Gun.weapon(self, info["gun"])
			Gun.hands(self, info["gun"], look["body"], look["skin"])
			if flash > 0.0: Gun.flash(self, info["gun"])
		draw_set_transform(Vector2.ZERO)
		if down:
			draw_arc(Vector2.ZERO, HELP_RANGE, 0, TAU, 40, Color(1.0, 0.3, 0.3, 0.5), 2.0)
			if help > 0.0: draw_arc(Vector2.ZERO, HELP_RANGE, -PI / 2, -PI / 2 + TAU * help / HELP_TIME, 40, Color(0.4, 1.0, 0.5), 5.0)
			label(Vector2(0, -42), Loc.t("help_mate"), Color(1.0, 0.45, 0.4))
		else:
			draw_rect(Rect2(-20, -50, 40, 5), Color(0.05, 0.06, 0.08, 0.9))
			draw_rect(Rect2(-19, -49, 38.0 * hp / 100.0, 3), Color(0.3, 0.95, 0.5))
		label(Vector2(0, -56), profile["nick"], Color(0.5, 0.9, 1.0))
	func label(at: Vector2, txt: String, col: Color):
		var font = ThemeDB.fallback_font
		draw_string_outline(font, at - Vector2(110, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 220, 13, 4, Color.BLACK)
		draw_string(font, at - Vector2(110, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 220, 13, col)

func _ready():
	add_to_group("crew")
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 58

func is_host() -> bool:
	return net.is_host()

func my_id() -> int:
	return multiplayer.get_unique_id()

func hero():
	return world.get_node_or_null("Player")

func player_shot():
	shot = true

# to: 0 - усім. Неважливе (кулі) шлемо без гарантії, щоб не гальмувало
func send(kind: String, data: Array = [], to: int = 0, sure: bool = true):
	net.send_event(kind, data, to, sure)

# Господар шле лише тим, у кого рівень уже завантажився: решта отримає все одразу після входу
func tell(kind: String, data: Array = [], sure: bool = true):
	for id in ready_peers: send(kind, data, id, sure)

func _process(delta):
	if not net.active: return
	if not is_host() and not synced:
		hello_timer -= delta
		if hello_timer <= 0.0:
			hello_timer = 1.0
			send("here", [], 1)
	help_mates(delta)
	var h = hero()
	if h:
		if h.hp <= 0 and not was_down: count(1)
		was_down = h.hp <= 0
	if is_host(): check_all_down()
	timer -= delta
	if timer > 0.0: return
	timer = SEND_TIME
	var p = hero()
	if p:
		var part = 0 if p.hp <= 0 else clampi(ceili(100.0 * p.hp / p.max_hp), 1, 100)
		net.send_state(p.global_position, p.aim_dir().angle(), p.velocity, p.current_weapon, part, shot)
		shot = false
	update_mates()
	if is_host() and not get_tree().paused: send_snapshot()

# --- Підсумок: кожен рахує своє й розповідає решті ---
func count(i: int):
	mine[i] += 1
	scores[my_id()] = mine.duplicate()
	send("score", mine.duplicate())

# --- Інші гравці ---
func update_mates():
	var now = Time.get_ticks_msec()
	for id in mates.keys():
		if not net.players.has(id) or not net.states.has(id) or now - net.states[id]["at"] > LOST_AFTER:
			mates[id].queue_free()
			mates.erase(id)
	for id in net.states:
		if id == my_id() or not net.players.has(id) or now - net.states[id]["at"] > LOST_AFTER: continue
		if not mates.has(id):
			mates[id] = Mate.new()
			mates[id].crew = self
			mates[id].id = id
			mates[id].profile = net.players[id]
			mates[id].info = net.states[id]
			mates[id].position = net.states[id]["pos"]
			mates[id].add_to_group("mates")
			add_child(mates[id])
		var m = mates[id]
		m.info = net.states[id]
		if not m.info["shot"]: continue
		m.info["shot"] = false
		m.firing = 0.25
		if m.info["gun"] in ["knuckles", "bat", "knife"]:
			m.swing = 0.25
			get_tree().call_group("sfx", "play_at", "swing_" + m.info["gun"], m.global_position)
		else:
			m.flash = 0.08
			get_tree().call_group("sfx", "play_at", "shot_" + m.info["gun"], m.global_position)

# Постій поруч із пораненим другом, і він встане
func help_mates(delta: float):
	var p = hero()
	for id in mates:
		var m = mates[id]
		if p and p.hp > 0 and m.hp <= 0 and p.global_position.distance_to(m.global_position) < HELP_RANGE and world.wall_hit(p.global_position, m.global_position).is_empty():
			m.help += delta
			if m.help >= HELP_TIME:
				m.help = 0.0
				send("revive", [], id)
				count(2)
		else: m.help = maxf(0.0, m.help - delta * 2.0)

func check_all_down():
	if world.is_dead or world.level_finished: return
	if world.waves and world.waves.mode == "guns": return # у гонці кожен встає сам
	var p = hero()
	if not p or p.hp > 0: return
	for id in mates:
		if net.states.has(id) and net.states[id]["hp"] > 0: return
	tell("over", [false, world.alarm])
	world.trigger_death()

func friends_up() -> bool:
	for id in mates:
		if mates[id].hp > 0: return true
	return false

# --- Вороги: бік господаря ---
func enemy_added(e):
	e.net_id = next_id
	next_id += 1
	foes[e.net_id] = e
	tell("spawn", [[describe(e)], world.total_enemies])

func describe(e) -> Array:
	return [e.net_id, e.enemy_role, e.weapon_type, e.variant, e.max_hp, e.hp, e.global_position]

func enemy_gone(e):
	foes.erase(e.net_id)
	tell("gone", [e.net_id, e.last_hitter])

func send_snapshot():
	if ready_peers.is_empty(): return
	var data = PackedFloat32Array()
	for id in foes.keys():
		var e = foes[id]
		if not is_instance_valid(e):
			foes.erase(id)
			continue
		var flags = int(e.alert_timer > 0.0) + 2 * int(e.stun_timer > 0.0) + 4 * int(e.tired > 0.0)
		data.append_array(PackedFloat32Array([id, e.global_position.x, e.global_position.y, e.velocity.x, e.velocity.y, e.facing.angle(), e.hp, flags, e.aim_time, e.aim_dir.angle(), e.punch_timer, e.plate]))
		if data.size() >= SNAP * SNAP_PART:
			net.send_snap(data, ready_peers.keys())
			data = PackedFloat32Array()
	if not data.is_empty(): net.send_snap(data, ready_peers.keys())

# --- Вороги: бік гостя ---
func on_snap(data: PackedFloat32Array):
	if is_host() or data.size() % SNAP != 0: return
	last_snap = Time.get_ticks_msec()
	for v in data: if not is_finite(v): return
	for i in range(0, data.size(), SNAP):
		var e = foes.get(int(data[i]))
		if e != null and is_instance_valid(e): e.apply_snap(data.slice(i + 1, i + SNAP))

func add_puppet(d):
	if typeof(d) != TYPE_ARRAY or d.size() != 7: return
	for i in [0, 3, 4, 5]: if typeof(d[i]) != TYPE_INT: return
	if not d[1] in ROLES or typeof(d[2]) != TYPE_STRING or typeof(d[6]) != TYPE_VECTOR2 or not d[6].is_finite(): return
	if foes.has(d[0]) and is_instance_valid(foes[d[0]]): return
	var e = ENEMY_SCENE.instantiate()
	e.puppet = true
	e.net_id = d[0]
	e.enemy_role = d[1]
	e.weapon_type = d[2]
	e.variant = absi(d[3]) % 48
	e.global_position = d[6]
	e.snap_pos = d[6]
	world.add_child(e)
	e.max_hp = maxi(1, d[4])
	e.hp = d[5]
	foes[d[0]] = e

func add_drop(kind: String, amount: int, pos: Vector2):
	if not kind in GUARDED and not Gun.CENTER.has(kind): return
	var item = LOOT_SCENE.instantiate()
	item.loot_type = kind
	item.amount = clampi(amount, 0, 500)
	item.global_position = pos
	world.add_child(item)

func add_bullet(pos: Vector2, dir: Vector2, speed: float, damage: int, from_enemy: bool):
	var b = BULLET_SCENE.instantiate()
	b.global_position = pos
	b.direction = dir.normalized()
	b.speed = clampf(speed, 200.0, 2000.0)
	b.is_enemy_bullet = from_enemy
	b.ghost = not from_enemy # чужа куля лише для вигляду: влучання рахує той, хто стріляв
	b.damage = clampi(damage, 0, 200)
	world.add_child(b)

# --- Повідомлення ---
static func fits(kind, data) -> bool:
	if typeof(kind) != TYPE_STRING or not RULES.has(kind) or typeof(data) != TYPE_ARRAY: return false
	var types = RULES[kind][1]
	if data.size() != types.size(): return false
	for i in range(types.size()):
		if typeof(data[i]) != types[i]: return false
		if types[i] == TYPE_VECTOR2 and not data[i].is_finite(): return false
		if types[i] == TYPE_FLOAT and not is_finite(data[i]): return false
	return true

func on_event(from: int, kind, data):
	if not fits(kind, data) or not net.players.has(from): return
	if RULES[kind][0] and from != 1: return
	var p = hero()
	match kind:
		"here": if is_host(): welcome(from)
		"hit":
			var e = foes.get(data[0])
			if is_host() and e != null and is_instance_valid(e): e.take_damage(clampi(data[1], 0, 4000), from)
		"plate":
			var e = foes.get(data[0])
			if is_host() and e != null and is_instance_valid(e): e.hit_plate(clampi(data[1], 0, 4000))
		"barrel": if data[0] >= 0 and data[0] < world.barrels.size(): world.blow_barrel(data[0], false, data[1])
		"nade": world.add_nade(data[0], data[1].limit_length(2200.0), 0, false)
		"stun":
			var e = foes.get(data[0])
			if is_host() and e != null and is_instance_valid(e): e.stun(clampf(data[1], 0.0, 5.0))
		"shot":
			add_bullet(data[0], data[1], data[2], 0, false)
			heard(data[0])
		"shell":
			world.hazards.fire_shell(data[0], data[1].normalized(), 0, false)
			heard(data[0])
		"bottle":
			world.hazards.throw_bottle(data[0], data[1], false)
			heard(data[0])
		"flash": world.add_flashbang(data[0], data[1].limit_length(2200.0), false)
		"door": if data[0] >= 0 and data[0] < world.doors.size(): world.open_door(world.doors[data[0]], data[1], false)
		"revive": if p and p.hp <= 0: p.get_up(0.4)
		"spawn":
			world.total_enemies = maxi(0, data[1])
			for d in data[0]: add_puppet(d)
		"gone":
			var e = foes.get(data[0])
			foes.erase(data[0])
			if e != null and is_instance_valid(e): e.puppet_die(data[1] == my_id())
		"drop": add_drop(data[0], data[1], data[2])
		"hurt": if p: p.take_damage(clampi(data[0], 0, 200), data[1])
		"dazed": if p: p.stun(clampf(data[0], 0.0, 2.0))
		"bullet":
			add_bullet(data[0], data[1], data[2], data[3], true)
			get_tree().call_group("sfx", "play_at", "shot_" + data[4], data[0])
			var e = foes.get(data[5])
			if e != null and is_instance_valid(e): e.muzzle_flash = 0.08
		"frag": world.add_frag(data[0], data[1], clampi(data[2], 0, 200), false)
		"slam": world.hazards.add_slam(data[0], clampf(data[1], 10.0, 400.0), clampf(data[2], 0.2, 3.0), clampi(data[3], 0, 200), false)
		"wave":
			world.total_enemies = maxi(0, data[1])
			if world.waves: world.waves.announce(data[0])
		"wave_end": if world.waves: world.waves.reward(data[0])
		"sync":
			synced = true
			if world.waves:
				world.waves.wave = data[0]
				world.waves.fighting = data[1]
				world.waves.pause = data[2]
			for i in data[3]: if i >= 0 and i < world.doors.size(): world.open_door(world.doors[i], world.doors[i]["center"] - Vector2(20, 20), false)
		"score": scores[from] = [clampi(data[0], 0, 9999), clampi(data[1], 0, 999), clampi(data[2], 0, 999)]
		"ult": world.extras.slow(clampf(data[0], 0.0, 5.0))
		"ping": world.extras.add_ping(data[0], from)
		"say": world.extras.heard_say(from, data[0])
		"build": world.extras.place(data[0], data[1], data[2], data[3], false)
		"unbuild": world.extras.remove(data[0])
		"race": race_steps[from] = clampi(data[0], 0, 20)
		"done": if is_host() and world.waves: world.waves.declare(from)
		"won": if world.waves and world.waves.mode == "guns": world.waves.race_over(data[0], maxi(1, data[1]))
		"car": world.need_car = true
		"over":
			world.alarm = data[1]
			if data[0]: world.trigger_level_win()
			else: world.trigger_death()

# Постріли друга вороги теж чують
func heard(pos: Vector2):
	if is_host(): get_tree().call_group("enemies", "hear", pos)

# Гість завантажив рівень: віддаємо йому все, що вже є
func welcome(id: int):
	ready_peers[id] = true
	var list = []
	for e in foes.values(): if is_instance_valid(e) and not e.is_dead: list.append(describe(e))
	send("spawn", [list, world.total_enemies], id)
	var open = PackedInt32Array()
	for i in range(world.doors.size()): if world.doors[i]["is_open"]: open.append(i)
	for i in range(world.barrels.size()): if world.barrels[i]["gone"]: send("barrel", [i, false], id)
	for i in world.extras.builds:
		var b = world.extras.builds[i]
		send("build", [i, b["kind"], b["pos"], b["upright"]], id)
	var w = world.waves
	send("sync", [w.wave if w else 0, w.fighting if w else false, float(w.pause) if w else 0.0, open], id)

	# Рівень закінчився, поки друг вантажився
	if is_over(): send("over", [world.level_finished, world.alarm], id)

func is_over() -> bool:
	return world.level_finished or world.is_dead

func peer_left(id: int):
	ready_peers.erase(id)
	race_steps.erase(id) # інакше вороги рівнялися б на того, хто вже вийшов
	world.extras.drop_from(id)
