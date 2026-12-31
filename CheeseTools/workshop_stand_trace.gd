extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for i in 70:
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false)
	var held_db = game.keyboard.last_voice.volume_db
	var tallest = 0.0
	var lowest = 1.0
	var ear_motion = 0.0
	for i in 170:
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,i == 0)
		tallest = max(tallest,game.stretch)
		lowest = min(lowest,game.stretch)
		ear_motion = max(ear_motion,max(game.milk_mesh.get_blend_shape_value(game.pose_indices[&"EarBack"]),game.milk_mesh.get_blend_shape_value(game.pose_indices[&"EarForward"])))
	var key = game.keyboard.keys[60]
	print("Jump stretch ",tallest," landing squash ",lowest," ear follow-through ",ear_motion," strike dB ",game.keyboard.last_voice.volume_db," original dB ",held_db)
	var ok = tallest>0.17 and lowest < -0.19 and ear_motion>0.1 and game.keyboard.last_voice.volume_db>held_db+2 and key.rotation.x>0.028
	for i in 360:
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false,1.0 if not game.fallen_cookie else 0.0)
	if not game.fallen_cookie:
		quit(1)
		return
	var seat = game.fallen_cookie.position
	game.advance(1.0/60,Vector2.ZERO,true)
	for i in 65:
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false)
	print("Seat ",seat," up ",game.rider.position," delta speed ",game.roll_velocity," floor ",game.rider.get_floor_normal())
	var drift = Vector2(seat.x-game.rider.position.x,seat.z-game.rider.position.z).length()
	print("Stand-up drift ",drift," final stretch ",game.stretch)
	quit(0 if ok and drift < 0.15 and abs(game.stretch)<0.02 else 1)
