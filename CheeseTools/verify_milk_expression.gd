extends SceneTree
## godot --headless --script verify_milk_expression.gd -- model.glb FallenMousePose.gd output.json

func _initialize() -> void:
	call_deferred("check")

func check() -> void:
	var args := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(args[0], state) != OK:
		quit(1)
		return
	var actor := Node3D.new()
	root.add_child(actor)
	actor.add_child(doc.generate_scene(state))
	var mesh := MeshInstance3D.new()
	mesh.mesh = state.get_meshes()[0].mesh.get_mesh()
	actor.add_child(mesh)
	for player: AnimationPlayer in actor.find_children("*","AnimationPlayer",true,false):
		player.active = false
	for i in mesh.get_blend_shape_count():
		mesh.set_blend_shape_value(i,0)
	var expression = load(args[1]).new()
	expression.bind(actor,mesh)
	expression.begin()
	var sit := mesh.find_blend_shape_by_name(&"Sit")
	mesh.set_blend_shape_value(sit,1)
	expression.advance(.38,1)
	assert(expression._effects.visible and expression._geometry.get_surface_count() == 2)
	var capture := {"weights":{}, "surfaces":[], "drops":[]}
	for i in mesh.get_blend_shape_count():
		var weight := mesh.get_blend_shape_value(i)
		if weight > 0:
			capture.weights[str(mesh.mesh.get_blend_shape_name(i))] = weight
	assert(capture.weights.FallWail > .95 and capture.weights.FallClutch > .95)
	for i in expression._geometry.get_surface_count():
		var arrays: Array = expression._geometry.surface_get_arrays(i)
		var verts := []
		var colors := []
		for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			verts.append([p.x,p.y,p.z])
		for c: Color in arrays[Mesh.ARRAY_COLOR]:
			colors.append([c.r,c.g,c.b])
		capture.surfaces.append({"points":verts, "colors":colors})
	for drop: MeshInstance3D in expression._drops:
		if drop.visible:
			capture.drops.append([drop.position.x,drop.position.y,drop.position.z,
				drop.scale.x,drop.scale.y,drop.scale.z])
	expression.clear()
	mesh.set_blend_shape_value(sit,0)
	assert(not expression._effects.visible and expression._geometry.get_surface_count() == 0)
	for i in mesh.get_blend_shape_count():
		assert(mesh.get_blend_shape_value(i) == 0)
	var output := FileAccess.open(args[2],FileAccess.WRITE)
	assert(output != null)
	output.store_string(JSON.stringify(capture))
	print("PASS: seated sob with mouth and tears; all weights zero after clear")
	quit()
