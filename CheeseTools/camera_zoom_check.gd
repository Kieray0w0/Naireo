extends SceneTree
func _initialize():
	call_deferred("check")
func scroll(button: MouseButton, times: int):
	for i in times:
		var e := InputEventMouseButton.new()
		e.position = root.get_visible_rect().size/2
		e.global_position = e.position
		e.button_index = button
		e.pressed = true
		root.push_input(e,true)
func settle():
	for i in 65: await physics_frame
func check():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	await settle()
	var start = game.camera.position.distance_to(game.camera_focus)
	scroll(MOUSE_BUTTON_WHEEL_UP,12)
	await settle()
	var near_dist = game.camera.position.distance_to(game.camera_focus)
	scroll(MOUSE_BUTTON_WHEEL_DOWN,36)
	await settle()
	var far_dist = game.camera.position.distance_to(game.camera_focus)
	var key := InputEventKey.new()
	key.keycode = KEY_EQUAL
	key.pressed = true
	root.push_input(key,true)
	await settle()
	var after_key = game.camera.position.distance_to(game.camera_focus)
	var left = game.keyboard.keys[21].global_position
	var right = game.keyboard.keys[108].global_position
	print("Measured near/default/far/after +: ",near_dist," / ",start," / ",far_dist," / ",after_key)
	print("Keyboard endpoints on screen at max zoom out: ")
	scroll(MOUSE_BUTTON_WHEEL_DOWN,2)
	await settle()
	var all_visible = root.get_visible_rect().has_point(game.camera.unproject_position(left)) and root.get_visible_rect().has_point(game.camera.unproject_position(right))
	print(all_visible)
	quit(0 if near_dist<start*0.4 and far_dist>start*5 and after_key<far_dist-2 and all_visible and game.cookie_factor==1 and game.mouse_factor==1 else 1)
