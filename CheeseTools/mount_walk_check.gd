extends SceneTree

const PARK_TOLERANCE := 0.12
var game


func _initialize():
	call_deferred("check")


func ticks(count: int):
	for frame in count:
		await physics_frame


func key(code: Key, down: bool):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(code: Key):
	key(code, true)
	await ticks(2)
	key(code, false)
	await ticks(2)


func planar(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func require(ok: bool, message: String) -> bool:
	if not ok:
		push_error("mount_walk_check: " + message)
		quit(1)
	return ok


func check():
	# Also terminate on a runtime error that interrupts the test coroutine.
	create_timer(60.0).timeout.connect(func(): require(false, "test timed out"))
	game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	if not require("parked_cookie" in game, "missing game.parked_cookie"):
		return
	game.reset_run()
	game.speed_factor = 1.0
	await ticks(45)
	if not require(game.rider.is_on_floor() and game.parked_cookie == null, "ground setup"):
		return
	if not await check_ground():
		return

	game.go_to_keys()
	await ticks(50)
	if not require(game.keyboard.pressed == 60 and game.parked_cookie == null, "piano setup"):
		return
	var keys_position := planar(game.rider.global_position)
	await tap(KEY_F)
	if not require(is_instance_valid(game.parked_cookie), "F did not dismount on middle C"):
		return
	if not require(planar(game.parked_cookie.global_position).distance_to(keys_position) < 0.35,
			"cookie was not parked on its original key"):
		return
	await tap(KEY_F)
	if not require(game.parked_cookie == null and planar(game.rider.global_position).distance_to(keys_position) < 1.0,
			"near F did not remount at the piano"):
		return
	await tap(KEY_G)
	await ticks(30)
	if not require(planar(game.rider.global_position).distance_to(planar(game.factory.SAFE_SPAWN)) < 0.6,
			"G did not reach the factory entrance"):
		return
	print("mount_walk_check passed (ground, walking controls, cookie edits, piano, factory)")
	quit(0)


func check_ground() -> bool:
	var mount_at := planar(game.rider.global_position)
	await tap(KEY_F)
	await ticks(35)
	if not require(is_instance_valid(game.parked_cookie), "F did not dismount on the ground"):
		return false
	var parked_at: Vector3 = game.parked_cookie.global_position
	if not require(planar(parked_at).distance_to(mount_at) < 0.35, "ground F moved the cookie"):
		return false
	var start := planar(game.rider.global_position)
	var mouse_start := planar(game.mouse.global_position)
	key(KEY_W, true)
	await ticks(20)
	var walk_start := planar(game.rider.global_position)
	await ticks(45)
	var walk_distance := walk_start.distance_to(planar(game.rider.global_position))
	key(KEY_SHIFT, true)
	await ticks(25)
	var sprint_start := planar(game.rider.global_position)
	await ticks(45)
	var sprint_distance := sprint_start.distance_to(planar(game.rider.global_position))
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	await ticks(40)
	if not require(walk_distance > 0.35 and sprint_distance > walk_distance * 1.15,
			"W/Shift travel over equal intervals: walk=%s sprint=%s" % [walk_distance, sprint_distance]):
		return false
	var far := planar(game.rider.global_position)
	if not require(far.distance_to(planar(parked_at)) > 4.0
			and planar(game.mouse.global_position).distance_to(mouse_start) > 4.0,
			"rider and mouse did not walk away from the cookie"):
		return false
	if not require(still_parked(parked_at), "cookie followed the walking mouse"):
		return false
	await tap(KEY_F)
	if not require(still_parked(parked_at) and planar(game.rider.global_position).distance_to(far) < 0.2,
			"far F moved the rider or cookie, or switched out of walking"):
		return false

	var floor_y: float = game.rider.global_position.y
	await tap(KEY_SPACE)
	var peak: float = game.rider.global_position.y
	for frame in 100:
		await physics_frame
		peak = maxf(peak, game.rider.global_position.y)
	if not require(peak > floor_y + 0.2 and game.rider.is_on_floor()
			and absf(game.rider.global_position.y - floor_y) < 0.15 and still_parked(parked_at),
			"Space did not produce an independent jump and landing"):
		return false

	game.cookie_slider.value = 150
	game.select_cookie_style(2)
	await ticks(10)
	if not require(is_instance_valid(game.parked_cookie) and game.cookie_style == 2
			and is_equal_approx(game.cookie_factor, 1.5)
			and planar(game.parked_cookie.global_position).distance_to(planar(parked_at)) < PARK_TOLERANCE,
			"size or recipe change lost the parked cookie"):
		return false

	# Retrace the walk to the dismount point using normal movement.
	key(KEY_S, true)
	var returned := false
	for frame in 900:
		await physics_frame
		if planar(game.rider.global_position).distance_to(start) < 0.25:
			returned = true
			break
	key(KEY_S, false)
	if not require(returned, "could not walk back to the dismount point"):
		return false
	await tap(KEY_F)
	if not require(game.parked_cookie == null and game.cookie_style == 2
			and is_equal_approx(game.wheel.scale.x, 1.5)
			and planar(game.rider.global_position).distance_to(planar(parked_at)) < 1.0,
			"near F did not remount the edited cookie in place"):
		return false
	var mounted_start := planar(game.wheel.global_position)
	key(KEY_W, true)
	await ticks(45)
	key(KEY_W, false)
	return require(game.parked_cookie == null and game.wheel.is_visible_in_tree()
			and planar(game.wheel.global_position).distance_to(mounted_start) > 0.35,
			"remounted cookie did not move with the rider")


func still_parked(at: Vector3) -> bool:
	return is_instance_valid(game.parked_cookie) and game.parked_cookie.global_position.distance_to(at) < PARK_TOLERANCE
