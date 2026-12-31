extends SceneTree
## Run with --path CheeseRun --script ../CheeseTools/nailiao_factory_check.gd [-- --photos].
const Factory := preload("res://NailiaoFactory.gd")
var stage := Node3D.new()
var factory := Factory.new()
var library := {}
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("run")

func load_part(parent: Node3D, part: String, pos: Vector3) -> Node3D:
	if not library.has(part):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		assert(doc.append_from_file("res://models/"+part+".glb",state) == OK)
		var source := doc.generate_scene(state)
		for mesh in source.find_children("*","MeshInstance3D",true,false):
			for i in mesh.mesh.get_surface_count():
				var baked := mesh.mesh.surface_get_material(i) as StandardMaterial3D
				if not baked: continue
				var finish := ShaderMaterial.new()
				if baked.resource_name in ["Dutch cocoa","Baked edge","Pressed cocoa"]:
					finish.shader = preload("res://cocoa.gdshader")
					finish.set_shader_parameter("baked_color",baked.albedo_color)
					finish.set_shader_parameter("embossed",baked.resource_name=="Pressed cocoa")
				elif baked.resource_name == "Vanilla filling":
					finish.shader = preload("res://vanilla_layers.gdshader")
				else: continue
				mesh.set_surface_override_material(i,finish)
		var packed := PackedScene.new()
		packed.pack(source)
		source.free()
		library[part] = packed
	var item: Node3D = library[part].instantiate()
	parent.add_child(item)
	item.position = pos
	return item

func check(ok: bool, message: String) -> void:
	if not ok: failures.append(message)

func run() -> void:
	root.add_child(stage)
	stage.add_child(factory)
	factory.setup(load_part)
	if "--photos" in OS.get_cmdline_user_args():
		await photos()
	else:
		await trials()
	for f in failures: push_error(f)
	print("FACTORY PASS" if failures.is_empty() else "FACTORY FAILED")
	quit(0 if failures.is_empty() else 1)

func attach_shape(body: PhysicsBody3D, s: Shape3D, p: Vector3) -> void:
	var hit := CollisionShape3D.new()
	hit.shape = s
	body.add_child(hit)
	body.collision_mask = 3
	stage.add_child(body)
	body.position = p

func trials() -> void:
	var rider := CharacterBody3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.8
	attach_shape(rider,ball,Factory.BELT_TEST_POINT+Vector3.UP*0.83)
	var cookie := RigidBody3D.new()
	var wafer := CylinderShape3D.new()
	wafer.height = 0.65
	wafer.radius = 0.8
	attach_shape(cookie,wafer,Factory.BELT_TEST_POINT+Vector3(-3,0.34,0))
	var start := rider.position
	var fallen_start := cookie.position
	for i in 121:
		await physics_frame
		rider.velocity = Vector3.DOWN
		rider.move_and_slide()
	var travel := rider.position.x-start.x
	var slide := cookie.position.x-fallen_start.x
	print("2 s displacement, character %.2f, flat rigid cookie %.2f" % [travel,slide])
	check(travel > 4.8 and travel < 5.8 and rider.is_on_floor(),"Character transport")
	check(slide > 4.0 and slide < 5.8 and absf(cookie.position.y-1.425)<0.07,"Fallen cookie transport")
	var state := stage.get_world_3d().direct_space_state
	for z in [13.0,18.0,23.0]:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(107,1,z),Vector3(168,1,z),2)
		check(state.intersect_ray(ray).is_empty(),"Entry aisle z=%s" % z)
	for p in [Vector3(108.05,0,18),Vector3(113,0,18),Vector3(169,0,46)]:
		var floor_hit := state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP,p+Vector3.DOWN,2))
		check(not floor_hit.is_empty() and absf(floor_hit.position.y)<0.002,"Floor at %s" % p)
	for end in [Vector3(171,1,18),Vector3(145,1,-11),Vector3(145,1,49)]:
		var from := Vector3(145,1,18) if end.x>170 else Vector3(145,1,clampf(end.z,-8,46))
		check(not state.intersect_ray(PhysicsRayQueryParameters3D.create(from,end,2)).is_empty(),"Guard at %s" % end)
	# Sweep the rider sphere against all three edges and both outer corners.
	for height in [4.0,16.0,48.0,160.0,4090.0]:
		for crossing: Vector4 in [Vector4(164,18,12,0),Vector4(145,-4,0,-12),
				Vector4(140,42,0,12),Vector4(164,-4,12,-12),Vector4(164,42,12,12)]:
			rider.position = Vector3(crossing.x,height,crossing.y)
			var move := Vector3(crossing.z,0,crossing.w)
			var hit := rider.move_and_collide(move)
			check(hit != null and hit.get_normal().dot(move)<0 and rider.position.x<170 and rider.position.z>-10 and rider.position.z<48,"Airborne boundary %s at y=%s" % [crossing,height])
		rider.position = Vector3(105,height,18)
		check(rider.move_and_collide(Vector3.RIGHT*12)==null,"Open gateway at y=%s" % height)
	print("25 airborne boundary sweeps and 5 gateway crossings checked")
	rider.position = Vector3(125,0.85,13)
	for i in 105:
		await physics_frame
		rider.velocity = Vector3(0,-1,-4)
		rider.move_and_slide()
	check(rider.position.z<8 and rider.position.y>1.8,"Ramp boarding")
	print("Ramp arrival ",rider.position)
	# Track one full biscuit from feed to dispatch, including the exposed fill and lid.
	var sample := factory._products[0]
	for distance in [2.0,11.0,15.0,22.0,33.0,43.0]:
		factory._travel = distance
		factory._animate()
		check(sample.get_child(1).visible == (distance >=11),"Cream at %s" % distance)
		check(sample.get_child(2).visible == (distance >=22),"Lid at %s" % distance)
		if distance == 11: check(factory._stream.visible,"Injection stream")
		if distance == 22: check(absf(factory._press.position.y-2.30)<0.01,"Platen contact")

func photos() -> void:
	root.msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("dfd9c2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3db")
	env.ambient_light_energy = 0.43
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.environment = env
	cam.current = true
	var sun := DirectionalLight3D.new()
	stage.add_child(sun)
	sun.rotation_degrees = Vector3(-48,-32,0)
	sun.light_color = Color("fff0da")
	sun.light_energy = 0.71
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.58
	sun.directional_shadow_max_distance = 100
	factory.set_physics_process(false)
	factory._travel = 0
	factory._animate()
	var mouse := load_part(stage,"MilkMouse",Vector3(129,1.1,6.65))
	mouse.scale = Vector3.ONE*1.25
	mouse.rotation.y = 0.6
	await shot(cam,Vector3(124,15,32),Vector3(138,2.9,1),56,"line")
	await shot(cam,Vector3(132,6.0,13.0),Vector3(128.4,3.2,3.2),46,"cream")
	await shot(cam,Vector3(96,5.8,19.8),Vector3(121,4.4,16.4),66,"gate")

func shot(cam: Camera3D, eye: Vector3, target: Vector3, fov: float, file: String) -> void:
	cam.fov = fov
	cam.look_at_from_position(eye,target,Vector3.UP)
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../CheeseTools/factory-"+file+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"Write "+path)
