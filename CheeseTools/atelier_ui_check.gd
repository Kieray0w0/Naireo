extends SceneTree
func _initialize(): call_deferred("check")
func click(p:Vector2):
	for down in [true,false]:
		var e=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		root.push_input(e,true);await process_frame
func press(g,label:String):
	for b in g.find_children('*','Button',true,false):
		if b.text==label and b.is_visible_in_tree():
			await click(b.get_global_rect().get_center());return true
	return false
func check():
	var g=load('res://Bakery.tscn').instantiate();root.add_child(g)
	for i in 15: await physics_frame
	if not await press(g,'奶利奥工坊') or not await press(g,'自制奶利奥'): quit(1);return
	if not g.atelier.view_active or g.parked_cookie==null or g.rider.position.distance_to(g.atelier.return_position())>.3: quit(7);return
	if not await press(g,'翻面') or not g.atelier.reversed_view: quit(2);return
	if not await press(g,'利 · 奶油') or g.atelier.editor.text!='利奶利奥': quit(3);return
	g.atelier.set_recipe('奶利利奥');await process_frame
	if not await press(g,'保存并使用') or g.cookie_style!=3 or g.cookie_skins[3].get_child_count()!=4: quit(4);return
	g.atelier.set_recipe('奶福奥');await process_frame
	if not g.atelier.use_recipe.disabled: quit(5);return
	if not await press(g,'奶利奥') or g.atelier.editor.text!='奶利奥': quit(6);return
	await press(g,'翻面');await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path('res://../CheeseTools/atelier-preview.png'))
	print('Workshop UI passed: ingredient buttons, flip, four-layer custom bake, invalid recipe, preset return.')
	if not await press(g,'返回桌边') or g.atelier.view_active or not g.nearby_cookie(): quit(8);return
	for key in [KEY_E,KEY_ESCAPE]:
		for down in [true,false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.pressed = down
			root.push_input(event,true)
			await process_frame
		if g.atelier.view_active!=(key==KEY_E): quit(10);return
	if root.get_camera_3d()!=g.camera or not g.nearby_cookie(): quit(11);return
	g.mount_cookie()
	if g.parked_cookie!=null: quit(9);return
	g.go_to_bench();g.set_physics_process(false)
	for i in 90:
		await physics_frame
		g.advance(1./60,Vector2.ZERO,false)
	for c in g.get_children():
		if c is CanvasLayer: c.hide()
	g.wheel.rotation.z=0
	var target=g.wheel.global_position
	for side in [1,-1]:
		var z=g.wheel.global_basis.z.normalized()*side
		g.camera.position=target+z*2.45+Vector3.UP*.22+g.wheel.global_basis.x.normalized()*.50
		g.camera.look_at(target,Vector3.UP); await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path('res://../CheeseTools/workshop-side-%d.png'%side))
	quit(0)
