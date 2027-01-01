extends Node2D
# Тіло вбитого: падає від гравця, лежить у калюжі крові й згодом зникає.
# Малюнок бере в самого ворога, тож нічого нового не запікає і не гальмує

const MAX = 24
const REST = 14.0 # с, скільки лежить

var blots = []
var pool = 0.0 # калюжа розтікається
var drawn = -1.0

static func add(world: Node, look: Node2D, parts: Dictionary, pos: Vector2, away: float, is_dog: bool, size: float):
	var old = world.get_tree().get_nodes_in_group("corpses").filter(func(c): return not c.is_queued_for_deletion())
	for c in old.slice(0, maxi(0, old.size() - MAX + 1)): c.queue_free()
	var c = new()
	c.add_to_group("corpses")
	c.process_mode = Node.PROCESS_MODE_PAUSABLE
	c.position = pos + Vector2(0, 14)
	c.z_index = 1
	for i in range(5): c.blots.append([Vector2(randf_range(-24, 24), randf_range(-3, 13)) * size, randf_range(11.0, 19.0) * size])
	look.z_index = 1
	look.position = Vector2(0, -14)
	for id in ["gun", "shield", "shadow"]: if parts.has(id): parts[id].visible = false
	for id in parts: parts[id].modulate = Color(0.72, 0.68, 0.7)
	c.add_child(look)
	world.add_child.call_deferred(c)
	c.ready.connect(func():
		var t = c.create_tween()
		if is_dog: t.tween_property(look, "scale:y", -0.9, 0.22)
		else: t.tween_property(look, "rotation", away * PI * 0.5, 0.26).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.parallel().tween_property(look, "position", Vector2(-away * 4.0, 0), 0.26)
		t.tween_property(c, "pool", 1.0, 0.9)
		t.tween_interval(REST)
		t.tween_property(c, "modulate:a", 0.0, 1.5)
		t.tween_callback(c.queue_free))

func _process(_delta):
	if pool == drawn: return
	drawn = pool
	queue_redraw()

func _draw():
	if pool <= 0.0: return
	for b in blots:
		draw_set_transform(b[0], 0.0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, b[1] * pool, Color(0.5, 0.02, 0.06, 0.5))
	draw_set_transform(Vector2.ZERO)
