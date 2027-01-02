extends CharacterBody2D

@export var weapon_type: String = "knife"
@export var enemy_role: String = "bandit"

const BULLET_SCENE = preload("res://Scenes/bullet.tscn")
const LOOT_SCENE = preload("res://Scenes/loot.tscn")
const WEAPON_DROP = 0.18 # шанс, що ворог впустить свою зброю
const ALERT_TIME = 9.0 # скільки секунд шукає гравця, коли не бачить його
const Season = preload("res://Scripts/season.gd")
const Hero = preload("res://Scripts/hero_draw.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const Loc = preload("res://Scripts/loc.gd")
const Quests = preload("res://Scripts/quests.gd")
const Corpse = preload("res://Scripts/corpse.gd")
const SKINS = [Color(0.95, 0.76, 0.6), Color(0.87, 0.66, 0.5), Color(0.7, 0.48, 0.34)]
const JACKETS = [Color(0.93, 0.66, 0.1), Color(0.78, 0.4, 0.12), Color(0.45, 0.5, 0.24), Color(0.3, 0.42, 0.6)]
var variant = randi() % 48 # щоб бандити були різні на вигляд. Межа не дає аркушу картинок рости без кінця

var hp = 50
var max_hp = 50
var speed = 185.0
var is_dead = false
var stun_timer = 0.0
var shoot_timer = 0.0
var punch_timer = 0.0
var muzzle_flash = 0.0
var slam_cooldown = 4.0
var walk_time = 0.0
var walk_power = 0.0
var facing = Vector2.from_angle(randf() * TAU) # куди дивиться: спиною гравця не бачить
var face_flip = 1.0
var notice = 0.0 # скільки вже придивляється
var steer_ang = 0.0
var idle_dir = Vector2.RIGHT
var alert_timer = 0.0
var enemy_visual: Node2D = null
var overlay: Node2D = null # смужка здоров'я й спалах пострілу
var overlay_state = []
var parts = {} # запечені частини тіла (sprite_bank.gd)
var body_scale = 1.0
var last_seen_pos = Vector2.ZERO
var see_time = 0.0
var strafe_dir = 1.0
var strafe_timer = 0.0
var path = PackedVector2Array()
var path_timer = 0.0
var level = 1
var damage_mult = 1.0
var reaction = 0.5
var wake_timer = 1.2 # вороги не одразу помічають гравця

# Складність з налаштувань: легко, нормально, важко, кошмар
const DIFF_DAMAGE = [0.75, 1.1, 1.35, 1.6]
const DIFF_REACTION = [1.5, 0.8, 0.55, 0.4]
const DIFF_HP = [1.0, 1.3, 1.5, 1.8]
const DIFF_SPEED = [1.0, 1.08, 1.14, 1.2]
const DIFF_PACE = [1.0, 1.18, 1.38, 1.65] # як часто стріляє й б'є
const DIFF_CALL = [280.0, 360.0, 440.0, 520.0] # як далеко чути крик про допомогу
const DODGE_WAIT = [99.0, 1.4, 1.0, 0.7]
var diff = 1
var home = Vector2.ZERO # тут ворог патрулює, поки нічого не чув
var goal = Vector2.ZERO
var goal_timer = 0.0
var flank = 0.0 # з якого боку цей ворог обходить гравця
var burst_left = 0
var dodge_timer = 0.0
var dodge_cooldown = 0.0
var dodge_dir = Vector2.ZERO
var retreat_timer = 0.0
var has_retreated = false
var grenade_cooldown = 5.0
var charge_timer = 0.0
var look_timer = randf() * 0.08
var call_timer = 0.0
var sees_player = false
const GUNS = ["pistol", "ak47", "uzi", "shotgun", "mg"]
const TURN_SPEED = {"shield": 3.6, "brute": 2.6} # зі щитом повертається повільно, його можна обійти
# Спільна гра (crew.gd). Копія чужого ворога нічого не вирішує сама, лише повторює за господарем
var puppet = false
var net_id = 0
var last_hitter = 1 # хто влучив останнім: йому й зарахують
var snap_pos = Vector2.ZERO
var snap_vel = Vector2.ZERO
var snap_ang = 0.0
var snap_age = 0.0
var prey: Node2D = null # на кого полює
var prey_timer = 0.0
var plate = 0 # скільки ще витримає щит
var plate_max = 0
var plate_look = -1
var tired = 0.0 # бос відсапується: щит опущено
var charging = false
var busy_timer = 0.0 # готує удар і стоїть на місці
var aim_time = 0.0 # снайпер цілиться: видно промінь
var aim_dir = Vector2.RIGHT
var blink_cooldown = 2.0
var hurt_sum = 0
var called_dogs = false
var patient: Node2D = null # кого лікує медик
var heal_timer = 0.0
var ambush = 0.0 # скільки ще сидить у засідці, а не лізе у двері під кулі
var checked_spot = false # чи вже зазирнув туди, де востаннє помітив гравця

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("enemies")
	var g = get_node_or_null("/root/Global")
	if g:
		level = get_parent().enemy_level if "enemy_level" in get_parent() else g.current_level
		diff = g.settings["difficulty"]
	# Частина бандитів стає "танками" (15%) або "бігунами" (15%)
	if enemy_role == "bandit" and not puppet:
		var roll = randf()
		if roll < 0.15:
			enemy_role = "tank"
		elif roll < 0.30:
			enemy_role = "runner"
			weapon_type = "knife" if randf() < 0.6 else "bat"
	collision_layer = 1
	collision_mask = 1
	if has_node("Sprite2D"): $Sprite2D.visible = false
	if has_node("ColorRect"): $ColorRect.visible = false
	
	if enemy_role == "guard":
		max_hp = 100; speed = 215.0
	elif enemy_role == "boss":
		max_hp = [1800, 3000, 4200, 5500][diff]; speed = 240.0
	elif enemy_role == "brute":
		max_hp = [1200, 2000, 2800, 3600][diff]; speed = 175.0
		slam_cooldown = 2.0
		plate_max = [450, 700, 950, 1200][diff]
	elif enemy_role == "hawk":
		max_hp = [1100, 1800, 2600, 3300][diff]; speed = 215.0
	elif enemy_role == "dog":
		max_hp = 35; speed = 330.0
	elif enemy_role == "shield":
		max_hp = 75; speed = 150.0
		plate_max = [70, 100, 125, 150][diff]
	elif enemy_role == "medic":
		max_hp = 60; speed = 190.0
	elif enemy_role == "tank":
		max_hp = 200; speed = 100.0
	elif enemy_role == "runner":
		max_hp = 30; speed = 270.0
	else:
		max_hp = 50; speed = 190.0
	home = global_position
	goal = home
	flank = randf() * TAU
	grenade_cooldown = randf_range(3.0, 8.0)
	if is_boss(): add_to_group("bosses")
	if not is_boss():
		max_hp = int(max_hp * (1.0 + 0.05 * (level - 1)) * DIFF_HP[diff])
		speed *= (0.88 + 0.015 * (level - 1)) * DIFF_SPEED[diff]
	else:
		max_hp = int(max_hp * (1.0 + 0.04 * (level - 1))) # пізні боси ще живучіші
	# У команді вороги міцніші
	max_hp = int(max_hp * (1.0 + 0.25 * (get_parent().crowd() - 1.0)))
	reset_ambush()
	# Проти гравця в бронежилеті виходять краще озброєні люди
	var tough = g != null and g.has_armor
	if tough:
		max_hp = int(max_hp * 1.25)
		speed *= 1.04
	damage_mult = (0.85 + 0.03 * (level - 1)) * DIFF_DAMAGE[diff]
	reaction = max(0.3, 0.6 - 0.02 * (level - 1)) * DIFF_REACTION[diff]
	if tough:
		damage_mult *= 1.12
		reaction *= 0.85
	damage_mult *= 1.0 + 0.12 * (get_parent().crowd() - 1.0)
	if is_boss(): damage_mult *= 1.3
	idle_dir = facing
	hp = max_hp
	plate = plate_max
	
	for child in get_children():
		if child is CollisionShape2D:
			var rect = RectangleShape2D.new()
			rect.size = Vector2(30, 46) if is_boss() or enemy_role == "tank" else (Vector2(28, 24) if enemy_role == "dog" else Vector2(22, 36))
			child.shape = rect
			child.position = Vector2(0, 4)
			
	enemy_visual = Node2D.new()
	enemy_visual.z_index = 55
	add_child(enemy_visual)
	build_look()
	for other in get_tree().get_nodes_in_group("enemies"):
		if other != self:
			add_collision_exception_with(other)
			other.add_collision_exception_with(self)

# Третина стрільців чекає гравця в кімнаті з наведеною зброєю, решта йде на нього
func reset_ambush():
	ambush = randf_range(3.0, 6.0) if diff > 0 and weapon_type in GUNS and flank > 4.1 and not is_boss() else 0.0

func is_boss() -> bool:
	return enemy_role in ["boss", "brute", "hawk"]

# Щит спереду ловить кулі й удари. Збоку, ззаду, під час оглушення чи втоми він не рятує
func blocks(dir: Vector2) -> bool:
	return plate > 0 and stun_timer <= 0.0 and tired <= 0.0 and facing.dot(-dir) > 0.45

# Щит приймає удар на себе, тріскається і врешті ламається
func hit_plate(amount: int):
	if is_dead or plate <= 0: return
	get_tree().call_group("sfx", "play", "block")
	get_tree().call_group("fx", "burst", global_position + facing * 26.0, Color(1.0, 0.85, 0.4), 5)
	get_tree().call_group("fx", "number", global_position, str(amount), Color(0.55, 0.85, 1.0))
	get_parent().tip("shield")
	if puppet: # зламався чи ні, вирішить господар
		crew().send("plate", [net_id, amount], 1)
		return
	plate = maxi(0, plate - amount)
	notice_player()
	if plate > 0: return
	show_broken_plate()
	if enemy_role == "brute": # у здорованя щит міцний: він лише опускає його і відсапується
		plate = plate_max
		charging = false
		charge_timer = minf(charge_timer, 3.9)
		tired = 2.4
	else: stun(1.3)

func show_broken_plate():
	Quests.add(get_node_or_null("/root/Global"), "plate")
	get_tree().call_group("sfx", "play_at", "crash", global_position)
	get_tree().call_group("fx", "burst", global_position + facing * 26.0, Color(0.55, 0.8, 1.0), 26)
	get_tree().call_group("fx", "number", global_position + Vector2(-50, -14), Loc.t("plate_broken"), Color(0.55, 0.9, 1.0))

# Нічого не підозрює і стоїть спиною або боком
func is_unaware(from: Vector2) -> bool:
	return alert_timer <= 0.0 and facing.dot(global_position.direction_to(from)) < 0.35

func stun(sec: float):
	if puppet:
		crew().send("stun", [net_id, float(sec)], 1)
		return
	if is_boss(): sec *= 0.35
	stun_timer = sec
	aim_time = 0.0
	see_time = 0.0
	notice_player()

func apply_stun(sec: float):
	stun(sec)

func can_see_target(target: Node2D) -> bool:
	if not is_instance_valid(target): return false
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsRayQueryParameters2D.create(global_position, target.global_position)
	query.exclude = [self]
	query.collision_mask = 1
	var result = space_state.intersect_ray(query)
	return result.is_empty() or result.collider == target

func crew():
	return get_parent().get("crew")

# Усі, на кого можна полювати: свій гравець і друзі по кімнаті
func people() -> Array:
	var list = get_tree().get_nodes_in_group("player")
	if crew(): list = (list + get_tree().get_nodes_in_group("mates")).filter(func(p): return p.hp > 0)
	return list

func nearest_player() -> Node2D:
	var best = null
	for p in people():
		if best == null or global_position.distance_to(p.global_position) < global_position.distance_to(best.global_position): best = p
	return best

# Тримається однієї цілі, поки інша не стане помітно ближчою
func choose_prey(delta: float) -> Node2D:
	if not crew(): return nearest_player()
	prey_timer -= delta
	if prey_timer <= 0.0 or not is_instance_valid(prey) or prey.hp <= 0:
		prey_timer = 0.4
		var other = nearest_player()
		if not is_instance_valid(prey) or prey.hp <= 0 or other == null or global_position.distance_to(other.global_position) < global_position.distance_to(prey.global_position) - 70.0: prey = other
	return prey

# Знімок від господаря: x, y, швидкість, кут, здоров'я, прапорці, приціл боса, удар
func apply_snap(d: PackedFloat32Array):
	snap_pos = Vector2(d[0], d[1])
	snap_vel = Vector2(d[2], d[3])
	snap_ang = d[4]
	snap_age = 0.0
	hp = int(d[5])
	var flags = int(d[6])
	alert_timer = 1.0 if flags & 1 else 0.0
	stun_timer = 1.0 if flags & 2 else 0.0
	tired = 1.0 if flags & 4 else 0.0
	aim_time = d[7]
	aim_dir = Vector2.from_angle(d[8])
	punch_timer = d[9]
	var was = plate
	plate = clampi(int(d[10]), 0, 5000)
	plate_max = maxi(plate_max, plate) # складність у господаря може бути інша
	if was > 0 and plate == 0: show_broken_plate()
	if alert_timer > 0.0: get_parent().alarm = true

func follow_host(delta: float):
	snap_age += delta
	if muzzle_flash > 0: muzzle_flash -= delta
	# Господар його вже не згадує, хоча знімки йдуть
	if snap_age > 2.0 and Time.get_ticks_msec() - crew().last_snap < 300:
		queue_free()
		return
	var goal = snap_pos + snap_vel * minf(snap_age, 0.15)
	if global_position.distance_to(goal) > 220.0: # бос зник у диму
		if enemy_role == "hawk":
			for at in [global_position, goal]: get_tree().call_group("fx", "burst", at, Color(0.75, 0.75, 0.8), 45)
			get_tree().call_group("sfx", "play", "smoke")
		global_position = goal
	else: global_position = global_position.lerp(goal, 1.0 - exp(-16.0 * delta))
	velocity = snap_vel
	walk_power = move_toward(walk_power, minf(1.0, velocity.length() / 110.0), delta * 6.0)
	walk_time += delta * velocity.length() * 0.06
	facing = Vector2.from_angle(lerp_angle(facing.angle(), snap_ang, 1.0 - exp(-16.0 * delta)))
	if absf(facing.x) > 0.15: face_flip = signf(facing.x)
	redraw()

func puppet_die(by_me: bool):
	if is_dead: return
	is_dead = true
	get_tree().call_group("sfx", "play", "kill")
	get_tree().call_group("fx", "burst", global_position, Color(0.6, 0.03, 0.08), 18)
	reward(by_me)
	fall()

# Тіло падає й трохи лежить, а сам ворог зникає одразу
func fall():
	if not parts.is_empty():
		var hero = nearest_player()
		var away = signf(global_position.x - hero.global_position.x) if hero else 1.0
		enemy_visual.visible = true
		overlay.queue_free()
		remove_child(enemy_visual)
		Corpse.add(get_parent(), enemy_visual, parts, global_position, away, enemy_role == "dog", body_scale)
		parts = {}
	queue_free()

# Серія й гроші тому, хто добив, а досвіду вчаться всі
func reward(mine: bool):
	for p in get_tree().get_nodes_in_group("player"):
		if not p.has_method("on_enemy_killed"): continue
		if mine: p.on_enemy_killed()
		p.learn(enemy_role)

# Ворог дізнається, де зараз гравець
func alert(pos: Vector2):
	if puppet: return
	if pos.distance_to(last_seen_pos) > 120.0: checked_spot = false
	if alert_timer <= 0.0:
		if get_parent().has_method("raise_alarm"): get_parent().raise_alarm()
		if enemy_role == "dog": get_tree().call_group("sfx", "play_at", "bark", global_position)
	last_seen_pos = pos
	alert_timer = maxf(alert_timer, ALERT_TIME)

# Постріл гравця чути поруч, а за стіною набагато гірше
func hear(pos: Vector2):
	if wake_timer > 0 or puppet: return
	var far = global_position.distance_to(pos)
	if far > 420.0 + level * 12.0: return
	if far < 340.0 + level * 6.0 or not wall_to(pos): alert(pos)

func wall_to(pos: Vector2) -> bool:
	return get_parent().has_method("wall_hit") and not get_parent().wall_hit(global_position, pos).is_empty()

# Наскільки далеко видно гравця. З дому на вулицю видно погано, тож до дверей можна підійти
func sight_range(pos: Vector2) -> float:
	var far = 640.0 if alert_timer > 0 else 420.0 + level * 6.0
	if get_parent().has_method("is_outside") and get_parent().is_outside(pos) and not get_parent().is_outside(global_position): far *= 0.5
	return far

func notice_player():
	var p = nearest_player()
	if p: alert(p.global_position)

# Якщо прямо стіна, шукаємо обхід збоку
func steer(dir: Vector2) -> Vector2:
	# Спершу той самий обхід, що й минулого кадру, щоб не смикатись туди-сюди
	for ang in [0.0, steer_ang, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
		var test_dir = dir.rotated(ang)
		if not test_move(global_transform, test_dir * 28.0) and not into_fire(test_dir):
			steer_ang = ang
			return test_dir
	return -dir

func into_fire(dir: Vector2) -> bool:
	var h = get_parent().get("hazards")
	return h != null and not h.fires.is_empty() and h.burning(global_position + dir * 40.0) and not h.burning(global_position)

# Шлях в обхід стін (сітку будує world.gd)
func path_dir(goal: Vector2) -> Vector2:
	if not get_parent().has_method("get_nav_path"):
		return steer(global_position.direction_to(goal))
	if path_timer <= 0:
		path_timer = 0.4
		path = get_parent().get_nav_path(global_position, goal)
	while path.size() > 0 and global_position.distance_to(path[0]) < 14.0:
		path.remove_at(0)
	# Зрізає кути: іде прямо, а не сходинками по сітці
	for i in range(2):
		if path.size() > 1 and not test_move(global_transform, path[1] - global_position): path.remove_at(0)
	if path.is_empty():
		return steer(global_position.direction_to(goal))
	return global_position.direction_to(path[0])

# Куди йти, коли гравця не видно: туди, де бачив востаннє, потім пошук поруч
func search_goal() -> Vector2:
	if not checked_spot:
		# Частина заходить збоку, а не всі в одну точку
		var side = 100.0 if diff > 0 and flank < 2.6 else 22.0
		if global_position.distance_to(goal) > 34.0 or goal.distance_to(last_seen_pos) > side + 68.0:
			goal = reachable(last_seen_pos + Vector2.from_angle(flank * (2.4 if side > 50.0 else 1.0)) * side)
			if side > 50.0 and way_length(goal, last_seen_pos) > 260.0: goal = reachable(last_seen_pos)
			return goal
		checked_spot = true
		goal_timer = randf_range(0.6, 1.2)
	if goal_timer <= 0:
		goal_timer = randf_range(2.0, 3.5)
		var reach = randf_range(90.0, 240.0)
		goal = reachable(last_seen_pos + Vector2.from_angle(randf() * TAU) * reach)
		# Точка за стіною змусила б бігти через увесь будинок
		if way_length(goal, last_seen_pos) > reach * 2.0 + 60.0: goal = reachable(last_seen_pos)
	return goal

# Ворогів за межами екрана не малюємо
func redraw():
	var cam = get_viewport().get_camera_2d()

	if cam:
		var off = (global_position - cam.get_screen_center_position()).abs()
		var half = get_viewport_rect().size * 0.5 / cam.zoom + Vector2(130, 130)
		enemy_visual.visible = off.x < half.x and off.y < half.y
	else: enemy_visual.visible = true
	if enemy_visual.visible: pose()

func way_length(from: Vector2, to: Vector2) -> float:
	if not get_parent().has_method("get_nav_path"): return from.distance_to(to)
	var way = get_parent().get_nav_path(from, to)
	var sum = 0.0
	for i in range(1, way.size()): sum += way[i - 1].distance_to(way[i])
	return sum

# Вороги проходять одне повз одного, щоб не застрягати у дверях, але не злипаються
func push_apart() -> Vector2:
	var push = Vector2.ZERO
	for other in get_tree().get_nodes_in_group("enemies"):
		var away = global_position - other.global_position
		if other != self and away.length() < 30.0:
			push += (away.normalized() if away.length() > 0.5 else Vector2.from_angle(flank)) * 45.0
	return push.limit_length(70.0)

func reachable(pos: Vector2) -> Vector2:
	return get_parent().free_pos(pos) if get_parent().has_method("free_pos") else pos

func patrol(delta: float) -> Vector2:
	goal_timer -= delta
	if goal_timer <= 0:
		goal_timer = randf_range(2.5, 6.0)
		idle_dir = Vector2.from_angle(randf() * TAU)
		goal = reachable(home + Vector2.from_angle(randf() * TAU) * randf_range(40.0, 200.0))
	return path_dir(goal) if global_position.distance_to(goal) > 24.0 else Vector2.ZERO

# Чи цілиться гравець саме в цього ворога і чи стріляє
func in_crosshair(target: Node2D, from_player: Vector2) -> bool:
	if target.is_in_group("mates"): return target.firing > 0.0 and Vector2.from_angle(target.info["aim"]).dot(from_player) > 0.985
	if not target.trigger(): return false
	var aim = target.aim_dir()
	return aim.dot(from_player) > 0.985

func _physics_process(delta):
	if is_dead: return
	if puppet:
		follow_host(delta)
		return
	var k: float = get_parent().pace() if get_parent().has_method("pace") else 1.0
	delta *= k
	if muzzle_flash > 0: muzzle_flash -= delta
	if stun_timer > 0:
		stun_timer -= delta
		velocity = Vector2.ZERO
		walk_power = 0.0
		redraw()
		return

	var pace = delta if is_boss() else delta * DIFF_PACE[diff]
	if shoot_timer > 0: shoot_timer -= pace
	if punch_timer > 0: punch_timer -= pace
	if slam_cooldown > 0: slam_cooldown -= delta
	if alert_timer > 0: alert_timer -= delta
	if dodge_cooldown > 0: dodge_cooldown -= delta
	if dodge_timer > 0: dodge_timer -= delta
	if retreat_timer > 0: retreat_timer -= delta
	if grenade_cooldown > 0: grenade_cooldown -= delta
	if charge_timer > 0: charge_timer -= delta
	if tired > 0: tired -= delta
	if busy_timer > 0: busy_timer -= delta
	if blink_cooldown > 0: blink_cooldown -= delta
	if enemy_role == "medic": heal(delta)
	# Після ривка здоровань відсапується зі щитом униз: саме тоді його й треба бити
	if enemy_role == "brute":
		if charge_timer > 3.9: charging = true
		elif charging:
			charging = false
			tired = 1.7
	strafe_timer -= delta
	path_timer -= delta
	if strafe_timer <= 0:
		strafe_timer = randf_range(1.2, 2.6)
		strafe_dir = [-1.0, 0.0, 1.0].pick_random() # 0 - стоїть і цілиться

	var target = choose_prey(delta)
	if not target or not target.visible: return
	if wake_timer > 0:
		wake_timer -= delta
		redraw()
		return

	var to_player = target.global_position - global_position
	var dist = to_player.length()
	var dir = to_player.normalized()
	look_timer -= delta
	if look_timer <= 0:
		look_timer = 0.08
		# Поки спокійний, бачить лише те, що перед ним
		var in_front = alert_timer > 0 or dist < (150.0 if enemy_role == "dog" else 60.0) or facing.dot(dir) > 0.2
		sees_player = in_front and dist < sight_range(target.global_position) and can_see_target(target)
	var has_los = sees_player
	# Спокійний ворог спершу придивляється, а вже потім кидається в бій
	if has_los and alert_timer <= 0.0:
		notice += delta * (2.0 if dist < 160.0 else 1.0)
		if notice < 0.55 * DIFF_REACTION[diff]: has_los = false
	else: notice = maxf(0.0, notice - delta)
	var watching = sees_player and not has_los
	call_timer -= delta

	if has_los:
		see_time += delta
		alert(target.global_position)
		goal_timer = 0.0
		# Кличе друзів поруч
		for other in (get_tree().get_nodes_in_group("enemies") if call_timer <= 0 else []):
			call_timer = 0.25
			if other != self and other.has_method("alert") and global_position.distance_to(other.global_position) < DIFF_CALL[diff] and not wall_to(other.global_position):
				other.alert(target.global_position)
	else:
		see_time = 0.0
		aim_time = 0.0

	var is_shooter = weapon_type in GUNS and not is_boss()
	var move_dir = Vector2.ZERO
	var move_speed = speed
	if watching: pass
	elif alert_timer <= 0.0:
		move_dir = patrol(delta)
		move_speed = speed * 0.4
	elif not has_los:
		goal_timer -= delta
		if is_shooter: flush_out()
		if ambush > 0.0: ambush -= delta
		else:
			var to = search_goal()
			if global_position.distance_to(to) > 24.0: move_dir = path_dir(to)
		if checked_spot: move_speed = speed * 0.6
	elif retreat_timer > 0:
		move_dir = -dir
	elif enemy_role == "medic" and is_instance_valid(patient):
		if global_position.distance_to(patient.global_position) > 70.0: move_dir = path_dir(patient.global_position)
	elif enemy_role == "hawk":
		if dist < 330.0: move_dir = -dir
		elif dist > 520.0: move_dir = dir
		else:
			if test_move(global_transform, dir.orthogonal() * strafe_dir * 30.0): strafe_dir = -strafe_dir
			move_dir = dir.orthogonal() * strafe_dir
			move_speed = speed * 0.6
	elif is_shooter:
		var keep = 140.0 if weapon_type == "shotgun" else 260.0
		if dist > keep + 60.0:
			move_dir = (dir + dir.orthogonal() * strafe_dir * 0.3).normalized()
		elif dist < keep - 90.0:
			move_dir = -dir
			move_speed = speed * 0.7
		else:
			move_speed = speed * [0.5, 0.65, 0.75, 0.85][diff]
			if test_move(global_transform, dir.orthogonal() * strafe_dir * 30.0): strafe_dir = -strafe_dir
			move_dir = dir.orthogonal() * strafe_dir
	elif dist > (34.0 if enemy_role == "dog" else 46.0):
		move_dir = dir
		# Біжить зигзагом, щоб у нього було важче влучити
		if dist > 130.0 and enemy_role in ["bandit", "runner", "dog"]:
			move_dir = (dir + dir.orthogonal() * strafe_dir * 0.3).normalized()
		elif diff > 0 and not enemy_role in ["tank", "shield"]: move_speed = speed * 1.2 # кидок на останніх метрах

	if has_los:
		# Поранений стрілець один раз відступає
		if is_shooter and not has_retreated and hp < max_hp * 0.35:
			has_retreated = true
			retreat_timer = 1.3
		# Ухиляється, коли гравець стріляє прямо в нього
		if diff > 0 and dodge_cooldown <= 0 and not is_boss() and not enemy_role in ["tank", "shield"] and dist > 110.0 and in_crosshair(target, -dir):
			dodge_cooldown = DODGE_WAIT[diff] * randf_range(0.75, 1.3)
			dodge_timer = 0.35
			dodge_dir = dir.orthogonal() * (strafe_dir if strafe_dir != 0.0 else 1.0)
		# Глава робить ривок
		if enemy_role in ["boss", "brute"] and charge_timer <= -0.0 and dist > 130.0 and dist < 480.0 and tired <= 0.0 and busy_timer <= 0.0:
			charge_timer = 4.5
	if dodge_timer > 0:
		move_dir = dodge_dir
		move_speed = speed * [1.1, 1.3, 1.45, 1.6][diff]
	elif charge_timer > 3.9:
		move_speed = speed * (2.9 if enemy_role == "brute" else 2.2)
	if tired > 0.0 or aim_time > 0.0: move_speed *= 0.25
	if busy_timer > 0.0: move_dir = Vector2.ZERO

	if move_dir != Vector2.ZERO and has_los and dist >= 90.0: move_dir = steer(move_dir)
	# Розганяється й гальмує плавно, а не миттєво стрибає вбік
	velocity = velocity.move_toward(move_dir * move_speed * k + push_apart(), delta * (2600.0 if dodge_timer > 0 else (1000.0 if has_los else 1500.0)))
	walk_power = move_toward(walk_power, minf(1.0, velocity.length() / 110.0), delta * 6.0)
	walk_time += delta * velocity.length() * 0.06
	# Дивиться на гравця, лише коли справді бачить його, інакше туди, куди йде
	var look = dir
	if not has_los and not watching: look = velocity.normalized() if velocity.length() > 20.0 else (idle_dir if alert_timer <= 0 else global_position.direction_to(last_seen_pos))
	facing = Vector2.from_angle(lerp_angle(facing.angle(), look.angle(), 1.0 - exp(-TURN_SPEED.get(enemy_role, 11.0) * delta)))
	if absf(facing.x) > 0.15: face_flip = signf(facing.x)
	move_and_slide()

	# Час на реакцію, щоб гра була чесною
	if has_los and see_time > reaction:
		attack(target, dist, is_shooter)
	redraw()

# Гравець щойно сховався: викурює його гранатою. Крізь стіну throw_frag не кидає
func flush_out():
	if diff == 0 or level < 4 or grenade_cooldown > 0.0 or alert_timer < ALERT_TIME - 4.0: return
	grenade_cooldown = 0.6
	var far = global_position.distance_to(last_seen_pos)
	if far < 170.0 or far > 460.0 or not get_parent().has_method("throw_frag"): return
	if get_parent().throw_frag(global_position, last_seen_pos, int(32 * damage_mult)): grenade_cooldown = randf_range(9.0, 15.0) / (1.0 + 0.25 * diff)

# Медик шукає найслабшого пораненого поруч і лікує його
func heal(delta: float):
	heal_timer -= delta
	if heal_timer > 0.0: return
	heal_timer = 0.6
	patient = null
	var worst = 0.95
	for other in get_tree().get_nodes_in_group("enemies"):
		var part = float(other.hp) / other.max_hp
		if other != self and not other.is_dead and part < worst and global_position.distance_to(other.global_position) < 380.0:
			worst = part
			patient = other
	if patient == null or global_position.distance_to(patient.global_position) > 130.0 or wall_to(patient.global_position): return
	patient.hp = mini(patient.max_hp, patient.hp + 12)
	get_tree().call_group("sfx", "play_at", "heal", global_position)
	get_tree().call_group("fx", "number", patient.global_position, "+12", Color(0.4, 1.0, 0.5))
	get_tree().call_group("fx", "burst", patient.global_position, Color(0.4, 1.0, 0.5), 4)

# Здоровань: удар щитом зблизька і удар об землю, від якого треба відбігти
func brute_attack(target: Node2D, dist: float):
	if tired > 0.0 or busy_timer > 0.0: return
	if dist <= 76.0 and punch_timer <= 0:
		punch_timer = 1.3
		get_tree().call_group("sfx", "play_at", "hit_bat", global_position)
		target.take_damage(int(26 * damage_mult), true)
		if charging and target.has_method("stun"): target.stun(0.7)
	elif slam_cooldown <= 0 and dist < 210.0 and charge_timer < 3.9:
		slam_cooldown = 6.5
		busy_timer = 1.1
		get_parent().hazards.add_slam(global_position, 165.0, 1.0, int(34 * damage_mult))
		tired = 0.0

# Снайпер: цілиться з видимим променем, в останню мить уже не рухає прицілу, тож від кулі можна відскочити
func hawk_attack(aim: Vector2, dist: float):
	if dist < 170.0 and blink_cooldown <= 0.0:
		blink()
		return
	if aim_time > 0.0:
		aim_time -= get_physics_process_delta_time() * (get_parent().pace() if get_parent().has_method("pace") else 1.0)
		if aim_time > 0.22: aim_dir = aim
		if aim_time <= 0.0:
			aim_time = 0.0
			shoot_timer = randf_range(0.7, 1.2)
			spawn_bullet(aim_dir, 42)
	elif shoot_timer <= 0:
		aim_time = [1.15, 0.9, 0.75, 0.6][diff]
		aim_dir = aim
		get_tree().call_group("sfx", "play", "aim")

# Кидає дим і зникає в інше місце будинку
func blink():
	blink_cooldown = 6.0
	hurt_sum = 0
	aim_time = 0.0
	var best = global_position
	for i in range(14):
		var pos = reachable(last_seen_pos + Vector2.from_angle(randf() * TAU) * randf_range(340.0, 540.0))
		if get_parent().is_outside(pos): continue
		if best == global_position or pos.distance_to(last_seen_pos) > best.distance_to(last_seen_pos): best = pos
	for at in [global_position, best]: get_tree().call_group("fx", "burst", at, Color(0.75, 0.75, 0.8), 45)
	get_tree().call_group("sfx", "play", "smoke")
	global_position = best
	path_timer = 0.0

func attack(target: Node2D, dist: float, is_shooter: bool):
	if enemy_role == "brute": return brute_attack(target, dist)
	if enemy_role == "medic" and is_instance_valid(patient): return
	# Стріляє на випередження
	var target_vel: Vector2 = target.velocity
	var aim = global_position.direction_to(target.global_position + target_vel * (dist / 750.0) * 0.8)
	if enemy_role == "hawk": return hawk_attack(global_position.direction_to(target.global_position + target_vel * (dist / 1300.0) * 0.6), dist)
	var is_guard = enemy_role == "guard"
	if is_shooter and level >= 6 - diff and grenade_cooldown <= 0 and dist > 190.0 and dist < 460.0:
		grenade_cooldown = randf_range(9.0, 15.0) / (1.0 + 0.25 * diff)
		if get_parent().has_method("throw_frag") and get_parent().throw_frag(global_position, target.global_position, int(32 * damage_mult)):
			shoot_timer = 0.8
			return
	if enemy_role == "boss":
		if dist <= 68.0 and punch_timer <= 0:
			punch_timer = 1.0
			get_tree().call_group("sfx", "play_at", "hit_knuckles", global_position)
			if target.has_method("take_damage"): target.take_damage(int(28 * damage_mult), true)
			if slam_cooldown <= 0 and target.has_method("stun"):
				slam_cooldown = 7.5
				target.stun(1.4)
	elif weapon_type == "pistol" and shoot_timer <= 0:
		shoot_timer = randf_range(0.5, 0.75)
		spawn_bullet(aim, 18 if is_guard else 12)
	elif weapon_type == "shotgun" and shoot_timer <= 0:
		shoot_timer = 1.25
		for ang in [-0.14, 0.0, 0.14]:
			spawn_bullet(aim.rotated(ang), 14)
	elif weapon_type in ["uzi", "ak47"] and shoot_timer <= 0:
		# Короткі черги з паузами: у паузу можна висунутись
		if burst_left <= 0: burst_left = randi_range(4, 6)
		burst_left -= 1
		var pause = 0.1 if weapon_type == "uzi" else 0.13
		shoot_timer = pause if burst_left > 0 else randf_range(0.7, 1.0)
		var dmg = 7 if weapon_type == "uzi" else 10
		spawn_bullet(aim, dmg + 3 if is_guard else dmg)
	elif weapon_type == "mg" and shoot_timer <= 0:
		if burst_left <= 0: burst_left = randi_range(9, 14)
		burst_left -= 1
		shoot_timer = 0.09 if burst_left > 0 else randf_range(1.2, 1.7)
		spawn_bullet(aim, 8)
	elif enemy_role == "dog":
		if dist <= 46.0 and punch_timer <= 0:
			punch_timer = 0.8
			get_tree().call_group("sfx", "play_at", "bark", global_position)
			target.take_damage(int(13 * damage_mult))
	elif not is_shooter and dist <= 58.0 and punch_timer <= 0:
		punch_timer = 0.75
		get_tree().call_group("sfx", "play_at", "swing_bat" if weapon_type == "bat" else "swing_knife", global_position)
		if target.has_method("take_damage"): target.take_damage(int((16 if enemy_role == "runner" else 22) * damage_mult))

# Чи є стіна або двері між стрільцем і точкою
func wall_between(to: Vector2) -> bool:
	var query = PhysicsRayQueryParameters2D.create(global_position, to)
	query.exclude = [get_rid()]
	var hit = get_world_2d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider is StaticBody2D and not hit.collider.is_in_group("enemies")

func spawn_bullet(dir: Vector2, dmg: int):
	muzzle_flash = 0.08
	if wall_between(global_position + dir * 42.0): return
	get_tree().call_group("sfx", "play_at", "shot_" + weapon_type, global_position)
	var b = BULLET_SCENE.instantiate()
	b.global_position = global_position + dir * 42.0
	var spread = 0.07 if weapon_type in ["uzi", "ak47"] else (0.1 if weapon_type == "mg" else 0.04)
	if weapon_type == "sniper":
		spread = 0.0
		b.speed = 1300.0
	b.direction = dir.rotated(randf_range(-spread, spread))
	b.is_enemy_bullet = true
	b.set("damage", int(round(dmg * damage_mult)))
	get_parent().add_child(b)
	if crew(): crew().tell("bullet", [b.global_position, b.direction, float(b.speed), b.damage, weapon_type, net_id], false)


# Малюнок ворога запікається один раз, далі частини тіла лише рухаються
func build_look():
	var skin: Color = SKINS[variant % SKINS.size()]
	var coat: Color = JACKETS[variant / 3 % JACKETS.size()]
	match enemy_role:
		"boss": coat = Color(0.62, 0.06, 0.12); body_scale = 1.35
		"guard": coat = Color(0.15, 0.18, 0.26)
		"tank": coat = Color(0.2, 0.55, 0.25); body_scale = 1.3
		"runner": coat = Color(0.55, 0.2, 0.85); body_scale = 0.85
		"shield": coat = Color(0.13, 0.2, 0.34); body_scale = 1.05
		"medic": coat = Color(0.93, 0.95, 0.97)
		"brute": coat = Color(0.5, 0.13, 0.1); body_scale = 1.6
		"hawk": coat = Color(0.2, 0.25, 0.22); body_scale = 1.2
	if enemy_role == "dog":
		build_dog()
		return
	var legs = Color(0.14, 0.15, 0.2)
	if enemy_role == "tank": legs = Color(0.25, 0.27, 0.18)
	elif enemy_role == "boss": legs = Color(0.09, 0.08, 0.1)
	elif enemy_role == "medic": legs = Color(0.7, 0.76, 0.8)
	elif enemy_role == "bandit" and variant % 2 == 0: legs = Color(0.17, 0.24, 0.38)
	var wide = body_width()
	var bank = get_parent().bank
	if bank == null: return # заготовки зі сцени: рівень одразу їх прибирає
	var role = enemy_role
	var look = variant
	var leg_key = "%s %s" % [role, legs]
	add_part("shadow", bank.sprite("shadow %s" % wide, Vector2(36, 8), Vector2(18, 4), func(v): v.draw_rect(Rect2(-wide - 8, -2.5, wide * 2 + 16, 5), Color(0, 0, 0, 0.35))))
	for i in range(2):
		add_part("shin%d" % i, bank.sprite("shin " + leg_key, Vector2(20, 26), Vector2(9, 7), func(v): draw_shin(v, role, legs)))
		add_part("thigh%d" % i, bank.sprite("thigh " + leg_key, Vector2(16, 20), Vector2(8, 7), func(v): draw_thigh(v, role, legs)))
	add_part("body", bank.sprite("body %s %d" % [role, variant], Vector2(64, 66), Vector2(32, 45), func(v): draw_body(v, role, look, wide, coat, skin)))
	var held = held_weapon()
	var glove = Color(0.12, 0.12, 0.14) if role in ["guard", "tank", "shield", "brute", "hawk"] else skin
	add_part("gun", bank.sprite("gun %s %s %s" % [held, coat, glove], Vector2(110, 56), Vector2(10, 28), func(v):
		Gun.weapon(v, held)
		Gun.hands(v, held, coat.darkened(0.12), glove)))
	if role in ["shield", "brute"]:
		for i in range(3): plate_cells.append(bank.bake("riot shield %s %d" % [role, i], Vector2(20, 60), Vector2(8, 30), func(v): draw_shield(v, role, i)))
		add_part("shield", bank.sprite("riot shield %s 0" % role, Vector2.ZERO, Vector2.ZERO, Callable()))
	parts["shadow"].position = Vector2(0, 26.5 * body_scale)
	parts["shadow"].scale = Vector2.ONE * body_scale
	add_overlay()

func add_overlay():
	overlay = Node2D.new()
	overlay.z_index = 1
	overlay.draw.connect(draw_overlay)
	enemy_visual.add_child(overlay)
	pose()

func body_width() -> float:
	return {"tank": 8.0, "brute": 8.0, "runner": 3.0}.get(enemy_role, 5.0)

# Собака: тулуб і чотири лапи
func build_dog():
	var bank = get_parent().bank
	if bank == null: return
	var fur = [Color(0.36, 0.24, 0.14), Color(0.17, 0.16, 0.18), Color(0.5, 0.36, 0.2)][variant % 3]
	add_part("shadow", bank.sprite("dog shadow", Vector2(48, 8), Vector2(24, 4), func(v): v.draw_rect(Rect2(-21, -2.5, 42, 5), Color(0, 0, 0, 0.35))))
	parts["shadow"].position = Vector2(0, 22)
	# Дальні лапи й хвіст позаду тулуба, ближні лапи та голова попереду
	for i in [0, 2]: add_dog_leg(bank, i, fur.darkened(0.3))
	add_part("tail", bank.sprite("dog tail %s" % fur, Vector2(24, 28), Vector2(20, 22), func(v): draw_dog_tail(v, fur)))
	add_part("body", bank.sprite("dog body %s" % fur, Vector2(48, 30), Vector2(26, 14), func(v): draw_dog(v, fur)))
	for i in [1, 3]: add_dog_leg(bank, i, fur)
	var jaws = []
	for open in [false, true]: jaws.append(bank.bake("dog head %s %s" % [fur, open], Vector2(38, 38), Vector2(9, 24), func(v): draw_dog_head(v, fur, open)))
	dog_jaws = jaws
	add_part("ear0", bank.sprite("dog ear %s" % fur, Vector2(14, 18), Vector2(7, 14), func(v): draw_dog_ear(v, fur)))
	add_part("head", bank.sprite("dog head %s false" % fur, Vector2.ZERO, Vector2.ZERO, Callable()))
	add_part("ear1", bank.sprite("dog ear %s" % fur, Vector2.ZERO, Vector2.ZERO, Callable()))
	add_overlay()

var dog_jaws = [] # голова із закритою й відкритою пащею
const DOG_HIPS = [Vector2(-14, 5), Vector2(-11, 6), Vector2(8, 5), Vector2(11, 6)] # дві задні, дві передні
const DOG_NECK = Vector2(12, 1)

func add_dog_leg(bank, i: int, col: Color):
	var hind = i < 2
	add_part("shin%d" % i, bank.sprite("dog shin %s" % col, Vector2(14, 18), Vector2(5, 5), func(v): draw_dog_shin(v, col)))
	add_part("thigh%d" % i, bank.sprite("dog thigh %s %s" % [col, hind], Vector2(16, 20), Vector2(8, 7), func(v): draw_dog_thigh(v, col, hind)))

# Стегно й гомілка завдовжки 7. Нуль у суглобі, лапа дивиться вниз
static func draw_dog_thigh(v: CanvasItem, col: Color, hind: bool):
	var r = 4.0 if hind else 3.1
	v.draw_circle(Vector2.ZERO, r + 1.5, Hero.BLACK)
	v.draw_line(Vector2.ZERO, Vector2(0, 7), Hero.BLACK, 7.6)
	v.draw_circle(Vector2.ZERO, r, col)
	v.draw_line(Vector2.ZERO, Vector2(0, 7), col, 4.8)
	v.draw_circle(Vector2(0, 7), 2.4, col)
	v.draw_arc(Vector2.ZERO, r - 1.0, PI * 0.6, PI * 1.3, 8, col.darkened(0.3), 1.0)

static func draw_dog_shin(v: CanvasItem, col: Color):
	Hero.capsule(v, Vector2.ZERO, Vector2(0, 6), 1.9, col)
	Hero.capsule(v, Vector2(0.4, 7), Vector2(2.8, 7), 1.6, col.lightened(0.14)) # лапа
	v.draw_line(Vector2(2.6, 6.4), Vector2(2.6, 8.4), col.darkened(0.5), 0.8)

static func draw_dog_tail(v: CanvasItem, fur: Color):
	var pts = PackedVector2Array([Vector2(1, 0), Vector2(-7, -5), Vector2(-11, -13)])
	v.draw_polyline(pts, Hero.BLACK, 6.0)
	v.draw_circle(pts[2], 3.0, Hero.BLACK)
	v.draw_polyline(pts, fur, 3.2)
	v.draw_circle(pts[2], 1.7, fur.lightened(0.2))

static func draw_dog_ear(v: CanvasItem, fur: Color):
	v.draw_colored_polygon(PackedVector2Array([Vector2(-3.4, 2), Vector2(3.4, 1), Vector2(-1.5, -9)]), Hero.BLACK)
	v.draw_colored_polygon(PackedVector2Array([Vector2(-1.8, 1), Vector2(1.8, 0.4), Vector2(-1.1, -5.8)]), fur.darkened(0.2))

# Шия й голова, нуль в основі шиї
static func draw_dog_head(v: CanvasItem, fur: Color, open: bool):
	var black = Hero.BLACK
	Hero.capsule(v, Vector2(0, -1), Vector2(5, -9), 5.4, fur)
	v.draw_line(Vector2(-2.5, -6), Vector2(5.5, 1), Color(0.8, 0.12, 0.12), 3.2) # нашийник
	v.draw_circle(Vector2(6, 2), 1.8, Color(1.0, 0.82, 0.2))
	if open: # нижня щелепа, язик і зуби
		Hero.capsule(v, Vector2(10, -6), Vector2(15, -2.4), 1.9, fur.darkened(0.12))
		v.draw_colored_polygon(PackedVector2Array([Vector2(9, -8), Vector2(18, -6.4), Vector2(15, -3.4), Vector2(10, -6)]), Color(0.4, 0.06, 0.09))
		v.draw_line(Vector2(11, -6), Vector2(16, -3.4), Color(0.95, 0.45, 0.5), 2.2)
	Hero.capsule(v, Vector2(5, -12), Vector2(8, -11), 6.4, fur)
	Hero.capsule(v, Vector2(11, -9), Vector2(17, -8), 3.0, fur.lightened(0.12))
	v.draw_circle(Vector2(19.4, -9.6), 2.0, black)
	v.draw_circle(Vector2(18.9, -10.2), 0.6, Color(0.6, 0.6, 0.65))
	if not open: v.draw_line(Vector2(11, -5.4), Vector2(18, -5.4), black, 1.2)
	for x in [13.0, 16.4]: v.draw_colored_polygon(PackedVector2Array([Vector2(x - 1.1, -5.8), Vector2(x + 1.1, -5.8), Vector2(x, -2.8)]), Color.WHITE)
	v.draw_circle(Vector2(9.4, -12.6), 1.9, Color(1.0, 0.75, 0.2))
	v.draw_circle(Vector2(10, -12.4), 0.9, black)
	v.draw_line(Vector2(6.6, -15.6), Vector2(11.4, -14), black, 1.4)

static func draw_dog(v: CanvasItem, fur: Color):
	Hero.capsule(v, Vector2(-13, 3), Vector2(-8, 3), 6.8, fur)
	Hero.capsule(v, Vector2(4, 2), Vector2(9, 2), 7.8, fur) # груди ширші за живіт
	v.draw_line(Vector2(-13, 3), Vector2(9, 2.4), fur, 12.4)
	v.draw_line(Vector2(-14, -2), Vector2(9, -3.4), fur.lightened(0.2), 2.2)
	v.draw_line(Vector2(-7, 8.4), Vector2(6, 8.4), fur.darkened(0.3), 2.2)
	for i in range(3): v.draw_line(Vector2(-3 + i * 3.2, 1.5), Vector2(-4 + i * 3.2, 6), fur.darkened(0.18), 1.0) # ребра

# Повільно йде риссю (лапи навхрест), а швидко переходить у галоп (задні разом, передні разом)
func pose_dog():
	var now = Time.get_ticks_msec() * 0.001 + variant * 0.37
	var run = smoothstep(110.0, 210.0, velocity.length()) * walk_power
	var angry = alert_timer > 0.0
	var dazed = stun_timer > 0.0
	var calm = 1.0 - walk_power
	var a = walk_time * lerpf(1.25, 0.95, run)
	var way = velocity.normalized() * walk_power
	way.x *= face_flip # дзеркало вже враховано: вперед - це туди, куди дивиться
	var side = maxf(absf(way.x), 0.35 * walk_power) * (signf(way.x) if absf(way.x) > 0.1 else 1.0)
	# Кидок під час укусу: присів, стрибнув, відкинувся назад
	var t = clampf((0.8 - punch_timer) / 0.34, 0.0, 1.0) if punch_timer > 0.0 else 1.0
	var bite = sin(t * PI)
	var hop = absf(sin(a)) * lerpf(1.4, 4.6, run) * walk_power + bite * 3.0
	var breath = sin(now * (7.0 if angry else 2.6)) * 0.45 * calm
	var pitch = sin(a + 0.9) * 0.15 * run - bite * 0.16 + (0.1 if dazed else 0.0)
	var mirror = Transform2D(0.0, Vector2(face_flip, 1.0), 0.0, Vector2.ZERO)
	var trunk = mirror * Transform2D(pitch, Vector2(bite * 8.0, breath - hop + (2.5 if dazed else 0.0)))
	parts["body"].transform = trunk * Transform2D(0.0, Vector2(1.0 + 0.05 * sin(a) * run, 1.0 + breath * 0.03), 0.0, Vector2.ZERO)
	for i in range(4):
		var trot = [0.0, PI, PI, 0.0][i]
		var gallop = [0.0, 0.55, PI * 0.85, PI * 0.85 + 0.55][i]
		var b = a + lerpf(trot, gallop, run)
		var hip: Vector2 = mirror.affine_inverse() * trunk * DOG_HIPS[i]
		var foot = Vector2(DOG_HIPS[i].x + sin(b) * lerpf(5.0, 10.0, run) * side, 18.0 + way.y * sin(b) * 2.0 - maxf(0.0, cos(b)) * lerpf(3.6, 6.5, run) * walk_power)
		foot.x += bite * (9.0 if i > 1 else 3.0)
		foot.y -= bite * (6.0 if i > 1 else 0.0)
		if dazed: foot.x += [-3.0, -2.0, 3.0, 4.0][i]
		bend_dog_leg(i, mirror, hip, foot)
	# Хвіст: на бігу витягнутий, спокійний собака ним виляє, злий тримає сторчма
	var wag = sin(now * (17.0 if angry else 6.0)) * (0.12 if angry else 0.4) * calm + sin(a - 0.8) * 0.25 * walk_power
	parts["tail"].transform = trunk * Transform2D(wag - run * 0.75 + (0.25 if angry and calm > 0.5 else 0.0) - (0.9 if dazed else 0.0), Vector2(-15, 0))
	# Голова тримається рівно, поки тулуб гойдається. Спокійний собака принюхується
	var sniff = smoothstep(0.55, 0.85, sin(now * 0.7)) * calm if not angry and not dazed else 0.0
	var nod = -pitch * 0.8 + sin(a + 2.2) * 0.08 * walk_power + run * 0.18 - bite * 0.22 + sniff * (0.75 + sin(now * 15.0) * 0.04) + (0.65 + sin(now * 5.0) * 0.12 if dazed else 0.0)
	var head = trunk * Transform2D(nod, DOG_NECK + Vector2(bite * 4.0 + sniff * 2.0, sniff * 3.0))
	parts["head"].transform = head
	var open = (t > 0.05 and t < 0.6) or (angry and not dazed and sin(now * (15.0 if run > 0.5 else 10.0)) > 0.1)
	parts["head"].show_cell(dog_jaws[int(open)])
	var flap = sin(a * 1.0 - 1.2) * 0.4 * run - run * 0.5 - (0.35 if angry else 0.0) - (0.7 if dazed else 0.0)
	parts["ear0"].transform = head * Transform2D(flap * 0.8, Vector2(7.5, -16))
	parts["ear1"].transform = head * Transform2D(flap, Vector2(1.5, -15))
	parts["shadow"].scale = Vector2(1.0 - hop * 0.025, 1.0)
	parts["shadow"].position.x = bite * 6.0 * face_flip

# Коліно шукаємо так, щоб обидві кісточки по 7 дістали від тулуба до землі. Згин завжди назад
func bend_dog_leg(i: int, mirror: Transform2D, hip: Vector2, foot: Vector2):
	var line = foot - hip
	var far = maxf(line.length(), 1.0)
	var out = sqrt(maxf(0.0, 49.0 - far * far * 0.25))
	var knee = hip + line * 0.5 + Vector2(-line.y, line.x) / far * (out + 0.8)
	var up = knee - hip
	var down = foot - knee
	parts["thigh%d" % i].transform = mirror * Transform2D(up.angle() - PI * 0.5, Vector2(1.0, up.length() / 7.0), 0.0, hip)
	parts["shin%d" % i].transform = mirror * Transform2D(down.angle() - PI * 0.5, Vector2(1.0, down.length() / 7.0), 0.0, knee)

var plate_cells = [] # цілий щит, тріснутий і майже зламаний

static func draw_shield(v: CanvasItem, role: String, cracks: int = 0):
	var col = Color(0.42, 0.45, 0.5) if role == "brute" else Color(0.13, 0.16, 0.22)
	v.draw_line(Vector2(-5, 0), Vector2(0, 0), Hero.BLACK, 5.0)
	var pts = PackedVector2Array([Vector2(0, -27), Vector2(5, -23), Vector2(8, -12), Vector2(9, 0), Vector2(8, 12), Vector2(5, 23), Vector2(0, 27), Vector2(-2, 24), Vector2(2, 0), Vector2(-2, -24)])
	Gun.shape(v, pts, col)
	v.draw_polyline(PackedVector2Array([Vector2(3.4, -22), Vector2(5.4, -11), Vector2(6.2, 0), Vector2(5.4, 11), Vector2(3.4, 22)]), col.lightened(0.3), 1.6)
	if role == "brute":
		for y in [-18.0, -9.0, 0.0, 9.0, 18.0]: v.draw_circle(Vector2(4.4 - absf(y) * 0.09, y), 1.5, Color(0.9, 0.75, 0.3))
	else: v.draw_line(Vector2(4.8, -8), Vector2(4.8, 8), Color(0.45, 0.8, 1.0, 0.9), 3.0) # скло
	var crack = Color(0.95, 0.97, 1.0)
	if cracks > 0:
		v.draw_polyline(PackedVector2Array([Vector2(7, -15), Vector2(3, -11), Vector2(6, -7), Vector2(1, -3)]), crack, 1.3)
		v.draw_line(Vector2(3, -11), Vector2(0, -16), crack, 1.1)
	if cracks > 1:
		v.draw_polyline(PackedVector2Array([Vector2(8, 4), Vector2(3, 8), Vector2(6, 13), Vector2(0, 18)]), crack, 1.4)
		v.draw_line(Vector2(3, 8), Vector2(1, 3), crack, 1.2)
		v.draw_colored_polygon(PackedVector2Array([Vector2(9, -5), Vector2(9.5, 4), Vector2(5, 0)]), Hero.BLACK)

func add_part(id: String, node: Node2D):
	parts[id] = node
	enemy_visual.add_child(node)

func held_weapon() -> String:
	return weapon_type if Gun.CENTER.has(weapon_type) and not enemy_role in ["boss", "brute"] else "knuckles"

# Зсув зброї: випад під час удару, віддача під час пострілу
func gun_push() -> float:
	if punch_timer > 0.5: return sin((punch_timer - 0.5) * 12.0) * 12.0
	return -3.0 if muzzle_flash > 0 else 0.0

func gun_place() -> Transform2D:
	var walk_sway = Vector2(sin(walk_time) * 0.9 * walk_power, -absf(cos(walk_time)) * 3.1 * walk_power) * body_scale
	return Transform2D(facing.angle(), Vector2(body_scale, body_scale * face_flip), 0.0, walk_sway + facing * gun_push() * body_scale)

# Розставляє частини тіла для цієї миті ходи
func pose():
	if parts.is_empty(): return
	if enemy_role == "dog": pose_dog()
	else: pose_human()
	var tint = Color(0.55, 0.9, 1.35) if stun_timer > 0 else (Color(1.25, 0.8, 0.75) if tired > 0.0 else Color.WHITE)
	for id in (["body", "gun"] if enemy_role != "dog" else parts):
		if parts.has(id) and id != "shadow": parts[id].modulate = tint
	# Смужку перемальовуємо, лише коли на ній щось змінилося
	var state = [hp, max_hp, plate, facing if muzzle_flash > 0 else null, [aim_time, global_position] if aim_time > 0.0 else null]
	if state != overlay_state:
		overlay_state = state
		overlay.queue_redraw()

func pose_human():
	var sc = body_scale
	var heading = velocity.normalized() * walk_power
	var walk = Vector3(walk_time, heading.x, heading.y)
	var up = Hero.bob(walk)
	for i in range(2):
		var s = -1.0 if i == 0 else 1.0
		Hero.pose_leg(parts["thigh%d" % i], parts["shin%d" % i], walk, s, up, sc, face_flip)
	parts["body"].transform = Transform2D(Hero.lean(walk), Vector2(sc * face_flip, sc), 0.0, Vector2(0, up * sc))
	parts["gun"].transform = gun_place()
	if parts.has("shield"):
		parts["shield"].visible = plate > 0
		var worn = 0 if plate * 3 > plate_max * 2 else (1 if plate * 3 > plate_max else 2)
		if worn != plate_look:
			plate_look = worn
			parts["shield"].show_cell(plate_cells[worn])
		# Втомлений або оглушений опускає щит убік
		var side = 1.5 if tired > 0.0 or stun_timer > 0.0 else 0.0
		var way = facing.rotated(side * face_flip)
		parts["shield"].transform = Transform2D(way.angle(), Vector2(sc, sc), 0.0, way * (24.0 + gun_push()) * sc)

func draw_overlay():
	var v = overlay
	var sc = body_scale
	if aim_time > 0.0: # промінь снайпера, наприкінці стає товстим
		var hit = get_parent().wall_hit(global_position, global_position + aim_dir * 1500.0)
		var to = aim_dir * 1500.0 if hit.is_empty() else hit["position"] - global_position
		var sure = aim_time <= 0.22
		v.draw_line(aim_dir * 40.0, to, Color(1.0, 0.1, 0.1, 0.9 if sure else 0.45), 4.0 if sure else 1.8)
		v.draw_circle(to, 4.0, Color(1.0, 0.2, 0.2, 0.9))
	v.draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))
	if enemy_role == "dog": v.draw_set_transform(Vector2(0, 10))
	v.draw_rect(Rect2(-18, -42, 36, 4), Color(0.1, 0.05, 0.05, 0.9))
	var hp_col = Color(1.0, 0.78, 0.1) if is_boss() else Color(1.0, 0.2, 0.25)
	v.draw_rect(Rect2(-17, -41, 34.0 * (float(hp) / max_hp), 2.5), hp_col)
	if plate > 0: # блакитна смужка: скільки ще витримає щит
		v.draw_rect(Rect2(-18, -48, 36, 4), Color(0.05, 0.07, 0.1, 0.9))
		v.draw_rect(Rect2(-17, -47, 34.0 * plate / maxi(1, plate_max), 2.5), Color(0.4, 0.8, 1.0))

	if muzzle_flash > 0:
		v.draw_set_transform_matrix(gun_place())
		Gun.flash(v, held_weapon())

# Стегно: без контуру на коліні, щоб нога виглядала цілою
static func draw_thigh(v: CanvasItem, role: String, col: Color):
	v.draw_line(Vector2.ZERO, Vector2(0, 6), Hero.BLACK, 10.2)
	v.draw_circle(Vector2.ZERO, 5.1, Hero.BLACK)
	v.draw_line(Vector2.ZERO, Vector2(0, 6), col, 7.0)
	v.draw_circle(Vector2.ZERO, 3.5, col)
	v.draw_circle(Vector2(0, 6), 3.5, col)
	if role == "runner": v.draw_line(Vector2(1.6, 0), Vector2(1.6, 7), Color.WHITE, 1.3)
	elif role in ["guard", "tank"]: v.draw_circle(Vector2(0, 6), 2.8, Hero.BLACK)

static func draw_shin(v: CanvasItem, role: String, col: Color):
	Hero.capsule(v, Vector2.ZERO, Vector2(0, 5.4), 3.4, col)
	if role == "runner":
		v.draw_line(Vector2(1.6, 0), Vector2(1.6, 5), Color.WHITE, 1.3)
		Hero.shoe(v, 0.0, 1.0, Color(1.0, 0.45, 0.15), -15.6)
	else:
		Hero.capsule(v, Vector2(-1.5, 8.4), Vector2(3.5, 8.4), 2.6, Color(0.17, 0.14, 0.13))
		v.draw_line(Vector2(-3.4, 10.7), Vector2(5.4, 10.7), Color(0.36, 0.33, 0.32), 1.3)

# Одяг і голова (дивиться праворуч). Кожна роль має своє спорядження
# Статична, бо малюнок на аркуші живе довше за ворога, який його замовив
static func draw_body(v: CanvasItem, role: String, look: int, wide: float, coat: Color, skin: Color):
	var flip = 1.0
	var black = Hero.BLACK
	var gold = Color(1.0, 0.82, 0.2)
	var shade = coat.darkened(0.35)
	Hero.capsule(v, Vector2(-wide, -2), Vector2(wide, -2), 9.0, coat)
	v.draw_line(Vector2(-flip * (wide + 6.0), -6), Vector2(-flip * (wide + 6.0), 4), shade, 2.6)
	v.draw_line(Vector2(-wide - 7, 7.4), Vector2(wide + 7, 7.4), Color(0.1, 0.08, 0.07), 2.4)
	v.draw_rect(Rect2(-2.2, 6, 4.4, 3), gold.darkened(0.25))
	match role:
		"shield": # щитоносець: чорний жилет із написом
			Hero.capsule(v, Vector2(-5, -1), Vector2(5, -1), 6.4, Color(0.08, 0.09, 0.12))
			v.draw_rect(Rect2(-8, -5, 16, 4.6), Color(0.9, 0.92, 0.95))
			v.draw_rect(Rect2(-6, -3.6, 12, 1.8), Color(0.1, 0.12, 0.2))
			for s in [-1.0, 1.0]: Hero.capsule(v, Vector2(s * 11.0, -7), Vector2(s * 13.0, -5), 3.0, Color(0.2, 0.22, 0.28))
		"medic": # халат із червоним хрестом
			v.draw_line(Vector2(0, -8), Vector2(0, 6), shade, 1.2)
			v.draw_rect(Rect2(3, -6, 7.4, 2.6), Color(0.9, 0.12, 0.15))
			v.draw_rect(Rect2(5.4, -8.4, 2.6, 7.4), Color(0.9, 0.12, 0.15))
			v.draw_line(Vector2(-6, -10), Vector2(-3, 0), Color(0.15, 0.2, 0.25), 1.6) # стетоскоп
			v.draw_circle(Vector2(-3, 1), 2.0, Color(0.7, 0.75, 0.8))
		"brute": # голий торс під залізом, ланцюги навхрест
			var iron = Color(0.42, 0.45, 0.5)
			for s in [-1.0, 1.0]:
				Hero.capsule(v, Vector2(s * 13.0, -7), Vector2(s * 15.0, -4), 5.0, iron)
				v.draw_colored_polygon(PackedVector2Array([Vector2(s * 12.0, -11), Vector2(s * 18.0, -8), Vector2(s * 17.0, -16)]), Color(0.85, 0.87, 0.9))
				v.draw_line(Vector2(s * 9.0, -9), Vector2(-s * 9.0, 6), Hero.BLACK, 3.6)
				v.draw_line(Vector2(s * 9.0, -9), Vector2(-s * 9.0, 6), iron.lightened(0.2), 1.8)
			v.draw_circle(Vector2(0, -1.5), 4.4, black)
			v.draw_circle(Vector2(0, -1.5), 3.0, gold)
		"hawk": # маскувальний плащ
			for q in [Vector2(-8, -6), Vector2(4, -8), Vector2(-2, 1), Vector2(9, -1), Vector2(-10, 3)]: v.draw_circle(q, 2.8, coat.lightened(0.16))
			for q in [Vector2(-4, -4), Vector2(8, -6), Vector2(3, 3)]: v.draw_circle(q, 2.4, coat.darkened(0.35))
			v.draw_line(Vector2(-9, -9), Vector2(8, 6), Color(0.35, 0.22, 0.12), 3.0)
			for i in range(4): v.draw_line(Vector2(-6 + i * 3.6, -8 + i * 3.2), Vector2(-4 + i * 3.6, -10 + i * 3.2), gold, 1.6)
		"boss": # костюм, сорочка, краватка, ланцюг
			v.draw_colored_polygon(PackedVector2Array([Vector2(-5, -11), Vector2(5, -11), Vector2(0, 4)]), Color(0.95, 0.93, 0.88))
			v.draw_colored_polygon(PackedVector2Array([Vector2(-1.6, -10), Vector2(1.6, -10), Vector2(2.2, 0), Vector2(0, 3), Vector2(-2.2, 0)]), black)
			for s in [-1.0, 1.0]:
				v.draw_colored_polygon(PackedVector2Array([Vector2(s * 4.0, -11), Vector2(s * 8.0, -9), Vector2(s * 6.0, -3), Vector2(0, 4)]), shade)
			v.draw_polyline(PackedVector2Array([Vector2(-7, -9), Vector2(-3, -2), Vector2(3, -2), Vector2(7, -9)]), gold, 2.2)
			v.draw_circle(Vector2(0, -1), 2.6, gold)
			v.draw_rect(Rect2(6, -4, 4, 2.4), Color.WHITE)
		"guard": # розвантаження з підсумками та рація
			Hero.capsule(v, Vector2(-5, -1), Vector2(5, -1), 6.2, Color(0.09, 0.1, 0.12))
			v.draw_line(Vector2(-10, -3), Vector2(10, -3), Color(0.24, 0.26, 0.3), 1.3)
			for i in range(3): v.draw_rect(Rect2(-8 + i * 5.6, -1, 4.8, 5.6), Color(0.2, 0.22, 0.26))
			v.draw_rect(Rect2(-flip * 9.0 - 2, -10, 4, 6), black)
			v.draw_line(Vector2(-flip * 9.0, -10), Vector2(-flip * 9.0, -16), black, 1.4)
			v.draw_circle(Vector2(-flip * 9.0, -8), 0.9, Color(0.3, 1.0, 0.4))
		"tank": # бронеплити й наплічники
			var plate = Color(0.32, 0.36, 0.26)
			for s in [-1.0, 1.0]:
				Hero.capsule(v, Vector2(s * 13.0, -7), Vector2(s * 15.0, -4), 4.4, plate)
				v.draw_arc(Vector2(s * 14.0, -6), 3.2, PI, TAU, 8, plate.lightened(0.3), 1.3)
			Gun.part(v, -9, -8, 18, 13, plate)
			v.draw_line(Vector2(-9, 0), Vector2(9, 0), plate.darkened(0.45), 1.4)
			for c in [Vector2(-7, -6), Vector2(7, -6), Vector2(-7, 3), Vector2(7, 3)]: v.draw_circle(c, 1.0, Color(0.7, 0.72, 0.68))
		"runner": # спортивка з лампасами
			v.draw_line(Vector2(0, -10), Vector2(0, 6), Color.WHITE, 1.4)
			for s in [-1.0, 1.0]: v.draw_line(Vector2(s * 5.0, -9), Vector2(s * 9.0, -4), Color.WHITE, 1.5)
		_: # шкіряна куртка на блискавці
			v.draw_line(Vector2(0, -9), Vector2(0, 6), Color(0.8, 0.82, 0.86), 1.3)
			for s in [-1.0, 1.0]:
				v.draw_colored_polygon(PackedVector2Array([Vector2(s * 0.8, -4), Vector2(s * 2.0, -11), Vector2(s * 7.0, -10)]), shade)
				v.draw_line(Vector2(s * 5.0, 1), Vector2(s * 9.0, 3), shade, 1.5)

	var head = Vector2(0, -19)
	var hair = Hero.HAIRS[look / 7 % Hero.HAIRS.size()].darkened(0.2)
	Hero.face(v, head, skin, hair.darkened(0.4), flip, true)
	match role:
		"shield": # шолом із прозорим забралом
			Hero.capsule(v, Vector2(-6, -28), Vector2(6, -28), 5.4, Color(0.12, 0.17, 0.28))
			v.draw_line(Vector2(-11, -25), Vector2(11, -25), black, 2.2)
			v.draw_rect(Rect2(-7, -24, 17, 12), Color(0.55, 0.85, 1.0, 0.35))
			v.draw_line(Vector2(5, -23), Vector2(8, -15), Color(1, 1, 1, 0.6), 1.3)
		"medic": # шапочка й маска
			Hero.capsule(v, Vector2(-6, -28), Vector2(6, -28), 4.6, Color(0.94, 0.96, 0.98))
			v.draw_rect(Rect2(-1.2, -31.4, 2.6, 7), Color(0.9, 0.12, 0.15))
			v.draw_rect(Rect2(-3.4, -29.2, 7, 2.6), Color(0.9, 0.12, 0.15))
			v.draw_rect(Rect2(-6, -16, 14, 6), Color(0.6, 0.85, 0.92))
		"brute": # залізна маска з рогами
			for s in [-1.0, 1.0]:
				v.draw_colored_polygon(PackedVector2Array([Vector2(s * 7.0, -30), Vector2(s * 12.0, -26), Vector2(s * 16.0, -38)]), black)
				v.draw_colored_polygon(PackedVector2Array([Vector2(s * 8.4, -29.4), Vector2(s * 11.2, -27.4), Vector2(s * 14.6, -35)]), Color(0.9, 0.86, 0.75))
			Hero.capsule(v, Vector2(-6, -27), Vector2(6, -27), 5.6, Color(0.42, 0.45, 0.5))
			v.draw_rect(Rect2(-8, -16, 17, 7), Color(0.3, 0.32, 0.36))
			for i in range(4): v.draw_line(Vector2(-6 + i * 4.2, -15), Vector2(-6 + i * 4.2, -10), black, 1.6)
			for ex in [-1.2, 6.2]: v.draw_circle(head + Vector2(ex, -0.4), 1.7, Color(1.0, 0.2, 0.1))
		"hawk": # каптур, маска й червоне око прицілу
			v.draw_arc(head, 11.0, PI * 0.95, PI * 2.05, 18, black, 8.0)
			v.draw_arc(head, 11.0, PI * 0.97, PI * 2.03, 18, coat, 5.6)
			v.draw_arc(head, 8.4, PI * 0.08, PI * 0.92, 14, Color(0.14, 0.16, 0.15), 5.4)
			v.draw_circle(head + Vector2(6.4, -0.4), 4.0, black)
			v.draw_circle(head + Vector2(6.8, -0.4), 2.5, Color(1.0, 0.15, 0.15))
			v.draw_circle(head + Vector2(7.6, -1.2), 0.8, Color.WHITE)
		"boss": # капелюх, вуса, сигара, шрам
			Hero.capsule(v, Vector2(-5, -33), Vector2(5, -33), 5.0, Color(0.13, 0.12, 0.15))
			v.draw_line(Vector2(-9, -29.6), Vector2(9, -29.6), gold, 2.6)
			Hero.capsule(v, Vector2(-13, -27), Vector2(13, -27), 1.6, Color(0.13, 0.12, 0.15))
			v.draw_line(head + Vector2(flip * 2.0 - 5, 5.4), head + Vector2(flip * 2.0 + 5, 5.4), black, 2.8)
			v.draw_line(head + Vector2(-flip * 5.0, -6), head + Vector2(-flip * 2.5, 4), Color(0.75, 0.3, 0.28), 1.3)
			v.draw_line(head + Vector2(flip * 4.0, 7.4), head + Vector2(flip * 12.0, 8.6), Color(0.45, 0.26, 0.12), 2.6)
			v.draw_circle(head + Vector2(flip * 12.6, 8.7), 1.6, Color(1.0, 0.5, 0.15))
		"guard": # шолом з окулярами та маска
			v.draw_arc(head, 8.6, PI * 0.12, PI * 0.88, 14, Color(0.1, 0.11, 0.14), 5.0)
			Hero.capsule(v, Vector2(-6, -28), Vector2(6, -28), 5.0, Color(0.2, 0.25, 0.3))
			v.draw_arc(Vector2(0, -26), 8.0, PI * 1.15, PI * 1.6, 8, Color(0.4, 0.46, 0.54), 1.5)
			v.draw_line(Vector2(-11, -26), Vector2(11, -26), black, 2.6)
			v.draw_rect(Rect2(flip * 2.0 - 6, -29.4, 12, 4), Color(0.25, 0.75, 0.9))
			v.draw_line(Vector2(flip * 2.0 - 4, -26.4), Vector2(flip * 2.0 - 1, -28.8), Color.WHITE, 1.0)
		"tank": # важкий шолом із гратами
			Hero.capsule(v, Vector2(-6, -28), Vector2(6, -28), 6.4, Color(0.35, 0.4, 0.25))
			v.draw_arc(Vector2(0, -27), 9.4, PI * 1.15, PI * 1.6, 8, Color(0.55, 0.6, 0.42), 1.6)
			v.draw_line(Vector2(-12, -24.6), Vector2(12, -24.6), black, 1.8)
			v.draw_rect(Rect2(-8, -15, 16, 6), Color(0.16, 0.18, 0.14))
			for i in range(4): v.draw_line(Vector2(-6 + i * 4, -15), Vector2(-6 + i * 4, -9), Color(0.6, 0.63, 0.56), 1.3)
		"runner": # пов'язка й маска
			Hero.capsule(v, Vector2(-6, -27), Vector2(6, -27), 4.2, hair)
			v.draw_line(Vector2(-11, -24), Vector2(11, -24), Color(0.9, 0.2, 0.35), 3.6)
			v.draw_line(Vector2(-flip * 11.0, -24), Vector2(-flip * 18.0, -20), Color(0.9, 0.2, 0.35), 2.4)
			v.draw_arc(head, 8.8, PI * 0.1, PI * 0.9, 14, Color(0.9, 0.2, 0.35), 4.4)
		_:
			match look / 5 % 4:
				0: # чорна шапка
					Hero.capsule(v, Vector2(-6, -27), Vector2(6, -27), 4.8, Color(0.12, 0.12, 0.15))
					v.draw_line(Vector2(-10, -24.4), Vector2(10, -24.4), Color(0.26, 0.26, 0.31), 2.8)
				1: # лисий, з бородою
					v.draw_arc(head, 9.0, PI * 0.06, PI * 0.94, 14, hair, 4.2)
					v.draw_arc(Vector2(0, -20), 8.0, PI * 1.2, PI * 1.5, 8, skin.lightened(0.4), 1.6)
				2: # кепка й бандана на обличчі
					Hero.capsule(v, Vector2(-5, -27.5), Vector2(5, -27.5), 4.6, Color(0.55, 0.12, 0.14))
					Hero.capsule(v, Vector2(flip * 6.0, -25), Vector2(flip * 15.0, -24.6), 1.3, Color(0.4, 0.08, 0.1))
					v.draw_arc(head, 8.6, PI * 0.1, PI * 0.9, 14, Color(0.75, 0.75, 0.78), 5.0)
				_: # ірокез
					for i in range(5): Hero.capsule(v, Vector2(-7 + i * 3.5, -29), Vector2(-7.6 + i * 3.8, -33 + abs(i - 2) * 1.2), 1.6, hair)
	# На свята боси й кожен третій бандит у шапках Санти
	if Season.holidays() and (role in ["boss", "brute"] or (role in ["bandit", "guard", "runner"] and look % 3 == 0)):
		var red = Color(0.85, 0.12, 0.16)
		var high = -34.0 if role == "boss" else -29.0
		var cap = PackedVector2Array([Vector2(-10, high + 3), Vector2(10, high + 3), Vector2(3, high - 9), Vector2(-9, high - 12), Vector2(-15, high - 4)])
		v.draw_colored_polygon(cap, red)
		v.draw_polyline(cap + PackedVector2Array([cap[0]]), black, 1.2)
		Hero.capsule(v, Vector2(-9, high + 3), Vector2(9, high + 3), 3.0, Color(0.96, 0.97, 1.0))
		v.draw_circle(Vector2(-15, high - 3), 4.0, black)
		v.draw_circle(Vector2(-15, high - 3), 3.1, Color(0.96, 0.97, 1.0))

func take_damage(amount: int, by: int = 1):
	if is_dead: return
	last_hitter = by
	hp -= amount
	if puppet: crew().send("hit", [net_id, amount], 1)
	get_tree().call_group("sfx", "play", "hit")
	get_tree().call_group("fx", "burst", global_position, Color(0.85, 0.1, 0.15), 6)
	get_tree().call_group("fx", "number", global_position, str(amount), Color(1.0, 0.85, 0.3))
	if puppet: return # чи загинув, вирішить господар
	if hp > 0: notice_player() # хто загинув одразу, той нікого не покличе
	if enemy_role == "hawk" and hp > 0:
		hurt_sum += amount
		if not called_dogs and hp < max_hp * 0.5:
			called_dogs = true
			get_parent().total_enemies += 2
			call_dogs.call_deferred() # посеред влучання кулі фізика не дає додавати нові тіла
		if hurt_sum > max_hp * 0.16 and blink_cooldown <= 0.0: blink()
	if enemy_role == "boss" and hp <= 1 and not crew():
		hp = 1
		if get_parent().has_method("trigger_boss_finale"):
			get_parent().trigger_boss_finale(self)
		return
	if hp <= 0:
		die(true)

func call_dogs():
	for i in range(2): get_parent().spawn_enemy("dog", "bite", reachable(global_position + Vector2(40 - i * 80, 30))).notice_player()

func die(_heavy_hit: bool = false):
	if is_dead: return
	is_dead = true
	get_tree().call_group("sfx", "play", "kill")
	get_tree().call_group("fx", "burst", global_position, Color(0.6, 0.03, 0.08), 18)
	reward(last_hitter == 1)
	if crew(): crew().enemy_gone(self)
	var cash = randi_range(8, 15)
	if enemy_role == "guard": cash = randi_range(15, 25)
	elif enemy_role == "tank": cash = randi_range(22, 35)
	if enemy_role in ["brute", "hawk"]: # нагорода за боса
		for i in range(6): spawn_drop("money", 50 if enemy_role == "brute" else 90)
		spawn_drop("medkit", 25)
		spawn_drop("frag", 1)
		spawn_drop("launcher" if enemy_role == "brute" else "sniper", 1)
		fall()
		return
	spawn_drop("money", cash)
	var roll = randf()
	if roll < 0.08: # аптечка - рідкість
		spawn_drop("medkit", 25)
	elif roll < 0.43:
		spawn_drop("ammo", 20)
	# Гранати: найчастіше в тих, хто їх сам кидає
	if enemy_role != "dog":
		var carries = enemy_role in ["shield", "guard", "tank"] or (weapon_type in GUNS and level >= 6 - diff)
		# У кімнаті кожен підбирає свою копію, тож на гурт шанс менший
		var share = 1.0 / get_parent().crowd()
		if randf() < (0.07 if carries else 0.02) * share: spawn_drop("frag", 1)
		elif randf() < 0.03 * share: spawn_drop("flash", 1)
	# Зброя випадає окремо від аптечок і патронів
	if enemy_role != "boss" and Gun.CENTER.has(weapon_type) and randf() < (0.06 if weapon_type == "mg" else WEAPON_DROP): spawn_drop(weapon_type, 1)
	fall()

func spawn_drop(l_type: String, amt: int):
	var w = get_parent().get("waves")
	if w and w.mode == "guns" and Gun.CENTER.has(l_type): return # зброю в гонці видає сам режим
	# У хвилях ворогів без кінця, тож гроші там скромніші. На захист хати ще треба будуватися
	# У команді ворогів більше, а здобич копіюється кожному, тож ділимо на гурт
	if l_type == "money": amt = maxi(1, int(amt * (0.6 if not w else {"defend": 0.45, "guns": 0.2}.get(w.mode, 0.4)) / get_parent().crowd()))
	var item = LOOT_SCENE.instantiate()
	if ResourceLoader.exists("res://Scenes/loot.gd"): item.set_script(load("res://Scenes/loot.gd"))
	item.set("loot_type", l_type)
	item.set("amount", amt)
	var at = global_position + Vector2(randf_range(-32, 32), randf_range(-26, 26))
	if not get_parent().wall_hit(global_position, at).is_empty(): at = global_position # не за стіну
	item.global_position = at
	if crew(): crew().tell("drop", [l_type, amt, item.global_position])
	get_parent().add_child.call_deferred(item) # куля влучає посеред розрахунку фізики
