extends Node
# Ворог горить: шість опіків по пів секунди. Нове влучання лише продовжує вогонь

const TICK = 0.5
const DAMAGE = 10

var left = 6
var wait = TICK

static func ignite(en: Node):
	var old = en.get_node_or_null("Burn")
	if old:
		old.left = 6
		return
	var b = load("res://Scripts/burn.gd").new()
	b.name = "Burn"
	en.add_child(b)

func _physics_process(delta):
	var en = get_parent()
	if en.is_dead:
		queue_free()
		return
	wait -= delta
	if wait > 0.0: return
	wait = TICK
	left -= 1
	get_tree().call_group("fx", "burst", en.global_position, Color(1.0, 0.55, 0.1), 5)
	en.take_damage(DAMAGE, en.last_hitter)
	if left <= 0: queue_free()
