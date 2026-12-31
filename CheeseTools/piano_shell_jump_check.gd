extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var g = load("res://Bakery.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await physics_frame
	var piano = g.piano
	var space = g.get_world_3d().direct_space_state
	var cases = [[Vector3(0,4.70,2.0),Vector3(0,4.70,1.30)], [Vector3(3.7,4.26,2.3),Vector3(4.4,4.26,2.3)], [Vector3(4.6,3.75,-1.5),Vector3(1.7,3.75,-1.5)], [Vector3(-2,3.75,-7.5),Vector3(-2,3.75,-6.7)], [Vector3(0,5.54,1.1),Vector3(0,5.54,0.2)], [Vector3(0,9,0),Vector3(0,6,0)]]
	for path in cases:
		var a = piano.to_global(path[0]); var b = piano.to_global(path[1])
		for reverse in [false,true]:
			var ray = PhysicsRayQueryParameters3D.create(b if reverse else a,a if reverse else b,2)
			var hit = space.intersect_ray(ray)
			if hit.is_empty() or hit.collider != piano:
				print('Missing piano collision ',path, ' reverse ',reverse); quit(1); return
	g.place_rider(piano.to_global(Vector3(0,4.24,2.1)))
	var toward = -piano.global_basis.z.normalized()
	for i in 180:
		await physics_frame
		g.advance(1.0/60,Vector2(toward.x,toward.z),false)
	var stop = piano.to_local(g.rider.position)
	print('Stopped facing fallboard: ',stop)
	if stop.z < 1.64 or stop.z>1.8: quit(2);return
	g.camera_yaw = -PI/2; g.camera_pitch = 0.04
	g.update_camera(1)
	var cam = piano.to_local(g.camera.position)
	print('Camera on player side: ',cam)
	if cam.z <= 1.63: quit(3);return
	g.reset_run()
	for i in 40:
		await physics_frame
		g.advance(1.0/60,Vector2.ZERO,false)
	for n in 4:
		await physics_frame
		var previous = g.rider.velocity.y
		g.advance(1.0/60,Vector2.ZERO,true)
		print('Press ',n+1,' speed ',g.rider.velocity.y,' left ',g.jumps_left)
		if (n<3 and g.rider.velocity.y<13.5) or (n==3 and g.rider.velocity.y>=previous): quit(4);return
		for i in 18:
			await physics_frame
			g.advance(1.0/60,Vector2.ZERO,false)
	for i in 230:
		await physics_frame
		g.advance(1.0/60,Vector2.ZERO,false)
	quit(0 if g.rider.is_on_floor() and g.jumps_left == 3 else 5)
