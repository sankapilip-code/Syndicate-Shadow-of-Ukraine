extends Node
# Нескінченний режим: хвилі ворогів, перерва між ними, рекорд. Кожна п'ята хвиля приводить боса

const Loc = preload("res://Scripts/loc.gd")
const MAPS = [4, 6, 11, 14] # просторі будинки, де зручно оборонятися
const BREAK_TIME = 6.0
const MAX_ENEMIES = 32

var world = null
var wave = 0
var pause = 4.0 # скільки лишилося до наступної хвилі
var fighting = false
var call_timer = 0.0

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE

static func best(g: Node) -> int:
	return int(g.best_wave) if g else 0

func alive() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.is_dead and not e.is_queued_for_deletion())

func _physics_process(delta):
	if world.is_dead or not world.has_node("Player") or world.get_node("Player").hp <= 0: return
	if fighting:
		if alive().is_empty(): finish_wave()
		else: hunt(delta)
		return
	pause -= delta
	if pause <= 0.0: start_wave()

# Вороги хвилі завжди знають, у який бік шукати гравця
func hunt(delta: float):
	call_timer -= delta
	if call_timer > 0.0: return
	call_timer = 3.0
	for e in alive(): e.alert(world.get_node("Player").global_position)

func start_wave():
	wave += 1
	fighting = true
	call_timer = 0.0
	world.enemy_level = mini(wave + 1, 30)
	var boss = wave % 5 == 0
	if boss: world.spawn_enemy("brute" if wave % 10 == 5 else "hawk", "", far_pos())
	var more = [0.8, 1.0, 1.2, 1.4][get_node("/root/Global").settings["difficulty"]]
	var count = maxi(2, mini(int((4 + wave * 2) * more), MAX_ENEMIES) - (4 if boss else 0))
	for i in range(count):
		var kit = world.pick_enemy(mini(wave + 1, 15))
		world.spawn_enemy(kit[0], kit[1], far_pos())
	world.total_enemies += count + int(boss)
	world.show_story_msg("%s %d" % [Loc.t("wave"), wave] + ("\n" + Loc.t("boss_come") if boss else ""))
	get_tree().call_group("sfx", "play", "bell")

# Точка в будинку, але не поруч із гравцем
func far_pos() -> Vector2:
	var hero: Vector2 = world.get_node("Player").global_position
	var found = hero
	for i in range(30):
		var r: Rect2 = world.rooms.pick_random()["rect"].grow(-70)
		var pos: Vector2 = world.free_pos(Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y, r.end.y)))
		if pos.distance_to(hero) > found.distance_to(hero): found = pos
		if pos.distance_to(hero) > 520.0 and randf() < 0.5: return pos
	return found

func finish_wave():
	fighting = false
	pause = BREAK_TIME
	var p = world.get_node("Player")
	var pay = 20 + wave * 10
	p.money += pay
	p.hp = mini(p.max_hp, p.hp + 30)
	p.pickup_loot("ammo", 1)
	world.flashbang_ammo = mini(5, world.flashbang_ammo + 1)
	get_tree().call_group("sfx", "play", "win")
	get_tree().call_group("fx", "number", p.global_position, "+$%d" % pay, Color(0.4, 1.0, 0.5))
	var g = get_node_or_null("/root/Global")
	if not g: return
	g.money = p.money
	g.best_wave = maxi(g.best_wave, wave)
	g.save_game()
