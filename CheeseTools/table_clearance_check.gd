extends SceneTree

func _initialize():
	call_deferred("check")

func check():
	var game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	var table: StaticBody3D = game.get_node("OrchardTable")
	for i in 12:
		await physics_frame
	var space := table.get_world_3d().direct_space_state
	for sample in [Vector3(-3.4,5.14,0), Vector3(2.45,5.9,0.75), Vector3(-.2,7.65,-.12)]:
		var at := table.to_global(sample)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*12, at-Vector3.UP*12,2))
		if hit.is_empty() or hit.collider != table or abs(hit.position.y-at.y)>2.5:
			push_error("Missing table or fruit surface at %s: %s" % [at,hit]); quit(1); return
		print("Surface ",sample," at world height ",hit.position.y)
	for x in [0.0,3.4]:
		var start := table.to_global(Vector3(x,0,3.2))+Vector3.UP*.82
		var end := table.to_global(Vector3(x,0,-3.2))+Vector3.UP*.82
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,2))
		if (x==0 and not hit.is_empty()) or (x>0 and (hit.is_empty() or hit.collider!=table)):
			push_error("Bad clearance under table at %s" % x); quit(2); return
	game.place_rider(table.to_global(Vector3(-2.4,5.6,0)))
	for i in 150:
		await physics_frame
	if not game.rider.is_on_floor() or abs(game.rider.position.y-(5.14*game.TABLE_SCALE+game.radius))>.25:
		push_error("Table landing failed: %s" % game.rider.position); quit(3); return
	print("Table landing ",game.rider.position,". Keyboard height ",game.keyboard.keys[60].global_position.y)
	var rear_edge: float = game.Area.KITCHEN.position.y
	var edge_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(42,60,rear_edge+2),Vector3(42,60,rear_edge-2),1))
	if edge_hit.is_empty():
		push_error("Missing boundary at tabletop height"); quit(4); return
	game.queue_free()
	await process_frame
	await process_frame
	quit(0)
