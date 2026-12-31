extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var piano: StaticBody3D
	for child in game.get_children():
		if child is StaticBody3D and child.collision_layer == 2 and child.position.x > 0:
			piano = child
	var ahead = -piano.basis.z.normalized()
	var forward = Vector2(ahead.x,ahead.z)
	game.rider.position = piano.to_global(Vector3(0,0.5,8.8))
	for frame in 20:
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false)
	for stage in [[7.8,5.1,2.29],[4.95,3.25,4.16]]:
		var jumped = false
		var landed = false
		for frame in 240:
			await physics_frame
			var local = piano.to_local(game.rider.position)
			var hop = not jumped and local.z < stage[0]
			jumped = jumped or hop
			var moving = forward if local.z > stage[1] else Vector2.ZERO
			game.advance(1.0/60,moving,hop)
			if jumped and game.rider.is_on_floor() and local.y > stage[2]+0.39:
				landed = true
				print("Landed at ",piano.to_local(game.rider.position))
				break
		if not landed:
			print("Missed stage ",stage," at ",piano.to_local(game.rider.position))
			quit(1)
			return
	for i in 45:
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false)
	var on_keys = piano.to_local(game.rider.position)
	print('Keys at rest: ',on_keys)
	quit(0 if game.rider.is_on_floor() and on_keys.z > 2.35 and on_keys.z < 3.15 and abs(on_keys.y - 4.605) < 0.03 else 2)
