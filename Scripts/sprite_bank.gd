extends Node
# Запікає складні малюнки в одну спільну текстуру.
# Ворог із сотні фігур стає кількома картинками, і відеокарта малює всіх ворогів майже одним викликом.

const WIDTH = 800.0 # ширина аркуша в одиницях гри
const GAP = 2.0

var view: SubViewport = null
var root: Node2D = null
var cells = {} # ключ -> {"rect": місце на аркуші, "origin": де в малюнка нуль}
var cursor = Vector2(GAP, GAP)
var row = 0.0
var scale_px = 1.0
var paint: CanvasItemMaterial = null

# Картинка з аркуша. Рухається, крутиться й віддзеркалюється без перемальовування
class Baked extends Node2D:
	var bank = null
	var cell = {}
	func show_cell(next: Dictionary):
		if cell == next: return
		cell = next
		queue_redraw()
	func _draw():
		var r: Rect2 = cell["rect"]
		draw_texture_rect_region(bank.view.get_texture(), Rect2(-cell["origin"], r.size), Rect2(r.position * bank.scale_px, r.size * bank.scale_px))

func _ready():
	add_to_group("sprite_bank")
	view = SubViewport.new()
	view.disable_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	root = Node2D.new()
	view.add_child(root)
	# У прозорій текстурі кольори вже помножені на прозорість
	paint = CanvasItemMaterial.new()
	paint.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	rescale()

func detail() -> float:
	var zoom = get_node("/root/Global").settings["zoom"] / 100.0
	return clampf(get_viewport().get_screen_transform().get_scale().x * zoom * 1.15, 1.0, 3.0)

func rescale():
	scale_px = detail()
	root.scale = Vector2.ONE * scale_px
	refresh()
	get_tree().call_group("baked", "queue_redraw")

func refresh():
	var need = Vector2i((Vector2(WIDTH, maxf(256.0, ceilf((cursor.y + row + GAP) / 128.0) * 128.0)) * scale_px).ceil())
	if view.size != need:
		view.size = need
		get_tree().call_group("baked", "queue_redraw")
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _process(_delta):
	if absf(detail() - scale_px) > 0.02: rescale()

# draw_it(v) малює навколо нуля. Однаковий ключ малюється лише раз
func sprite(key: String, size: Vector2, origin: Vector2, draw_it: Callable) -> Node2D:
	var s = Baked.new()
	s.bank = self
	s.cell = bake(key, size, origin, draw_it)
	s.material = paint
	s.add_to_group("baked")
	return s

func bake(key: String, size: Vector2, origin: Vector2, draw_it: Callable) -> Dictionary:
	if not cells.has(key):
		if cursor.x + size.x + GAP > WIDTH:
			cursor = Vector2(GAP, cursor.y + row + GAP)
			row = 0.0
		cells[key] = {"rect": Rect2(cursor, size), "origin": origin}
		var painter = Node2D.new()
		painter.position = cursor + origin
		# Хто замовив малюнок, міг зникнути раніше, ніж його намалювали. Тоді наступний замовить знову
		var who = draw_it.get_object_id()
		painter.draw.connect(func():
			if is_instance_id_valid(who): draw_it.call(painter)
			elif not painter.has_meta("done"): cells.erase(key)
			painter.set_meta("done", true))
		root.add_child(painter)
		cursor.x += size.x + GAP
		row = maxf(row, size.y)
		refresh()
	return cells[key]
