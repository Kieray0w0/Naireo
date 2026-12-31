extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var g = load("res://Bakery.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await physics_frame
	var p = g.piano
	var space = g.get_world_3d().direct_space_state
	for x in [-1.49,-0.72,0.0,0.72,1.49]:
		for y in [4.79,5.50,6.23]:
			var plane_z = .823-(y-5.50)*tan(.17)
			var a = p.to_global(Vector3(x,y,plane_z+.24)); var b = p.to_global(Vector3(x,y,plane_z-.17))
			var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,2))
			if hit.is_empty() or abs(p.to_local(hit.position).z-plane_z)>.083:
				print('Page missing ',x,' ',y,' ',hit);quit(1);return
			var h = KinematicCollision3D.new()
			var start = g.rider.global_transform; start.origin = a
			if not g.rider.test_move(start,b-a,h) or h.get_collider()!=p:
				quit(2);return
	var low = p.to_global(Vector3(0.77,4.58,1.27))
	var toward = -p.global_basis.z.normalized()*5
	var probe = KinematicCollision3D.new()
	var tr = g.rider.global_transform; tr.origin = low
	if not g.rider.test_move(tr,toward,probe) or probe.get_collider()!=p:
		quit(3);return
	print('Both page faces and central spine block rider across 15 sampled positions; lower body approach blocked.')
	quit(0)
