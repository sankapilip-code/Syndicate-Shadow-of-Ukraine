extends Node
# Нескінченний режим: хвилі ворогів, перерва між ними, рекорд. Кожна п'ята хвиля приводить боса

const Loc = preload("res://Scripts/loc.gd")
const MAPS = [4, 6, 11, 14] # просторі будинки, де зручно оборонятися
const BREAK_TIME = 6.0
const PERKS = preload("res://Scripts/perks.gd")
const Goals = preload("res://Scripts/goals.gd")
const MAX_ENEMIES = 32 # на одного; кожен друг додає ще 12

var world = null
var wave = 0
var pause = 4.0 # скільки лишилося до наступної хвилі
var fighting = false
var remote = false # гість у кімнаті: хвилі веде господар
var call_timer = 0.0
const GUNS = ["pistol", "uzi", "shotgun", "ak47", "mg", "sniper", "launcher", "molotov", "knife", "bat", "knuckles"]
const GUN_KILLS = 3 # скільки вбити кожною зброєю
const REVIVE_AFTER = 3.0
var down = 0.0 # скільки лежить у гонці
var asked = false # гість уже сказав господарю, що пройшов усе

var mode = "" # "", "bosses", "guns", "night", "defend" (Global.mode)
var step = 0 # гонка зброї: яка зброя по черзі
var kills = 0 # скільки вбито нею
var spawn_timer = 0.0
var coming = [] # хто ще має вийти: по двоє за раз, щоб хвиля не починалася з ривка

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var g = get_node_or_null("/root/Global")
	mode = g.mode if g else ""
	if mode == "guns": pause = 3.0

static func best(g: Node) -> int:
	return int(g.best_wave) if g else 0

func alive() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.is_dead and not e.is_queued_for_deletion())

func _physics_process(delta):
	if world.is_dead or not world.has_node("Player"): return
	if mode == "guns":
		if not world.level_finished: race(delta) # у гонці кожен веде свою зброю, тож і гість теж
		return
	if remote:
		pause = maxf(0.0, pause - delta)
		if mode == "bosses" and fighting and not world.level_finished: spare_ammo(delta)
		return
	if world.get_node("Player").hp <= 0 and not (world.crew and world.crew.friends_up()): return
	if world.level_finished: return
	if mode == "bosses" and fighting: spare_ammo(delta)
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

# Гонка зброї: ворогів завжди кілька, набої не кінчаються, кожні три вбивства - нова зброя
func race(delta: float):
	var p = world.get_node("Player")
	if not p.locked: give_gun(p)
	p.set_current_reserve(999)
	if p.hp <= 0: # у гонці не чекають допомоги
		down += delta
		if down >= REVIVE_AFTER: p.get_up(0.5)
	else: down = 0.0
	if not fighting:
		pause -= delta
		if pause <= 0.0:
			fighting = true
			announce(0)
		return
	if remote: return # ворогів випускає лише господар
	spawn_timer -= delta
	if spawn_timer <= 0.0 and alive().size() < (5 + get_node("/root/Global").settings["difficulty"]) * world.crowd():
		spawn_timer = 0.6
		world.enemy_level = 1 + leader()
		var kit = world.pick_enemy(2 + leader() / 2)
		if kit[0] in ["shield", "medic"]: kit = ["bandit", "pistol"] # вони лише гальмують гонку
		world.spawn_enemy(kit[0], kit[1], far_pos()).notice_player()
		world.total_enemies += 1
	hunt(delta)

func give_gun(p):
	p.locked = true
	var id: String = GUNS[step]
	p.equip_weapon(id)
	if p.AMMO_BOX.has(p.ammo_key()): p.set_current_mag(p.WEAPON_STATS[id]["mag"])
	p.set_current_reserve(999)

# Викликає гравець за кожного вбитого
func gun_kill():
	if mode != "guns" or not fighting or world.level_finished: return
	kills += 1
	if kills < GUN_KILLS: return
	kills = 0
	step += 1
	if step >= GUNS.size(): return finish_race()
	if world.crew: world.crew.send("race", [step])
	var p = world.get_node("Player")
	give_gun(p)
	p.hp = mini(p.max_hp, p.hp + 20)
	get_tree().call_group("sfx", "play", "ding")
	get_tree().call_group("fx", "number", p.global_position + Vector2(0, -40), Loc.t("w_" + GUNS[step]), Color(0.4, 1.0, 0.5))

# Наскільки далеко зайшов перший: під нього й вороги
func leader() -> int:
	var far = step
	if world.crew:
		for v in world.crew.race_steps.values(): far = maxi(far, v)
	return mini(far, GUNS.size() - 1)

# Свої 11 пройдено. У кімнаті переможця називає господар: хто перший до нього дійшов
func finish_race():
	step = GUNS.size() - 1
	if not world.crew: return race_over(1, maxi(1, int(world.level_time)))
	if world.crew.is_host(): declare(world.crew.my_id())
	elif not asked:
		asked = true
		world.crew.send("done", [], 1)

func declare(id: int):
	if mode != "guns" or world.level_finished: return
	var sec = maxi(1, int(world.level_time))
	world.crew.tell("won", [id, sec])
	race_over(id, sec)

func race_over(winner: int, sec: int):
	if world.level_finished: return
	var won = not world.crew or winner == world.crew.my_id()
	var g = get_node("/root/Global")
	var p = world.get_node("Player")
	var record = won and (g.best_gun == 0 or sec < g.best_gun)
	if record: g.best_gun = sec
	if won: p.money += 60
	g.money = p.money
	g.save_game()
	world.level_finished = true
	get_tree().call_group("sfx", "play", "win" if won else "death")
	world.show_result(won, [])
	world.result.subtitle = "%s   •   %d:%02d%s" % [Loc.t("m_guns"), sec / 60, sec % 60, "   •   " + Loc.t("new_record") if record else ""]
	if not won:
		var who = world.crew.net.players.get(winner, {}).get("nick", "?")
		world.result.title = Loc.t("race_lost") % who

# У режимі босів набої можуть скінчитись посеред бою: тоді поруч з'являється коробка
func spare_ammo(delta: float):
	spawn_timer -= delta
	if spawn_timer > 0.0: return
	spawn_timer = 6.0
	var p = world.get_node("Player")
	if not p.AMMO_BOX.has(p.ammo_key()) or p.get_current_mag() + p.get_current_reserve() > 5: return
	var box = world.LOOT_SCRIPT_SCENE.instantiate()
	box.loot_type = "ammo"
	box.global_position = world.free_pos(p.global_position + Vector2.from_angle(randf() * TAU) * 110.0)
	world.add_child(box)

# Раунд режиму «Боси»: здоровань і яструб по черзі, з кожним разом їх і помічників більше
func boss_round():
	var count = mini(1 + (wave - 1) / 3, 3)
	for i in range(count):
		world.spawn_enemy("brute" if (wave + i) % 2 == 1 else "hawk", "", far_pos()).notice_player()
	var helpers = mini(int(mini(wave - 1, 8) * world.crowd()), max_enemies() - count)
	world.total_enemies += count + helpers
	for i in range(helpers): coming.append(world.pick_enemy(mini(wave + 1, 15)))

func max_enemies() -> int:
	return MAX_ENEMIES + 12 * (int(world.crowd()) - 1)

func start_wave():
	fighting = true
	wave += 1
	call_timer = 0.0
	world.enemy_level = mini(wave + 1, 30)
	if mode == "bosses":
		boss_round()
		if world.crew: world.crew.tell("wave", [wave, world.total_enemies])
		announce(wave)
		return
	var boss = wave % 5 == 0
	if boss: world.spawn_enemy("brute" if wave % 10 == 5 else "hawk", "", far_pos())
	var more = [0.8, 1.0, 1.2, 1.4][get_node("/root/Global").settings["difficulty"]]
	if mode == "defend": more *= 1.25 # за барикадами було надто легко
	var count = maxi(2, mini(int((4 + wave * 2) * more * world.crowd()), max_enemies()) - (4 if boss else 0))
	world.total_enemies += count + int(boss)
	if world.crew: world.crew.tell("wave", [wave, world.total_enemies])
	for i in range(count):
		coming.append(world.pick_enemy(mini(wave + 1, 15)))
	announce(wave)

func announce(n: int):
	wave = n
	fighting = true
	var boss = n % 5 == 0
	if mode == "guns": world.show_story_msg(Loc.t("m_guns") + "\n" + Loc.t("md_guns"))
	elif mode == "bosses": world.show_story_msg("%s: %d" % [Loc.t("m_bosses"), wave])
	else: world.show_story_msg("%s%s %d" % [Loc.t("m_" + mode) + "\n" if mode in ["night", "defend"] else "", Loc.t("wave"), wave] + ("\n" + Loc.t("boss_come") if boss else ""))
	get_tree().call_group("sfx", "play", "bell")

# Точка в будинку, але не поруч із гравцями
func far_pos() -> Vector2:
	var heroes = [world.get_node("Player").global_position]
	for m in get_tree().get_nodes_in_group("mates"): heroes.append(m.global_position)
	var found: Vector2 = heroes[0]
	var best = 0.0
	# На захист хати нападають лише з вулиці, тож вхід можна барикадувати
	var street = Rect2(world.house.position.x - 900.0, -420.0, 600.0, 840.0)
	for i in range(30):
		var r: Rect2 = street if mode == "defend" else world.rooms.pick_random()["rect"].grow(-70)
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

# Хвилю відбито: гроші, патрони й аптечки летять до гравця самі, зайва зброя зникає
func tidy_floor(p: Node2D):
	var seen = {}
	for l in get_tree().get_nodes_in_group("loot"):
		if l.loot_type in l.AUTO: l.flying = p
		elif p.owned_weapons.has(l.loot_type) or seen.has(l.loot_type): l.queue_free()
		else: seen[l.loot_type] = true

func reward(n: int):
	wave = n
	fighting = false
	pause = BREAK_TIME if not world.crew else BREAK_TIME + 4.0 # у кімнаті час на вибір, бо гра не стоїть
	var p = world.get_node("Player")
	var pay = 12 + wave * 5 if mode == "defend" else 10 + wave * 4
	p.money += pay
	if p.hp <= 0: p.get_up(0.4) # поранений встає сам, коли хвилю відбито
	p.hp = mini(p.max_hp, p.hp + 30)
	p.pickup_loot("ammo", 1)
	if mode == "bosses": # після босів повне відновлення
		p.hp = p.max_hp
		p.pickup_loot("ammo", 1)
	# Між хвилями поповнення лише до двох, решту треба здобути
	world.flashbang_ammo = maxi(world.flashbang_ammo, mini(2, world.flashbang_ammo + 1))
	world.frag_ammo = maxi(world.frag_ammo, mini(2, world.frag_ammo + 1))
	var pick = PERKS.new()
	pick.world = world
	pick.solo = world.crew == null
	world.add_child(pick)
	get_tree().call_group("sfx", "play", "win")
	get_tree().call_group("fx", "number", p.global_position, "+$%d" % pay, Color(0.4, 1.0, 0.5))
	var g = get_node_or_null("/root/Global")
	if not g: return
	g.money = p.money
	Goals.add(g, "wave")
	if mode == "bosses": g.best_boss = maxi(g.best_boss, wave)
	elif mode in ["night", "defend"]: Goals.top(g, "best_" + mode, wave)
	else: g.best_wave = maxi(g.best_wave, wave)
	tidy_floor(p)
	g.save_game()
