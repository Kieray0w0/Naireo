extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var kb = game.keyboard
	for i in 25:
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false)
	if kb.pressed != 60 or kb.keys.size() != 88:
		print("Initial note: ",kb.pressed)
		quit(1)
		return
	var heard = {}
	var across = game.piano.global_basis.x.normalized()
	for i in 140:
		await physics_frame
		game.advance(1.0/60,Vector2(across.x,across.z),false)
		if kb.pressed >= 0: heard[kb.pressed] = true
	print("Rolled over notes ",heard.keys())
	if heard.size()<5:
		quit(2)
		return
	for midi in range(21,109):
		var key = kb.keys[midi]
		var at = key.global_position
		if midi%12 not in [1,3,6,8,10]:
			at += game.piano.global_basis.z.normalized()*3.4
		at.y += game.RADIUS+1.4
		game.place_rider(at)
		for i in 48:
			await physics_frame
			game.advance(1.0/60,Vector2.ZERO,false)
		if kb.pressed != midi or key.rotation.x < 0.028 or not kb.voices[(kb.next_voice+7)%8].playing:
			print("Failed note ",midi," got ",kb.pressed," pos ",game.rider.position)
			quit(3)
			return
	game.reset_run()
	game.place_rider(game.lift.position+Vector3.UP*1.1)
	for i in 450:
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false)
	print("88 notes OK, lift ",game.lift.position.y," rider ",game.rider.position.y)
	quit(0 if game.rider.position.y > 52.4 else 4)
