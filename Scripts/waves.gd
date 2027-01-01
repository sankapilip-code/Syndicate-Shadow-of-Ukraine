extends Node
# Нескінченний режим: хвилі ворогів, перерва між ними, рекорд. Кожна п'ята хвиля приводить боса

const Loc = preload("res://Scripts/loc.gd")
const MAPS = [4, 6, 11, 14] # просторі будинки, де зручно оборонятися
const BREAK_TIME = 6.0
const MAX_ENEMIES = 32
const MAX_LOOT = 120

var world = null
var wave = 0
var pause = 4.0 # скільки лишилося до наступної хвилі
var fighting = false
var remote = false # гість у кімнаті: хвилі веде господар
var call_timer = 0.0
var coming = [] # хто ще має вийти: по двоє за раз, щоб хвиля не починалася з ривка

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE

static func best(g: Node) -> int:
	return int(g.best_wave) if g else 0

func alive() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.is_dead and not e.is_queued_for_deletion())

func _physics_process(delta):
	if world.is_dead or not world.has_node("Player"): return
	if remote:
		pause = maxf(0.0, pause - delta)
		return
	if world.get_node("Player").hp <= 0 and not (world.crew and world.crew.friends_up()): return
	if fighting:
		for kit in coming.slice(0, 2): world.spawn_enemy(kit[0], kit[1], far_pos()).notice_player()
		coming = coming.slice(2)
		if coming.is_empty() and alive().is_empty(): finish_wave()
		else: hunt(delta)
		return
	pause -= delta
	if pause <= 0.0: start_wave()

# Вороги хвилі завжди знають, у який бік шукати гравця
func hunt(delta: float):
	call_timer -= delta
	if call_timer > 0.0: return
	call_timer = 3.0
	for e in alive(): e.notice_player()

func start_wave():
	fighting = true
	wave += 1
	call_timer = 0.0
	world.enemy_level = mini(wave + 1, 30)
	var boss = wave % 5 == 0
	if boss: world.spawn_enemy("brute" if wave % 10 == 5 else "hawk", "", far_pos())
	var more = [0.8, 1.0, 1.2, 1.4][get_node("/root/Global").settings["difficulty"]]
	var count = maxi(2, mini(int((4 + wave * 2) * more * world.crowd()), MAX_ENEMIES) - (4 if boss else 0))
	world.total_enemies += count + int(boss)
	if world.crew: world.crew.tell("wave", [wave, world.total_enemies])
	for i in range(count):
		coming.append(world.pick_enemy(mini(wave + 1, 15)))
	announce(wave)

func announce(n: int):
	wave = n
	fighting = true
	var boss = n % 5 == 0
	world.show_story_msg("%s %d" % [Loc.t("wave"), wave] + ("\n" + Loc.t("boss_come") if boss else ""))
	get_tree().call_group("sfx", "play", "bell")

# Точка в будинку, але не поруч із гравцями
func far_pos() -> Vector2:
	var heroes = [world.get_node("Player").global_position]
	for m in get_tree().get_nodes_in_group("mates"): heroes.append(m.global_position)
	var found: Vector2 = heroes[0]
	var best = 0.0
	for i in range(30):
		var r: Rect2 = world.rooms.pick_random()["rect"].grow(-70)
		var pos: Vector2 = world.free_pos(Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y, r.end.y)))
		var gap = INF
		for hero in heroes: gap = minf(gap, pos.distance_to(hero))
		if gap > best:
			best = gap
			found = pos
		if gap > 520.0 and randf() < 0.5: return pos
	return found

func finish_wave():
	if world.crew: world.crew.tell("wave_end", [wave])
	reward(wave)

func reward(n: int):
	wave = n
	fighting = false
	pause = BREAK_TIME
	var p = world.get_node("Player")
	var pay = 20 + wave * 10
	p.money += pay
	if p.hp <= 0: p.get_up(0.4) # поранений встає сам, коли хвилю відбито
	p.hp = mini(p.max_hp, p.hp + 30)
	p.pickup_loot("ammo", 1)
	world.flashbang_ammo = maxi(world.flashbang_ammo, mini(5, world.flashbang_ammo + 1))
	world.frag_ammo = maxi(world.frag_ammo, mini(5, world.frag_ammo + 1))
	get_tree().call_group("sfx", "play", "win")
	get_tree().call_group("fx", "number", p.global_position, "+$%d" % pay, Color(0.4, 1.0, 0.5))
	var g = get_node_or_null("/root/Global")
	if not g: return
	g.money = p.money
	g.best_wave = maxi(g.best_wave, wave)
	# За десятки хвиль набираються сотні предметів. Найстаріші прибираємо, щоб гра не важчала
	var old = get_tree().get_nodes_in_group("loot").filter(func(l): return l.loot_type in l.AUTO)
	for l in old.slice(0, maxi(0, old.size() - MAX_LOOT)): l.queue_free()
	g.save_game()
