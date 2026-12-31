extends SceneTree
func _initialize():
	call_deferred("capture")
func capture():
	change_scene_to_file("res://Bakery.tscn")
	for i in 24:
		await process_frame
	await RenderingServer.frame_post_draw
	var path = ProjectSettings.globalize_path("res://../CheeseTools/kitchen-preview.png")
	quit(root.get_texture().get_image().save_png(path))
