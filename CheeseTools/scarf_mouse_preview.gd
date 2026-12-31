extends SceneTree
func _initialize():
	call_deferred("capture")
func capture():
	var game=load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	for i in 45: await physics_frame
	game.camera_yaw -= 0.68
	game.camera_pitch = 0.21
	game.camera_zoom = 0.60
	game.update_camera(1)
	await RenderingServer.frame_post_draw
	var path = ProjectSettings.globalize_path("res://../CheeseTools/scarf-mouse-preview.png")
	quit(root.get_texture().get_image().save_png(path))
