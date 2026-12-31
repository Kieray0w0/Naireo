extends SceneTree
func _initialize():
	call_deferred("capture")
func capture():
	var game=load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	for i in 45: await physics_frame
	game.camera_yaw = -game.rider.rotation.y + PI/2 + 0.18; game.camera_yaw = atan2(game.rider.basis.x.x,game.rider.basis.x.z)+0.16
	game.camera_pitch = 0.14
	game.camera_zoom = 0.54
	game.update_camera(1)
	await RenderingServer.frame_post_draw
	var path = ProjectSettings.globalize_path("res://../CheeseTools/milk-mouse-preview.png")
	quit(root.get_texture().get_image().save_png(path))
