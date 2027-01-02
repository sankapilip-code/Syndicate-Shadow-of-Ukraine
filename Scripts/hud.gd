extends Control
# Панель гравця: здоров'я, гроші, слоти зброї та патрони

const Loc = preload("res://Scripts/loc.gd")
const Gun = preload("res://Scripts/gun_draw.gd")

var world = null
var boxes = {}
var map_base: Control = null # нерухома частина мінікарти, малюється один раз
var map_scale = 1.0
var map_shift = Vector2.ZERO
var map_frame = Rect2()

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_base = Control.new()
	map_base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_base.show_behind_parent = true
	map_base.draw.connect(draw_map_base)
	add_child(map_base)

func box(r: Rect2, border: Color, bg: Color = Color(0.05, 0.04, 0.09, 0.85)):
	draw_style_box(box_style(border, bg), r)

func box_style(border: Color, bg: Color) -> StyleBoxFlat:
	var key = [border, bg]
	if not boxes.has(key):
		var sb = StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		boxes[key] = sb
	return boxes[key]

func text(pos: Vector2, value: String, px: int, col: Color = Color.WHITE, width: float = -1, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT):
	var font = ThemeDB.fallback_font
	draw_string_outline(font, pos, value, align, width, px, 5, Color(0, 0, 0, 0.9))
	draw_string(font, pos, value, align, width, px, col)

# Мінікарта: кімнати, стіни, гравець і вороги, які поруч або вже помітили гравця
func draw_map_base():
	map_frame = Rect2(size.x - 234, 14, 220, 140)
	map_base.draw_style_box(box_style(Color(0.45, 0.3, 0.75), Color(0.03, 0.03, 0.07, 0.82)), map_frame)
	var area: Rect2 = world.rooms[0]["rect"]
	for r in world.rooms: area = area.merge(r["rect"])
	area = area.grow(90)
	map_scale = minf((map_frame.size.x - 12) / area.size.x, (map_frame.size.y - 12) / area.size.y)
	map_shift = map_frame.get_center() - area.get_center() * map_scale
	for r in world.rooms:
		map_base.draw_rect(Rect2(r["rect"].position * map_scale + map_shift, r["rect"].size * map_scale), Color(r["col"].lightened(0.12), 0.75))
	for w in world.walls:
		map_base.draw_rect(Rect2(w.position * map_scale + map_shift, (w.size * map_scale).max(Vector2(1.5, 1.5))), Color(0.75, 0.72, 0.85))

func draw_minimap(p):
	var frame = map_frame
	var k = map_scale
	var shift = map_shift
	for d in world.doors:
		draw_circle(d["center"] * k + shift, 1.8, Color(0.4, 0.95, 0.5) if d["is_open"] else Color(1.0, 0.65, 0.2))
	for item in get_tree().get_nodes_in_group("loot"):
		if item.loot_type == "medkit": draw_circle(item.global_position * k + shift, 1.8, Color(1.0, 0.6, 0.75))
	var night: bool = world.waves != null and world.waves.mode == "night" # у темряві мапа ворогів не видає
	for en in get_tree().get_nodes_in_group("enemies"):
		if night: continue
		if en.alert_timer > 0 or en.global_position.distance_to(p.global_position) < 330.0:
			draw_circle(en.global_position * k + shift, 3.0, Color(1.0, 0.25, 0.25))
	for m in get_tree().get_nodes_in_group("mates"):
		draw_circle(m.global_position * k + shift, 3.6, Color(0.35, 0.85, 1.0) if m.hp > 0 else Color(1.0, 0.75, 0.2))
	if world.current_level == 5 and not world.max_event_done:
		draw_circle(world.max_toilet_pos * k + shift, 3.5, Color(0.3, 0.7, 1.0))
	var me = (p.global_position * k + shift).clamp(frame.position + Vector2(6, 6), frame.end - Vector2(6, 6))
	draw_circle(me, 4.5, Color.BLACK)
	draw_circle(me, 3.3, Color(0.3, 1.0, 0.5))

# Смуга здоров'я боса з'являється, коли він побачив гравця
func draw_boss_bar():
	for b in get_tree().get_nodes_in_group("bosses"):
		if b.is_dead or (b.alert_timer <= 0.0 and b.hp == b.max_hp): continue
		var w = minf(440.0, size.x - 580.0)
		var r = Rect2((size.x - w) * 0.5 + 30, 16, w, 44)
		box(r, Color(1.0, 0.25, 0.25))
		text(r.position + Vector2(0, 19), Loc.t("boss_" + b.enemy_role), 15, Color(1.0, 0.85, 0.4), w, HORIZONTAL_ALIGNMENT_CENTER)
		draw_rect(Rect2(r.position + Vector2(12, 26), Vector2(w - 24, 10)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(r.position + Vector2(12, 26), Vector2((w - 24) * clampf(float(b.hp) / b.max_hp, 0.0, 1.0), 10)), Color(0.95, 0.2, 0.25))
		return

# Підказка на 5 рівні: напис зверху і стрілка від гравця до зачиненого туалету
# Стрілка до машини, коли все зачищено
func draw_to_car(p):
	var green = Color(0.4, 1.0, 0.5)
	var w = 440.0
	var r = Rect2(max(326.0, (size.x - w) * 0.5), 14, w, 34)
	box(r, green)
	text(r.position + Vector2(0, 23), Loc.t("to_car"), 16, Color.WHITE, w, HORIZONTAL_ALIGNMENT_CENTER)
	var view = get_viewport().get_canvas_transform()
	var at = view * world.CAR_SPOT
	var from = view * p.global_position
	if from.distance_to(at) < 150.0: return
	var dir = (at - from).normalized()
	var tip = from + dir * 92.0
	var side = dir.orthogonal() * 11.0
	draw_colored_polygon(PackedVector2Array([tip + dir * 38.0, tip + side, tip - side]), green)

func draw_find_max(p):
	var blue = Color(0.35, 0.75, 1.0)
	var w = 440.0
	var r = Rect2(max(326.0, (size.x - w) * 0.5), 14, w, 50)
	box(r, blue)
	text(r.position + Vector2(0, 21), Loc.t("no_enemies"), 14, Color(1.0, 0.8, 0.3), w, HORIZONTAL_ALIGNMENT_CENTER)
	text(r.position + Vector2(0, 41), Loc.t("crying"), 15, Color.WHITE, w, HORIZONTAL_ALIGNMENT_CENTER)
	var canvas = world.get_viewport().get_canvas_transform()
	var from = canvas * p.global_position
	var dir = (canvas * world.max_toilet_pos - from).normalized()
	var tip = from + dir * 95.0
	var side = dir.orthogonal() * 15.0
	draw_colored_polygon(PackedVector2Array([tip, tip - dir * 30.0 + side, tip - dir * 30.0 - side]), blue)

# Червоні краї, коли здоров'я мало або щойно влучили, і дуга з того боку, звідки вдарили
func draw_danger(p):
	var low = clampf(1.0 - float(p.hp) / (p.max_hp * 0.35), 0.0, 1.0) * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006))
	var power = clampf(maxf(low * 0.5, p.hurt_time * 0.45), 0.0, 0.5)
	if power > 0.01:
		var on = Color(0.85, 0.0, 0.05, power)
		var off = Color(0.85, 0.0, 0.05, 0.0)
		var d = minf(size.x, size.y) * 0.16
		var out = [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
		var inner = [Vector2(d, d), Vector2(size.x - d, d), size - Vector2(d, d), Vector2(d, size.y - d)]
		for i in range(4):
			var k = (i + 1) % 4
			draw_polygon(PackedVector2Array([out[i], out[k], inner[k], inner[i]]), PackedColorArray([on, on, off, off]))
	if p.hurt_time > 0.0 and p.hurt_from.is_finite():
		var me = world.get_viewport().get_canvas_transform() * p.global_position
		var ang = p.global_position.angle_to_point(p.hurt_from)
		draw_arc(me, 84.0, ang - 0.42, ang + 0.42, 16, Color(1.0, 0.15, 0.15, minf(1.0, p.hurt_time * 1.6)), 7.0)

# Останніх трьох ворогів не треба шукати по всьому будинку
func draw_last_foes(p):
	if world.waves and not world.waves.coming.is_empty(): return
	var foes = get_tree().get_nodes_in_group("enemies")
	if foes.is_empty() or foes.size() > 3: return
	var canvas = world.get_viewport().get_canvas_transform()
	var from = canvas * p.global_position
	for en in foes:
		var at = canvas * en.global_position
		if Rect2(Vector2(40, 40), size - Vector2(80, 80)).has_point(at): continue
		var dir = (at - from).normalized()
		var tip = from + dir * 118.0
		var side = dir.orthogonal() * 9.0
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * 20.0 + side, tip - dir * 20.0 - side]), Color(1.0, 0.3, 0.3, 0.8))

# Хто скільки вбив: видно весь час, коли граєте разом
func draw_kills():
	var crew = world.crew
	var ids = crew.net.players.keys()
	var kills = func(id): return crew.scores.get(id, [0, 0, 0])[0]
	ids.sort_custom(func(a, b): return kills.call(a) > kills.call(b))
	var r = Rect2(size.x - 214, 160, 200, 24 + ids.size() * 18)
	draw_rect(r, Color(0.03, 0.03, 0.07, 0.62))
	text(r.position + Vector2(8, 16), Loc.t("sum_kills"), 12, Color(0.68, 0.68, 0.78), 184)
	for row in range(ids.size()):
		var at = r.position + Vector2(8, 34 + row * 18)
		var col = Color(1.0, 0.82, 0.2) if row == 0 else Color.WHITE
		text(at, str(crew.net.players[ids[row]]["nick"]), 13, col, 140)
		text(at + Vector2(140, 0), str(kills.call(ids[row])), 13, col, 44, HORIZONTAL_ALIGNMENT_RIGHT)

func _draw():
	if not world or not world.has_node("Player"): return
	var p = world.get_node("Player")
	if world.crew: draw_kills()
	draw_danger(p)
	draw_last_foes(p)
	var pink = Color(1.0, 0.2, 0.5)

	# Зверху зліва: рівень, здоров'я, гроші
	box(Rect2(14, 14, 300, 104), pink)
	text(Vector2(28, 38), world.level_title(), 14, Color(1.0, 0.8, 0.3), 280)
	var hp_part = clamp(float(p.hp) / p.max_hp, 0.0, 1.0)
	var hp_col = Color(0.95, 0.2, 0.3) if p.hp <= 35 else Color(0.2, 0.85, 0.45)
	draw_rect(Rect2(28, 48, 270, 22), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(30, 50, 266 * hp_part, 18), hp_col)
	text(Vector2(28, 65), "%d HP" % p.hp, 15, Color.WHITE, 270, HORIZONTAL_ALIGNMENT_CENTER)
	# Великі гроші дрібнішають, щоб не налазити на гранати
	var cash = "$%d" % p.money
	var room = 108.0 if Loc.touch else 88.0
	var px = 20
	while px > 10 and ThemeDB.fallback_font.get_string_size(cash, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room: px -= 1
	text(Vector2(28, 100), cash, px, Color(0.3, 1.0, 0.5))
	var x = 120.0
	for kit in [["G", "flash", world.flashbang_ammo, Color(0.4, 0.85, 1.0)], ["Q", "frag", world.frag_ammo, Color(0.65, 0.95, 0.4)]]:
		var tone: Color = kit[3] if kit[2] > 0 else Color(0.5, 0.5, 0.55)
		if not Loc.touch: text(Vector2(x, 90), "[%s]" % kit[0], 13, tone) # на телефоні клавіш немає
		draw_set_transform(Vector2(x + 34, 86), 0.0, Vector2(0.9, 0.9))
		Gun.grenade(self, kit[1])
		draw_set_transform(Vector2.ZERO)
		text(Vector2(x + 48, 90), "x%d" % kit[2], 14, tone)
		x += 92.0
	text(Vector2(120, 111), "%s: %d" % [Loc.t("enemies"), get_tree().get_nodes_in_group("enemies").size()], 13, Color(1.0, 0.5, 0.5))
	if world.waves and world.waves.mode == "guns":
		var w = world.waves
		var sec = int(world.level_time)
		var line = "%s %d/%d   •   %s: %d   •   %d:%02d" % [Loc.t("gun_step"), w.step + 1, w.GUNS.size(), Loc.t("gun_left"), w.GUN_KILLS - w.kills, sec / 60, sec % 60]
		text(Vector2(size.x * 0.5 - 300, size.y - 92), line, 18, Color(0.5, 1.0, 0.65), 600, HORIZONTAL_ALIGNMENT_CENTER)
		if world.crew: # суперники в гонці
			var others = []
			for id in world.crew.net.players:
				if id != world.crew.my_id(): others.append("%s %d/%d" % [world.crew.net.players[id]["nick"], world.crew.race_steps.get(id, 0) + 1, w.GUNS.size()])
			text(Vector2(size.x * 0.5 - 300, size.y - 114), "   •   ".join(others), 15, Color(1.0, 0.75, 0.45), 600, HORIZONTAL_ALIGNMENT_CENTER)
		if not w.fighting: text(Vector2(size.x * 0.5 - 250, 190), Loc.t("get_ready") % ceili(maxf(0.0, w.pause)), 26, Color(1.0, 0.8, 0.3), 500, HORIZONTAL_ALIGNMENT_CENTER)
	elif world.waves:
		if not world.waves.fighting: text(Vector2(size.x * 0.5 - 250, 190), Loc.t("next_wave") % ceili(maxf(0.0, world.waves.pause)), 26, Color(1.0, 0.8, 0.3), 500, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var tag = Rect2(14, 124, 130, 24)
		var mood = Color(1.0, 0.35, 0.35) if world.alarm else Color(0.45, 0.85, 1.0)
		box(tag, mood)
		text(tag.position + Vector2(0, 17), Loc.t("alarm" if world.alarm else "quiet"), 13, mood, tag.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var sk = get_node("/root/Global").skill()
	var plate = Rect2(152, 124, 162, 24)
	var violet = Color(0.75, 0.55, 1.0)
	box(plate, violet)
	draw_rect(Rect2(plate.position + Vector2(76, 9), Vector2(76, 6)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(plate.position + Vector2(76, 9), Vector2(76.0 * clampf(float(sk[1]) / sk[2], 0.0, 1.0), 6)), violet)
	text(plate.position + Vector2(8, 17), "%s %d" % [Loc.t("skill"), sk[0]], 12, violet, 66)
	draw_boss_bar()
	map_base.visible = get_node("/root/Global").settings["minimap"]
	if map_base.visible: draw_minimap(p)
	if world.near_trunk():
		var hint = Rect2((size.x - 460) * 0.5, size.y - 142, 460, 44)
		box(hint, Color(0.3, 1.0, 0.5))
		text(hint.position + Vector2(0, 28), Loc.t("trunk_hint"), 16, Color.WHITE, 460, HORIZONTAL_ALIGNMENT_CENTER)
	if p.streak >= 2 and p.streak_timer > 0.0:
		var mid = size.x * 0.5
		text(Vector2(mid - 150, 210), "%s x%d" % [Loc.t("combo"), p.streak], 28, Color(1.0, 0.6, 0.2), 300, HORIZONTAL_ALIGNMENT_CENTER)
		draw_rect(Rect2(mid - 60, 220, 120.0 * p.streak_timer / p.STREAK_TIME, 5), Color(1.0, 0.6, 0.2))
		# Вигук коментатора: що довша серія, то гучніший, на початку кожної нової трохи підскакує
		var rank = 4 if p.streak >= 14 else (3 if p.streak >= 9 else (2 if p.streak >= 6 else (1 if p.streak >= 3 else 0)))
		if rank > 0:
			var fresh = clampf((p.streak_timer - p.STREAK_TIME + 0.35) / 0.35, 0.0, 1.0)
			var tone = [Color(1.0, 0.85, 0.3), Color(1.0, 0.55, 0.2), Color(1.0, 0.3, 0.3), Color(0.8, 0.45, 1.0)][rank - 1]
			text(Vector2(mid - 200, 178), Loc.t("rank%d" % rank), int(24 + rank * 3 + fresh * 10.0), tone, 400, HORIZONTAL_ALIGNMENT_CENTER)

	if world.need_find_max: draw_find_max(p)
	elif world.need_car and world.leaving <= 0.0: draw_to_car(p)
	if p.hp <= 0 and world.crew:
		var note = Rect2((size.x - 520) * 0.5, size.y * 0.5 + 70, 520, 48)
		box(note, Color(1.0, 0.3, 0.3))
		text(note.position + Vector2(0, 31), Loc.t("you_down"), 17, Color.WHITE, 520, HORIZONTAL_ALIGNMENT_CENTER)

	# Знизу по центру: три слоти зброї
	var w = 130.0
	var x0 = size.x * 0.5 - (w * 3 + 16) * 0.5
	var y = size.y - 76
	for i in range(3):
		var id = p.slot_weapon(i)
		var active = id == p.current_weapon
		var r = Rect2(x0 + i * (w + 8), y - (8 if active else 0), w, 62 + (8 if active else 0))
		box(r, Color(1.0, 0.82, 0.2) if active else Color(0.35, 0.3, 0.5), Color(0.2, 0.13, 0.05, 0.92) if active else Color(0.05, 0.04, 0.09, 0.8))
		text(r.position + Vector2(9, 20), str(i + 1), 18, Color(1.0, 0.82, 0.2))
		if id != "":
			draw_set_transform(r.position + Vector2(74, 25 + (4 if active else 0)) - Gun.CENTER[id] * 1.15, 0.0, Vector2(1.15, 1.15))
			Gun.weapon(self, id)
			draw_set_transform(Vector2.ZERO)
		text(Vector2(r.position.x, r.end.y - (7 if id != "" else 14)), Loc.t("w_" + id if id != "" else "empty"), 15 if Loc.t("w_" + id).length() < 12 else 12, Color.WHITE if id != "" else Color(0.5, 0.5, 0.6), w, HORIZONTAL_ALIGNMENT_CENTER)

	# Знизу справа: патрони
	var a = Rect2(size.x - 214, size.y - 112, 200, 98)
	box(a, Color(0.3, 0.8, 1.0))
	text(a.position + Vector2(14, 22), Loc.t("w_" + p.current_weapon), 14, Color(0.6, 0.85, 1.0))
	var stats = p.WEAPON_STATS[p.current_weapon]
	if stats["type"] != "gun":
		text(a.position + Vector2(14, 66), Loc.t("melee"), 18, Color.WHITE, 180)
		return
	var mag = p.get_current_mag()
	text(a.position + Vector2(14, 66), str(mag), 40, Color(1.0, 0.35, 0.35) if mag <= p.mag_size(p.current_weapon) / 4 else Color.WHITE)
	text(a.position + Vector2(84, 66), "/ %d" % p.get_current_reserve(), 22, Color(0.7, 0.7, 0.8))
	# кулі в обоймі смужками (під час перезарядки - прогрес)
	if p.reload_timer > 0:
		var prog = clamp(1.0 - p.reload_timer / p.reload_time(), 0.0, 1.0)
		draw_rect(Rect2(a.position.x + 14, a.position.y + 78, 172, 10), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(a.position.x + 14, a.position.y + 78, 172 * prog, 10), Color(1.0, 0.82, 0.2))
	elif p.mag_size(p.current_weapon) > 40: # довга стрічка кулемета
		draw_rect(Rect2(a.position.x + 14, a.position.y + 77, 172, 12), Color(0.25, 0.25, 0.32))
		draw_rect(Rect2(a.position.x + 14, a.position.y + 77, 172.0 * mag / p.mag_size(p.current_weapon), 12), Color(1.0, 0.82, 0.2))
	else:
		var cell = 172.0 / p.mag_size(p.current_weapon)
		for i in range(p.mag_size(p.current_weapon)):
			var col = Color(1.0, 0.82, 0.2) if i < mag else Color(0.25, 0.25, 0.32)
			draw_rect(Rect2(a.position.x + 14 + i * cell, a.position.y + 77, max(2.0, cell - 2.0), 12), col)
