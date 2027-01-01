extends CharacterBody2D

const Burn = preload("res://Scripts/burn.gd")
const Loc = preload("res://Scripts/loc.gd")
const SPEED = 310.0
const BLOCK_SPEED = 145.0
const Hero = preload("res://Scripts/hero_draw.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const Quests = preload("res://Scripts/quests.gd")
const Goals = preload("res://Scripts/goals.gd")
const ULT_PER_KILL = 8.0 # 13 вбивств заповнюють шкалу
const ULT_TIME = 5.0
var charge = 0.0 # шкала ультимейта
var mods = {} # прокачка зброї з меню: {зброя: {mag, sil, laser, color}}
const PAINTS = [Color.WHITE, Color(1.0, 0.45, 0.4), Color(0.5, 1.0, 0.55), Color(0.5, 0.75, 1.0), Color(1.0, 0.82, 0.3), Color(1.0, 0.55, 0.95)]

func ulting() -> bool:
	var t = get_parent().get("slow_time")
	return t != null and t > 0.0

func has_mod(id: String) -> bool:
	return mods.get(current_weapon, {}).get(id, false) == true

func mag_size(w: String) -> int:
	var n: int = WEAPON_STATS[w].get("mag", 0)
	return int(ceil(n * 1.5)) if mods.get(w, {}).get("mag", false) and not locked else n
const STREAK_TIME = 4.0
var streak = 0 # вбивства поспіль
var streak_timer = 0.0
const BULLET_SCENE = preload("res://Scenes/bullet.tscn")
const LOOT_SCENE = preload("res://Scenes/loot.tscn")

var hp: int = 100
var next_hit_ms = 0
var max_hp: int = 100
var walk_time = 0.0
var walk_power = 0.0 # 0 - стоїть, 1 - іде: хода плавно починається й зупиняється
var money = 0
var has_armor = false
var is_blocking = false
var in_safe_zone = false
var stun_timer = 0.0
var frozen = false # відкрито меню в спільній грі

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
var sniper_mag = 5
var sniper_reserve = 20
var mg_mag = 100
var mg_reserve = 200
var launcher_mag = 4
var launcher_reserve = 8
var molotov_mag = 1
var molotov_reserve = 3
# Скільки патронів дає одна коробка
const AMMO_BOX = {"pistol": 15, "uzi": 35, "shotgun": 6, "ak": 60, "sniper": 5, "mg": 50, "launcher": 2, "molotov": 1}

var reload_timer = 0.0
var shoot_cooldown = 0.0
var punch_cooldown = 0.0
var swing_timer = 0.0
var recoil_offset = 0.0
var hero_visual: Node2D = null
var shield_timer = 3.0 # захист на старті рівня
var temp_weapons: Array = [] # підібрана на рівні зброя: стає своєю після перемоги
var money_loaded = false
var locked = false # гонка зброї: зброю видає режим, свою не чіпаємо
var best_streak = 0
var step_timer = 0.0
var empty_click = 0.0
# Ривок на пробіл: коротка мить, коли не влучити. Забирає витривалість
const DASH_COST = 30.0
const DASH_COOLDOWN = 5.0 # секунд між ривками
var dash_cd = 0.0
var dash_timer = -1.0
var dash_dir = Vector2.ZERO
var dash_held = false
var hurt_time = 0.0 # панель показує, звідки вдарили
var hurt_from = Vector2.INF

const WEAPON_STATS = {
	"knuckles": {"type": "melee", "damage": 20, "rate": 0.5, "range": 52.0},
	"bat":      {"type": "melee", "damage": 30, "rate": 1.0, "range": 74.0},
	"knife":    {"type": "melee", "damage": 50, "rate": 1.5, "range": 62.0},
	"pistol":   {"type": "gun",   "damage": 25, "rate": 0.3, "mag": 12, "reload": 1.5},
	"uzi":      {"type": "gun",   "damage": 25, "rate": 0.1, "mag": 30, "reload": 1.8},
	"shotgun":  {"type": "gun",   "damage": 100,"rate": 0.8, "mag": 6,  "reload": 2.5},
	"ak47":     {"type": "gun",   "damage": 35, "rate": 0.15, "mag": 30, "reload": 2.2},
	"sniper":   {"type": "gun",   "damage": 160, "rate": 1.0, "mag": 5, "reload": 2.4},
	"mg":       {"type": "gun",   "damage": 28, "rate": 0.08, "mag": 100, "reload": 4.0},
	"launcher": {"type": "gun",   "damage": 170, "rate": 0.9, "mag": 4, "reload": 3.0},
	"molotov":  {"type": "gun",   "damage": 15, "rate": 0.5, "mag": 1, "reload": 0.9}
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
	max_hp += 10 * bonus("health") # скіл здоров'я не додає, тільки урон
	hp = max_hp
	var ammo_mult = 1.0 + 0.25 * bonus("max_ammo")
	for key in AMMO_BOX: set(key + "_reserve", int(get(key + "_reserve") * ammo_mult))
	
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
	return WEAPON_STATS[current_weapon].get("reload", 2.0) * (1.0 - 0.1 * bonus("reload")) * pow(0.8, perks.get("reload", 0))

func skill_level() -> int:
	var g = get_node_or_null("/root/Global")
	return g.skill()[0] if g else 0

# Досвід за вбитого: у броні вороги сильніші, тож і вчишся швидше
func learn(role: String):
	var g = get_node_or_null("/root/Global")
	if not g: return
	if role in ["boss", "brute", "hawk"]: Goals.add(g, "boss")
	var xp = {"boss": 100, "brute": 60, "hawk": 60, "guard": 8, "tank": 8, "shield": 8}.get(role, 5) * (3 if has_armor else 1)
	if not g.add_xp(xp): return
	if hp > 0: hp = mini(max_hp, hp + 25)
	get_tree().call_group("sfx", "play", "win")
	get_tree().call_group("fx", "number", global_position + Vector2(0, -30), "%s %d!" % [Loc.t("skill"), g.skill()[0]], Color(0.75, 0.55, 1.0))

# Досвід і гроші не губляться (і не повертаються за куплені споруди), навіть якщо вийти посеред рівня
func _exit_tree():
	var g = get_node_or_null("/root/Global")
	if not g: return
	if money_loaded: g.money = money
	g.save_game()

func with_crit(dmg: int) -> int:
	dmg = int(round(dmg * (1.0 + 0.03 * skill_level()) * perk_damage()))
	return dmg * 2 if randf() < 0.07 * bonus("crit") else dmg

func perk_damage() -> float:
	return 1.0 + 0.2 * perks.get("dmg", 0)

func add_perk(id: String):
	perks[id] = perks.get(id, 0) + 1
	if id == "hp":
		max_hp += 25
		if hp > 0: hp = mini(max_hp, hp + 25)
	elif id == "nades":
		get_parent().frag_ammo = mini(get_parent().MAX_NADES, get_parent().frag_ammo + 2)
		get_parent().flashbang_ammo = mini(get_parent().MAX_NADES, get_parent().flashbang_ammo + 2)

# --- Бонуси хвиль, що діють на влучання ---
const BIG = ["boss", "brute", "hawk"]
var wind_used = false

func hit_bonus(en: Node, dmg: int) -> int:
	if en.get("enemy_role") in BIG: dmg = int(dmg * (1.0 + 0.35 * perks.get("hunter", 0)))
	return dmg

func after_hit(en: Node):
	if en.is_in_group("enemies") and not en.is_dead and randf() < 0.2 * perks.get("burn", 0): Burn.ignite(en)

# Блок із цим бонусом відбиває завжди, без блоку - інколи
func reflects() -> bool:
	var n = perks.get("reflect", 0)
	if n == 0 or hp <= 0: return false
	if is_blocking and stamina > 10.0:
		stamina -= 10.0
		return true
	return randf() < 0.15 * n

func on_enemy_killed():
	var g = get_node_or_null("/root/Global")
	var w = get_parent().get("waves")
	if w: w.gun_kill()
	streak = streak + 1 if streak_timer > 0.0 else 1
	streak_timer = STREAK_TIME
	best_streak = maxi(best_streak, streak)
	Goals.top(g, "combo", streak)
	if charge < 100.0 and not ulting(): charge = minf(100.0, charge + ULT_PER_KILL)
	var team = get_tree().get_first_node_in_group("crew")
	if team: team.count(0)
	Quests.add(g, "kill")
	if streak == 3: Quests.add(g, "streak")
	if streak >= 2:
		var pay = 2 * mini(streak, 5) if w else 5 * mini(streak, 6) # у хвилях ворогів без кінця
		money += pay
		get_tree().call_group("fx", "number", global_position, "x%d  +$%d" % [streak, pay], Color(1.0, 0.65, 0.2))
	if upgrade("vampire") > 0 and hp > 0:
		hp = min(max_hp, hp + 8)
	if perks.has("vamp") and hp > 0: hp = min(max_hp, hp + 6 * perks["vamp"])

func apply_saved_loadout():
	var g = get_node_or_null("/root/Global")
	if not g: return
	if typeof(g.menu_data.get("mods")) == TYPE_DICTIONARY: mods = g.menu_data["mods"]
	for w in mods: # більший магазин повний уже на старті, а не після першої перезарядки
		var key = "ak" if w == "ak47" else str(w)
		if AMMO_BOX.has(key) and mods[w].get("mag", false): set(key + "_mag", mag_size(w))
	if g.get("money") != null:
		money = g.money
		money_loaded = true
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
	if locked: return g.save_game()
	if g.get("has_armor") != null: g.has_armor = has_armor
	g.owned_weapons = owned_weapons.filter(func(w): return not temp_weapons.has(w))
	if not temp_weapons.has(current_weapon): g.equipped_weapon = current_weapon
	if g.has_method("save_game"): g.save_game()

# Рівень пройдено: підібрана зброя лишається назавжди. Повертає, що додалося
func keep_found_weapons() -> Array:
	var found = temp_weapons.duplicate()
	temp_weapons.clear()
	save_loadout_to_global()
	return found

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
const SLOTS = [["mg", "launcher", "sniper", "ak47", "shotgun", "uzi"], ["pistol", "molotov"], ["knife", "bat", "knuckles"]]

func slot_weapon(i: int) -> String:
	if SLOTS[i].has(current_weapon): return current_weapon
	if locked: return ""
	for w in SLOTS[i]:
		if owned_weapons.has(w): return w
	return ""

# Повторне натискання тієї ж цифри перемикає зброю всередині слота
func _unhandled_key_input(event):
	if not event.pressed or event.echo or hp <= 0 or not visible or get_tree().paused or locked: return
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
	streak_timer = maxf(0.0, streak_timer - delta)
	if hp <= 0: # поранений лежить і чекає на друга
		velocity = Vector2.ZERO
		if hero_visual: hero_visual.rotation = move_toward(hero_visual.rotation, 1.45, delta * 7.0)
		return
	if shield_timer > 0: shield_timer -= delta
	if shoot_cooldown > 0: shoot_cooldown -= delta
	if punch_cooldown > 0: punch_cooldown -= delta
	if swing_timer > 0: swing_timer -= delta
	if block_broken_timer > 0: block_broken_timer -= delta
	if block_hit_cooldown > 0: block_hit_cooldown -= delta
	if empty_click > 0: empty_click -= delta
	if hurt_time > 0: hurt_time -= delta
	if dash_timer > -1.0: dash_timer -= delta
	if dash_cd > 0: dash_cd = max(0.0, dash_cd - delta)
	recoil_offset = lerp(recoil_offset, 0.0, delta * 18.0)
	
	if stun_timer > 0 or frozen:
		stun_timer -= delta
		velocity = Vector2.ZERO
		pose()
		return
		
	if reload_timer > 0:
		reload_timer -= delta
		if reload_timer <= 0:
			finish_reload()
			
	if Input.is_physical_key_pressed(KEY_R) and reload_timer <= 0:
		start_reload()
		
	# Блок на праву кнопку миші
	if (touch.block if touch else Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) and block_broken_timer <= 0 and stamina > 5.0:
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
		
	var cur_speed = BLOCK_SPEED if is_blocking else SPEED * (1.0 + 0.05 * bonus("speed")) * (1.0 + 0.1 * perks.get("speed", 0))
	if current_weapon == "mg": cur_speed *= 0.82 # важкий
	velocity = velocity.move_toward(input_dir * cur_speed, delta * 2800.0)
	var dash_key = Input.is_physical_key_pressed(KEY_SPACE)
	if dash_key and not dash_held: dash(input_dir)
	dash_held = dash_key
	if dash_timer > 0.0: velocity = dash_dir * (720.0 if current_weapon == "mg" else 880.0)
	walk_power = move_toward(walk_power, minf(1.0, velocity.length() / 150.0), delta * 7.0)
	if velocity.length() > 10.0:
		walk_time += delta * velocity.length() * 0.055
		step_timer -= delta
		if step_timer <= 0:
			step_timer = 0.42 if is_blocking else 0.25
			get_tree().call_group("sfx", "play", "step")
	move_and_slide()
	
	# Атака на ліву кнопку миші
	if trigger() and not is_blocking and reload_timer <= 0:
		if WEAPON_STATS[current_weapon]["type"] == "gun":
			try_shoot()
		else:
			try_melee()
			
	pose()

func dash(dir: Vector2):
	if dash_cd > 0 or stamina < DASH_COST or block_broken_timer > 0: return
	stamina -= DASH_COST * (1.0 - 0.12 * bonus("stamina"))
	dash_dir = dir if dir != Vector2.ZERO else aim_dir()
	dash_timer = 0.16
	dash_cd = DASH_COOLDOWN
	is_blocking = false
	get_tree().call_group("sfx", "play", "swing_knuckles")
	get_tree().call_group("fx", "burst", global_position + Vector2(0, 20), Color(0.8, 0.8, 0.85, 0.7), 10)

var perks = {} # бонуси між хвилями (perks.gd), лише на цей забіг
var touch = null # керування пальцями (touch.gd), на комп'ютері його немає

# Куди цілиться гравець: мишка або правий джойстик
func aim_point() -> Vector2:
	return touch.aim_point() if touch else get_global_mouse_position()

func trigger() -> bool:
	return touch.firing if touch else Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func aim_dir() -> Vector2:
	return (aim_point() - global_position).normalized()

# Друг підняв або хвилю відбито
func get_up(part: float):
	hp = maxi(1, int(max_hp * part))
	shield_timer = 2.0
	stun_timer = 0.0
	if hero_visual: hero_visual.rotation = 0.0
	get_tree().call_group("sfx", "play", "heal")

func ammo_key() -> String:
	return "ak" if current_weapon == "ak47" else current_weapon

func get_current_mag() -> int:
	return get(ammo_key() + "_mag") if AMMO_BOX.has(ammo_key()) else 0

func get_current_reserve() -> int:
	return get(ammo_key() + "_reserve") if AMMO_BOX.has(ammo_key()) else 0

func set_current_mag(val: int):
	if AMMO_BOX.has(ammo_key()): set(ammo_key() + "_mag", val)

func set_current_reserve(val: int):
	if AMMO_BOX.has(ammo_key()): set(ammo_key() + "_reserve", val)

func start_reload():
	if WEAPON_STATS[current_weapon]["type"] != "gun": return
	var max_m = mag_size(current_weapon)
	if get_current_mag() >= max_m or get_current_reserve() <= 0: return
	reload_timer = reload_time()
	get_tree().call_group("sfx", "play", "reload_" + current_weapon)

func finish_reload():
	if WEAPON_STATS[current_weapon]["type"] != "gun": return
	var max_m = mag_size(current_weapon)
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
	if has_mod("sil"): # з глушником чують лише ті, хто поруч
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.global_position.distance_to(global_position) < 150.0: e.hear(global_position)
	else: get_tree().call_group("enemies", "hear", global_position)
	get_tree().call_group("crew", "player_shot")
	var heavy = current_weapon in ["shotgun", "sniper", "launcher"]
	get_tree().call_group("fx", "shake", 6.0 if heavy else 2.0)
	recoil_offset = 6.0 if heavy else 3.5
	
	var dir = (aim_point() - global_position).normalized()
	if dir == Vector2.ZERO: dir = Vector2.RIGHT
	
	if current_weapon == "shotgun":
		for ang in [-0.14, -0.05, 0.05, 0.14]:
			spawn_player_bullet(dir.rotated(ang), with_crit(int(stats["damage"] / 2)))
	elif current_weapon == "launcher": get_parent().hazards.fire_shell(global_position, dir, with_crit(stats["damage"]))
	elif current_weapon == "molotov": get_parent().hazards.throw_bottle(global_position, aim_point())
	elif current_weapon == "sniper": spawn_player_bullet(dir, with_crit(stats["damage"]), 1300.0, 3)
	else:
		var spread = {"uzi": 0.08, "mg": 0.07}.get(current_weapon, 0.03) * (0.35 if has_mod("laser") else 1.0)
		spawn_player_bullet(dir.rotated(randf_range(-spread, spread)), with_crit(stats["damage"]))
		
	if get_current_mag() <= 0 and get_current_reserve() > 0:
		start_reload()

# Чи є стіна або двері між стрільцем і точкою
func wall_between(to: Vector2) -> bool:
	var query = PhysicsRayQueryParameters2D.create(global_position, to)
	query.exclude = [get_rid()]
	var hit = get_world_2d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider is StaticBody2D and not hit.collider.is_in_group("enemies") and not hit.collider.has_meta("barricade")

func spawn_player_bullet(dir: Vector2, dmg: int, speed: float = 750.0, pierce: int = 0):
	if wall_between(global_position + dir * 36.0): return
	var b = BULLET_SCENE.instantiate()
	b.global_position = global_position + dir * 36.0
	b.direction = dir
	b.is_enemy_bullet = false
	b.speed = speed
	b.pierce = pierce + perks.get("pierce", 0)
	b.bounces = perks.get("ricochet", 0)
	b.walls = perks.get("wallbang", 0)
	b.set("damage", dmg)
	get_parent().add_child(b)
	if get_parent().get("crew"): get_parent().crew.send("shot", [b.global_position, dir, speed], 0, false)

func try_melee():
	if punch_cooldown > 0: return
	var stats = WEAPON_STATS[current_weapon]
	punch_cooldown = stats["rate"]
	swing_timer = 0.25
	get_tree().call_group("crew", "player_shot")
	get_tree().call_group("sfx", "play", "swing_" + current_weapon)
	var dir = (aim_point() - global_position).normalized()
	for en in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(en): continue
		var to_en = en.global_position - global_position
		if to_en.length() <= stats["range"] and dir.dot(to_en.normalized()) > 0.25 and not wall_between(en.global_position):
			if en.has_method("take_damage"):
				if en.blocks(dir):
					# Бита трощить щит найкраще
					en.hit_plate(int(stats["damage"] * (2.0 if current_weapon == "bat" else 1.0) * (1.0 + 0.2 * bonus("melee_dmg"))))
					en.alert(global_position)
					continue
				get_tree().call_group("sfx", "play", "hit_" + current_weapon)
				var dmg = hit_bonus(en, int(stats["damage"] * (1.0 + 0.2 * bonus("melee_dmg")) * (1.0 + 0.03 * skill_level()) * perk_damage()))
				# Удар зі спини: ніж убиває одразу й тихо, решта б'є втричі сильніше
				if en.is_unaware(global_position):
					if current_weapon == "knife" and not en.is_boss(): dmg = en.hp
					else: dmg *= 3.0
					if dmg >= en.hp: get_parent().on_silent_kill(self)
				en.take_damage(int(ceil(dmg)))
func take_damage(amount: int, heavy_hit: bool = false, from: Vector2 = Vector2.INF):
	if hp <= 0 or in_safe_zone or shield_timer > 0 or dash_timer > -0.05: return
	# Після влучання є мить перепочинку, щоб кілька ворогів не вбивали миттєво
	if Engine.get_physics_frames() * 1000 / Engine.physics_ticks_per_second < next_hit_ms: return
	next_hit_ms = Engine.get_physics_frames() * 1000 / Engine.physics_ticks_per_second + [350, 170, 110, 70][get_node("/root/Global").settings["difficulty"]]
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
	final_dmg = int(final_dmg * pow(0.85, perks.get("armor", 0)))
	hp = max(0, hp - max(5, final_dmg))
	if hp <= 0 and perks.get("wind", 0) > 0 and not wind_used:
		wind_used = true
		hp = int(max_hp * 0.3)
		get_tree().call_group("fx", "number", global_position, Loc.t("perk_wind"), Color(0.6, 1.0, 0.9))
	get_tree().call_group("sfx", "play", "hurt")
	get_tree().call_group("fx", "burst", global_position, Color(0.85, 0.1, 0.15), 8)
	get_tree().call_group("fx", "shake", 7.0)
	hurt_time = 0.9
	if get_parent().has_method("tip"): get_parent().tip("dash")
	hurt_from = from if from.is_finite() else nearest_foe()

# Хто б'є впритул. INF: невідомо звідки
func nearest_foe() -> Vector2:
	var best = Vector2.INF
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.global_position.distance_to(global_position) < minf(130.0, best.distance_to(global_position) if best.is_finite() else 130.0): best = en.global_position
	return best

func die(_heavy: bool = false):
	# Захист: якщо старий скрипт викличе die(), знімаємо 25 HP замість миттєвої смерті
	take_damage(25, false)

func pickup_loot(l_type: String, amt: int):
	if l_type == "medkit":
		hp = min(max_hp, hp + 25)
	elif l_type in ["ammo", "ammo_pistol", "ammo_ak"]:
		for key in AMMO_BOX: set(key + "_reserve", get(key + "_reserve") + AMMO_BOX[key])
	elif l_type == "frag":
		get_parent().frag_ammo = mini(get_parent().MAX_NADES, get_parent().frag_ammo + 1)
		get_parent().tip("frag")
	elif l_type == "flash": get_parent().flashbang_ammo = mini(get_parent().MAX_NADES, get_parent().flashbang_ammo + 1)
	elif WEAPON_STATS.has(l_type) and not locked:
		if not owned_weapons.has(l_type):
			owned_weapons.append(l_type)
			temp_weapons.append(l_type)
		equip_weapon(l_type)
		save_loadout_to_global()
# Округла частина тіла з чорним контуром
var parts = {} # запечені частини тіла (sprite_bank.gd)
var hero_state = []

# Вигляд героя: у блоці й під оглушенням одяг синіє, броня видна лише поза блоком
func hero_look() -> Dictionary:
	var g = get_node_or_null("/root/Global")
	var look = Hero.make_look(g.menu_data if g else {})
	look["armor"] = false
	return look

func bake_torso(bank, look: Dictionary, col: Color, flip: float) -> Dictionary:
	return bank.bake("hero %s %s %s" % [look, col, flip], Vector2(76, 84), Vector2(38, 58), func(v): Hero.torso(v, look, col, 0.0, flip))

func bake_gun(bank, look: Dictionary, id: String) -> Dictionary:
	var sleeve: Color = look["body"] if look["bare"] else look["body"].lightened(0.07)
	return bank.bake("hero gun %s %s %s" % [id, sleeve, look["skin"]], Vector2(110, 60), Vector2(12, 30), func(v):
		Gun.weapon(v, id)
		Gun.hands(v, id, sleeve, look["skin"]))

func build_parts(bank):
	var look = hero_look()
	parts["look"] = look
	parts["shadow"] = bank.sprite("hero shadow", Vector2(30, 8), Vector2(15, 4), func(v): v.draw_rect(Rect2(-13, -2.5, 26, 5), Color(0, 0, 0, 0.35)))
	parts["shadow"].position = Vector2(0, 26.5)
	for i in range(2):
		parts["shin%d" % i] = bank.sprite("hero shin %s" % look["pants"], Vector2(22, 26), Vector2(10, 7), func(v): Hero.shin(v, look["pants"]))
		parts["thigh%d" % i] = bank.sprite("hero thigh %s" % look["pants"], Vector2(16, 20), Vector2(8, 7), func(v): Hero.thigh(v, look["pants"]))
	# Усі варіанти запікаємо на старті, щоб у бою не було ривків
	for flip in [1.0, -1.0]:
		for col in [look["body"], BLOCK_COLOR, STUN_COLOR]:
			for vest in [false, true]:
				look["armor"] = vest
				bake_torso(bank, look.duplicate(), col, flip)
	look["armor"] = false
	for id in WEAPON_STATS: bake_gun(bank, look, id)
	parts["body"] = bank.sprite("hero shadow", Vector2.ZERO, Vector2.ZERO, Callable())
	parts["gun"] = bank.sprite("hero shadow", Vector2.ZERO, Vector2.ZERO, Callable())
	for id in ["shadow", "shin0", "thigh0", "shin1", "thigh1", "body", "gun"]: hero_visual.add_child(parts[id])

const BLOCK_COLOR = Color(0.3, 0.7, 1.0)
const STUN_COLOR = Color(0.45, 0.75, 1.0)

# Розставляє запечені частини героя для цієї миті
func pose():
	if not hero_visual: return
	var bank = get_parent().get("bank")
	if bank == null: return
	if parts.is_empty(): build_parts(bank)
	var mouse_dir = (aim_point() - global_position).normalized()
	var flip = -1.0 if mouse_dir.x < 0 else 1.0
	var heading = velocity.normalized() * walk_power
	var walk = Vector3(walk_time, heading.x, heading.y)
	var bounce = Hero.bob(walk)
	for i in range(2): Hero.pose_leg(parts["thigh%d" % i], parts["shin%d" % i], walk, -1.0 if i == 0 else 1.0, bounce, 1.0, flip)
	var look: Dictionary = parts["look"]
	var col: Color = BLOCK_COLOR if is_blocking else (STUN_COLOR if stun_timer > 0 else look["body"])
	look["armor"] = has_armor and not is_blocking
	var state = [col, look["armor"], flip, current_weapon]
	if state != parts.get("state"):
		parts["state"] = state
		parts["body"].show_cell(bake_torso(bank, look.duplicate(), col, flip))
		parts["gun"].show_cell(bake_gun(bank, look, current_weapon))
	hero_visual.modulate.a = 0.55 if dash_timer > 0.0 else 1.0
	var paint = int(mods.get(current_weapon, {}).get("color", 0))
	parts["gun"].modulate = PAINTS[clampi(paint, 0, PAINTS.size() - 1)]
	parts["body"].transform = Transform2D(Hero.lean(walk), Vector2(0, bounce))
	var swing = sin(swing_timer * 25.0) * 1.2 if swing_timer > 0 else 0.0
	var turn = mouse_dir.angle() + swing
	parts["gun"].transform = Transform2D(turn, Vector2(1.0, flip), 0.0, Vector2(sin(walk_time) * 0.9 * walk_power, bounce * 1.3) + Vector2.from_angle(turn) * gun_push())
	# Смужки, щит і спалах перемальовуємо, лише коли вони є або щойно зникли
	var busy = [reload_timer > 0, stamina if stamina < max_stamina or block_broken_timer > 0 else -1.0, shield_timer > 0, recoil_offset > 1.6, dash_cd]
	if busy != hero_state or busy[0] or busy[3]:
		hero_state = busy
		hero_visual.queue_redraw()

func gun_push() -> float:
	if WEAPON_STATS[current_weapon]["type"] == "melee":
		return sin(swing_timer * 15.0) * (18.0 if current_weapon == "knuckles" else 11.0) if swing_timer > 0 else 0.0
	return -recoil_offset

func _on_hero_draw():
	var bounce = 0.0
	if reload_timer > 0:
		hero_visual.draw_rect(Rect2(-20, -48 + bounce, 40, 5), Color(0.1, 0.1, 0.14, 0.9))
		var max_r = reload_time()
		var prog = clamp(1.0 - (reload_timer / max_r), 0.0, 1.0)
		hero_visual.draw_rect(Rect2(-19, -47 + bounce, 38.0 * prog, 3), Color(1.0, 0.85, 0.2))
	elif stamina < max_stamina or block_broken_timer > 0:
		hero_visual.draw_rect(Rect2(-18, -44 + bounce, 36, 5), Color(0.08, 0.08, 0.12, 0.85))
		var bar_col = Color(1.0, 0.2, 0.25) if block_broken_timer > 0 else Color(0.2, 0.85, 1.0)
		hero_visual.draw_rect(Rect2(-17, -43 + bounce, 34.0 * (stamina / max_stamina), 3), bar_col)
		

	if dash_cd > 0: # біла смужка заповнюється, поки ривок перезаряджається
		hero_visual.draw_rect(Rect2(-17, -38, 34.0 * (1.0 - dash_cd / DASH_COOLDOWN), 2), Color(1, 1, 1, 0.85))
	
	if shield_timer > 0:
		hero_visual.draw_arc(Vector2(0, -3), 34.0, 0, TAU, 32, Color(0.3, 0.85, 1.0, 0.8), 2.5)
	
	if parts.has("gun"): hero_visual.draw_set_transform_matrix(parts["gun"].transform)
	if recoil_offset > 1.6: Gun.flash(hero_visual, current_weapon)
	hero_visual.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
