extends Node3D

enum Mode { IDLE, AIM, PULL }
var mode := Mode.IDLE
var anchor := Vector3.ZERO
var destination := Vector3.ZERO
var waypoint := Vector3.ZERO
var use_waypoint := false
var landed_target := false
var anchor_valid := false
var fire_on_tick := false
var hold_time := 0.0
var aim_forward := 8.0
var aim_side := 0.0
var aim_up := 8.0
var elapsed := 0.0
var stalled := 0.0
var marker := Node3D.new()
var line := MeshInstance3D.new()

func _ready() -> void:
	add_child(marker)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("f6bb56")
	brass.metallic = .42
	brass.roughness = .32
	brass.emission_enabled = true
	brass.emission = Color("945a15")
	var loop := TorusMesh.new()
	loop.inner_radius = .22
	loop.outer_radius = .32
	var eye := MeshInstance3D.new()
	eye.mesh = loop
	eye.material_override = brass
	marker.add_child(eye)
	eye.rotation.x = PI/2
	for i in 3:
		var hook := CSGPolygon3D.new()
		hook.polygon = PackedVector2Array([Vector2(-.055,.14),Vector2(.045,.14),
			Vector2(.08,.47),Vector2(.25,.53),Vector2(.33,.39),Vector2(.35,.62),
			Vector2(.22,.68),Vector2(-.035,.57)])
		hook.depth = .065
		hook.material = brass
		marker.add_child(hook)
		hook.rotation.y = i*TAU/3
	var cord := CylinderMesh.new()
	cord.height = 1
	cord.top_radius = .038
	cord.bottom_radius = .038
	cord.radial_segments = 8
	line.mesh = cord
	var braid := StandardMaterial3D.new()
	braid.albedo_color = Color("b68447")
	braid.roughness = .82
	line.material_override = braid
	add_child(line)
	cancel()

func begin_aim() -> void:
	if mode != Mode.IDLE: return
	mode = Mode.AIM
	hold_time = 0
	aim_forward = 8
	aim_up = 8
	aim_side = 0
	fire_on_tick = false

func release() -> void:
	if mode == Mode.AIM:
		fire_on_tick = true

func cancel() -> void:
	mode = Mode.IDLE
	fire_on_tick = false
	anchor_valid = false
	use_waypoint = false
	hide()

func aim(dt: float, rider: CharacterBody3D, yaw: float, radius: float,
		side: float, depth: float, height: float) -> void:
	if mode != Mode.AIM: return
	hold_time += dt
	if hold_time > .22:
		aim_forward = clampf(aim_forward-depth*14*dt,2,30)
		aim_side = clampf(aim_side+side*12*dt,-18,18)
		aim_up = clampf(aim_up+height*15*dt,2.5,38)
	var forward := Vector3(cos(yaw),0,-sin(yaw))
	var right := forward.cross(Vector3.UP)
	var start := rider.global_position
	var proposed := start+forward*aim_forward+right*aim_side+Vector3.UP*aim_up
	proposed = preload("res://PlayArea.gd").keep_inside(proposed,radius+0.2)
	var world := get_world_3d().direct_space_state
	# Only aim at higher walkable tops; otherwise the hook creates an aerial anchor.
	var top := world.intersect_ray(PhysicsRayQueryParameters3D.create(
		proposed+Vector3.UP*2.5,Vector3(proposed.x,maxf(start.y+.6,proposed.y-4.5),proposed.z),3,[rider.get_rid()]))
	landed_target = not top.is_empty() and top.normal.y>.7
	anchor = top.position if landed_target else proposed
	destination = anchor+Vector3.UP*(radius+.12) if landed_target else anchor
	var obstruction := world.intersect_ray(PhysicsRayQueryParameters3D.create(start,destination,3,[rider.get_rid()]))
	use_waypoint = false
	if not obstruction.is_empty():
		if landed_target:
			# Gain clearance on the approach side before crossing the lip.
			waypoint = Vector3(start.x,destination.y+radius+1.2,start.z)
			use_waypoint = true
		else:
			anchor = obstruction.position
			destination = anchor+obstruction.normal*(radius+.16)
	anchor_valid = anchor.y > start.y+.45 and start.distance_to(destination)>1.1
	visible = anchor_valid
	marker.global_position = anchor
	line.hide()
	if fire_on_tick:
		if not anchor_valid:
			cancel()
			return
		mode = Mode.PULL
		elapsed = 0
		stalled = 0
		line.show()

func pull_velocity(dt: float, pos: Vector3) -> Vector3:
	elapsed += dt
	if use_waypoint and pos.distance_to(waypoint)<.35:
		use_waypoint = false
	var delta := (waypoint if use_waypoint else destination)-pos
	return delta.normalized()*minf(delta.length()/dt,lerpf(10,28,minf(1,elapsed*4)))

func after_move(dt: float, rider: CharacterBody3D, before: Vector3, requested: Vector3, jump: bool) -> void:
	if mode != Mode.PULL: return
	var pos := rider.global_position
	var delta := anchor-pos
	if delta.length_squared()>.001:
		var axis := delta.normalized()
		var across := axis.cross(Vector3.RIGHT if absf(axis.x)<.9 else Vector3.BACK).normalized()
		line.global_transform = Transform3D(Basis(across,axis*delta.length(),across.cross(axis)),(anchor+pos)/2)
	var progress := (pos-before).dot(requested.normalized())
	stalled = stalled+dt if progress<requested.length()*dt*.15 else 0.0
	if jump or (not use_waypoint and pos.distance_to(destination)<.28) or stalled>.22 or elapsed>4.5:
		var blocked := stalled>.22
		rider.velocity = Vector3.ZERO
		if not blocked and (jump or not landed_target):
			rider.velocity.y = 7.2
		cancel()
