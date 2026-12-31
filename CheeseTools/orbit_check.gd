extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.reset_run()
	for i in 5:
		await physics_frame
	var prev_yaw = game.camera_yaw
	var pos = game.rider.position
	var button = InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_RIGHT
	button.pressed = true
	Input.parse_input_event(button)
	await process_frame
	var drag = InputEventMouseMotion.new()
	drag.screen_relative = Vector2(393,75)
	drag.relative = drag.screen_relative
	Input.parse_input_event(drag)
	await physics_frame
	button.pressed = false
	Input.parse_input_event(button)
	var key = InputEventKey.new()
	key.keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	for i in 45:
		await physics_frame
	print("Yaw ", game.camera_yaw," pitch ",game.camera_pitch," rider ",game.rider.position)
	var travel = game.rider.position-pos
	quit(0 if abs(angle_difference(prev_yaw,game.camera_yaw)+PI/2)<0.05 and travel.x>1 and abs(travel.z)<0.1 and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE else 1)
