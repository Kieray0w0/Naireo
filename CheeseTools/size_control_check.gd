extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var g = load("res://Bakery.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	for i in 45:
		await physics_frame
		g.advance(1.0/60,Vector2.ZERO,false)
	for pair in [Vector2(50,200),Vector2(200,50)]:
		g.cookie_slider.value = pair.x
		g.mouse_slider.value = pair.y
		for i in 80:
			await physics_frame
			g.advance(1.0/60,Vector2.ZERO,false)
		print('Riding: ',g.wheel.scale, ' mouse ',g.mouse.scale,' note ',g.keyboard.pressed)
		if g.keyboard.pressed != 60 or abs(g.mouse.scale.y-1.25*pair.y/100)>0.02 or abs(g.rolling_shape.radius-0.8*pair.x/100)>0.001:
			quit(1)
			return
	g.reset_run()
	for i in 300:
		await physics_frame
		g.advance(1.0/60,Vector2.ZERO,false,1.0 if not g.fallen_cookie else 0.0)
	if not g.fallen_cookie:
		quit(2)
		return
	g.cookie_slider.value = 65
	g.mouse_slider.value = 135
	for i in 90:
		await physics_frame
		g.advance(1.0/60,Vector2.ZERO,false)
	print('Seated: radius ',g.fallen_shape.radius,' mouse ',g.mouse.scale.y)
	if abs(g.fallen_shape.radius-0.52)>0.001 or abs(g.mouse.scale.y-1.6875)>0.02:
		quit(3)
		return
	g.advance(1.0/60,Vector2.ZERO,true)
	for i in 75:
		await physics_frame
		g.advance(1.0/60,Vector2.ZERO,false)
	if g.fallen_cookie or abs(g.rider.position.y-0.52)>0.03:
		quit(4)
		return
	for b in g.find_children('*','Button',true,false):
		if b.text == '恢复默认大小': b.pressed.emit()
	g.advance(1.0/60,Vector2.ZERO,false)
	quit(0 if g.cookie_factor==1 and g.mouse_factor==1 else 5)
