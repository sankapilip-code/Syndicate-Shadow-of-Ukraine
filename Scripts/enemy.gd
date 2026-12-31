extends CharacterBody2D

@export var weapon_type: String = "knife"
@export var enemy_role: String = "bandit"

const BULLET_SCENE = preload("res://Scenes/bullet.tscn")
const LOOT_SCENE = preload("res://Scenes/loot.tscn")
const WEAPON_DROP = 0.45 # шанс, що ворог впустить свою зброю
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
var alert_timer = 0.0
var enemy_visual: Node2D = null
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
	reaction = max(0.14, 0.42 - 0.022 * (level - 1)) * DIFF_REACTION[diff]
	hp = max_hp
	
	for child in get_children():
		if child is CollisionShape2D:
			var rect = RectangleShape2D.new()
			rect.size = Vector2(30, 46) if enemy_role in ["boss", "tank"] else Vector2(22, 36)
			child.shape = rect
			child.position = Vector2(0, 4)
			
	enemy_visual = Node2D.new()
	enemy_visual.z_index = 55
	enemy_visual.draw.connect(_on_enemy_draw)
	add_child(enemy_visual)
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
	alert_timer = maxf(alert_timer, 14.0)

# Постріл гравця чути навіть крізь стіни
func hear(pos: Vector2):
	if wake_timer <= 0 and global_position.distance_to(pos) < 420.0 + level * 20.0:
		alert(pos)

func notice_player():
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		alert(players[0].global_position)

# Якщо прямо стіна, шукаємо обхід збоку
func steer(dir: Vector2) -> Vector2:
	for ang in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
		var test_dir = dir.rotated(ang * strafe_dir)
		if not test_move(global_transform, test_dir * 28.0):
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
	if path.is_empty():
		return steer(global_position.direction_to(goal))
	return global_position.direction_to(path[0])

# Куди йти, коли гравця не видно: обхід збоку, потім саме місце, потім пошук поруч
func search_goal() -> Vector2:
	if global_position.distance_to(goal) < 30.0 or goal_timer <= 0:
		goal_timer = randf_range(1.8, 3.2)
		var near = global_position.distance_to(last_seen_pos) < 150.0
		if near and not checked_spot:
			checked_spot = true
			goal_timer = 20.0 # до сусідньої кімнати треба ще обійти стіну
			alert_timer = maxf(alert_timer, 20.0)
			goal = reachable(last_seen_pos)
			return goal
		var reach = randf_range(90.0, 260.0) if near else 110.0
		if near: flank = randf() * TAU
		goal = reachable(last_seen_pos + Vector2.from_angle(flank) * reach)
		# Точка за стіною змусила б бігти через увесь будинок
		if way_length(goal, last_seen_pos) > reach * 2.0 + 60.0: goal = reachable(last_seen_pos)
	return goal

# Ворогів за межами екрана не малюємо
func redraw():
	var cam = get_viewport().get_camera_2d()
	var was_visible = enemy_visual.visible
	if cam:
		var off = (global_position - cam.get_screen_center_position()).abs()
		var half = get_viewport_rect().size * 0.5 / cam.zoom + Vector2(130, 130)
		enemy_visual.visible = off.x < half.x and off.y < half.y
	else: enemy_visual.visible = true
	# Детальних ворогів перемальовуємо через кадр фізики, по черзі: 30 разів на секунду вистачає
	var turn = (Engine.get_physics_frames() + variant) % 2 == 0
	if enemy_visual.visible and (turn or not was_visible): enemy_visual.queue_redraw()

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
		goal = reachable(home + Vector2.from_angle(randf() * TAU) * randf_range(30.0, 130.0))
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
		strafe_timer = randf_range(0.6, 1.6)
		strafe_dir = 1.0 if randf() < 0.5 else -1.0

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
		sees_player = dist < 750.0 and can_see_target(target)
	var has_los = sees_player
	call_timer -= delta

	if has_los:
		see_time += delta
		alert(target.global_position)
		goal_timer = 0.0
		# Кличе друзів поруч
		for other in (get_tree().get_nodes_in_group("enemies") if call_timer <= 0 else []):
			call_timer = 0.25
			if other != self and other.has_method("alert") and global_position.distance_to(other.global_position) < 350.0:
				other.alert(target.global_position)
	else:
		see_time = 0.0

	var is_shooter = weapon_type in ["pistol", "ak47", "uzi", "shotgun"] and enemy_role != "boss"
	var move_dir = Vector2.ZERO
	var move_speed = speed
	if alert_timer <= 0.0:
		move_dir = patrol(delta)
		move_speed = speed * 0.4
	elif not has_los:
		goal_timer -= delta
		move_dir = path_dir(search_goal())
	elif retreat_timer > 0:
		move_dir = -dir
	elif is_shooter:
		var keep = 140.0 if weapon_type == "shotgun" else 260.0
		if dist > keep + 60.0:
			move_dir = (dir + dir.orthogonal() * strafe_dir * 0.6).normalized()
		elif dist < keep - 90.0:
			move_dir = -dir
		else:
			move_dir = dir.orthogonal() * strafe_dir
	elif dist > 46.0:
		move_dir = dir
		# Біжить зигзагом, щоб у нього було важче влучити
		if dist > 130.0 and enemy_role in ["bandit", "runner"]:
			move_dir = (dir + dir.orthogonal() * strafe_dir * 0.5).normalized()

	if has_los:
		# Поранений стрілець один раз відступає
		if is_shooter and not has_retreated and hp < max_hp * 0.35:
			has_retreated = true
			retreat_timer = 1.3
		# Ухиляється, коли гравець стріляє прямо в нього
		if diff > 0 and dodge_cooldown <= 0 and not enemy_role in ["tank", "boss"] and dist > 110.0 and in_crosshair(target, -dir):
			dodge_cooldown = randf_range(1.4, 2.6) if diff == 1 else randf_range(0.9, 1.7)
			dodge_timer = 0.2
			dodge_dir = dir.orthogonal() * strafe_dir
		# Глава робить ривок
		if enemy_role == "boss" and charge_timer <= -0.0 and dist > 130.0 and dist < 480.0:
			charge_timer = 4.5
	if dodge_timer > 0:
		move_dir = dodge_dir
		move_speed = speed * 1.8
	elif charge_timer > 3.9:
		move_speed = speed * 2.2

	if move_dir != Vector2.ZERO:
		if has_los and dist >= 90.0:
			move_dir = steer(move_dir)
		velocity = move_dir * move_speed + push_apart()
		walk_time += delta * 15.0 * clampf(move_speed / speed, 0.5, 1.5)
	else:
		velocity = push_apart()
		walk_time = 0.0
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


func _on_enemy_draw():
	var black = Color(0.05, 0.05, 0.07)
	var skin: Color = SKINS[variant % SKINS.size()]
	var jacket: Color = JACKETS[variant / 3 % JACKETS.size()]
	if enemy_role == "boss": jacket = Color(0.62, 0.06, 0.12)
	elif enemy_role == "guard": jacket = Color(0.15, 0.18, 0.26)
	var sc = 1.35 if enemy_role == "boss" else 1.0
	if enemy_role == "tank":
		jacket = Color(0.2, 0.55, 0.25)
		sc = 1.3
	elif enemy_role == "runner":
		jacket = Color(0.55, 0.2, 0.85)
		sc = 0.85
	
	var players = get_tree().get_nodes_in_group("player")
	var target = players[0] if players.size() > 0 else null
	var look_dir = Vector2.RIGHT
	if target and alert_timer > 0: look_dir = (target.global_position - global_position).normalized()
	elif velocity.length() > 5.0: look_dir = velocity.normalized()
	var flip = -1.0 if look_dir.x < 0 else 1.0
	
	enemy_visual.draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))
	
	enemy_visual.draw_rect(Rect2(-18, -42, 36, 4), Color(0.1, 0.05, 0.05, 0.9))
	var hp_col = Color(1.0, 0.78, 0.1) if enemy_role == "boss" else Color(1.0, 0.2, 0.25)
	enemy_visual.draw_rect(Rect2(-17, -41, 34.0 * (float(hp) / max_hp), 2.5), hp_col)
	
	# Знак оклику: ворог помітив або почув гравця
	if alert_timer > 12.8 and stun_timer <= 0:
		enemy_visual.draw_rect(Rect2(-2, -60, 4, 9), Color(1.0, 0.85, 0.2))
		enemy_visual.draw_rect(Rect2(-2, -49, 4, 4), Color(1.0, 0.85, 0.2))
	if stun_timer > 0:
		enemy_visual.draw_circle(Vector2(-7, -49), 3.0, Color(1.0, 0.95, 0.2))
		enemy_visual.draw_circle(Vector2(7, -49), 3.0, Color(0.3, 0.85, 1.0))
	
	var coat = Color(0.4, 0.85, 1.0) if stun_timer > 0 else jacket
	draw_body(coat, skin, sin(walk_time) * 5.0, flip)

	enemy_visual.draw_set_transform(Vector2.ZERO, look_dir.angle(), Vector2(sc, sc * flip))
	var held = weapon_type if Gun.CENTER.has(weapon_type) and enemy_role != "boss" else "knuckles"
	var r = 0.0
	if punch_timer > 0.5: r = sin((punch_timer - 0.5) * 12.0) * 12.0 # випад під час удару
	elif muzzle_flash > 0: r = -3.0
	Gun.weapon(enemy_visual, held, r)
	Gun.hands(enemy_visual, held, coat.darkened(0.12), Color(0.12, 0.12, 0.14) if enemy_role in ["guard", "tank"] else skin, r)
	if muzzle_flash > 0: Gun.flash(enemy_visual, held, r)
	enemy_visual.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# Ноги, одяг і голова. Кожна роль має своє спорядження
func draw_body(coat: Color, skin: Color, step: float, flip: float):
	var v = enemy_visual
	var black = Hero.BLACK
	var gold = Color(1.0, 0.82, 0.2)
	var legs = Color(0.14, 0.15, 0.2)
	if enemy_role == "tank": legs = Color(0.25, 0.27, 0.18)
	elif enemy_role == "boss": legs = Color(0.09, 0.08, 0.1)
	elif enemy_role == "bandit" and variant % 2 == 0: legs = Color(0.17, 0.24, 0.38)
	var wide = 8.0 if enemy_role == "tank" else (3.0 if enemy_role == "runner" else 5.0)
	var shade = coat.darkened(0.35)
	v.draw_rect(Rect2(-wide - 8, 24, wide * 2 + 16, 5), Color(0, 0, 0, 0.35))
	for s in [-1.0, 1.0]:
		var foot = Vector2(s * 6.0 - s * step, 21)
		Hero.capsule(v, Vector2(s * 6.0, 10), foot, 3.5, legs)
		if enemy_role == "runner": v.draw_line(Vector2(s * 7.6, 11), foot + Vector2(s * 1.6, -1), Color.WHITE, 1.3)
		elif enemy_role in ["guard", "tank"]: v.draw_circle(Vector2(s * 6.0, 10).lerp(foot, 0.55), 2.8, black)
		if enemy_role == "runner":
			Hero.shoe(v, foot.x, flip, Color(1.0, 0.45, 0.15))
		else:
			Hero.capsule(v, Vector2(foot.x - 1.5, 24), Vector2(foot.x + 1.5 + flip * 2.0, 24), 2.6, Color(0.17, 0.14, 0.13))
			v.draw_line(Vector2(foot.x - 3.4, 26.3), Vector2(foot.x + 3.4 + flip * 2.0, 26.3), Color(0.36, 0.33, 0.32), 1.3)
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
	enemy_visual.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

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
	var cash = randi_range(2, 5)
	if enemy_role == "guard": cash = randi_range(4, 8)
	elif enemy_role == "tank": cash = randi_range(6, 12)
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
