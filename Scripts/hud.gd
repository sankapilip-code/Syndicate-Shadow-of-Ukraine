extends Control
# Панель гравця: здоров'я, гроші, слоти зброї та патрони

const NAMES = {"ak47": "АК-47", "shotgun": "ДРОБОВИК", "uzi": "УЗІ", "pistol": "ПІСТОЛЕТ", "knife": "НІЖ", "bat": "БИТА", "knuckles": "КАСТЕТ"}

var world = null

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func box(r: Rect2, border: Color, bg: Color = Color(0.05, 0.04, 0.09, 0.85)):
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	draw_style_box(sb, r)

func text(pos: Vector2, value: String, px: int, col: Color = Color.WHITE, width: float = -1, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT):
	var font = ThemeDB.fallback_font
	draw_string_outline(font, pos, value, align, width, px, 5, Color(0, 0, 0, 0.9))
	draw_string(font, pos, value, align, width, px, col)

# Підказка на 5 рівні: напис зверху і стрілка від гравця до зачиненого туалету
func draw_find_max(p):
	var blue = Color(0.35, 0.75, 1.0)
	var w = 440.0
	var r = Rect2(max(326.0, (size.x - w) * 0.5), 14, w, 50)
	box(r, blue)
	text(r.position + Vector2(0, 21), "ВОРОГІВ БІЛЬШЕ НЕМАЄ", 14, Color(1.0, 0.8, 0.3), w, HORIZONTAL_ALIGNMENT_CENTER)
	text(r.position + Vector2(0, 41), "Хтось плаче в туалеті. Іди за стрілкою!", 16, Color.WHITE, w, HORIZONTAL_ALIGNMENT_CENTER)
	var canvas = world.get_viewport().get_canvas_transform()
	var from = canvas * p.global_position
	var dir = (canvas * world.max_toilet_pos - from).normalized()
	var tip = from + dir * 95.0
	var side = dir.orthogonal() * 15.0
	draw_colored_polygon(PackedVector2Array([tip, tip - dir * 30.0 + side, tip - dir * 30.0 - side]), blue)

func _draw():
	if not world or not world.has_node("Player"): return
	var p = world.get_node("Player")
	var pink = Color(1.0, 0.2, 0.5)

	# Зверху зліва: рівень, здоров'я, гроші
	box(Rect2(14, 14, 300, 104), pink)
	text(Vector2(28, 38), "РІВЕНЬ %d/15: %s" % [world.current_level, world.theme_info["name"]], 14, Color(1.0, 0.8, 0.3))
	var hp_part = clamp(float(p.hp) / p.max_hp, 0.0, 1.0)
	var hp_col = Color(0.95, 0.2, 0.3) if p.hp <= 35 else Color(0.2, 0.85, 0.45)
	draw_rect(Rect2(28, 48, 270, 22), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(30, 50, 266 * hp_part, 18), hp_col)
	text(Vector2(28, 65), "%d HP" % p.hp, 15, Color.WHITE, 270, HORIZONTAL_ALIGNMENT_CENTER)
	text(Vector2(28, 100), "$%d" % p.money, 20, Color(0.3, 1.0, 0.5))
	text(Vector2(150, 100), "[G] Гранати: %d" % world.flashbang_ammo, 14, Color(0.4, 0.85, 1.0))

	if world.need_find_max: draw_find_max(p)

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
		text(Vector2(r.position.x, r.end.y - 14), NAMES.get(id, "пусто"), 15, Color.WHITE if id != "" else Color(0.5, 0.5, 0.6), w, HORIZONTAL_ALIGNMENT_CENTER)

	# Знизу справа: патрони
	var a = Rect2(size.x - 214, size.y - 112, 200, 98)
	box(a, Color(0.3, 0.8, 1.0))
	text(a.position + Vector2(14, 22), NAMES.get(p.current_weapon, ""), 14, Color(0.6, 0.85, 1.0))
	var stats = p.WEAPON_STATS[p.current_weapon]
	if stats["type"] != "gun":
		text(a.position + Vector2(14, 66), "БЛИЖНІЙ БІЙ", 20)
		return
	var mag = p.get_current_mag()
	text(a.position + Vector2(14, 66), str(mag), 40, Color(1.0, 0.35, 0.35) if mag <= stats["mag"] / 4 else Color.WHITE)
	text(a.position + Vector2(84, 66), "/ %d" % p.get_current_reserve(), 22, Color(0.7, 0.7, 0.8))
	# кулі в обоймі смужками (під час перезарядки - прогрес)
	if p.reload_timer > 0:
		var prog = clamp(1.0 - p.reload_timer / p.reload_time(), 0.0, 1.0)
		draw_rect(Rect2(a.position.x + 14, a.position.y + 78, 172, 10), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(a.position.x + 14, a.position.y + 78, 172 * prog, 10), Color(1.0, 0.82, 0.2))
	else:
		var cell = 172.0 / stats["mag"]
		for i in range(stats["mag"]):
			var col = Color(1.0, 0.82, 0.2) if i < mag else Color(0.25, 0.25, 0.32)
			draw_rect(Rect2(a.position.x + 14 + i * cell, a.position.y + 77, max(2.0, cell - 2.0), 12), col)
