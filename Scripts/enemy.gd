extends CharacterBody2D

@export var weapon_type: String = "knife"
@export var enemy_role: String = "bandit"

const BULLET_SCENE = preload("res://Scenes/bullet.tscn")
const LOOT_SCENE = preload("res://Scenes/loot.tscn")
const WEAPON_DROP = 0.45 # шанс, що ворог впустить свою зброю
const ALERT_TIME = 9.0 # скільки секунд шукає гравця, коли не бачить його
const Hero = preload("res://Scripts/hero_draw.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const SKINS = [Color(0.95, 0.76, 0.6), Color(0.87, 0.66, 0.5), Color(0.7, 0.48, 0.34)]
const JACKETS = [Color(0.93, 0.66, 0.1), Color(0.78, 0.4, 0.12), Color(0.45, 0.5, 0.24), Color(0.3, 0.42, 0.6)]
var variant = randi() # щоб бандити були різні на вигляд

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
var overlay: Node2D = null # смужка здоров'я, знаки й спалах пострілу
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

# Складність з налаштувань: легко, нормально, важко
const DIFF_DAMAGE = [0.75, 1.0, 1.3]
const DIFF_REACTION = [1.5, 1.0, 0.75]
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
var checked_spot = false # чи вже зазирнув туди, де востаннє помітив гравця

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("enemies")
	var g = get_node_or_null("/root/Global")
	if g:
		level = g.current_level
		diff = g.settings["difficulty"]
	# Частина бандитів стає "танками" (15%) або "бігунами" (15%)
	if enemy_role == "bandit":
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
		max_hp = [900, 1200, 1500][diff]; speed = 240.0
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
	if enemy_role != "boss":
		max_hp = int(max_hp * (1.0 + 0.05 * (level - 1)))
		speed *= 0.88 + 0.015 * (level - 1)
	damage_mult = (0.85 + 0.03 * (level - 1)) * DIFF_DAMAGE[diff]
	reaction = max(0.3, 0.6 - 0.02 * (level - 1)) * DIFF_REACTION[diff]
	idle_dir = facing
	hp = max_hp
	
	for child in get_children():
		if child is CollisionShape2D:
			var rect = RectangleShape2D.new()
			rect.size = Vector2(30, 46) if enemy_role in ["boss", "tank"] else Vector2(22, 36)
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

func stun(sec: float):
	stun_timer = sec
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

# Ворог дізнається, де зараз гравець
func alert(pos: Vector2):
	if pos.distance_to(last_seen_pos) > 120.0: checked_spot = false
	last_seen_pos = pos
	alert_timer = maxf(alert_timer, ALERT_TIME)

# Постріл гравця чути поруч, а за стіною набагато гірше
func hear(pos: Vector2):
	if wake_timer > 0: return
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
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		alert(players[0].global_position)

# Якщо прямо стіна, шукаємо обхід збоку
func steer(dir: Vector2) -> Vector2:
	# Спершу той самий обхід, що й минулого кадру, щоб не смикатись туди-сюди
	for ang in [0.0, steer_ang, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
		var test_dir = dir.rotated(ang)
		if not test_move(global_transform, test_dir * 28.0):
			steer_ang = ang
			return test_dir
	return -dir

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
		if global_position.distance_to(goal) > 34.0 or goal.distance_to(last_seen_pos) > 90.0:
			goal = reachable(last_seen_pos + Vector2.from_angle(flank) * 22.0)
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
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): return false
	var aim = (get_global_mouse_position() - target.global_position).normalized()
	return aim.dot(from_player) > 0.985

func _physics_process(delta):
	if is_dead: return
	if muzzle_flash > 0: muzzle_flash -= delta
	if stun_timer > 0:
		stun_timer -= delta
		velocity = Vector2.ZERO
		walk_power = 0.0
		redraw()
		return

	if shoot_timer > 0: shoot_timer -= delta
	if punch_timer > 0: punch_timer -= delta
	if slam_cooldown > 0: slam_cooldown -= delta
	if alert_timer > 0: alert_timer -= delta
	if dodge_cooldown > 0: dodge_cooldown -= delta
	if dodge_timer > 0: dodge_timer -= delta
	if retreat_timer > 0: retreat_timer -= delta
	if grenade_cooldown > 0: grenade_cooldown -= delta
	if charge_timer > 0: charge_timer -= delta
	strafe_timer -= delta
	path_timer -= delta
	if strafe_timer <= 0:
		strafe_timer = randf_range(1.2, 2.6)
		strafe_dir = [-1.0, 0.0, 1.0].pick_random() # 0 - стоїть і цілиться

	var players = get_tree().get_nodes_in_group("player")
	var target = players[0] if players.size() > 0 else get_parent().get_node_or_null("Player")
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
		var in_front = alert_timer > 0 or dist < 60.0 or facing.dot(dir) > 0.2
		sees_player = in_front and dist < sight_range(target.global_position) and can_see_target(target)
	var has_los = sees_player
	# Спокійний ворог спершу придивляється (знак питання), а вже потім кидається в бій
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
			if other != self and other.has_method("alert") and global_position.distance_to(other.global_position) < 280.0 and not wall_to(other.global_position):
				other.alert(target.global_position)
	else:
		see_time = 0.0

	var is_shooter = weapon_type in ["pistol", "ak47", "uzi", "shotgun"] and enemy_role != "boss"
	var move_dir = Vector2.ZERO
	var move_speed = speed
	if watching: pass
	elif alert_timer <= 0.0:
		move_dir = patrol(delta)
		move_speed = speed * 0.4
	elif not has_los:
		goal_timer -= delta
		var to = search_goal()
		if global_position.distance_to(to) > 24.0: move_dir = path_dir(to)
		if checked_spot: move_speed = speed * 0.6
	elif retreat_timer > 0:
		move_dir = -dir
	elif is_shooter:
		var keep = 140.0 if weapon_type == "shotgun" else 260.0
		if dist > keep + 60.0:
			move_dir = (dir + dir.orthogonal() * strafe_dir * 0.3).normalized()
		elif dist < keep - 90.0:
			move_dir = -dir
			move_speed = speed * 0.7
		else:
			move_speed = speed * 0.5
			if test_move(global_transform, dir.orthogonal() * strafe_dir * 30.0): strafe_dir = -strafe_dir
			move_dir = dir.orthogonal() * strafe_dir
	elif dist > 46.0:
		move_dir = dir
		# Біжить зигзагом, щоб у нього було важче влучити
		if dist > 130.0 and enemy_role in ["bandit", "runner"]:
			move_dir = (dir + dir.orthogonal() * strafe_dir * 0.3).normalized()

	if has_los:
		# Поранений стрілець один раз відступає
		if is_shooter and not has_retreated and hp < max_hp * 0.35:
			has_retreated = true
			retreat_timer = 1.3
		# Ухиляється, коли гравець стріляє прямо в нього
		if diff > 0 and dodge_cooldown <= 0 and not enemy_role in ["tank", "boss"] and dist > 110.0 and in_crosshair(target, -dir):
			dodge_cooldown = randf_range(1.4, 2.6) if diff == 1 else randf_range(0.9, 1.7)
			dodge_timer = 0.35
			dodge_dir = dir.orthogonal() * (strafe_dir if strafe_dir != 0.0 else 1.0)
		# Глава робить ривок
		if enemy_role == "boss" and charge_timer <= -0.0 and dist > 130.0 and dist < 480.0:
			charge_timer = 4.5
	if dodge_timer > 0:
		move_dir = dodge_dir
		move_speed = speed * 1.1
	elif charge_timer > 3.9:
		move_speed = speed * 2.2

	if move_dir != Vector2.ZERO and has_los and dist >= 90.0: move_dir = steer(move_dir)
	# Розганяється й гальмує плавно, а не миттєво стрибає вбік
	velocity = velocity.move_toward(move_dir * move_speed + push_apart(), delta * (1000.0 if has_los else 1500.0))
	walk_power = move_toward(walk_power, minf(1.0, velocity.length() / 110.0), delta * 6.0)
	walk_time += delta * velocity.length() * 0.06
	# Дивиться на гравця, лише коли справді бачить його, інакше туди, куди йде
	var look = dir
	if not has_los and not watching: look = velocity.normalized() if velocity.length() > 20.0 else (idle_dir if alert_timer <= 0 else global_position.direction_to(last_seen_pos))
	facing = Vector2.from_angle(lerp_angle(facing.angle(), look.angle(), 1.0 - exp(-11.0 * delta)))
	if absf(facing.x) > 0.15: face_flip = signf(facing.x)
	move_and_slide()

	# Час на реакцію, щоб гра була чесною
	if has_los and see_time > reaction:
		attack(target, dist, is_shooter)
	redraw()

func attack(target: Node2D, dist: float, is_shooter: bool):
	# Стріляє на випередження
	var target_vel = target.velocity if target is CharacterBody2D else Vector2.ZERO
	var aim = global_position.direction_to(target.global_position + target_vel * (dist / 750.0) * 0.8)
	var is_guard = enemy_role == "guard"
	if is_shooter and level >= 6 and grenade_cooldown <= 0 and dist > 190.0 and dist < 460.0:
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
	var spread = 0.07 if weapon_type in ["uzi", "ak47"] else 0.04
	b.direction = dir.rotated(randf_range(-spread, spread))
	b.is_enemy_bullet = true
	b.set("damage", int(round(dmg * damage_mult)))
	get_parent().add_child(b)


# Малюнок ворога запікається один раз, далі частини тіла лише рухаються
func build_look():
	var skin: Color = SKINS[variant % SKINS.size()]
	var coat: Color = JACKETS[variant / 3 % JACKETS.size()]
	match enemy_role:
		"boss": coat = Color(0.62, 0.06, 0.12); body_scale = 1.35
		"guard": coat = Color(0.15, 0.18, 0.26)
		"tank": coat = Color(0.2, 0.55, 0.25); body_scale = 1.3
		"runner": coat = Color(0.55, 0.2, 0.85); body_scale = 0.85
	var legs = Color(0.14, 0.15, 0.2)
	if enemy_role == "tank": legs = Color(0.25, 0.27, 0.18)
	elif enemy_role == "boss": legs = Color(0.09, 0.08, 0.1)
	elif enemy_role == "bandit" and variant % 2 == 0: legs = Color(0.17, 0.24, 0.38)
	var wide = 8.0 if enemy_role == "tank" else (3.0 if enemy_role == "runner" else 5.0)
	var bank = get_parent().bank
	if bank == null: return # заготовки зі сцени: рівень одразу їх прибирає
	var role = enemy_role
	var leg_key = "%s %s" % [role, legs]
	add_part("shadow", bank.sprite("shadow %s" % wide, Vector2(36, 8), Vector2(18, 4), func(v): v.draw_rect(Rect2(-wide - 8, -2.5, wide * 2 + 16, 5), Color(0, 0, 0, 0.35))))
	for i in range(2):
		add_part("shin%d" % i, bank.sprite("shin " + leg_key, Vector2(20, 26), Vector2(9, 7), func(v): draw_shin(v, role, legs)))
		add_part("thigh%d" % i, bank.sprite("thigh " + leg_key, Vector2(16, 20), Vector2(8, 7), func(v): draw_thigh(v, role, legs)))
	add_part("body", bank.sprite("body %s %d" % [role, variant], Vector2(64, 66), Vector2(32, 45), func(v): draw_body(v, coat, skin)))
	var held = held_weapon()
	var glove = Color(0.12, 0.12, 0.14) if role in ["guard", "tank"] else skin
	add_part("gun", bank.sprite("gun %s %s %s" % [held, coat, glove], Vector2(100, 56), Vector2(10, 28), func(v):
		Gun.weapon(v, held)
		Gun.hands(v, held, coat.darkened(0.12), glove)))
	parts["shadow"].position = Vector2(0, 26.5 * body_scale)
	parts["shadow"].scale = Vector2.ONE * body_scale
	overlay = Node2D.new()
	overlay.z_index = 1
	overlay.draw.connect(draw_overlay)
	enemy_visual.add_child(overlay)
	pose()

func add_part(id: String, node: Node2D):
	parts[id] = node
	enemy_visual.add_child(node)

func held_weapon() -> String:
	return weapon_type if Gun.CENTER.has(weapon_type) and enemy_role != "boss" else "knuckles"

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
	var sc = body_scale
	var heading = velocity.normalized() * walk_power
	var walk = Vector3(walk_time, heading.x, heading.y)
	var up = Hero.bob(walk)
	for i in range(2):
		var s = -1.0 if i == 0 else 1.0
		Hero.pose_leg(parts["thigh%d" % i], parts["shin%d" % i], walk, s, up, sc, face_flip)
	parts["body"].transform = Transform2D(Hero.lean(walk), Vector2(sc * face_flip, sc), 0.0, Vector2(0, up * sc))
	parts["gun"].transform = gun_place()
	var tint = Color(0.55, 0.9, 1.35) if stun_timer > 0 else Color.WHITE
	parts["body"].modulate = tint
	parts["gun"].modulate = tint
	# Смужку перемальовуємо, лише коли на ній щось змінилося
	var state = [hp, max_hp, stun_timer > 0, notice > 0.05 and alert_timer <= 0, alert_timer > ALERT_TIME - 1.2, facing if muzzle_flash > 0 else null]
	if state != overlay_state:
		overlay_state = state
		overlay.queue_redraw()

func draw_overlay():
	var v = overlay
	var sc = body_scale
	var black = Color(0.05, 0.05, 0.07)
	v.draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))
	v.draw_rect(Rect2(-18, -42, 36, 4), Color(0.1, 0.05, 0.05, 0.9))
	var hp_col = Color(1.0, 0.78, 0.1) if enemy_role == "boss" else Color(1.0, 0.2, 0.25)
	v.draw_rect(Rect2(-17, -41, 34.0 * (float(hp) / max_hp), 2.5), hp_col)
	# Знак оклику: ворог помітив або почув гравця
	if stun_timer > 0:
		v.draw_circle(Vector2(-7, -49), 3.0, Color(1.0, 0.95, 0.2))
		v.draw_circle(Vector2(7, -49), 3.0, Color(0.3, 0.85, 1.0))
	elif notice > 0.05 and alert_timer <= 0:
		v.draw_string_outline(ThemeDB.fallback_font, Vector2(-5, -46), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, black)
		v.draw_string(ThemeDB.fallback_font, Vector2(-5, -46), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.95, 0.6))
	elif alert_timer > ALERT_TIME - 1.2:
		v.draw_rect(Rect2(-2, -60, 4, 9), Color(1.0, 0.85, 0.2))
		v.draw_rect(Rect2(-2, -49, 4, 4), Color(1.0, 0.85, 0.2))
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
func draw_body(v: CanvasItem, coat: Color, skin: Color):
	var flip = 1.0
	var black = Hero.BLACK
	var gold = Color(1.0, 0.82, 0.2)
	var wide = 8.0 if enemy_role == "tank" else (3.0 if enemy_role == "runner" else 5.0)
	var shade = coat.darkened(0.35)
	Hero.capsule(v, Vector2(-wide, -2), Vector2(wide, -2), 9.0, coat)
	Hero.capsule(v, Vector2(-wide, -2), Vector2(wide, -2), 9.0, coat)
	v.draw_line(Vector2(-flip * (wide + 6.0), -6), Vector2(-flip * (wide + 6.0), 4), shade, 2.6)
	v.draw_line(Vector2(-wide - 7, 7.4), Vector2(wide + 7, 7.4), Color(0.1, 0.08, 0.07), 2.4)
	v.draw_rect(Rect2(-2.2, 6, 4.4, 3), gold.darkened(0.25))
	match enemy_role:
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
	var hair = Hero.HAIRS[variant / 7 % Hero.HAIRS.size()].darkened(0.2)
	Hero.face(v, head, skin, hair.darkened(0.4), flip, true)
	match enemy_role:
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
			match variant / 5 % 4:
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

func take_damage(amount: int):
	if is_dead: return
	hp -= amount
	get_tree().call_group("sfx", "play", "hit")
	get_tree().call_group("fx", "burst", global_position, Color(0.85, 0.1, 0.15), 6)
	get_tree().call_group("fx", "number", global_position, str(amount), Color(1.0, 0.85, 0.3))
	notice_player()
	if enemy_role == "boss" and hp <= 1:
		hp = 1
		if get_parent().has_method("trigger_boss_finale"):
			get_parent().trigger_boss_finale(self)
		return
	if hp <= 0:
		die(true)

func die(_heavy_hit: bool = false):
	if is_dead: return
	is_dead = true
	get_tree().call_group("sfx", "play", "kill")
	get_tree().call_group("fx", "burst", global_position, Color(0.6, 0.03, 0.08), 18)
	for p in get_tree().get_nodes_in_group("player"):
		if p.has_method("on_enemy_killed"): p.on_enemy_killed()
	var cash = randi_range(8, 15)
	if enemy_role == "guard": cash = randi_range(15, 25)
	elif enemy_role == "tank": cash = randi_range(22, 35)
	spawn_drop("money", cash)
	var roll = randf()
	if roll < 0.35:
		spawn_drop("medkit", 25)
	elif roll < 0.70:
		spawn_drop("ammo", 20)
	# Зброя випадає окремо від аптечок і патронів
	if enemy_role != "boss" and randf() < WEAPON_DROP: spawn_drop(weapon_type, 1)
	queue_free()

func spawn_drop(l_type: String, amt: int):
	var item = LOOT_SCENE.instantiate()
	if ResourceLoader.exists("res://Scenes/loot.gd"): item.set_script(load("res://Scenes/loot.gd"))
	item.set("loot_type", l_type)
	item.set("amount", amt)
	item.global_position = global_position + Vector2(randf_range(-32, 32), randf_range(-26, 26))
	get_parent().add_child(item)
