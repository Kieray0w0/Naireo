extends SceneTree
func _initialize(): call_deferred("check")
func check():
	var g=load("res://Bakery.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	var bench=g.cushion
	var point=Vector3(6.25,0,-2.5)
	var world=bench.to_global(point)
	for i in 3: await physics_frame
	var original=height_at(g,world)
	g.place_rider(world+Vector3.UP*(g.radius+0.04))
	for i in 150:
		await physics_frame
		g.advance(1./60,Vector2.ZERO,false)
	var depressed=height_at(g,world)
	var far_height=height_at(g,bench.to_global(-point))
	print('Bench original ',original,' contact ',depressed,' far ',far_height,' rider base ',g.rider.position.y-g.radius,' visual delta ',bench.surface_y(point))
	if original-depressed<0.45 or abs(original-far_height)>0.02 or abs(depressed-g.rider.position.y+g.radius)>0.10 or abs(depressed-(bench.position.y+bench.surface_y(point)))>0.02: quit(1);return
	g.reset_run()
	for i in 125:
		await physics_frame
		g.advance(1./60,Vector2.ZERO,false)
	if abs(height_at(g,world)-original)>.015: quit(2);return
	for i in 20: await physics_frame
	g.set_physics_process(true)
	g.camera_yaw=PI*.7
	var start=g.rider.position
	key(KEY_W,true)
	for i in 70: await physics_frame
	var travel=g.rider.position-start
	print('W travel after orbit ',travel,' yaw ',g.drive_yaw,' gait ',g.walk_weight,' / ',g.run_weight)
	if travel.x<1.8 or abs(travel.z)>.05 or g.walk_weight<.90 or g.run_weight>.001: quit(3);return
	key(KEY_SHIFT,true)
	for i in 65: await physics_frame
	print('Shift velocity ',g.roll_velocity,' gait ',g.walk_weight,' / ',g.run_weight)
	if g.roll_velocity.length()<6.5 or g.run_weight<.95: quit(4);return
	key(KEY_SHIFT,false)
	for i in 50: await physics_frame
	if g.walk_weight<.95 or g.roll_velocity.length()>2.3: quit(5);return
	key(KEY_W,false)
	key(KEY_D,true)
	for i in 35: await physics_frame
	key(KEY_D,false)
	for i in 3: await physics_frame
	var yaw=g.drive_yaw
	if abs(yaw)<1: quit(6);return
	g.camera_yaw+=1.2
	key(KEY_W,true)
	for i in 45: await physics_frame
	var alignment=g.roll_velocity.normalized().dot(Vector2(cos(yaw),-sin(yaw)))
	print('Turned forward alignment ',alignment,', bench recovered ',height_at(g,world))
	quit(0 if alignment>.999 else 7)
func height_at(g,world:Vector3)->float:
	var hit=g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(world+Vector3.UP*1.5,world-Vector3.UP*1.5,2))
	return hit.position.y if not hit.is_empty() else -999
func key(k:Key,down:bool):
	var e=InputEventKey.new();e.keycode=k;e.pressed=down;Input.parse_input_event(e);Input.flush_buffered_events()
