extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for i in range(100):
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false,1.0 if i < 14 else 0.0)
	if game.falls or abs(game.lean) > 0.08:
		quit(1)
		return
	var flattest = 0.0
	var sitting_frames = 0
	for i in range(960):
		await physics_frame
		var dir = Vector2.ZERO
		game.advance(1.0/60,dir,false,1.0 if game.falls == 0 else 0.0)
		if game.fallen_cookie:
			if game.seated_time > 0.4 and game.mouse.global_position.y > game.fallen_cookie.position.y + 0.26 and game.mouse_parts[0].rotation.z > 0.9:
				sitting_frames += 1
			flattest = max(flattest,abs(game.fallen_cookie.basis.z.y))
	var stayed_down = game.fallen_cookie != null and game.seated_time > 14
	game.advance(1.0/60,Vector2.ZERO,true)
	print("Sitting frames: ",sitting_frames," Falls: ", game.falls, " maximum vertical component of cookie axle: ",flattest," respawn distance: ",game.rider.position.distance_to(game.START))
	quit(0 if stayed_down and sitting_frames > 800 and game.mouse.get_parent() == game.assembly and flattest > 0.95 and game.falls == 1 and not game.fallen_cookie and game.rider.position.distance_to(game.START) < 0.5 else 1)



