extends SceneTree
func _initialize(): call_deferred("check")
func click(p: Vector2):
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=p; e.global_position=p; e.button_index=MOUSE_BUTTON_LEFT; e.pressed=down
		root.push_input(e,true)
		await process_frame
func select_item(g, index):
	for b in g.find_children('*','Button',true,false):
		if b.text == g.COOKIE_NAMES[index]:
			await click(b.get_global_rect().get_center())
			for i in g.cookie_skins.size():
				if g.cookie_skins[i].visible != (i == index): return false
			return b.button_pressed and g.cookie_style==index
	return false
func check():
	var g=load("res://Bakery.tscn").instantiate();root.add_child(g)
	for i in 12: await physics_frame
	if not g.cookie_skins[0].visible or g.cookie_skins[1].visible: quit(1);return
	for b in g.find_children('*','Button',true,false):
		if b.text == '奶利奥工坊': await click(b.get_global_rect().get_center())
	g.cookie_slider.value=150
	if not await select_item(g,1): quit(2);return
	g.reset_run()
	g.set_physics_process(false)
	for i in 250:
		await physics_frame
		g.advance(1.0/60,Vector2.ZERO,false,1.0 if not g.fallen_cookie else 0.0)
	if not g.fallen_cookie or not g.cookie_skins[1].visible: quit(3);return
	if not await select_item(g,2): quit(6);return
	if abs(g.fallen_shape.height-1.222*1.5)>0.001: quit(7);return
	if not await select_item(g,0): quit(4);return
	g.advance(1.0/60,Vector2.ZERO,true)
	for i in 60:
		await physics_frame
		g.advance(1.0/60,Vector2.ZERO,false)
	print('All three styles switch; four-layer cookie changes collision thickness and seated recovery preserves 150% scale.')
	quit(0 if not g.fallen_cookie and is_equal_approx(g.wheel.scale.x,1.5) else 5)
