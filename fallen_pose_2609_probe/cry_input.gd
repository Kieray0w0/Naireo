extends SceneTree
func _initialize(): call_deferred("check")
func press(key: Key, down: bool):
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func check():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var rest: Transform3D = game.milk_mesh.transform
	var overlay: Material = game.milk_mesh.material_overlay
	press(KEY_E,true)
	for i in 360:
		await physics_frame
		game._physics_process(1./60)
		if game.fallen_cookie and game.seated_time>1.: break
	press(KEY_E,false)
	if not game.fallen_cookie or not game.fallen_expression._effects.visible: quit(1); return
	if game.milk_mesh.material_overlay == overlay or game.milk_mesh.transform.is_equal_approx(rest): quit(5); return
	var seat: Vector3 = game.fallen_cookie.position
	press(KEY_SPACE,true)
	game._physics_process(1./60)
	press(KEY_SPACE,false)
	for i in 65:
		await physics_frame
		game._physics_process(1./60)
	var drift := Vector2(seat.x-game.rider.position.x,seat.z-game.rider.position.z).length()
	if game.fallen_cookie or game.fallen_expression._effects.visible or drift>.15: quit(2); return
	if game.milk_mesh.material_overlay != overlay or not game.milk_mesh.transform.is_equal_approx(rest): quit(6); return
	for key in [&"FallClutch", &"FallWail", &"FallBlink", &"FallHeave"]:
		if absf(game.milk_mesh.get_blend_shape_value(game.pose_indices[key]))>.0001: quit(3); return
	press(KEY_SHIFT,true)
	press(KEY_W,true)
	var stride := 0.
	for i in 100:
		await physics_frame
		game._physics_process(1./60)
		stride = maxf(stride,game.run_weight)
	press(KEY_W,false)
	press(KEY_SHIFT,false)
	print("E fall, Space recovery drift=",drift,", W+Shift run weight=",stride)
	quit(0 if stride>.95 else 4)
