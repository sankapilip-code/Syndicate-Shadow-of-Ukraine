extends Node2D
# Інші гравці кімнати на рівні. Свого героя надсилає 20 разів на секунду, чужих плавно веде до останньої позиції

const Hero = preload("res://Scripts/hero_draw.gd")
const Gun = preload("res://Scripts/gun_draw.gd")
const SEND_TIME = 0.05
const LOST_AFTER = 2500 # мс без новин: гравець вийшов із рівня

var world = null
var net = null
var timer = 0.0
var shot = false
var mates = {} # id -> вузол

class Mate extends Node2D:
	var profile = {}
	var info = {}
	var steps = 0.0
	var flash = 0.0
	func _process(delta):
		var goal: Vector2 = info["pos"]
		global_position = goal if global_position.distance_to(goal) > 260.0 else global_position.lerp(goal, 1.0 - exp(-14.0 * delta))
		if info["vel"].length() > 20.0: steps += delta * info["vel"].length() * 0.055
		flash = maxf(0.0, flash - delta)
	func _draw():
		var flip = -1.0 if absf(info["aim"]) > PI * 0.5 else 1.0
		var power = minf(1.0, info["vel"].length() / 150.0)
		var head = info["vel"].normalized() * power
		var walk = Vector3(steps, head.x, head.y)
		var up = Hero.bob(walk)
		var look = Hero.make_look(profile["look"])
		Hero.body(self, look, look["body"], walk, up, flip)
		draw_set_transform(Vector2(0, up), info["aim"], Vector2(1.0, flip))
		Gun.weapon(self, info["gun"])
		Gun.hands(self, info["gun"], look["body"], look["skin"])
		if flash > 0.0: Gun.flash(self, info["gun"])
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(-20, -50, 40, 5), Color(0.05, 0.06, 0.08, 0.9))
		draw_rect(Rect2(-19, -49, 38.0 * info["hp"] / 100.0, 3), Color(0.3, 0.95, 0.5))
		var font = ThemeDB.fallback_font
		draw_string_outline(font, Vector2(-70, -56), profile["nick"], HORIZONTAL_ALIGNMENT_CENTER, 140, 13, 4, Color.BLACK)
		draw_string(font, Vector2(-70, -56), profile["nick"], HORIZONTAL_ALIGNMENT_CENTER, 140, 13, Color(0.5, 0.9, 1.0))

func _ready():
	add_to_group("crew")
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 58

func player_shot():
	shot = true

func _process(delta):
	timer -= delta
	if timer > 0.0: return
	timer = SEND_TIME
	if world.has_node("Player"):
		var p = world.get_node("Player")
		net.send_state(p.global_position, (get_global_mouse_position() - p.global_position).angle(), p.velocity, p.current_weapon, p.hp, shot)
		shot = false
	update_mates()

func update_mates():
	var now = Time.get_ticks_msec()
	for id in mates.keys():
		if not net.players.has(id) or not net.states.has(id) or now - net.states[id]["at"] > LOST_AFTER:
			mates[id].queue_free()
			mates.erase(id)
	for id in net.states:
		if id == multiplayer.get_unique_id() or not net.players.has(id) or now - net.states[id]["at"] > LOST_AFTER: continue
		if not mates.has(id):
			mates[id] = Mate.new()
			mates[id].profile = net.players[id]
			mates[id].info = net.states[id]
			mates[id].position = net.states[id]["pos"]
			add_child(mates[id])
		var m = mates[id]
		if net.states[id]["shot"]:
			m.flash = 0.08
			net.states[id]["shot"] = false
			get_tree().call_group("sfx", "play_at", "shot_" + net.states[id]["gun"], m.global_position)
		m.info = net.states[id]
		m.queue_redraw()
