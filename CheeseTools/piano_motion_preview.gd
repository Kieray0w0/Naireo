extends SceneTree
func _initialize():
	call_deferred("capture")
func capture():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var folder = ProjectSettings.globalize_path("res://../CheeseTools/motion_frames")
	DirAccess.make_dir_recursive_absolute(folder)
	var right = game.piano.global_basis.x.normalized()
	for i in 200:
		await physics_frame
		game.advance(1.0/60,Vector2(right.x,right.z) if i>28 and i<147 else Vector2.ZERO,i==65)
		if i>=15 and i%3==0:
			await RenderingServer.frame_post_draw
			var image = root.get_texture().get_image()
			image.resize(640,360,Image.INTERPOLATE_LANCZOS)
			image.save_png(folder+"/%03d.png" % i)
	quit()
