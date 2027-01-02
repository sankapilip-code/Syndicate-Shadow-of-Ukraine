extends Control
# Плакат «РОЗШУК» крупно: твій герой, нагорода за голову (росте з прогресом) і статистика.
# Відкривається дотиком по плакатах на вулиці в лобі, закривається будь-яким дотиком.

const Hero = preload("res://Scripts/hero_draw.gd")
const Goals = preload("res://Scripts/goals.gd")
const Loc = preload("res://Scripts/loc.gd")
const PAPER = Color(0.86, 0.8, 0.62)
const INK = Color(0.1, 0.07, 0.05)
const RED = Color(0.6, 0.08, 0.08)
const CARD = Rect2(376, 34, 400, 580)

var face: Node2D

static func bounty(g: Node) -> int:
	return 1000 + g.money + int(Goals.stats(g).get("kill", 0)) * 25 + g.skill()[0] * 500 + (g.max_level - 1) * 300

func _ready():
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var g = get_node("/root/Global")
	face = Node2D.new()
	face.position = Vector2(576, 260)
	face.scale = Vector2(6, 6)
	var look = Hero.make_look(g.menu_data)
	face.draw.connect(func():
		face.draw_colored_polygon(PackedVector2Array([Vector2(-15, 14), Vector2(-12, 9), Vector2(-5, 7), Vector2(5, 7), Vector2(12, 9), Vector2(15, 14)]), look["body"])
		Hero.head(face, Vector2.ZERO, look, 1.0))
	add_child(face)
	var nick: String = g.settings["nick"]
	if nick == "": nick = "Player" # як у кімнаті
	var px = 30
	while ThemeDB.fallback_font.get_string_size(nick, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > CARD.size.x - 44: px -= 2
	text(nick, 352, px, INK)
	text(Loc.t("wanted_bounty"), 392, 17, RED)
	text("$%d" % bounty(g), 416, 46, INK)
	var stats = Goals.stats(g)
	var lines = [
		"%s %d/20" % [Loc.t("level"), g.max_level],
		"%s %d" % [Loc.t("skill"), g.skill()[0]],
		Loc.t("st_kills") % int(stats.get("kill", 0)),
		Loc.t("st_waves") % g.best_wave,
		Loc.t("st_bosses") % g.best_boss]
	for i in range(lines.size()): text(lines[i], 482 + i * 23, 17, INK)

func text(value: String, y: float, px: int, col: Color):
	var l = Label.new()
	l.text = value
	l.position = Vector2(CARD.position.x, y)
	l.size = Vector2(CARD.size.x, px * 1.4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	add_child(l)

func _draw():
	draw_rect(Rect2(-900, -700, 3000, 2100), Color(0, 0, 0, 0.72))
	draw_rect(CARD.grow(8), Color(0.05, 0.04, 0.03))
	draw_rect(CARD, PAPER)
	draw_rect(CARD.grow(-12), INK, false, 3.0)
	for corner in [Vector2(28, 28), Vector2(372, 28), Vector2(28, 552), Vector2(372, 552)]:
		draw_circle(CARD.position + corner, 5.0, Color(0.35, 0.36, 0.4))
	var font = ThemeDB.fallback_font
	var title = Loc.t("wanted")
	var px = 60
	while font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > CARD.size.x - 48: px -= 2
	draw_string(font, CARD.position + Vector2(0, 84), title, HORIZONTAL_ALIGNMENT_CENTER, CARD.size.x, px, RED)
	draw_rect(Rect2(476, 156, 200, 188), Color(0.72, 0.65, 0.47))
	for i in range(6): draw_line(Vector2(476, 180 + i * 28), Vector2(676, 180 + i * 28), Color(0.4, 0.34, 0.22, 0.5), 1.0)

# Дотик будь-де на екрані, хоч меню й зсунуте на широкому телефоні
func _has_point(_at: Vector2) -> bool:
	return true

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		queue_free()
