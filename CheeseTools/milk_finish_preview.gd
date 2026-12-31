extends SceneTree
func _initialize():
	call_deferred("capture")
func capture():
	var g = load("res://Bakery.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	for child in g.get_children():
		if child is CanvasLayer: child.hide()
	var table: Node3D
	for child in g.get_children():
		if child is StaticBody3D and child.position.x==42: table=child
	g.place_rider(table.to_global(Vector3(1.4,6.0,1.6)),-PI/2)
	for i in 30:
		await physics_frame
		g.advance(1.0/60,Vector2.ZERO,false)
	var target = g.rider.position+Vector3.UP*1.31
	for shot in [["milk-front",Vector3(0,0.07,4.4)],["milk-table",Vector3(3.0,1.62,4.1)],["milk-profile",Vector3(4.6,0.25,0.3)]]:
		g.camera.position=target+shot[1]
		g.camera.look_at(target,Vector3.UP)
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image()
		im.save_png(ProjectSettings.globalize_path("res://../CheeseTools/"+shot[0]+".png"))
	quit()
