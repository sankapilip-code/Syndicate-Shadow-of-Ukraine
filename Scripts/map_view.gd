extends Sprite2D
# Один раз малює нерухому карту в текстуру і показує її.
# Перемальовує лише тоді, коли змінився розмір вікна або масштаб камери.

const MapDraw = preload("res://Scripts/map_draw.gd")
const MARGIN = 110.0 # камера бачить на 70 за край двору, решта на тремтіння від вибухів

var world = null
var view: SubViewport = null
var region = Rect2()
var baked = 0.0

func _ready():
	z_index = -10
	centered = false
	region = world.arena.grow(MARGIN)
	position = region.position
	view = SubViewport.new()
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var map = MapDraw.new()
	map.world = world
	view.add_child(map)
	texture = view.get_texture()
	bake()

# Скільки пікселів екрана припадає на одиницю карти
func detail() -> float:
	var zoom = get_node("/root/Global").settings["zoom"] / 100.0
	return clampf(get_viewport().get_screen_transform().get_scale().x * zoom, 1.0, 2.0)

func bake():
	baked = detail()
	view.size = Vector2i(region.size * baked)
	view.canvas_transform = Transform2D(0.0, Vector2(baked, baked), 0.0, -region.position * baked)
	scale = Vector2.ONE / baked
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _process(_delta):
	if absf(detail() - baked) > 0.02: bake()

# Земля за межами текстури: така сама притемнена, як за бетонними блоками
func _draw():
	draw_rect(Rect2(Vector2(-2000, -2000) * baked, (region.size + Vector2(4000, 4000)) * baked), world.theme_info["ground"].darkened(0.45))
	draw_texture(texture, Vector2.ZERO)
