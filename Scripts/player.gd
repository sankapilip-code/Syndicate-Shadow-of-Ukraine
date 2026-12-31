extends CharacterBody2D

const SPEED = 310.0
const BLOCK_SPEED = 145.0
const Hero = preload("res://Scripts/hero_draw.gd")
const BULLET_SCENE = preload("res://Scenes/bullet.tscn")
const LOOT_SCENE = preload("res://Scenes/loot.tscn")

var hp: int = 100
var next_hit_ms = 0
var max_hp: int = 100
var walk_time = 0.0
var money = 0
var has_armor = false
var is_blocking = false
var in_safe_zone = false
var stun_timer = 0.0

var stamina = 100.0
var max_stamina = 100.0
var block_broken_timer = 0.0
var block_hit_cooldown = 0.0

# Відкритий арсенал (завантажується з Global)
var owned_weapons = ["pistol"]
var current_weapon = "pistol"
var current_gun = "pistol"
var melee_weapon = "knuckles"

# Обойми та запас патронів
var pistol_mag = 12
var pistol_reserve = 60
var uzi_mag = 30
var uzi_reserve = 120
var shotgun_mag = 6
var shotgun_reserve = 24
var ak_mag = 30
var ak_reserve = 120

var reload_timer = 0.0
var shoot_cooldown = 0.0
var punch_cooldown = 0.0
var swing_timer = 0.0
var recoil_offset = 0.0
var hero_visual: Node2D = null
var shield_timer = 3.0 # захист на старті рівня
var temp_weapons: Array = [] # підібрана зброя тільки на один рівень
var step_timer = 0.0
var empty_click = 0.0

const WEAPON_STATS = {
	"knuckles": {"type": "melee", "damage": 20, "rate": 0.5, "range": 52.0},
	"bat":      {"type": "melee", "damage": 30, "rate": 1.0, "range": 74.0},
	"knife":    {"type": "melee", "damage": 50, "rate": 1.5, "range": 62.0},
	"pistol":   {"type": "gun",   "damage": 25, "rate": 0.3, "mag": 12, "reload": 1.5},
	"uzi":      {"type": "gun",   "damage": 25, "rate": 0.1, "mag": 30, "reload": 1.8},
	"shotgun":  {"type": "gun",   "damage": 100,"rate": 0.8, "mag": 6,  "reload": 2.5},
	"ak47":     {"type": "gun",   "damage": 35, "rate": 0.15, "mag": 30, "reload": 2.2}
}
func _ready():
	add_to_group("player")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	apply_zoom()
	collision_layer = 1
	collision_mask = 1
	if has_node("Sprite2D"): $Sprite2D.visible = false
	if has_node("AnimatedSprite2D"): $AnimatedSprite2D.visible = false
	if has_node("ColorRect"): $ColorRect.visible = false
	
	for child in get_children():
		if child is CollisionShape2D:
			var rect = RectangleShape2D.new()
			rect.size = Vector2(22, 36)
			child.shape = rect
			child.position = Vector2(0, 4)
			
	apply_saved_loadout()
	var ammo_mult = 1.0 + 0.25 * bonus("max_ammo")
	pistol_reserve = int(pistol_reserve * ammo_mult)
	uzi_reserve = int(uzi_reserve * ammo_mult)
	shotgun_reserve = int(shotgun_reserve * ammo_mult)
	ak_reserve = int(ak_reserve * ammo_mult)
	
	hero_visual = Node2D.new()
	hero_visual.z_index = 60
	hero_visual.draw.connect(_on_hero_draw)
	add_child(hero_visual)

func apply_zoom():
	var g = get_node_or_null("/root/Global")
	if g and has_node("Camera2D"): $Camera2D.zoom = Vector2.ONE * g.settings["zoom"] / 100.0

# Рівень прокачки з меню
func upgrade(key: String) -> int:
	var g = get_node_or_null("/root/Global")
	if not g: return 0
	return int(g.menu_data.get("upgrades_lvl", {}).get(key, 0))

# Скільки рівнів куплено понад перший
func bonus(key: String) -> int:
	return max(0, upgrade(key) - 1)

func reload_time() -> float:
	return WEAPON_STATS[current_weapon].get("reload", 2.0) * (1.0 - 0.1 * bonus("reload"))

func with_crit(dmg: int) -> int:
	return dmg * 2 if randf() < 0.07 * bonus("crit") else dmg

func on_enemy_killed():
	if upgrade("vampire") > 0 and hp > 0:
		hp = min(max_hp, hp + 8)

func apply_saved_loadout():
	var g = get_node_or_null("/root/Global")
	if not g: return
	if g.get("money") != null: money = g.money
	if g.get("has_armor") != null: has_armor = g.has_armor
	if g.get("owned_weapons") != null and g.owned_weapons.size() > 0:
		owned_weapons = g.owned_weapons.duplicate()
	if g.get("equipped_weapon") != null and owned_weapons.has(g.equipped_weapon):
		equip_weapon(g.equipped_weapon)
	else:
		equip_weapon(owned_weapons[-1])

func save_loadout_to_global():
	var g = get_node_or_null("/root/Global")
	if not g: return
	g.money = money
	if g.get("has_armor") != null: g.has_armor = has_armor
	g.owned_weapons = owned_weapons.filter(func(w): return not temp_weapons.has(w))
	if not temp_weapons.has(current_weapon): g.equipped_weapon = current_weapon
	if g.has_method("save_game"): g.save_game()

func equip_weapon(w_name: String):
	if not WEAPON_STATS.has(w_name): return
	current_weapon = w_name
	reload_timer = 0.0
	if WEAPON_STATS[w_name]["type"] == "gun":
		current_gun = w_name
	else:
		current_gun = "none"
		melee_weapon = w_name

func stun(sec: float):
	stun_timer = max(stun_timer, sec)
# Слоти: 1 - основна зброя, 2 - пістолет, 3 - ближній бій
const SLOTS = [["ak47", "shotgun", "uzi"], ["pistol"], ["knife", "bat", "knuckles"]]

func slot_weapon(i: int) -> String:
	if SLOTS[i].has(current_weapon): return current_weapon
	for w in SLOTS[i]:
		if owned_weapons.has(w): return w
	return ""

# Повторне натискання тієї ж цифри перемикає зброю всередині слота
func _unhandled_key_input(event):
	if not event.pressed or event.echo or hp <= 0 or not visible or get_tree().paused: return
	var i = [KEY_1, KEY_2, KEY_3].find(event.physical_keycode)
	if i < 0: return
	var mine = SLOTS[i].filter(func(w): return owned_weapons.has(w))
	if mine.is_empty(): return
	var next = mine[0]
	if mine.has(current_weapon):
		next = mine[(mine.find(current_weapon) + 1) % mine.size()]
	if next != current_weapon:
		equip_weapon(next)
		save_loadout_to_global()

func _physics_process(delta):
	if hp <= 0: return
	if shield_timer > 0: shield_timer -= delta
	if shoot_cooldown > 0: shoot_cooldown -= delta
	if punch_cooldown > 0: punch_cooldown -= delta
	if swing_timer > 0: swing_timer -= delta
	if block_broken_timer > 0: block_broken_timer -= delta
	if block_hit_cooldown > 0: block_hit_cooldown -= delta
	if empty_click > 0: empty_click -= delta
	recoil_offset = lerp(recoil_offset, 0.0, delta * 18.0)
	
	if stun_timer > 0:
		stun_timer -= delta
		velocity = Vector2.ZERO
		if hero_visual: hero_visual.queue_redraw()
		return
		
	if reload_timer > 0:
		reload_timer -= delta
		if reload_timer <= 0:
			finish_reload()
			
	if Input.is_physical_key_pressed(KEY_R) and reload_timer <= 0:
		start_reload()
		
	# Блок на праву кнопку миші
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and block_broken_timer <= 0 and stamina > 5.0:
		is_blocking = true
		stamina = max(0.0, stamina - delta * 14.0 * (1.0 - 0.12 * bonus("stamina")))
		if stamina <= 0.0:
			is_blocking = false
			block_broken_timer = 2.5
	else:
		is_blocking = false
		stamina = min(max_stamina, stamina + delta * 22.0)
		
	var input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if input_dir == Vector2.ZERO:
		# Фізичні клавіші: працює на будь-якій розкладці
		var kx = int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
		var ky = int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
		input_dir = Vector2(kx, ky).normalized()
		
	var cur_speed = BLOCK_SPEED if is_blocking else SPEED * (1.0 + 0.05 * bonus("speed"))
	velocity = input_dir * cur_speed
	if velocity.length() > 10.0:
		walk_time += delta * 15.0
		step_timer -= delta
		if step_timer <= 0:
			step_timer = 0.42 if is_blocking else 0.25
			get_tree().call_group("sfx", "play", "step")
	else:
		walk_time = 0.0
	move_and_slide()
	
	# Атака на ліву кнопку миші
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not is_blocking and reload_timer <= 0:
		if WEAPON_STATS[current_weapon]["type"] == "gun":
			try_shoot()
		else:
			try_melee()
			
	if hero_visual: hero_visual.queue_redraw()
func get_current_mag() -> int:
	match current_weapon:
		"pistol": return pistol_mag
		"uzi": return uzi_mag
		"shotgun": return shotgun_mag
		"ak47": return ak_mag
	return 0

func get_current_reserve() -> int:
	match current_weapon:
		"pistol": return pistol_reserve
		"uzi": return uzi_reserve
		"shotgun": return shotgun_reserve
		"ak47": return ak_reserve
	return 0

func set_current_mag(val: int):
	match current_weapon:
		"pistol": pistol_mag = val
		"uzi": uzi_mag = val
		"shotgun": shotgun_mag = val
		"ak47": ak_mag = val

func set_current_reserve(val: int):
	match current_weapon:
		"pistol": pistol_reserve = val
		"uzi": uzi_reserve = val
		"shotgun": shotgun_reserve = val
		"ak47": ak_reserve = val

func start_reload():
	if WEAPON_STATS[current_weapon]["type"] != "gun": return
	var max_m = WEAPON_STATS[current_weapon]["mag"]
	if get_current_mag() >= max_m or get_current_reserve() <= 0: return
	reload_timer = reload_time()
	get_tree().call_group("sfx", "play", "reload_" + current_weapon)

func finish_reload():
	if WEAPON_STATS[current_weapon]["type"] != "gun": return
	var max_m = WEAPON_STATS[current_weapon]["mag"]
	var need = max_m - get_current_mag()
	var take = min(need, get_current_reserve())
	set_current_mag(get_current_mag() + take)
	set_current_reserve(get_current_reserve() - take)

func try_shoot():
	if shoot_cooldown > 0: return
	var mag = get_current_mag()
	if mag <= 0:
		start_reload()
		if reload_timer <= 0 and empty_click <= 0:
			empty_click = 0.3
			get_tree().call_group("sfx", "play", "empty")
		return
	var stats = WEAPON_STATS[current_weapon]
	shoot_cooldown = stats["rate"] * (1.0 - 0.07 * bonus("fire_rate"))
	set_current_mag(mag - 1)
	get_tree().call_group("sfx", "play", "shot_" + current_weapon)
	get_tree().call_group("enemies", "hear", global_position)
	get_tree().call_group("fx", "shake", 6.0 if current_weapon == "shotgun" else 2.0)
	recoil_offset = 6.0 if current_weapon == "shotgun" else 3.5
	
	var dir = (get_global_mouse_position() - global_position).normalized()
	if dir == Vector2.ZERO: dir = Vector2.RIGHT
	
	if current_weapon == "shotgun":
		for ang in [-0.14, -0.05, 0.05, 0.14]:
			spawn_player_bullet(dir.rotated(ang), with_crit(int(stats["damage"] / 2)))
	else:
		var spread = 0.08 if current_weapon == "uzi" else 0.03
		spawn_player_bullet(dir.rotated(randf_range(-spread, spread)), with_crit(stats["damage"]))
		
	if get_current_mag() <= 0 and get_current_reserve() > 0:
		start_reload()

# Чи є стіна або двері між стрільцем і точкою
func wall_between(to: Vector2) -> bool:
	var query = PhysicsRayQueryParameters2D.create(global_position, to)
	query.exclude = [get_rid()]
	var hit = get_world_2d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider is StaticBody2D and not hit.collider.is_in_group("enemies")

func spawn_player_bullet(dir: Vector2, dmg: int):
	if wall_between(global_position + dir * 36.0): return
	var b = BULLET_SCENE.instantiate()
	b.global_position = global_position + dir * 36.0
	b.direction = dir
	b.is_enemy_bullet = false
	b.set("damage", dmg)
	get_parent().add_child(b)

func try_melee():
	if punch_cooldown > 0: return
	var stats = WEAPON_STATS[current_weapon]
	punch_cooldown = stats["rate"]
	swing_timer = 0.25
	get_tree().call_group("sfx", "play", "swing_" + current_weapon)
	var dir = (get_global_mouse_position() - global_position).normalized()
	for en in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(en): continue
		var to_en = en.global_position - global_position
		if to_en.length() <= stats["range"] and dir.dot(to_en.normalized()) > 0.25 and not wall_between(en.global_position):
			if en.has_method("take_damage"):
				get_tree().call_group("sfx", "play", "hit_" + current_weapon)
				en.take_damage(int(stats["damage"] * (1.0 + 0.2 * bonus("melee_dmg"))))
func take_damage(amount: int, heavy_hit: bool = false):
	if hp <= 0 or in_safe_zone or shield_timer > 0: return
	# Після влучання є мить перепочинку, щоб кілька ворогів не вбивали миттєво
	if Engine.get_physics_frames() * 1000 / Engine.physics_ticks_per_second < next_hit_ms: return
	next_hit_ms = Engine.get_physics_frames() * 1000 / Engine.physics_ticks_per_second + [350, 200, 110][get_node("/root/Global").settings["difficulty"]]
	if upgrade("reflex") > 0 and randf() < 0.2: return # ухилення
	
	# Блок на ПКМ поглинає удар
	if is_blocking and stamina > 10.0:
		stamina = max(0.0, stamina - (35.0 if heavy_hit else 20.0))
		get_tree().call_group("sfx", "play", "block")
		if stamina <= 0.0:
			is_blocking = false
			block_broken_timer = 2.0
		return
		
	# Бронежилет зменшує вхідний урон на 35%
	var final_dmg = int(amount * 0.65) if has_armor else amount
	hp = max(0, hp - max(5, final_dmg))
	get_tree().call_group("sfx", "play", "hurt")
	get_tree().call_group("fx", "burst", global_position, Color(0.85, 0.1, 0.15), 8)
	get_tree().call_group("fx", "shake", 7.0)

func die(_heavy: bool = false):
	# Захист: якщо старий скрипт викличе die(), знімаємо 25 HP замість миттєвої смерті
	take_damage(25, false)

func pickup_loot(l_type: String, amt: int):
	if l_type == "medkit":
		hp = min(max_hp, hp + 25)
	elif l_type in ["ammo", "ammo_pistol", "ammo_ak"]:
		pistol_reserve += 15
		uzi_reserve += 35
		shotgun_reserve += 6
		ak_reserve += 60
	elif WEAPON_STATS.has(l_type):
		if not owned_weapons.has(l_type):
			owned_weapons.append(l_type)
			temp_weapons.append(l_type)
		equip_weapon(l_type)
		save_loadout_to_global()
# Округла частина тіла з чорним контуром
func _on_hero_draw():
	var black = Color(0.05, 0.05, 0.07)
	var skin = Color(0.95, 0.76, 0.62)
	var hoodie = Color(0.11, 0.11, 0.14)
	var hoodie_dark = Color(0.07, 0.07, 0.09)
	var metal = Color(0.45, 0.5, 0.58)
	var dark_metal = Color(0.18, 0.2, 0.24)
	var wood = Color(0.72, 0.36, 0.12)
	var light_wood = Color(0.9, 0.58, 0.24)
	var steel = Color(0.88, 0.94, 1.0)
	
	# Скін з меню
	var g = get_node_or_null("/root/Global")
	var look = Hero.make_look(g.menu_data if g else {})
	look["armor"] = has_armor and not is_blocking
	skin = look["skin"]
	hoodie = look["body"]
	hoodie_dark = hoodie.darkened(0.35)
	
	var mouse_dir = (get_global_mouse_position() - global_position).normalized()
	var flip = -1.0 if mouse_dir.x < 0 else 1.0
	var is_moving = velocity.length() > 10.0
	var step = sin(walk_time) * 5.0 if is_moving else 0.0
	var bounce = -abs(sin(walk_time)) * 3.0 if is_moving else 0.0
	
	if reload_timer > 0:
		hero_visual.draw_rect(Rect2(-20, -48 + bounce, 40, 5), Color(0.1, 0.1, 0.14, 0.9))
		var max_r = reload_time()
		var prog = clamp(1.0 - (reload_timer / max_r), 0.0, 1.0)
		hero_visual.draw_rect(Rect2(-19, -47 + bounce, 38.0 * prog, 3), Color(1.0, 0.85, 0.2))
	elif stamina < max_stamina or block_broken_timer > 0:
		hero_visual.draw_rect(Rect2(-18, -44 + bounce, 36, 5), Color(0.08, 0.08, 0.12, 0.85))
		var bar_col = Color(1.0, 0.2, 0.25) if block_broken_timer > 0 else Color(0.2, 0.85, 1.0)
		hero_visual.draw_rect(Rect2(-17, -43 + bounce, 34.0 * (stamina / max_stamina), 3), bar_col)
		
	var body_col = Color(0.3, 0.7, 1.0) if is_blocking else (Color(0.45, 0.75, 1.0) if stun_timer > 0 else hoodie)
	Hero.body(hero_visual, look, body_col, step, bounce, flip)
	if shield_timer > 0:
		hero_visual.draw_arc(Vector2(0, -3), 34.0, 0, TAU, 32, Color(0.3, 0.85, 1.0, 0.8), 2.5)
	
	var swing_offset = sin(swing_timer * 25.0) * 1.2 if swing_timer > 0 else 0.0
	hero_visual.draw_set_transform(Vector2(0, bounce), mouse_dir.angle() + swing_offset, Vector2(1.0, flip))
	var r = -recoil_offset
	
	if current_weapon == "ak47":
		hero_visual.draw_rect(Rect2(8 + r, -2, 16, 6), hoodie_dark)
		var stock = PackedVector2Array([Vector2(14 + r, -4), Vector2(28 + r, -5), Vector2(28 + r, 2), Vector2(14 + r, 5)])
		hero_visual.draw_colored_polygon(stock, wood)
		hero_visual.draw_rect(Rect2(28 + r, -6, 18, 8), dark_metal)
		var mag_pts = PackedVector2Array([Vector2(38 + r, 2), Vector2(44 + r, 2), Vector2(48 + r, 15), Vector2(42 + r, 16)])
		hero_visual.draw_colored_polygon(mag_pts, Color(0.86, 0.42, 0.12))
		hero_visual.draw_rect(Rect2(46 + r, -5, 13, 6), light_wood)
		hero_visual.draw_rect(Rect2(59 + r, -4, 16, 3), metal)
	elif current_weapon == "shotgun":
		hero_visual.draw_rect(Rect2(8 + r, -2, 16, 6), hoodie_dark)
		hero_visual.draw_rect(Rect2(14 + r, -4, 16, 7), wood)
		hero_visual.draw_rect(Rect2(30 + r, -6, 36, 6), dark_metal)
		hero_visual.draw_rect(Rect2(42 + r, -1, 14, 5), light_wood)
	elif current_weapon == "uzi":
		hero_visual.draw_rect(Rect2(8 + r, -2, 16, 6), hoodie_dark)
		hero_visual.draw_rect(Rect2(22 + r, -7, 20, 8), dark_metal)
		hero_visual.draw_rect(Rect2(29 + r, 1, 6, 14), metal)
		hero_visual.draw_rect(Rect2(42 + r, -5, 6, 3), steel)
	elif current_weapon == "pistol":
		hero_visual.draw_rect(Rect2(8 + r, -2, 16, 6), hoodie_dark)
		var grip = PackedVector2Array([Vector2(22 + r, 0), Vector2(30 + r, 0), Vector2(28 + r, 11), Vector2(20 + r, 11)])
		hero_visual.draw_colored_polygon(grip, dark_metal)
		hero_visual.draw_rect(Rect2(21 + r, -6, 23, 6), metal)
		hero_visual.draw_rect(Rect2(21 + r, -6, 23, 6), black, false, 1.5)
	elif current_weapon == "bat":
		var ext = sin(swing_timer * 15.0) * 10.0 if swing_timer > 0 else 0.0
		hero_visual.draw_rect(Rect2(8 + ext, -2, 14, 6), hoodie_dark)
		var bat_pts = PackedVector2Array([Vector2(20 + ext, -2), Vector2(62 + ext, -6), Vector2(64 + ext, 6), Vector2(20 + ext, 2)])
		hero_visual.draw_colored_polygon(bat_pts, light_wood)
		hero_visual.draw_polyline(bat_pts + PackedVector2Array([Vector2(20 + ext, -2)]), black, 1.8)
	elif current_weapon == "knife":
		var ext = sin(swing_timer * 15.0) * 12.0 if swing_timer > 0 else 0.0
		hero_visual.draw_rect(Rect2(8 + ext, -2, 14, 6), hoodie_dark)
		hero_visual.draw_rect(Rect2(21 + ext, -3, 9, 6), Color(0.75, 0.15, 0.15))
		var blade = PackedVector2Array([Vector2(32 + ext, -3), Vector2(50 + ext, 0), Vector2(32 + ext, 3)])
		hero_visual.draw_colored_polygon(blade, steel)
	else:
		var ext = sin(swing_timer * 15.0) * 22.0 if swing_timer > 0 else 0.0
		hero_visual.draw_rect(Rect2(10, -7, 10 + ext, 6), hoodie_dark)
		hero_visual.draw_rect(Rect2(18 + ext, -7, 8, 8), skin)
		hero_visual.draw_rect(Rect2(25 + ext, -8, 4, 10), Color(0.85, 0.72, 0.15))
		
	hero_visual.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
