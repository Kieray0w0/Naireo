extends SceneTree
func _initialize():
	call_deferred("check")
func click_at(p: Vector2):
	for down in [true,false]:
		var e = InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e,true)
		await process_frame
func check():
	var g = load("res://Bakery.tscn").instantiate()
	root.add_child(g)
	for i in 10: await process_frame
	for b in g.find_children('*','Button',true,false):
		if b.text == '奶利奥工坊': await click_at(b.get_global_rect().get_center())
	if not g.cookie_slider.is_visible_in_tree():
		quit(1)
		return
	for slider in [g.cookie_slider,g.mouse_slider]:
		var rect = slider.get_global_rect()
		if not root.get_visible_rect().encloses(rect):
			quit(2)
			return
		await click_at(rect.position+rect.size*Vector2(0.8,0.5))
	for i in 5: await physics_frame
	print('UI click: ',g.cookie_factor,' / ',g.mouse_factor)
	quit(0 if g.cookie_factor>1.4 and g.mouse_factor>1.4 else 3)
