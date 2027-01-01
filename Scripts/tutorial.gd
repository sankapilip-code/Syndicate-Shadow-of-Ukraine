extends CanvasLayer
# Навчання на першому рівні: одна коротка підказка за раз, наступна лише після дії

const Loc = preload("res://Scripts/loc.gd")
const STEPS = ["move", "dash", "shoot", "door", "nade", "kill"]

var world = null
var step = 0
var start = Vector2.ZERO
var ammo = 0
var nades = 0
var foes = -1
var open_doors = 0
var done_for = 0.0 # скільки ще показувати «готово»
var panel: Control = null

func _ready():
	layer = 4
	add_to_group("tutorial")
	panel = Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.draw.connect(draw_panel)
	add_child(panel)
	begin()

# Чи показувати: лише новачкові на першому рівні сюжету
static func wanted(g: Node, world_: Node) -> bool:
	return g != null and world_.current_level == 1 and g.max_level == 1 and not world_.waves and not world_.online and not "tutorial" in seen(g)

static func seen(g: Node) -> Array:
	return g.menu_data["tips"] if typeof(g.menu_data.get("tips")) == TYPE_ARRAY else []

func hero():
	return world.get_node_or_null("Player")

func alive() -> int:
	return get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.is_dead).size()

func begin():
	var p = hero()
	if not p: return
	start = p.global_position
	ammo = p.get_current_mag()
	nades = world.frag_ammo
	foes = alive()
	open_doors = world.doors.filter(func(d): return d["is_open"]).size()

func passed() -> bool:
	var p = hero()
	match STEPS[step]:
		"move": return p.global_position.distance_to(start) > 140.0
		"dash": return p.dash_cd > 0.0
		"shoot": return p.get_current_mag() < ammo or p.swing_timer > 0.0
		"door": return world.doors.filter(func(d): return d["is_open"]).size() > open_doors or world.doors.all(func(d): return d["is_open"])
		"nade": return world.frag_ammo < nades or world.frag_ammo == 0
		"kill": return alive() < foes or alive() == 0
	return false

func finish():
	var g = world.get_node("/root/Global")
	if not "tutorial" in seen(g):
		var list = seen(g)
		list.append("tutorial")
		g.menu_data["tips"] = list
		g.save_game()
	queue_free()

func box() -> Rect2:
	return Rect2(panel.size.x * 0.5 - 270, 96, 540, 62)

func skip_rect() -> Rect2:
	var r = box()
	return Rect2(r.end.x - 118, r.position.y + 8, 108, 24)

func _input(event):
	if not panel.visible: return
	var tap: bool = event is InputEventScreenTouch and event.pressed or event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if tap and skip_rect().has_point(event.position):
		get_viewport().set_input_as_handled()
		finish()

func _process(delta):
	var p = hero()
	panel.visible = p != null and p.hp > 0 and not get_tree().paused and not world.is_dead and not world.level_finished \
		and not (world.story_panel and world.story_panel.visible) # одне повідомлення за раз
	if not panel.visible: return
	panel.queue_redraw()
	if done_for > 0.0:
		done_for -= delta
		if done_for > 0.0: return
		step += 1
		if step >= STEPS.size(): return finish()
		begin()
	elif passed():
		done_for = 0.8
		get_tree().call_group("sfx", "play", "ding")

func draw_panel():
	var font = ThemeDB.fallback_font
	var r = box()
	var ok = done_for > 0.0
	var edge = Color(0.4, 1.0, 0.5) if ok else Color(1.0, 0.8, 0.25)
	panel.draw_rect(r, Color(0.04, 0.04, 0.08, 0.93))
	panel.draw_rect(r, edge, false, 2.0)
	panel.draw_string(font, r.position + Vector2(14, 22), "%s  %d/%d" % [Loc.t("tut"), step + 1, STEPS.size()], HORIZONTAL_ALIGNMENT_LEFT, 300, 13, edge)
	var line = Loc.t("tut_ok") if ok else Loc.t("tut_" + STEPS[step])
	var px = 19
	while px > 11 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > r.size.x - 28: px -= 1
	panel.draw_string(font, r.position + Vector2(14, 49), line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28, px, Color.WHITE)
	var s = skip_rect()
	panel.draw_rect(s, Color(0.14, 0.14, 0.2))
	panel.draw_string(font, s.position + Vector2(0, 17), Loc.t("tut_skip"), HORIZONTAL_ALIGNMENT_CENTER, s.size.x, 12, Color(0.75, 0.78, 0.88))
