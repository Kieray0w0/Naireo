extends SceneTree
func _initialize():
	call_deferred("capture")
func capture():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.place_rider(Vector3(8,1.1,58))
	game.camera_yaw = 0.32
	game.camera_pitch = 0.16
	game.camera_zoom = 0.87
	game.update_camera(1)
	var folder = ProjectSettings.globalize_path("res://../CheeseTools/milk_run_frames")
	DirAccess.make_dir_recursive_absolute(folder)
	var last_phase = 0.0
	var starts: Array[int] = []
	for i in 182:
		await physics_frame
		game.advance(1.0/60,Vector2.RIGHT if i>=20 and i<155 else Vector2.ZERO,false)
		if i>55 and i<150 and game.step_phase < last_phase: starts.append(i)
		last_phase = game.step_phase
		if i>=8 and i%2==0:
			await RenderingServer.frame_post_draw
			var image = root.get_texture().get_image()
			image.resize(640,360,Image.INTERPOLATE_LANCZOS)
			image.save_png(folder+"/%03d.png" % i)
	print("Steady run cycle frames at 60 fps: ",starts)
	quit(0 if starts.size()>=3 and abs(starts[2]-starts[1]-25)<=1 else 1)
