extends SceneTree
## Run with --path CheeseRun --script <this file> -- <output.png>.

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(320, 320)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_4X
	root.add_child(viewport)
	var actor := Node3D.new()
	viewport.add_child(actor)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file("res://models/MilkMouse.glb", state) != OK:
		quit(1)
		return
	var model := doc.generate_scene(state)
	actor.add_child(model)
	for player: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		player.active = false
	var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.transform = Transform3D.IDENTITY
	var pose := preload("res://FallenMousePose.gd").new()
	pose.bind(actor, mesh)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	viewport.add_child(camera)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#434854")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.7
	camera.environment = env
	var light := DirectionalLight3D.new()
	viewport.add_child(light)
	light.position = Vector3(3, 4, 2)
	light.look_at(Vector3.ZERO)
	var sheet := Image.create_empty(5 * 320, 3 * 320, false, Image.FORMAT_RGB8)
	# Columns exercise closed, onset, partial Sit, full sob and a scaled copy.
	for column in 5:
		var sit: float = [1.0, 1.0, 0.5, 1.0, 1.0][column]
		var elapsed: float = [0.0, 0.054, 0.39, 0.39, 0.39][column]
		var factor := 0.55 if column == 4 else 1.0
		actor.scale = Vector3.ONE * factor
		mesh.set_blend_shape_value(mesh.find_blend_shape_by_name("Sit"), sit)
		pose.begin()
		pose.advance(elapsed, sit)
		# Even the first worried reference frame has a slightly open mouth.
		if mesh.material_overlay == null:
			push_error("Unexpected mouth visibility in preview column %d" % column)
			quit(2)
			return
		for row in 3:
			var angle := deg_to_rad(float([0, 70, 90][row]))
			# Frame the face identically at both model scales.
			var center := Vector3(.32, 1.11 - .32 * sit, 0) * factor
			camera.size = .87 * factor
			camera.position = center + Vector3(cos(angle), 0, sin(angle)) * 3
			camera.look_at(center)
			await RenderingServer.frame_post_draw
			var tile := viewport.get_texture().get_image()
			tile.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(tile, Rect2i(0, 0, 320, 320), Vector2i(column, row) * 320)
	pose.clear()
	if mesh.material_overlay != null:
		push_error("Mouth still active after clearing the fallen pose")
		quit(3)
		return
	quit(sheet.save_png(OS.get_cmdline_user_args()[0]))
