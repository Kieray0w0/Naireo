extends SceneTree
## godot --path CheeseRun --script <this file> -- <output directory>

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var output := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var targets := [0, 4, 10]
	for tick in 360:
		await physics_frame
		game.advance(1.0/60, Vector2.ZERO, false, 1.0 if tick > 15 and not game.fallen_cookie else 0.0)
		if not game.fallen_cookie or game.seated_time < .05:
			continue
		var pose = game.fallen_expression
		if pose._frame != targets.front():
			continue
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.save_png(output.path_join("game-%02d.png" % pose._frame)) != OK:
			quit(1)
			return
		print("game frame ", pose._frame, " seated ", game.seated_time, " camera local ", game.mouse.to_local(game.camera.global_position))
		print("lip ", pose._mouth.get_shader_parameter("lip"), " span ",pose._mouth.get_shader_parameter("half_span"))
		targets.pop_front()
		if targets.is_empty():
			quit()
			return
	push_error("Game did not reach all requested sob frames")
	quit(2)
