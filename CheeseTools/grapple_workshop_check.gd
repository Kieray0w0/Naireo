extends SceneTree
func _initialize(): call_deferred("check")
func key(k: Key,down: bool):
	var e=InputEventKey.new();e.keycode=k;e.pressed=down
	Input.parse_input_event(e);Input.flush_buffered_events()
func ticks(n: int):
	for i in n: await physics_frame
func check():
	var g=load("res://Bakery.tscn").instantiate();root.add_child(g)
	await ticks(20)
	g.place_rider(Vector3(25,1,58),0.0)
	await ticks(20)
	g.camera_yaw = PI/2
	var origin = g.rider.position
	key(KEY_T,true);key(KEY_T,false)
	await ticks(15)
	print('Tap mode ',g.grapple.mode,' anchor ',g.grapple.anchor,' origin ',origin)
	if g.grapple.mode!=g.grapple.Mode.PULL or g.grapple.anchor.x<origin.x+7 or abs(g.grapple.anchor.z-origin.z)>.1: quit(1);return
	await ticks(40)
	if g.rider.position.y<origin.y+6 or g.grapple.mode!=g.grapple.Mode.IDLE: quit(2);return
	g.place_rider(g.cushion.global_position+Vector3(-10,-27.6,0),0.0)
	await ticks(30)
	key(KEY_T,true)
	key(KEY_E,true);key(KEY_D,true)
	await ticks(28);key(KEY_D,false)
	await ticks(62);key(KEY_E,false)
	print('Held anchor ',g.grapple.anchor,' bench ',g.cushion.position,' top target ',g.grapple.landed_target,' via lip ',g.grapple.use_waypoint)
	if not g.grapple.landed_target or not g.grapple.use_waypoint or g.grapple.aim_side<1: quit(3);return
	key(KEY_T,false)
	await ticks(225)
	print('Bench landing height ',g.rider.position.y,' grounded ',g.rider.is_on_floor())
	if not g.rider.is_on_floor() or abs(g.rider.position.y-g.cushion.position.y)>1.2 or g.grapple.mode!=g.grapple.Mode.IDLE: quit(4);return
	# Face the floor from a high position, then reset during an active shot.
	key(KEY_T,true);key(KEY_T,false);await ticks(4)
	g.reset_run();await ticks(10)
	if g.grapple.visible or g.grapple.mode!=g.grapple.Mode.IDLE: quit(5);return
	var skin=g.cookie_skins[0]
	if skin.get_child_count()!=3 or skin.get_child(0).position.z<=0 or skin.get_child(2).basis.z.z>-.99: quit(6);return
	g.save_recipe('奶利利奥奶')
	var half=(.229*2+.19*2+.231)*.5
	if g.cookie_style!=3 or g.cookie_skins[3].get_child_count()!=5 or abs(g.cookie_half_depth-half)>.0001: quit(7);return
	g.select_cookie_style(1);g.select_cookie_style(3)
	var saved=ConfigFile.new();saved.load(g.RECIPE_FILE)
	if saved.get_value('workshop','recipe')!='奶利利奥奶': quit(8);return
	g.save_recipe('利');await ticks(10)
	print('Single filling radius ',g.rolling_shape.radius,' depth ',g.cookie_half_depth)
	if abs(g.rolling_shape.radius-.755)>.001 or abs(g.cookie_half_depth-.095)>.001: quit(9);return
	quit(0)
