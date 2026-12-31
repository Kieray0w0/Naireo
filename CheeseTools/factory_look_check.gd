extends SceneTree
func _initialize():call_deferred("capture")
func capture():
	var g=load("res://Bakery.tscn").instantiate();root.add_child(g)
	g.go_to_factory();g.set_physics_process(false)
	for i in 24: await physics_frame
	for child in g.get_children():
		if child is CanvasLayer: child.hide()
	g.camera.position=Vector3(122,17.4,36)
	g.camera.look_at(Vector3(137,2.5,1.7),Vector3.UP)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path('res://../CheeseTools/factory-ingame.png'))
	quit()
