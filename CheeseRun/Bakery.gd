extends Node3D
const Finish := preload("res://SurfaceFinish.gd")
const Stack := preload("res://CookieStack.gd")
const Area := preload("res://PlayArea.gd")
const ParkedCookie := preload("res://ParkedCookie.gd")

const START := Vector3(50, 1.2, -16)
const FIELD := Area.KITCHEN.size
const TABLE_SCALE := 10.5
const KITCHEN_FIXTURE_SCALE := 5.8
const EDGE_HEIGHT := 4096.0
const RADIUS := 0.8
var cookie_factor := 1.0
var mouse_factor := 1.0
var radius: float:
	get: return stack_radius*cookie_factor
var cookie_half_depth: float:
	get: return stack_depth*cookie_factor*0.5
var stack_depth := 0.650
var stack_radius := RADIUS
var edge_hit := CollisionShape3D.new()
var edge_shape := CylinderShape3D.new()
var mouse_size: float:
	get: return 1.25*mouse_factor
var rolling_shape := SphereShape3D.new()
var tread_hit := CollisionShape3D.new()
var parked_cookie: ParkedCookie
var foot_offset: float:
	get: return 0.0 if parked_cookie else radius
var mouse_hit := CollisionShape3D.new()
var mouse_capsule := CapsuleShape3D.new()
var fallen_shape: CylinderShape3D
var cookie_slider: HSlider
var mouse_slider: HSlider
var speed_slider: HSlider
var speed_factor := 1.0
const MOVE_SETTINGS := "user://movement.cfg"
const JUMP_SPEED := 13.6
const MAX_JUMPS := 3
var jumps_left := MAX_JUMPS-1
var camera_probe := SphereShape3D.new()
var rider := CharacterBody3D.new()
var assembly := Node3D.new()
var fallen_cookie: RigidBody3D
var lean := 0.0
var lean_rate := 0.0
var seated_time := 0.0
var fallen_expression := preload("res://FallenMousePose.gd").new()
var fallen_yaw := 0.0
var standing_up: Tween
var wheel := Node3D.new()
var cookie_skins: Array[Node3D] = []
const COOKIE_NAMES := ["奶利奥","奥利奥","奥利利利利奥","我的配方"]
const RECIPE_FILE := "user://cookie_workshop.cfg"
var cookie_style := 0
var custom_recipe := ""
var custom_flavors := []
var atelier := preload("res://CookieAtelier.gd").new()
var workshop_menu := Button.new()
var custom_button: Button
var grapple := preload("res://Grapple.gd").new()
var mouse := Node3D.new()
var milk_mesh: MeshInstance3D
var pose_indices := {}
var stretch := 0.0
var stretch_speed := 0.0
var ear_lag := 0.0
var ear_speed := 0.0
var paw_tuck := 0.0
var landing_speed := 0.0
var camera := Camera3D.new()
var keyboard := preload("res://PianoKeyboard.gd").new()
var piano := StaticBody3D.new()
var factory := preload("res://NailiaoFactory.gd").new()
var cushion := preload("res://BenchCushion.gd").new()
var lift := StaticBody3D.new()
var lift_ascending := false
var lift_wait := 0.0
var camera_yaw := 0.19
var camera_pitch := atan2(1.65,9.0)
var camera_focus := Vector3.ZERO
var camera_distance := 6.3
var camera_zoom := 1.0
var hud := Label.new()
var hint := Label.new()


var roll_velocity := Vector2.ZERO
const WALK_SPEED := 2.2
const SPRINT_SPEED := 6.6
const WALK_CYCLE_SECONDS := 1.0
var drive_yaw := 0.0
var step_phase := 0.0
var run_weight := 0.0
var walk_weight := 0.0
const FULL_STRIDE_SECONDS := 25.0/60.0
const RUN_POSES := [&"Run00",&"Run01",&"Run02",&"Run03",&"Run04",&"Run05",&"Run06",&"Run07"]
const WALK_POSES := [&"Walk00",&"Walk01",&"Walk02",&"Walk03",&"Walk04",&"Walk05",&"Walk06",&"Walk07"]


var jump_held := false
var grace := 0.0
var falls := 0
var materials := {}

func material(color: String) -> StandardMaterial3D:
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		mat.roughness = 0.85
		match color:
			"477f78","86b9a7","99c7b5","ac7654","8eaa95","c99a73","756046":
				Finish.apply(mat,"walnut",0.61,0.33,1.0)
			"f1d1aa","e9bf9a","edd0af":
				Finish.apply(mat,"nap",0.80,0.8,1.0)
			"c55e4d","fff0ca":
				Finish.apply(mat,"weave",0.62,0.93,1.0)
			"bd5344","d96a57","e37b64","e3c391","ebb04d","fff0d3":
				Finish.apply(mat,"ceramic",1.28,0.30,0.82)
		materials[color] = mat
	return materials[color]

func mesh_at(parent: Node3D, shape: Mesh, pos: Vector3, color: String) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = shape
	item.material_override = material(color)
	parent.add_child(item)
	item.position = pos
	return item

func box(parent: Node3D, pos: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return mesh_at(parent, shape, pos, color)

func oval(parent: Node3D, pos: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	var item := mesh_at(parent, SphereMesh.new(), pos, color)
	item.scale = size
	return item

func disk(parent: Node3D, pos: Vector3, radius: float, depth: float, color: String) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = depth
	var item := mesh_at(parent, shape, pos, color)
	item.rotation.x = PI / 2
	return item

func solid_block(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = pos
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	return body

func build_field() -> void:
	var size := Vector3(FIELD.x + 1, 1, FIELD.y + 2)
	var floor_body := solid_block(Vector3(-0.5,-0.5,0), size)
	var floor_mesh := box(floor_body, Vector3.ZERO, size, "ebbc84")
	var shader := Shader.new()
	shader.code = "shader_type spatial;
		varying vec2 floor_pos;
		uniform sampler2D ceramic_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
		uniform sampler2D ceramic_nr : repeat_enable, filter_linear_mipmap_anisotropic;
		uniform vec4 light_tile : source_color = vec4(0.97, 0.88, 0.70, 1.0);
		uniform vec4 dark_tile : source_color = vec4(0.50, 0.72, 0.68, 1.0);
		void vertex() { floor_pos = VERTEX.xz; }
		void fragment() {
			vec2 uv = floor_pos / 16.0;
			vec2 tile = floor(uv);
			vec2 edge = 0.5 - abs(fract(uv)-0.5);
			float d = min(edge.x,edge.y);
			float grout = smoothstep(0.001,0.003+min(0.012,fwidth(d)),d);
			float mottling = sin(floor_pos.x*3.1 + sin(floor_pos.y*4.6)) * sin(floor_pos.y*2.0) * 0.018;
			vec3 glaze = mix(light_tile.rgb, dark_tile.rgb, mod(tile.x + tile.y, 2.0));
			float sunlight = smoothstep(-0.8,0.8,cos(floor_pos.x*0.28+floor_pos.y*0.13));
			ALBEDO = mix(vec3(0.41,0.41,0.34),glaze*(0.76+mottling),grout) * mix(vec3(0.80,0.87,0.92),vec3(1.0,0.96,0.88),sunlight);
			vec2 local_uv = floor_pos*0.59 + vec2(fract(sin(dot(tile,vec2(17.1,83.7)))*231.7));
			vec4 pores = texture(ceramic_nr,local_uv);
			ALBEDO *= texture(ceramic_color,local_uv).rgb;
			ROUGHNESS = mix(0.96,0.30+0.41*pores.a+mottling,grout);
			NORMAL_MAP = pores.rgb;
			NORMAL_MAP_DEPTH = 0.64;
		}"
	var surface := ShaderMaterial.new()
	surface.shader = shader
	surface.set_shader_parameter("ceramic_color",Finish.texture("ceramic"))
	surface.set_shader_parameter("ceramic_nr",Finish.texture("ceramic",true))
	floor_mesh.material_override = surface
	for side in [-1, 1]:
		for along_x in [true, false]:
			if side==1 and not along_x:
				for span: Vector2 in [Vector2(-FIELD.y/2,Area.DOOR_MIN),Vector2(Area.DOOR_MAX,FIELD.y/2)]:
					var fence := solid_block(Vector3(FIELD.x/2+.5,EDGE_HEIGHT/2,(span.x+span.y)*.5),Vector3(1,EDGE_HEIGHT,span.y-span.x))
					box(fence,Vector3.DOWN*(EDGE_HEIGHT/2-.25),Vector3(1,.5,span.y-span.x),"ac7654")
				continue
			var pos := Vector3(0, EDGE_HEIGHT/2, side*(FIELD.y+1)/2) if along_x else Vector3(side*(FIELD.x+1)/2, EDGE_HEIGHT/2, 0)
			var wall_size := Vector3(FIELD.x+2, EDGE_HEIGHT, 1) if along_x else Vector3(1, EDGE_HEIGHT, FIELD.y)
			var wall := solid_block(pos, wall_size)
			box(wall, Vector3.DOWN*(EDGE_HEIGHT/2-.25), Vector3(wall_size.x,0.5,wall_size.z), "ac7654")

func enamel(parent: Node3D, pos: Vector3, size: Vector3, radius: float, color: String) -> void:
	# Rounded enamel fronts extruded toward the back wall.
	var outline := PackedVector2Array()
	for corner in range(4):
		var angle := corner * PI / 2
		var center_dir := Vector2.from_angle(angle + PI/4).sign()
		var center := center_dir * (Vector2(size.x,size.y)/2 - Vector2.ONE*radius)
		for step in range(7):
			outline.append(center + Vector2.from_angle(angle + step*PI/12)*radius)
	var panel := CSGPolygon3D.new()
	panel.polygon = outline
	panel.depth = size.z
	panel.material = material(color)
	parent.add_child(panel)
	panel.position = pos

func counter(parent: Node3D, x: float, width: float, doors: int) -> void:
	box(parent,Vector3(x,4.4,-3),Vector3(width,8.8,5.8),"477f78")
	box(parent,Vector3(x,9,-2.8),Vector3(width+0.4,0.64,6.6),"fff0d3")
	for i in doors:
		var w := width/doors
		var dx := x-width/2+w*(i+0.5)
		enamel(parent,Vector3(dx,4.55,0.06),Vector3(w-0.22,7.7,0.32),0.24,"86b9a7")
		box(parent,Vector3(dx,4.45,0.13),Vector3(w-1.25,5.9,0.12),"99c7b5")
		oval(parent,Vector3(dx+w*0.27,7.25,0.32),Vector3.ONE*0.53,"bc884d")

func build_kitchen() -> void:
	var back := StaticBody3D.new()
	add_child(back)
	back.collision_layer = 2
	back.position.z = -FIELD.y/2-1.1
	back.scale = Vector3.ONE*KITCHEN_FIXTURE_SCALE
	box(back,Vector3(0,17,-7),Vector3(42,34,1),"f1d1aa")
	for x in range(-20,21,2):
		box(back,Vector3(x,17,-6.46),Vector3(0.14,34,0.04),"e9bf9a")
	box(back,Vector3(0,10,-6.25),Vector3(42,0.55,0.5),"fff0ce")
	var far_wall := back.position.z-7*KITCHEN_FIXTURE_SCALE
	for side in [-1,1]:
		var spans := [Vector2(far_wall,FIELD.y/2+5)] if side<0 else [Vector2(far_wall,Area.FACTORY.position.y),Vector2(Area.FACTORY.end.y,FIELD.y/2+5)]
		for span: Vector2 in spans:
			var z := (span.x+span.y)*.5
			box(self,Vector3(side*(FIELD.x/2+5),95,z),Vector3(1,190,span.y-span.x),"edd0af")
			box(self,Vector3(side*(FIELD.x/2+4.4),4,z),Vector3(0.35,8,span.y-span.x),"8eaa95")
	var lintel_size := Vector3(1,160,Area.FACTORY.size.y)
	var lintel := solid_block(Vector3(FIELD.x/2+5,110,Area.FACTORY.get_center().y),lintel_size)
	lintel.collision_layer = 2
	box(lintel,Vector3.ZERO,lintel_size,"edd0af")
	counter(back,-1.0,15.6,4)
	furniture_box(back,Vector3(-1.0,4.4,-3),Vector3(15.6,8.8,5.8))
	furniture_box(back,Vector3(-1.0,9,-2.8),Vector3(16,0.64,6.6))
	furniture_box(back,Vector3(-15,4.8,-2.5),Vector3(12,9.6,6.2))
	furniture_box(back,Vector3(11,8.3,-2.15),Vector3(10.4,16.6,6.55))
	# Oven with a dark glass door, cream handle and four burner controls.
	enamel(back,Vector3(-15,4.8,0.6),Vector3(12,9.6,6.2),0.65,"bd5344")
	enamel(back,Vector3(-15,4.1,0.74),Vector3(10.2,5.3,0.28),0.55,"f1be87")
	enamel(back,Vector3(-15,4.1,0.86),Vector3(8.9,4.2,0.22),0.5,"34464a")
	box(back,Vector3(-15,6.75,1.08),Vector3(8.9,0.4,0.52),"fff1cf")
	for knob in range(4):
		disk(back,Vector3(-19+knob*2.65,8.15,0.85),0.48,0.32,"ffe1aa")
	# A kettle with a spout and arched handle.
	oval(back,Vector3(-15,11,-2.4),Vector3(4.3,3.5,3.4),"ebb04d")
	var spout := oval(back,Vector3(-17,11.35,-2.4),Vector3(2.8,0.94,1.0),"edb44e")
	spout.rotation.z = -0.62
	var hoop := TorusMesh.new()
	hoop.inner_radius = 1.15
	hoop.outer_radius = 1.45
	mesh_at(back,hoop,Vector3(-15,12.65,-2.4),"704a3e").rotation.x = PI/2
	# A two-door, cherry-red icebox.
	enamel(back,Vector3(11,8.3,0.9),Vector3(10.4,16.6,6.6),0.92,"803e39")
	enamel(back,Vector3(11,5.7,1.12),Vector3(10,10.9,0.6),0.72,"d96a57")
	enamel(back,Vector3(11,13.9,1.12),Vector3(10,5.05,0.6),0.71,"e37b64")
	for y in [9.4,12.6]:
		enamel(back,Vector3(8.1,y,1.55),Vector3(2.7,0.46,0.56),0.2,"ffdfae")
	# Pressed steel vents, enamel badge, and the oven's wire shelves.
	for i in range(6):
		enamel(back,Vector3(10.3+i*0.72,1.45,1.19),Vector3(0.22,0.94,0.08),0.10,"9e4a3c")
	enamel(back,Vector3(13.8,14.6,1.21),Vector3(2.2,0.73,0.14),0.32,"f0d19c")
	enamel(back,Vector3(13.8,14.6,1.3),Vector3(1.65,0.15,0.06),0.07,"815747")
	for y in [3.18,4.0]:
		box(back,Vector3(-15,y,0.99),Vector3(7.8,0.085,0.06),"899295")
	# The sink and faucet sit just below the window.
	oval(back,Vector3(-3,9.36,-2.4),Vector3(7.2,0.24,3.4),"b8b5a3")
	oval(back,Vector3(-3,9.42,-2.4),Vector3(6.6,0.20,2.9),"526367")
	var faucet := TorusMesh.new()
	faucet.inner_radius = 0.88
	faucet.outer_radius = 1.12
	mesh_at(back,faucet,Vector3(-3,10.85,-3.6),"a49470").rotation.x = PI/2
	box(back,Vector3(-4,9.98,-3.6),Vector3(0.28,1.3,0.28),"a49470")
	# Shaped ceramic canisters with turned lids on the far counter.
	for j in range(3):
		var jar_x := 1.4+j*2.07
		var jar_height := 3.4-j*0.44
		var jar := CylinderMesh.new()
		jar.top_radius = 0.95
		jar.bottom_radius = 1.05
		jar.height = jar_height
		mesh_at(back,jar,Vector3(jar_x,9.33+jar_height/2,-1.9),"e3c391")
		oval(back,Vector3(jar_x,9.33+jar_height,-1.9),Vector3(2.19,0.44,2.19),"925948")
		oval(back,Vector3(jar_x,9.65+jar_height,-1.9),Vector3(0.44,0.40,0.44),"714e3b")
	# Broad daylight window with scalloped cafe curtains.
	box(back,Vector3(-4,19,-6),Vector3(18,11,0.8),"fff0ce")
	box(back,Vector3(-4,19,-5.5),Vector3(16.9,10,0.4),"9bd6df")
	for dx in [-5,0,5]:
		box(back,Vector3(-4+dx,19,-5.18),Vector3(0.23,10,0.24),"fff0ce")
	box(back,Vector3(-4,19,-5.18),Vector3(17,0.23,0.24),"fff0ce")
	for i in range(12):
		var color := "c55e4d" if i%2==0 else "fff0ca"
		var x := -12.25+i*1.5
		box(back,Vector3(x,23.3,-4.95),Vector3(1.5,2,0.4),color)
		disk(back,Vector3(x,22.4,-4.95),0.75,0.4,color)
	# Wall clock with a minute track and two hands.
	disk(back,Vector3(12,22,-5.7),3.2,0.65,"a45040")
	disk(back,Vector3(12,22,-5.23),2.82,0.34,"ffedc5")
	for i in range(12):
		var a := TAU*i/12
		box(back,Vector3(12+sin(a)*2.35,22+cos(a)*2.35,-4.98),Vector3(0.17,0.39,0.12),"634e42").rotation.z = -a
	for hand in [Vector2(-0.94,0.66),Vector2(1.45,1.21)]:
		box(back,Vector3(12+hand.x/2,22+hand.y/2,-4.82),Vector3(hand.length(),0.22,0.12),"53463e").rotation.z = hand.angle()
	disk(back,Vector3(12,22,-4.7),0.25,0.12,"a45040")
	# Arched mouse hole set into a short stretch of baseboard.
	box(back,Vector3(19.5,2,-2),Vector3(8,4,4),"c99a73")
	disk(back,Vector3(19.5,1.4,0.14),1.45,0.15,"483931")
	box(back,Vector3(19.5,0.68,0.15),Vector3(2.9,1.43,0.16),"483931")

var model_library := {}

func furniture_box(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	body.add_child(hit)
	hit.position = center

func furnish_room() -> void:
	var table := StaticBody3D.new()
	table.name = "OrchardTable"
	add_child(table)
	table.collision_layer = 2
	table.position = Vector3(42,0,-87)
	table.rotation.y = 0.14
	table.scale = Vector3.ONE*TABLE_SCALE
	var furniture := model(table,"OrchardTable",Vector3.ZERO)
	# The runner, bowl and individual fruit are also reachable at mouse scale.
	for part: MeshInstance3D in furniture.find_children("*","MeshInstance3D",true,false):
		var hit := CollisionShape3D.new()
		hit.shape = part.mesh.create_trimesh_shape()
		table.add_child(hit)
		hit.transform = table.global_transform.affine_inverse()*part.global_transform

	add_child(piano)
	piano.collision_layer = 2
	piano.position = Vector3(-3,0,0)
	piano.scale = Vector3.ONE * 12.5
	piano.rotation.y = PI/2
	model(piano,"ParlorGrand",Vector3.ZERO)
	piano.add_child(keyboard)
	var shell := CollisionShape3D.new()
	shell.shape = preload("res://models/PianoShell.tres")
	piano.add_child(shell)
	add_child(cushion)
	cushion.position = piano.to_global(Vector3(0,2.29,5.20))
	cushion.rotation.y = piano.rotation.y
	# Keep the lift at world scale so its speed and the rider's speed agree.
	add_child(lift)
	lift.position = piano.to_global(Vector3(0,0,2.915))
	lift.rotation.y = piano.rotation.y
	lift.collision_layer = 2
	furniture_box(lift,Vector3.ZERO,Vector3(7,0.42,8))
	box(lift,Vector3.ZERO,Vector3(7,0.42,8),"a87839")
	box(lift,Vector3(0,0.22,0),Vector3(6.6,0.06,7.65),"756046")

func model(parent: Node3D, part: String, pos: Vector3) -> Node3D:
	if not model_library.has(part):
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var result := document.append_from_file("res://models/"+part+".glb",state)
		assert(result == OK, "Unable to load " + part)
		var source := document.generate_scene(state)
		if part == "MilkMouse":
			# Apply the softer cheek/chest shading to the player and the seated workshop mouse alike.
			for item: MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
				for i in item.mesh.get_surface_count():
					var coat := item.mesh.surface_get_material(i) as StandardMaterial3D
					if coat and coat.resource_name in ["Butterscotch velvet","Warm inner ear"]:
						coat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		if part in ["OrchardTable","ParlorGrand"]:
			for item: MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
				for i in item.mesh.get_surface_count():
					var surface := item.mesh.surface_get_material(i) as StandardMaterial3D
					if surface:
						Finish.dress_furniture(surface)
		if part in ["DragonWafer","OreoWafer","VanillaLayer"]:
			for item: MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
				for i in item.mesh.get_surface_count():
					var baked := item.mesh.surface_get_material(i) as StandardMaterial3D
					if baked and baked.resource_name in ["Dutch cocoa","Baked edge","Pressed cocoa"]:
						var cocoa := ShaderMaterial.new()
						cocoa.shader = preload("res://cocoa.gdshader")
						cocoa.set_shader_parameter("baked_color",baked.albedo_color)
						cocoa.set_shader_parameter("embossed",baked.resource_name == "Pressed cocoa")
						item.set_surface_override_material(i,cocoa)
					elif part == "VanillaLayer" and baked and baked.resource_name == "Vanilla filling":
						var filling := ShaderMaterial.new()
						filling.shader = preload("res://vanilla_layers.gdshader")
						item.set_surface_override_material(i,filling)
		var packed := PackedScene.new()
		packed.pack(source)
		source.free()
		model_library[part] = packed
	var node: Node3D = model_library[part].instantiate()
	parent.add_child(node)
	node.position = pos
	return node

func build_rider() -> void:
	add_child(rider)
	rider.collision_mask |= 2
	rolling_shape.radius = radius
	tread_hit.shape = rolling_shape
	rider.add_child(tread_hit)
	edge_hit.shape = edge_shape
	edge_hit.rotation.x = PI/2
	rider.add_child(edge_hit)
	update_rolling_shapes()
	mouse_hit.shape = mouse_capsule
	rider.add_child(mouse_hit)
	update_mouse_hit()
	rider.floor_snap_length = 0.2
	rider.add_child(assembly)
	assembly.add_child(wheel)
	var saved := ConfigFile.new()
	if saved.load(RECIPE_FILE)==OK:
		var recipe = saved.get_value("workshop","recipe","")
		if recipe is String and Stack.valid(recipe):
			custom_recipe = recipe
			custom_flavors = Stack.clean_flavors(recipe,saved.get_value("workshop","flavors",[]))
	for i in COOKIE_NAMES.size():
		var skin := Node3D.new()
		wheel.add_child(skin)
		cookie_skins.append(skin)
		var recipe: String = Stack.PRESETS[i] if i<Stack.PRESETS.size() else custom_recipe
		if not recipe.is_empty(): Stack.assemble(skin,recipe,model,custom_flavors if i==3 else [])
		skin.visible = i==0
	assembly.add_child(mouse)
	mouse.position.y = radius
	mouse.scale = Vector3.ONE*mouse_size
	var milk := model(mouse,"MilkMouse",Vector3.ZERO)
	milk_mesh = milk.find_children("*","MeshInstance3D",true,false)[0]
	# The portable model has a baked run clip. Gameplay drives its poses from actual travel.
	for player: AnimationPlayer in milk.find_children("*","AnimationPlayer",true,false):
		player.active = false
	milk_mesh.transform = Transform3D.IDENTITY
	for i in milk_mesh.get_blend_shape_count():
		pose_indices[milk_mesh.mesh.get_blend_shape_name(i)] = i
	fallen_expression.bind(mouse,milk_mesh)

func set_pose(name: StringName, amount: float) -> void:
	milk_mesh.set_blend_shape_value(pose_indices[name],clampf(amount,0,1))

func relax_pose(dt: float) -> void:
	for name: StringName in pose_indices:
		if name != &"Sit":
			var i: int = pose_indices[name]
			milk_mesh.set_blend_shape_value(i,move_toward(milk_mesh.get_blend_shape_value(i),0,dt*7))

func update_mouse_hit() -> void:
	mouse_capsule.radius = 0.55*mouse_size
	mouse_capsule.height = 1.84*mouse_size
	mouse_hit.position = Vector3(0,foot_offset+0.92*mouse_size,0)

func _ready() -> void:
	get_window().title = "奶鼠滚奶利奥"
	camera_probe.radius = 0.18
	build_field()
	build_kitchen()
	furnish_room()
	add_child(factory)
	factory.setup(model)
	build_rider()
	add_child(grapple)
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-47,48,0)
	light.light_energy = 0.50
	light.shadow_enabled = true
	# Window and wall bounce keep curved forms readable in the grand piano's shadow.
	var fill := DirectionalLight3D.new()
	add_child(fill)
	fill.rotation_degrees = Vector3(-30,-30,0)
	fill.light_color = Color("e3eaff")
	fill.light_energy = 0.21
	var rim := DirectionalLight3D.new()
	add_child(rim)
	rim.rotation_degrees = Vector3(-18,149,0)
	rim.light_color = Color("ffdeb3")
	rim.light_energy = 0.17
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("c6ddd9")
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 0.8
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff0dd")
	env.ambient_light_energy = 0.36
	world.environment = env
	add_child(world)
	add_child(camera)
	camera.fov = 62
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var ui := CanvasLayer.new()
	add_child(ui)
	var panel := PanelContainer.new()
	ui.add_child(panel)
	panel.position = Vector2(24,20)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("32493f")
	style.set_corner_radius_all(12)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel",style)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var ui_font := SystemFont.new()
	ui_font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Segoe UI"])
	hud.add_theme_font_override("font",ui_font)
	hint.add_theme_font_override("font",ui_font)
	stack.add_child(hud)
	hud.add_theme_font_size_override("font_size",23)
	stack.add_child(hint)
	build_workshop(ui,ui_font,style)
	go_to_keys()

func build_workshop(ui: CanvasLayer, font: Font, style: StyleBoxFlat) -> void:
	var controls := VBoxContainer.new()
	ui.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	controls.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	controls.offset_right = -24
	controls.offset_top = 20
	var toggle := workshop_menu
	toggle.text = "奶利奥工坊"
	toggle.toggle_mode = true
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	toggle.add_theme_font_override("font",font)
	controls.add_child(toggle)
	var panel := PanelContainer.new()
	controls.add_child(panel)
	panel.add_theme_stylebox_override("panel",style)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var create := Button.new()
	create.text = "自制奶利奥"
	create.focus_mode = Control.FOCUS_NONE
	create.add_theme_font_override("font",font)
	stack.add_child(create)
	create.pressed.connect(open_workbench)
	var skin_row := HBoxContainer.new()
	stack.add_child(skin_row)
	var styles := ButtonGroup.new()
	for i in COOKIE_NAMES.size():
		var choice := Button.new()
		choice.text = COOKIE_NAMES[i]
		choice.toggle_mode = true
		choice.button_group = styles
		choice.button_pressed = i == cookie_style
		choice.add_theme_font_override("font",font)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.focus_mode = Control.FOCUS_NONE
		skin_row.add_child(choice)
		if i==3:
			custom_button = choice
			choice.disabled = custom_recipe.is_empty()
		choice.pressed.connect(select_cookie_style.bind(i))
	stack.add_child(atelier)
	atelier.setup(font,model,self)
	atelier.set_recipe(Stack.PRESETS[0])
	atelier.recipe_applied.connect(save_recipe)
	atelier.hide()
	atelier.view_changed.connect(func(active: bool):
		create.visible = not active
		atelier.visible = active)
	atelier.return_requested.connect(leave_workbench)
	cookie_slider = add_percent_slider(stack,"饼干大小",font)
	mouse_slider = add_percent_slider(stack,"奶鼠大小",font)
	var settings := ConfigFile.new()
	if settings.load(MOVE_SETTINGS)==OK:
		var previous = settings.get_value("movement","percent",100)
		if previous is float or previous is int: speed_factor=clampf(float(previous)/100.0,.5,3.0)
	speed_slider = add_percent_slider(stack,"移动速度",font,300,roundi(speed_factor*100))
	speed_slider.value_changed.connect(func(value: float):
		speed_factor = value/100.0
		settings.set_value("movement","percent",value)
		if settings.save(MOVE_SETTINGS)!=OK: atelier.feedback.text="移速已修改，本次未能保存")
	var reset := Button.new()
	reset.text = "恢复默认大小"
	reset.focus_mode = Control.FOCUS_NONE
	reset.add_theme_font_override("font",font)
	stack.add_child(reset)
	reset.pressed.connect(func():
		cookie_slider.value = 100
		mouse_slider.value = 100)
	panel.hide()
	toggle.toggled.connect(panel.set_visible)
	toggle.toggled.connect(func(open: bool):
		hint.visible = not open
		if not open and atelier.view_active: atelier.exit_view()
		if open and grapple.mode==grapple.Mode.AIM: grapple.cancel())

func open_workbench() -> void:
	if atelier.view_active: return
	workshop_menu.button_pressed = true
	var feet := atelier.return_position()+Vector3.UP*.05
	var parking := feet+Vector3(0,radius,-radius-mouse_capsule.radius-.30)
	place_rider(parking,PI/2)
	park_at(parking,feet)
	mouse.hide()
	hud.text = "奶利奥工坊   ·   自制奶利奥"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not atelier.enter_view():
		leave_workbench(feet)

func leave_workbench(at: Vector3) -> void:
	mouse.show()
	# Keep room beside the wheel even if both size sliders changed during assembly.
	if parked_cookie:
		parked_cookie.position = at+Vector3(0,radius+.04,-radius-mouse_capsule.radius-.30)
	travel_to(at+Vector3.UP*.045,PI/2)
	workshop_menu.button_pressed = false
	camera_yaw = 0.2
	camera_pitch = .28
	update_camera(1)
	jump_held = Input.is_key_pressed(KEY_SPACE)

func beside_workbench() -> bool:
	return rider.position.distance_to(atelier.return_position())<5.8

func select_cookie_style(selected: int) -> void:
	if selected==3 and custom_recipe.is_empty(): return
	var recipe: String = Stack.PRESETS[selected] if selected<3 else custom_recipe
	var old_depth := cookie_half_depth
	var old_radius := radius
	cookie_style = selected
	stack_depth = Stack.thickness(recipe)
	stack_radius = RADIUS if recipe.contains("奶") or recipe.contains("奥") else 0.755
	for i in cookie_skins.size():
		cookie_skins[i].visible = i == selected
	atelier.set_recipe(recipe,custom_flavors if selected==3 else [])
	update_rolling_shapes()
	update_mouse_hit()
	if fallen_cookie:
		var axis_y := absf(fallen_cookie.global_basis.z.y)
		fallen_cookie.position.y += (cookie_half_depth-old_depth)*axis_y+(radius-old_radius)*sqrt(maxf(0,1-axis_y*axis_y))
		fallen_shape.height = 2.0*cookie_half_depth
		fallen_shape.radius = radius
		fallen_cookie.sleeping = false
	elif not parked_cookie and rider.is_on_floor():
		rider.position.y += radius-old_radius

func update_rolling_shapes() -> void:
	rolling_shape.radius = radius
	tread_hit.disabled = parked_cookie != null
	if parked_cookie:
		parked_cookie.resize(radius,cookie_half_depth)
	# The sphere handles the tread; the slightly inset cylinder stops wide stacks
	# from passing sideways through a wall or a table leg.
	edge_shape.radius = radius*0.88
	edge_shape.height = 2.0*cookie_half_depth
	edge_hit.disabled = fallen_cookie!=null or parked_cookie!=null or cookie_half_depth<radius*0.55

func save_recipe(recipe: String, flavors: Array = []) -> void:
	if not Stack.valid(recipe): return
	var skin := cookie_skins[3]
	for old in skin.get_children():
		skin.remove_child(old)
		old.queue_free()
	custom_recipe = recipe
	custom_flavors = Stack.clean_flavors(recipe,flavors)
	Stack.assemble(skin,recipe,model,custom_flavors)
	custom_button.disabled = false
	custom_button.button_pressed = true
	select_cookie_style(3)
	var saved := ConfigFile.new()
	saved.set_value("workshop","recipe",recipe)
	saved.set_value("workshop","flavors",custom_flavors)
	var err := saved.save(RECIPE_FILE)
	atelier.feedback.text = "已保存 · %d 层" % recipe.length() if err==OK else "已使用，保存失败"

func add_percent_slider(stack: VBoxContainer, title: String, font: Font, maximum := 200, initial := 100) -> HSlider:
	var row := HBoxContainer.new()
	stack.add_child(row)
	var label := Label.new()
	label.text = title
	label.add_theme_font_override("font",font)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 50
	slider.max_value = maximum
	slider.step = 5
	slider.value = initial
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size.x = 130
	row.add_child(slider)
	var value_label := Label.new()
	value_label.custom_minimum_size.x = 48
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.text = "%d%%" % initial
	row.add_child(value_label)
	slider.value_changed.connect(func(value: float): value_label.text = "%d%%" % roundi(value))
	return slider

func apply_sizes() -> void:
	if standing_up and standing_up.is_running():
		return
	var new_mouse := mouse_slider.value/100.0
	if new_mouse != mouse_factor:
		mouse.scale *= new_mouse/mouse_factor
		mouse_factor = new_mouse
		update_mouse_hit()
	var new_cookie := cookie_slider.value/100.0
	if new_cookie == cookie_factor:
		return
	var delta := new_cookie-cookie_factor
	cookie_factor = new_cookie
	update_mouse_hit()
	wheel.scale = Vector3.ONE*cookie_factor
	update_rolling_shapes()
	if fallen_cookie:
		var vertical_axis := absf(fallen_cookie.global_basis.z.y)
		var support_height := stack_radius*sqrt(maxf(0,1-vertical_axis*vertical_axis))+cookie_half_depth/cookie_factor*vertical_axis
		fallen_cookie.position.y += delta*support_height
		fallen_shape.radius = radius
		fallen_shape.height = 2.0*cookie_half_depth
		fallen_cookie.sleeping = false
	elif not parked_cookie:
		if rider.is_on_floor():
			rider.position.y += delta*stack_radius
		mouse.position.y += delta*stack_radius

func go_to_keys() -> void:
	var middle_c: Node3D = keyboard.keys[60]
	var at := middle_c.global_position + Vector3.UP*(0.09*12.5+foot_offset+0.1)
	at += piano.global_basis.z.normalized()*3.4
	travel_to(at,piano.rotation.y)
	camera_yaw = piano.rotation.y
	camera_pitch = 0.83
	update_camera(1)

func go_to_bench() -> void:
	var seat := cushion.global_position
	seat.y += cushion.surface_y(Vector3.ZERO)+foot_offset+0.16
	travel_to(seat,piano.rotation.y)
	camera_yaw = piano.rotation.y-0.35
	camera_pitch = 0.34
	update_camera(1)

func go_to_factory() -> void:
	var entry := factory.SAFE_SPAWN
	entry.y = foot_offset+.16
	travel_to(entry,0.0)
	camera_yaw = -0.92
	camera_pitch = 0.31
	update_camera(1)

func reset_run() -> void:
	falls = 0
	place_rider()

func travel_to(at: Vector3, heading: float) -> void:
	if not parked_cookie:
		place_rider(at,heading)
		return
	grapple.cancel()
	rider.position = at
	rider.rotation.y = heading
	drive_yaw = heading
	rider.velocity = Vector3.ZERO
	roll_velocity = Vector2.ZERO

func nearby_cookie() -> bool:
	if not parked_cookie: return false
	var feet := rider.global_position
	var center := parked_cookie.global_position
	var local := parked_cookie.to_local(feet)
	var side := maxf(absf(local.z)-cookie_half_depth,0)
	var front := maxf(absf(local.x)-radius,0)
	if Vector2(front,side).length()>1.15+mouse_capsule.radius or absf(feet.y-center.y)>radius+1.15*mouse_factor:
		return false
	var ray := PhysicsRayQueryParameters3D.create(feet+Vector3.UP*(.8*mouse_size),center,3,[rider.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func space_for_mouse(feet: Vector3) -> bool:
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = mouse_capsule
	probe.collision_mask = 3
	probe.exclude = [rider.get_rid()]
	probe.transform.origin = feet+Vector3.UP*(mouse_capsule.height*.5+.04)
	return get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty()

func park_at(at: Vector3, feet: Vector3) -> void:
	grapple.cancel()
	parked_cookie = ParkedCookie.new()
	add_child(parked_cookie)
	parked_cookie.add_collision_exception_with(rider)
	parked_cookie.rotation.y = rider.rotation.y
	parked_cookie.resize(radius,cookie_half_depth)
	parked_cookie.position = at
	wheel.reparent(parked_cookie,false)
	lean = 0
	lean_rate = 0
	assembly.transform = Transform3D.IDENTITY
	mouse.position = Vector3.ZERO
	update_rolling_shapes()
	update_mouse_hit()
	rider.collision_mask |= 4
	travel_to(feet,drive_yaw)

func step_off_cookie() -> void:
	if not rider.is_on_floor() or fallen_cookie or (standing_up and standing_up.is_running()): return
	var center := rider.global_position
	var space := get_world_3d().direct_space_state
	for dir: Vector3 in [rider.basis.z,-rider.basis.z,rider.basis.x,-rider.basis.x]:
		var reach := cookie_half_depth if absf(dir.dot(rider.basis.z))>.5 else radius
		var next := center+dir*(reach+mouse_capsule.radius+.24)
		var path := PhysicsRayQueryParameters3D.create(center,next,3,[rider.get_rid()])
		if not space.intersect_ray(path).is_empty(): continue
		var ray := PhysicsRayQueryParameters3D.create(next+Vector3.UP*.2,next-Vector3.UP*(radius+1.2),3,[rider.get_rid()])
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y<.6: continue
		var feet: Vector3 = hit.position+Vector3.UP*.035
		if space_for_mouse(feet):
			park_at(center,feet)
			return

func collect_parked_cookie() -> void:
	wheel.reparent(assembly,false)
	parked_cookie.collision_layer = 0
	parked_cookie.set_physics_process(false)
	parked_cookie.queue_free()
	parked_cookie = null
	rider.collision_mask &= ~4

func mount_cookie() -> void:
	if not nearby_cookie(): return
	var at := parked_cookie.global_position
	if space_for_mouse(at+Vector3.UP*radius):
		place_rider(at,parked_cookie.rotation.y)

func place_rider(at := START, heading := 0.0) -> void:
	if parked_cookie: collect_parked_cookie()
	grapple.cancel()
	fallen_expression.clear()
	if standing_up:
		standing_up.kill()
		standing_up = null
	if fallen_cookie:
		assembly.reparent(rider, false)
		mouse.reparent(assembly, false)
		fallen_cookie.queue_free()
		fallen_cookie = null
	mouse.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*mouse_size), Vector3.UP * radius)
	for i in milk_mesh.get_blend_shape_count():
		milk_mesh.set_blend_shape_value(i,0)
	stretch = 0
	stretch_speed = 0
	ear_lag = 0
	ear_speed = 0
	paw_tuck = 0
	landing_speed = 0
	step_phase = 0
	run_weight = 0
	walk_weight = 0
	assembly.transform = Transform3D.IDENTITY
	mouse_hit.disabled = false
	update_mouse_hit()
	update_rolling_shapes()
	rider.rotation.y = heading
	drive_yaw = heading
	lean = 0
	lean_rate = 0
	rider.position = at
	if at == START:
		rider.position.y += radius-RADIUS
	roll_velocity = Vector2.ZERO
	grace = 0
	jumps_left = MAX_JUMPS-1
	rider.velocity = Vector3.ZERO
	if at == START:
		update_camera(1)

func stand_up_here() -> void:
	var cookie_pose := assembly.global_transform
	var mouse_pose := mouse.global_transform
	var previous_pose := PackedFloat32Array()
	for i in milk_mesh.get_blend_shape_count():
		previous_pose.append(milk_mesh.get_blend_shape_value(i))
	var at := fallen_cookie.position
	at = Area.keep_inside(at,radius)
	var down := PhysicsRayQueryParameters3D.create(at,Vector3(at.x,-1,at.z),3)
	down.exclude = [rider.get_rid(),fallen_cookie.get_rid()]
	var support := get_world_3d().direct_space_state.intersect_ray(down)
	at.y = support.position.y + radius if not support.is_empty() else radius
	# A sphere overhanging a raised black key can rest higher than the point
	# directly below its centre. Find that height before restoring the rider.
	var seat_probe := PhysicsShapeQueryParameters3D.new()
	seat_probe.shape = rolling_shape
	seat_probe.collision_mask = 3
	seat_probe.exclude = [rider.get_rid(),fallen_cookie.get_rid()]
	seat_probe.transform.origin = at+Vector3.UP*(radius+1.4)
	seat_probe.motion = Vector3.DOWN*(radius+1.42)
	var sweep := get_world_3d().direct_space_state.cast_motion(seat_probe)
	if sweep.size()==2 and sweep[0]<1.0:
		at.y = seat_probe.transform.origin.y+seat_probe.motion.y*sweep[0]
	place_rider(at,rider.rotation.y)
	var upright := assembly.global_transform
	var riding := mouse.global_transform
	var pose_step := func(t: float) -> void:
		assembly.global_transform = cookie_pose.interpolate_with(upright,t)
		mouse.global_transform = mouse_pose.interpolate_with(riding,t)
		for i in previous_pose.size():
			milk_mesh.set_blend_shape_value(i,previous_pose[i]*(1-t))
	pose_step.call(0.0)
	standing_up = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	standing_up.tween_method(pose_step,0.0,1.0,0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func update_camera(weight: float) -> void:
	var back := Vector3(sin(camera_yaw),0,cos(camera_yaw))
	var target := rider.position + Vector3.UP*(0.95+0.5*(radius-RADIUS)+0.48*(mouse_factor-1)) - back*0.55
	var distance := 6.3
	var local := piano.to_local(rider.position)
	if local.y >= 3.95 and absf(local.x)<4.4 and local.z>1.3 and local.z<3.2:
		distance = 10.5
	if fallen_cookie:
		target = mouse.global_position + Vector3.UP*0.48*mouse_size
		distance = 4.4
	elif grapple.anchor_valid:
		var span := grapple.anchor-rider.position
		target = rider.position+span*.46
		distance = maxf(distance,span.length()*1.25)
	camera_focus = camera_focus.lerp(target,weight)
	var space := get_world_3d().direct_space_state
	var anchor := fallen_cookie.position if fallen_cookie else rider.position
	if anchor.distance_squared_to(camera_focus)>0.0001:
		var sight := space.intersect_ray(PhysicsRayQueryParameters3D.create(anchor,camera_focus,2))
		if not sight.is_empty():
			camera_focus = sight.position+sight.normal*0.20
	var close_limit := maxf(1.8, radius+0.75*mouse_factor)
	camera_distance = lerpf(camera_distance,maxf(close_limit,distance*camera_zoom),weight)
	var pitch := camera_pitch
	if fallen_cookie:
		pitch = minf(pitch+0.3,1.25)
	var offset := (back*cos(pitch) + Vector3.UP*sin(pitch))*camera_distance
	# Shorten the boom near the scenery so cupboards cannot hide the mouse.
	var reach := 1.0
	for axis in [Vector3.AXIS_X,Vector3.AXIS_Z]:
		var limit := FIELD.x*.5 if axis==Vector3.AXIS_X else FIELD.y*.5
		if axis==Vector3.AXIS_X and offset.x>0.001:
			var at_edge_z := camera_focus.z+offset.z*maxf(0,(FIELD.x*.5-camera_focus.x)/offset.x)
			if camera_focus.x>FIELD.x*.5 or (at_edge_z>=Area.DOOR_MIN and at_edge_z<=Area.DOOR_MAX):
				limit = Area.FACTORY.end.x
		limit += .4
		if absf(offset[axis]) > 0.001:
			reach = minf(reach,(signf(offset[axis])*limit-camera_focus[axis])/offset[axis])
	var end := camera_focus + offset*clampf(reach,0.04,1)
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = camera_probe
	sweep.collision_mask = 2
	sweep.transform.origin = camera_focus
	sweep.motion = end-camera_focus
	var travel := space.cast_motion(sweep)
	if travel.size() == 2 and travel[0] < 1.0:
		end = camera_focus+sweep.motion*maxf(0.001,travel[0]-0.001)
	camera.position = end
	camera.look_at(camera_focus,Vector3.UP)

func _input(event: InputEvent) -> void:
	if atelier.view_active:
		if event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed and not event.echo:
			atelier.exit_view()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if event.pressed else Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_yaw = wrapf(camera_yaw-event.screen_relative.x*0.004,-PI,PI)
		camera_pitch = clampf(camera_pitch+event.screen_relative.y*0.004,0.025,1.25)
	elif event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if is_instance_valid(grapple) and grapple.mode==grapple.Mode.AIM: grapple.cancel()

func _unhandled_input(event: InputEvent) -> void:
	if atelier.view_active: return
	var factor := 1.0
	if event is InputEventMouseButton and event.pressed:
		if event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			return
		var steps: float = event.factor if event.factor > 0 else 1.0
		factor = pow(1.20,-steps if event.button_index == MOUSE_BUTTON_WHEEL_UP else steps)
	elif event is InputEventMagnifyGesture and event.factor > 0:
		factor = 1.0/event.factor
	elif event is InputEventKey and event.pressed:
		if event.keycode in [KEY_EQUAL,KEY_PLUS,KEY_KP_ADD]:
			factor = 1.0/1.20
		elif event.keycode in [KEY_MINUS,KEY_KP_SUBTRACT]:
			factor = 1.20
		else:
			return
	else:
		return
	camera_zoom = clampf(camera_zoom*factor,0.28,6.5)
	get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey: return
	if atelier.view_active: return
	if atelier.editor.has_focus():
		if event.keycode==KEY_ESCAPE and event.pressed: atelier.editor.release_focus()
		return
	if event.keycode==KEY_T and not event.echo:
		if event.pressed:
			if not fallen_cookie and not (standing_up and standing_up.is_running()): grapple.begin_aim()
		else:
			grapple.release()
		get_viewport().set_input_as_handled()
		return
	if event.keycode==KEY_ESCAPE and event.pressed:
		grapple.cancel()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			reset_run()
		elif event.keycode == KEY_P:
			go_to_keys()
		elif event.keycode == KEY_B:
			go_to_bench()
		elif event.keycode == KEY_F:
			if parked_cookie:
				mount_cookie()
			else:
				step_off_cookie()
		elif event.keycode == KEY_G:
			go_to_factory()
		elif event.keycode == KEY_E and parked_cookie and beside_workbench() and grapple.mode==grapple.Mode.IDLE:
			open_workbench()

func _physics_process(dt: float) -> void:
	if atelier.view_active:
		apply_sizes()
		keyboard.update_contact(-1,dt,0,0)
		return
	var horizontal := float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var depth := float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	var jump := Input.is_key_pressed(KEY_SPACE)
	var balance := float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q))
	if atelier.editor.has_focus():
		horizontal = 0
		depth = 0
		jump = false
		balance = 0
	var aiming := grapple.mode==grapple.Mode.AIM
	if aiming:
		grapple.aim(dt,rider,drive_yaw,foot_offset,horizontal,depth,balance)
		depth = 0
		balance = 0
		jump = false
	if not aiming and grapple.mode!=grapple.Mode.PULL and not fallen_cookie and not (standing_up and standing_up.is_running()):
		drive_yaw = wrapf(drive_yaw-horizontal*2.55*dt,-PI,PI)
	var direction := -depth*Vector2(cos(drive_yaw),-sin(drive_yaw))
	advance(dt,direction,jump and not jump_held,balance,Input.is_key_pressed(KEY_SHIFT),drive_yaw)
	jump_held = jump

func update_piano(dt: float) -> void:
	var note := -1
	var on_lift := false
	if not fallen_cookie and rider.is_on_floor():
		var pick := PhysicsRayQueryParameters3D.create(rider.position+Vector3.UP*.08,rider.position-Vector3.UP*(foot_offset+0.18),2)
		var hit := get_world_3d().direct_space_state.intersect_ray(pick)
		if not hit.is_empty():
			note = hit.collider.get_meta("midi",-1)
			on_lift = hit.collider == lift
	var strike := clampf(0.25+roll_velocity.length()*0.035+landing_speed*0.055,0.25,1.0)
	keyboard.update_contact(note,dt,strike,minf(cookie_factor,1.0))
	if on_lift:
		lift_ascending = true
		lift_wait = 2.0
	elif lift_ascending and lift.position.y >= 51.78:
		lift_wait -= dt
		if lift_wait <= 0:
			lift_ascending = false
	var previous_height := lift.position.y
	lift.position.y = move_toward(previous_height,51.79 if lift_ascending else 0.0,10*dt)
	if on_lift:
		rider.position.y += lift.position.y-previous_height

func topple() -> void:
	grapple.cancel()
	mouse_hit.disabled = true
	edge_hit.disabled = true
	fallen_cookie = RigidBody3D.new()
	fallen_cookie.continuous_cd = true
	fallen_cookie.collision_mask |= 2
	add_child(fallen_cookie)
	fallen_cookie.global_transform = assembly.global_transform
	fallen_cookie.add_collision_exception_with(rider)
	var collider := CollisionShape3D.new()
	fallen_shape = CylinderShape3D.new()
	fallen_shape.radius = radius
	fallen_shape.height = 2.0*cookie_half_depth
	collider.shape = fallen_shape
	collider.rotation.x = PI / 2
	fallen_cookie.add_child(collider)
	assembly.reparent(fallen_cookie)
	mouse.reparent(self)
	fallen_cookie.linear_velocity = rider.get_real_velocity()
	fallen_cookie.angular_velocity = rider.basis.x * signf(lean) * maxf(absf(lean_rate),3.5) - fallen_cookie.basis.z * roll_velocity.length()/radius
	var toward_viewer := camera.global_position-mouse.global_position
	fallen_yaw = atan2(-toward_viewer.z,toward_viewer.x)
	fallen_expression.begin()
	seated_time = 0
	falls += 1

func animate_fallen_mouse(dt: float) -> void:
	var normal := fallen_cookie.global_basis.z
	if normal.y < 0:
		normal = -normal
	var seat := fallen_cookie.position + normal * (cookie_half_depth+0.08*cookie_factor)
	var upright_rim := Vector3.UP.slide(normal)
	seat += upright_rim.normalized() * radius * smoothstep(0.015,0.48,upright_rim.length())
	if normal.y > 0.92 or seated_time > 0:
		seated_time += dt
	var sit := smoothstep(0,0.32,seated_time)
	mouse.position = mouse.position.lerp(seat,1-exp(-24*dt))
	var facing := Basis(Vector3.UP,fallen_yaw + 0.06*sin(4*seated_time)*sit)
	mouse.basis = mouse.basis.orthonormalized().slerp(facing,1-exp(-10*dt)).scaled(Vector3.ONE*mouse_size)
	relax_pose(dt)
	set_pose(&"Sit",sit)
	fallen_expression.advance(dt,sit)

func animate_running_mouse(dt: float, distance: float, takeoff: bool, grounded: bool, sprinting: bool, backward: bool) -> void:
	var speed := distance/dt
	var moving := clampf(speed/(WALK_SPEED*speed_factor),0.0,1.0) if grounded else 0.0
	var fast := smoothstep(WALK_SPEED,SPRINT_SPEED*0.91,speed/speed_factor) if sprinting else 0.0
	var smoothing := 1-exp(-14.0*dt)
	run_weight = lerpf(run_weight,moving*fast,smoothing)
	walk_weight = lerpf(walk_weight,moving*(1-fast),smoothing)
	var cycle_distance := lerpf(WALK_SPEED*WALK_CYCLE_SECONDS,SPRINT_SPEED*FULL_STRIDE_SECONDS,fast)*pow(speed_factor,0.45)
	step_phase = fposmod(step_phase + (-1.0 if backward else 1.0)*distance*TAU/cycle_distance,TAU)
	var stride := sin(step_phase)
	var target := 0.0 if grounded else 0.055
	if takeoff:
		stretch_speed = 4.9
	if landing_speed > 1.8:
		stretch_speed = -minf(7.6,landing_speed*0.67)
	stretch_speed += ((target-stretch)*185.0-stretch_speed*11.0)*dt
	stretch = clampf(stretch+stretch_speed*dt,-0.32,0.28)
	# Scale around the feet. A taller pose narrows, and a compressed pose widens.
	var height := 1.0+stretch
	var width := 1.0/sqrt(height)
	mouse.scale = Vector3(width,height,width)*mouse_size
	mouse.rotation.z = 0
	mouse.position.y = foot_offset
	# Each reference pose includes sole rotation, hip bank and actual flight height.
	# Interpolating the two neighbouring poses keeps the planted foot under the body.
	var sample := step_phase*RUN_POSES.size()/TAU
	var first := floori(sample)%RUN_POSES.size()
	var second := (first+1)%RUN_POSES.size()
	var blend := fmod(sample,1.0)
	for i in RUN_POSES.size():
		var weight := 0.0
		if i == first:
			weight = 1.0-blend
		elif i == second:
			weight = blend
		set_pose(RUN_POSES[i],weight*run_weight)
		set_pose(WALK_POSES[i],weight*walk_weight)
	paw_tuck = lerpf(paw_tuck,0.0 if grounded else 1.0,1-exp(-14.0*dt))
	set_pose(&"ArmsOpen",0.80*paw_tuck)
	set_pose(&"Breath",0.12+run_weight*(0.51+0.21*stride*stride))
	set_pose(&"Tuck",paw_tuck)
	ear_speed += ((-stretch_speed*0.14-ear_lag)*128.0-10.0*ear_speed)*dt
	ear_lag = clampf(ear_lag+ear_speed*dt,-0.48,0.48)
	var flap := ear_lag*2.4
	set_pose(&"EarBack",maxf(flap,0))
	set_pose(&"EarForward",maxf(-flap,0))
	set_pose(&"TailSwing",(0.46+lean*0.12-paw_tuck*0.24)*(1-run_weight))

func advance(dt: float, direction: Vector2, jump: bool, balance := 0.0, sprinting := true, heading := NAN) -> void:
	apply_sizes()
	var bottom_offset := foot_offset
	var center := rider.position
	if fallen_cookie:
		var axis_y := absf(fallen_cookie.global_basis.z.y)
		bottom_offset = radius*sqrt(maxf(0.0,1.0-axis_y*axis_y))+cookie_half_depth*axis_y
		center = fallen_cookie.position
	var reach := mouse_capsule.radius if parked_cookie else radius+cookie_half_depth
	var pressure := .29*mouse_factor if parked_cookie else .40*cookie_factor+.18*mouse_factor+.18*cookie_half_depth
	cushion.step_pressure(dt,center,bottom_offset,reach,clampf(pressure,.20,1.15))
	landing_speed = 0.0
	if fallen_cookie:
		animate_fallen_mouse(dt)
		if fallen_cookie.position.y < -3:
			place_rider()
		elif jump:
			stand_up_here()
	elif standing_up and standing_up.is_running():
		update_piano(dt)
		update_camera(1-exp(-7*dt))
		return
	elif grapple.mode==grapple.Mode.PULL:
		var before := rider.global_position
		var pull := grapple.pull_velocity(dt,before)
		roll_velocity = Vector2.ZERO
		lean = move_toward(lean,0,3.0*dt)
		lean_rate = 0
		assembly.rotation.x = lean
		assembly.position.y = 0
		rider.velocity = pull
		rider.move_and_slide()
		animate_running_mouse(dt,0,false,false,false,false)
		grapple.after_move(dt,rider,before,pull,jump)
	else:
		var ground := rider.is_on_floor()
		grace = 0.09 if ground else maxf(0,grace-dt)
		if ground:
			jumps_left = MAX_JUMPS
		elif grace <= 0:
			jumps_left = mini(jumps_left,MAX_JUMPS-1)
		var incoming := roll_velocity
		var acceleration := 19.0 if ground or direction.is_zero_approx() else 6.0
		roll_velocity = roll_velocity.move_toward(direction*(SPRINT_SPEED if sprinting else WALK_SPEED)*speed_factor,acceleration*speed_factor*dt)
		if not parked_cookie:
			var sideways_accel := incoming.normalized().cross(roll_velocity - incoming) / dt
			var turn_load := -sideways_accel/speed_factor * minf(incoming.length()/(SPRINT_SPEED*speed_factor),1.0) if ground else 0.0
			lean_rate += (turn_load * 1.3 + balance * 16.0 - lean * 12.0 - lean_rate * 3.5) * dt
			lean += lean_rate * dt
			assembly.rotation.x = lean
			assembly.position.y = radius * (cos(lean)-1) + cookie_half_depth * absf(sin(lean))
			if ground and (not direction.is_zero_approx() or roll_velocity.length()>0.2):
				var normal := rider.get_floor_normal()
				roll_velocity += Vector2(normal.x, normal.z)*12*dt
		rider.velocity.x = roll_velocity.x
		rider.velocity.z = roll_velocity.y
		# A round wheel can roll over the small step between a held key and its neighbour.
		rider.floor_max_angle = deg_to_rad(76.0) if keyboard.pressed >= 0 else PI/4
		rider.velocity.y -= 19*dt
		var takeoff := jump and jumps_left > 0
		if takeoff:
			rider.velocity.y = JUMP_SPEED
			jumps_left -= 1
			grace = 0
		var previous := rider.position
		var vertical_speed := rider.velocity.y
		var carried := rider.get_platform_velocity()*dt if ground else Vector3.ZERO
		rider.move_and_slide()
		if not ground and rider.is_on_floor():
			landing_speed = maxf(0,-vertical_speed)
		var travel := Vector2(rider.position.x-previous.x-carried.x,rider.position.z-previous.z-carried.z)
		var distance := travel.length()
		if is_finite(heading):
			rider.rotation.y = heading
		elif distance > 0.001:
			rider.rotation.y = -travel.angle()
			drive_yaw = rider.rotation.y
		var backward := travel.dot(Vector2(rider.basis.x.x,rider.basis.x.z))<0
		if not parked_cookie:
			wheel.rotation.z -= (-distance if backward else distance)/radius
		animate_running_mouse(dt,distance,takeoff,rider.is_on_floor(),sprinting,backward)
		if rider.position.y < -3:
			falls += 1
			place_rider()
		if absf(lean) >= 0.85:
			topple()
	update_camera(1-exp(-7*dt))
	update_piano(dt)
	var recipe_name: String = COOKIE_NAMES[cookie_style] if cookie_style<3 else custom_recipe
	var shown_name := recipe_name if recipe_name.length()<=12 else recipe_name.left(11)+"…"
	hud.text = "奶鼠滚奶利奥   ·   %s" % shown_name
	if Area.FACTORY.has_point(Vector2(rider.position.x,rider.position.z)):
		hud.text = "奶利奥工厂   ·   %s" % shown_name
	if keyboard.pressed >= 0:
		var names := ["C","C♯","D","D♯","E","F","F♯","G","G♯","A","A♯","B"]
		hud.text = "%s   ·   三角钢琴   ·   %s%d" % [shown_name,names[keyboard.pressed%12],floori(keyboard.pressed/12.0)-1]
	if fallen_cookie:
		hint.text = "空格原地站起   ·   右键环视   ·   滚轮缩放   ·   R 重开"
	elif parked_cookie and grapple.mode==grapple.Mode.IDLE:
		hud.text += "   ·   步行"
		hint.text = ("F 踩上奶利奥" if nearby_cookie() else "靠近自己的奶利奥后按 F 骑上")+" · W/S 进退 · A/D 转向 · Shift 奔跑 · 空格跳 · T 钩锁 · G 工厂"
		if beside_workbench(): hint.text = "E 自制奶利奥 · "+hint.text
	elif grapple.mode==grapple.Mode.AIM:
		hint.text = "钩锁瞄准 · W/S 远近 · A/D 左右 · Q/E 降低/升高 · 松开 T 发射 · Esc 取消"
	elif grapple.mode==grapple.Mode.PULL:
		hint.text = "钩锁牵引中 · 空格脱钩起跳"
	else:
		hint.text = "F 下饼干 · W/S 进退 · A/D 转向 · Shift 冲刺 · 空格三段跳 · T 钩锁 · Q/E 平衡 · P 琴键 · B 琴凳 · G 工厂 · R 地面"
