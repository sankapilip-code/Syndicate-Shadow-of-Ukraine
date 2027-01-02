extends Node2D
# Сніг, листя чи пелюстки надворі (в хату не залітають) і ялинка біля входу взимку

const Season = preload("res://Scripts/season.gd")
const TREE = Vector2(-400, -75)

var world = null
var season = ""
var t = 0.0
var tree: Node2D = null

func _ready():
	season = Season.current()
	z_index = 80
	set_process(season != "summer")
	if season == "winter": # ялинка під героєм і ворогами, а не поверх
		var fir = Node2D.new()
		fir.z_as_relative = false
		fir.z_index = 1
		fir.draw.connect(func(): Season.fir(fir, TREE, 1.0, t))
		add_child(fir)
		tree = fir

func _process(delta):
	t += delta
	queue_redraw()
	if tree and Engine.get_process_frames() % 8 == 0: tree.queue_redraw() # гірлянді досить кількох разів на секунду

func _draw():
	var cam = get_viewport().get_camera_2d()
	if not cam or not get_node("/root/Global").settings["weather"]: return
	var size = get_viewport_rect().size / cam.zoom
	var area = Rect2(cam.get_screen_center_position() - size * 0.5, size).grow(40)
	# Сніжинки прив'язані до землі: крок камери їх не тягне за собою
	var shift = Vector2(floorf(area.position.x), floorf(area.position.y))
	Season.fall(self, season, area, t, 90, world.house, shift.x)
