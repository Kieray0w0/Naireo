extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for direction in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2(1,1).normalized()]:
		game.reset_run()
		game.rider.position = Vector3(sign(direction.x)*56,1,sign(direction.y)*41)
		for i in range(120):
			await physics_frame
			game.advance(1.0/60,direction,i == 35)
			var p = game.rider.position
			if abs(p.x)>60 or abs(p.z)>45 or p.y<0 or game.falls:
				quit(1)
				return
		if game.rider.position.length() < 40:
			quit(2)
			return
	for i in range(400):
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false,1.0)
	if not game.fallen_cookie or game.seated_time < 3:
		quit(3)
		return
	for trial in range(2):
		if trial == 1:
			game.reset_run()
			for i in range(180):
				await physics_frame
				game.advance(1.0/60,Vector2.ZERO,false,1.0)
		var down = game.fallen_cookie.position
		game.advance(1.0/60,Vector2.ZERO,true)
		for i in range(35):
			await physics_frame
			game.advance(1.0/60,Vector2.ZERO,false)
		var up = game.rider.position
		print("Stand-up ",down," -> ",up)
		if Vector2(up.x-down.x,up.z-down.z).length() > 0.05 or game.fallen_cookie or not game.assembly.transform.is_equal_approx(Transform3D.IDENTITY):
			quit(4)
			return
		for i in range(30):
			await physics_frame
			game.advance(1.0/60,Vector2.LEFT,false)
		if game.rider.position.x > up.x-1:
			quit(5)
			return
	quit(0)