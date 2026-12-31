extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var phase = 0
	var first = false
	var second = false
	for i in range(1800):
		await physics_frame
		var p = game.rider.position
		if phase == 0 and p.x > 13.4:
			phase = 1
		if phase == 1 and p.z < -7.2:
			phase = 2
		var dir = Vector2.UP if phase == 1 else Vector2.RIGHT
		if phase == 0 and p.x > 11.5:
			dir *= 0.4
		if phase == 1 and p.z < -5.5:
			dir *= 0.4
		var hop = false
		if phase == 2 and p.x > 19.3 and not first:
			first = true
			hop = true
		if game.falls == 1 and p.x > 33.3 and not second:
			second = true
			hop = true
		game.advance(1.0/60,dir,hop)
		if game.won:
			print("Finish ",game.rider.position," falls ",game.falls," checkpoint ",game.respawn)
			var ok = second and game.falls == 1 and phase == 2
			game.reset_run()
			quit(0 if ok and game.rider.position == game.START else 1)
			return
	print("Failed ",game.rider.position," phase ",phase," falls ",game.falls)
	quit(1)

