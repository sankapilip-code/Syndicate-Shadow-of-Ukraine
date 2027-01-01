extends Node2D
# Один раз малює нерухому карту в текстури і показує їх.
# Перемальовує лише тоді, коли змінився розмір вікна або масштаб камери.
# Великий екран-малюнок (SubViewport) їсть удвічі більше відеопам'яті, ніж сама картинка.
# Тому малюємо карту плитками через один маленький екран, а його потім прибираємо.

const MapDraw = preload("res://Scripts/map_draw.gd")
const MARGIN = 110.0 # камера бачить на 70 за край двору, решта на тремтіння від вибухів
const TILE = 1024    # найбільша плитка, пікселів. Більші вантажаться швидше, але їдять більше оперативи
const CALM = 0.3     # с, поки тягнуть край вікна, карту не перемальовуємо

var world = null
var region = Rect2()
var baked = 0.0
var calm = 0.0
var tiles = [] # [текстура, місце на карті]
var view: SubViewport = null

func _ready():
	z_index = -10
	region = world.arena.grow(MARGIN)
	prepare()

# Скільки пікселів екрана припадає на одиницю карти
func detail() -> float:
	var zoom = get_node("/root/Global").settings["zoom"] / 100.0
	return clampf(get_viewport().get_screen_transform().get_scale().x * zoom, 1.0, 2.0)

# Карта намалюється в наступному _process, коли малюнок уже готовий
func prepare():
	view = SubViewport.new()
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var map = MapDraw.new()
	map.world = world
	view.add_child(map)

func _process(delta):
	if view: return bake()
	if absf(detail() - baked) <= 0.02:
		calm = CALM
		return
	calm -= delta
	if calm <= 0.0: prepare()

func bake():
	baked = detail()
	calm = CALM
	tiles = []
	if DisplayServer.get_name() != "headless": # без екрана малювати нічого
		# Плитки рівно вкривають карту. У кожної піксель запасу з усіх боків, щоб не було швів
		var count = (region.size * baked / TILE).ceil()
		var px = (region.size * baked / count).ceil()
		var step = region.size / count
		var k = px / step
		view.size = Vector2i(px) + Vector2i(2, 2)
		for y in range(int(count.y)):
			for x in range(int(count.x)):
				var at = region.position + Vector2(x, y) * step
				view.canvas_transform = Transform2D(0.0, k, 0.0, -at * k + Vector2.ONE)
				view.render_target_update_mode = SubViewport.UPDATE_ONCE
				RenderingServer.force_draw(false)
				tiles.append([ImageTexture.create_from_image(view.get_texture().get_image()), Rect2(at, step)])
	view.queue_free()
	view = null
	queue_redraw()

func _draw():
	# Земля за межами карти: така сама притемнена, як за бетонними блоками
	draw_rect(region.grow(3000), world.theme_info["ground"].darkened(0.45))
	for t in tiles: draw_texture_rect_region(t[0], t[1], Rect2(Vector2.ONE, t[0].get_size() - Vector2(2, 2)))
