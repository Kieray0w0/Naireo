extends SceneTree
const Pose = preload("res://FallenMousePose.gd")
func _initialize():
	call_deferred("check")
func check():
	for path in OS.get_cmdline_user_args():
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		assert(doc.append_from_file(path, state) == OK)
		var actor := Node3D.new()
		root.add_child(actor)
		var model := doc.generate_scene(state)
		actor.add_child(model)
		var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
		var p = Pose.new()
		p.bind(actor, mesh)
		var rest := actor.transform
		for fps in [30, 60, 120]:
			p.begin()
			p.advance(1,0)
			assert(not p._effects.visible and p._elapsed == 0)
			for i in fps*3:
				p.advance(1.0/fps,1)
			assert(p._effects.visible and p._geometry.get_surface_count()==1 and p._frame >= 6)
			assert(actor.transform == rest)
			for key in [&"FallClutch", &"FallWail"]:
				if p._indices.has(key): assert(mesh.get_blend_shape_value(p._indices[key]) > .8)
			assert(mesh.get_blend_shape_value(p._indices[&"FallBlink"]) == 1)
			p.clear()
			assert(not p._effects.visible and p._geometry.get_surface_count()==0)
			for key in [&"FallClutch", &"FallWail", &"FallBlink", &"FallHeave"]:
				if p._indices.has(key): assert(mesh.get_blend_shape_value(p._indices[key]) == 0)
		print("PASS ", path, " shapes=", mesh.get_blend_shape_count())
		actor.free()
	quit()
