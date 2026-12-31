extends SceneTree
func _initialize(): call_deferred("check")
func ticks(n: int):
	for i in n: await physics_frame
func key(k:Key,down:bool):
	var e=InputEventKey.new();e.keycode=k;e.pressed=down;Input.parse_input_event(e);Input.flush_buffered_events()
func check():
	var g=load("res://Bakery.tscn").instantiate();root.add_child(g);await ticks(15)
	g.place_rider(Vector3(102,1.05,18),0)
	g.speed_slider.value=50;key(KEY_W,true);await ticks(120)
	var slow=g.roll_velocity.length()
	g.speed_slider.value=300;await ticks(130)
	var fast=g.roll_velocity.length()
	print('Door entry ',g.rider.position,' walking 50/300% ',slow,' / ',fast)
	if not g.rider.is_on_floor() or g.rider.position.x<114 or abs(slow-1.1)>.05 or abs(fast-6.6)>.05: quit(1);return
	key(KEY_SHIFT,true);await ticks(100)
	if abs(g.roll_velocity.length()-19.8)>.2 or g.run_weight<.95: quit(2);return
	key(KEY_W,false);key(KEY_SHIFT,false);key(KEY_G,true);key(KEY_G,false);await ticks(20)
	if g.rider.position.distance_to(g.factory.SAFE_SPAWN)>.6 or not '工厂' in g.hud.text: quit(3);return
	g.speed_slider.value=100
	g.place_rider(g.factory.BELT_TEST_POINT+Vector3.UP*(g.radius+.04),0)
	await ticks(30)
	var start=g.rider.position
	await ticks(90)
	var belt=g.rider.position-start
	print('Carried with no input ',belt,' gait weights ',g.run_weight,' ',g.walk_weight)
	if belt.x<2.4 or not g.rider.is_on_floor():quit(4);return
	key(KEY_E,true);await ticks(130);key(KEY_E,false)
	if not g.fallen_cookie: quit(5);return
	var down=g.fallen_cookie.position
	await ticks(60)
	print('Seated on belt travelled ',g.fallen_cookie.position-down)
	if g.fallen_cookie.position.x<down.x+1.2:quit(6);return
	key(KEY_SPACE,true);await ticks(2);key(KEY_SPACE,false);await ticks(50)
	if g.fallen_cookie or g.rider.position.x<108: quit(7);return
	g.place_rider(Vector3(135,1,19),0);await ticks(20)
	key(KEY_T,true);key(KEY_T,false);await ticks(8)
	if g.grapple.mode!=g.grapple.Mode.PULL or g.grapple.anchor.x<140: quit(8);return
	print('Grapple target beyond original field ',g.grapple.anchor)
	g.go_to_factory();g.speed_slider.value=175;g.queue_free();await process_frame;await process_frame
	var g2=load("res://Bakery.tscn").instantiate();root.add_child(g2);await ticks(5)
	var saved=g2.speed_slider.value;g2.speed_slider.value=100;print('Move preference reloaded ',saved)
	quit(0 if saved==175 else 9)
