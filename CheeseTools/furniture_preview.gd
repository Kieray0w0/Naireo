extends SceneTree
func _initialize(): call_deferred("capture")
func capture():
	var game = load("res://Bakery.tscn").instantiate();root.add_child(game)
	game.set_physics_process(false)
	for layer in game.get_children():
		if layer is CanvasLayer: layer.hide()
	for i in 8: await process_frame
	game.camera.position=Vector3(78,93,102)
	game.camera.look_at(Vector3(4,53,-50),Vector3.UP)
	await RenderingServer.frame_post_draw
	quit(root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../CheeseTools/furniture-scale.png")))
