extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for child in game.get_children():
		if child is CanvasLayer: child.hide()
	for i in 20:
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false)
	game.wheel.rotation.z = 0
	var at = game.wheel.global_position
	for index in game.COOKIE_NAMES.size():
		game.select_cookie_style(index)
		for side in [1,-1]:
			var front = game.wheel.global_basis.z.normalized()*side
			var sideways = game.wheel.global_basis.x.normalized()*(1.65 if index==2 else 0.45)
			game.camera.position = at+front*2.10+sideways+Vector3.UP*0.19
			game.camera.look_at(at,Vector3.UP)
			await RenderingServer.frame_post_draw
			var output = "res://../CheeseTools/cookie-%d-%d.png" % [index,side]
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(output))
	game.go_to_bench()
	game.select_cookie_style(0)
	for i in 120:
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false)
	var target=game.rider.position+Vector3.UP*0.4
	game.camera.position=target+Vector3(3.6,2.65,4.5)
	game.camera.look_at(target,Vector3.UP)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../CheeseTools/bench-pressure.png"))
	quit(0)
