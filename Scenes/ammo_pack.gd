extends Area2D

func _process(delta):
	var player = get_parent().get_node_or_null("Player")
	if player and global_position.distance_to(player.global_position) < 60.0:
		modulate = Color(1.8, 1.8, 0.6) # Яскраво підсвічується, коли можна натиснути E!
	else:
		modulate = Color(1.0, 1.0, 1.0)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			var player = get_parent().get_node_or_null("Player")
			if player and global_position.distance_to(player.global_position) < 60.0:
				if player.reserve_ammo < player.MAX_RESERVE:
					player.reserve_ammo = min(player.reserve_ammo + 15, player.MAX_RESERVE)
					queue_free()
