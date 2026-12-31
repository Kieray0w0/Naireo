extends SceneTree
func _initialize(): call_deferred('check')
func click(node: Control):
	var p=node.get_global_rect().get_center()
	for down in [true,false]:
		var e=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		root.push_input(e,true);await process_frame
func press(g,label:String):
	for b in g.find_children('*','Button',true,false):
		if b.text==label and b.is_visible_in_tree():
			await click(b);return true
	return false
func check():
	var g=load('res://Bakery.tscn').instantiate();root.add_child(g)
	for i in 8: await physics_frame
	var a=g.atelier
	if not await press(g,'奶利奥工坊') or not await press(g,'自制奶利奥'): quit(1);return
	a.set_recipe('奥');await process_frame
	for flavor in [0,1]:
		a.first.select(flavor);a.first.item_selected.emit(flavor)
		if flavor==1:
			a.second.select(4);a.dual.button_pressed=true
		if not await press(g,'利 · 奶油'): quit(2);return
		for i in 4: await process_frame
	if not await press(g,'奶 · 奶娃饼干'): quit(3);return
	# Editing an existing layer must not recolor the other one.
	a.cream_layer.select(a.cream_layer.get_item_index(2));a.cream_layer.item_selected.emit(a.cream_layer.selected)
	a.first.select(1);a.first.item_selected.emit(1);a.dual.button_pressed=true;a.second.select(2);a.second.item_selected.emit(2)
	a.cream_layer.select(a.cream_layer.get_item_index(3));a.cream_layer.item_selected.emit(a.cream_layer.selected)
	a.dual.button_pressed=false;a.first.select(0);a.first.item_selected.emit(0)
	if a.recipe!='奶利利奥' or a.flavors[1]!=['草莓','薄荷'] or a.flavors[2]!=['原味']: print(a.recipe,a.flavors);quit(4);return
	for i in 40: await physics_frame
	if not await press(g,'保存并使用'): quit(5);return
	for i in 80: await physics_frame
	var preview=a.preview
	if g.custom_flavors!=[[],['草莓','薄荷'],['原味'],[]] or preview.get_child_count()!=4: quit(6);return
	var mesh= g.cookie_skins[3].get_child(1).find_children('*','MeshInstance3D',true,false)[0]
	if not mesh.get_active_material(0).get_shader_parameter('split'): quit(7);return
	var cfg=ConfigFile.new();cfg.load(g.RECIPE_FILE)
	if cfg.get_value('workshop','flavors')!=g.custom_flavors: quit(8);return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path('res://../CheeseTools/flavor-kitchen.png'))
	if not await press(g,'翻面'): quit(9);return
	await RenderingServer.frame_post_draw
	var min_y=INF
	for index in a.recipe.length():
		var n=preview.get_child(index);var extent=g.Stack.DEPTH[a.recipe[index]]/2
		min_y=min(min_y,n.to_global(Vector3(0,0,extent)).y,n.to_global(Vector3(0,0,-extent)).y)
	print('Game and save: ',g.custom_recipe,' ',g.custom_flavors,' flipped bottom Y ',min_y)
	if abs(min_y-a.stage.to_global(Vector3.UP*a.stage.PLATE_TOP).y)>=.01: quit(10);return
	g.queue_free();await process_frame;await process_frame
	var again=load("res://Bakery.tscn").instantiate();root.add_child(again)
	again.select_cookie_style(3)
	if again.custom_flavors!=[[],["草莓","薄荷"],["原味"],[]] or again.atelier.flavors!=again.custom_flavors: quit(11);return
	print("Recipe reload, layer order and per-layer flavors verified. Window title: ",again.get_window().title)
	quit(0 if again.get_window().title=="奶鼠滚奶利奥" else 12)
