extends Node3D
## World-aligned factory extension. Instantiate at the origin and call setup once.
const SAFE_SPAWN := Vector3(113, 1.2, 18)
const ENTRY_DIRECTION := Vector3.RIGHT
const ENTRY_HEADING := 0.0 # Bakery drives along local +X.
const BELT_TEST_POINT := Vector3(124, 1.1, 6)
const BELT_VELOCITY := Vector3(2.75, 0, 0)
const PERIMETER_HEIGHT := 4096.0
const CREAM_X := 128.0
const PRESS_X := 139.0
const PITCH := 11.0
const ENAMEL := "297870"
const DARK := "234842"
const MILK := "fff0cd"
const COPPER := "d09a55"
const RED := "bb5243"
const COCOA := "593c33"
const Finish := preload("res://SurfaceFinish.gd")
var _materials := {}
var _font := SystemFont.new()
var _products: Array[Node3D] = []
var _injector: Node3D
var _stream: MeshInstance3D
var _press: Node3D
var _belt_skin: ShaderMaterial
var _travel := 0.0

func _mat(color: String) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(color)
		m.roughness = 0.42
		m.metallic = 0.35 if color == COPPER else 0.05
		if color in [ENAMEL, MILK, RED]:
			Finish.apply(m, "ceramic", 0.9, 0.23, 0.78)
		_materials[color] = m
	return _materials[color]

func _part(parent: Node3D, mesh: Mesh, p: Vector3, color: String) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = _mat(color)
	parent.add_child(n)
	n.position = p
	return n

func _box(parent: Node3D, p: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _part(parent, m, p, color)

func _drum(parent: Node3D, p: Vector3, lower: float, upper: float, h: float, color: String) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = lower
	m.top_radius = upper
	m.height = h
	m.radial_segments = 40
	m.rings = 1
	return _part(parent, m, p, color)

func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, color: String) -> void:
	var n := _drum(parent, (a+b)*0.5, r, r, a.distance_to(b), color)
	n.quaternion = Quaternion(Vector3.UP, a.direction_to(b))

func _collider(p: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 2
	add_child(body)
	body.position = p
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	body.add_child(hit)
	return body

func _block(p: Vector3, size: Vector3, color: String) -> StaticBody3D:
	var body := _collider(p, size)
	_box(body, Vector3.ZERO, size, color)
	return body

func _label(parent: Node3D, p: Vector3, text: String, height: float, color: String, yaw := 0.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = _font
	l.font_size = 80
	l.pixel_size = height / 80.0
	l.outline_size = 0
	l.modulate = Color(color)
	parent.add_child(l)
	l.position = p
	l.rotation.y = yaw

func setup(loader: Callable) -> void:
	if not _products.is_empty(): return
	_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "DejaVu Sans"])
	_font.font_weight = 700
	_build_room()
	_build_gate()
	_build_belt()
	_build_stations()
	for i in 4:
		var carrier := Node3D.new()
		add_child(carrier)
		for part in ["OreoWafer", "VanillaLayer", "DragonWafer"]:
			var layer: Node3D = loader.call(carrier, part, Vector3.ZERO)
			layer.rotation.x = PI/2 if part == "OreoWafer" else -PI/2
			layer.scale = Vector3.ONE * 1.85
		_products.append(carrier)
	_animate()

func _build_room() -> void:
	var floor_body := _collider(Vector3(139,-0.4,19), Vector3(62,0.8,58))
	var floor_mesh := _box(floor_body, Vector3.ZERO, Vector3(62,0.8,58), MILK)
	var tiles := ShaderMaterial.new()
	tiles.shader = preload("res://factory_tiles.gdshader")
	tiles.set_shader_parameter("glaze", Finish.texture("ceramic"))
	floor_mesh.material_override = tiles
	# One continuous collision face per edge, including above the visible rail.
	for z in [-9.65,47.65]:
		_collider(Vector3(139,PERIMETER_HEIGHT/2,z), Vector3(62,PERIMETER_HEIGHT,0.7))
	_collider(Vector3(169.65,PERIMETER_HEIGHT/2,19), Vector3(0.7,PERIMETER_HEIGHT,58))
	_box(self,Vector3(139,4.75,-9.65), Vector3(62,9.5,0.7), "e3b889")
	_box(self,Vector3(169.65,3,19), Vector3(0.7,6,58), "9abca9")
	_box(self,Vector3(139,1.3,47.65), Vector3(62,2.6,0.7), ENAMEL)
	_box(self, Vector3(139,2.6,47.65), Vector3(62,0.22,0.7), COPPER)
	_box(self, Vector3(139,1.5,-9.17), Vector3(62,3,0.22), ENAMEL)
	_box(self, Vector3(139,3,-9.1), Vector3(62,0.18,0.32), COPPER)
	for x in [116,127,138,149,160]:
		_box(self, Vector3(x,6.15,-9.05), Vector3(9.8,5.5,0.3), MILK)
		_box(self, Vector3(x,6.15,-8.84), Vector3(9.38,5.06,0.16), "8dc3be")
		for dx in [-3.12,0,3.12]:
			_box(self, Vector3(x+dx,6.15,-8.70), Vector3(0.12,5.1,0.14), MILK)
		_box(self, Vector3(x,6.85,-8.70), Vector3(9.4,0.13,0.14), MILK)
	_box(self, Vector3(139,9.58,-9.45), Vector3(62,0.32,1.0), DARK)
	# Dispatch yard. Low parcel stacks leave a free loop around the central lane.
	for z in [30,40]:
		_box(self, Vector3(169.15,2.75,z), Vector3(0.25,5.4,8), DARK)
		for j in 9:
			_box(self, Vector3(168.97,0.48+j*0.53,z), Vector3(0.12,0.45,7.5), "67968a")
		_label(self, Vector3(168.86,3.3,z), "EXP  /  %02d" % (z/10), 0.92, MILK, -PI/2)
	for x in [149,157]:
		for z in [35,39]:
			var parcel := _block(Vector3(x,1.05,z),Vector3(4.2,2.1,3.4),"c38a57")
			_box(parcel,Vector3.ZERO,Vector3(0.66,2.12,3.42),MILK)
			_label(parcel, Vector3(-1.02,0,1.72), "NL", 0.49, DARK)
	# Inlaid stripes mark the walking lane and the packing bays.
	for z in [12,24]:
		_box(self,Vector3(139,0.006,z),Vector3(60,0.009,0.13),COPPER)
	for x in [119,133,147,161]:
		for dz in [-1,1]:
			_box(self,Vector3(x,0.013,18+dz*0.47),Vector3(0.20,0.012,1.28),"b9aa82").rotation.y = -dz*0.65

func _build_gate() -> void:
	for z in [10.8,25.2]:
		_block(Vector3(109.65,3.5,z),Vector3(1.25,7,1.35),ENAMEL)
		_box(self,Vector3(109.65,0.58,z),Vector3(1.48,1.16,1.65),DARK)
		_box(self,Vector3(109.65,6.55,z),Vector3(1.45,0.23,1.57),COPPER)
	_block(Vector3(109.65,8.4,18),Vector3(1.45,3.1,16.4),DARK)
	for x in [108.89,110.41]:
		var yaw := -PI/2 if x < 109 else PI/2
		_label(self,Vector3(x,8.76,18),"奶 利 奥 工 厂",1.10,MILK,yaw)
		_label(self,Vector3(x,7.5,18),"N A I L I A O    /    B I S C U I T   W O R K S",0.34,"f0c184",yaw)
		for z in [11.85,24.15]:
			_drum(self,Vector3(x,8.40,z),0.65,0.65,0.12,COPPER).rotation.z = PI/2
			_drum(self,Vector3(x+signf(x-109.65)*0.09,8.40,z),0.52,0.52,0.08,COCOA).rotation.z = PI/2
			_label(self,Vector3(x+signf(x-109.65)*0.15,8.40,z),"N",0.61,MILK,yaw)
	_box(self,Vector3(109.65,10,18),Vector3(1.8,0.22,16.65),COPPER)

func _build_belt() -> void:
	var belt := _collider(Vector3(138,0.55,4.8),Vector3(50,1.1,7.4))
	belt.constant_linear_velocity = BELT_VELOCITY
	var deck := _box(belt,Vector3.ZERO,Vector3(50,1.1,7.4),DARK)
	_belt_skin = ShaderMaterial.new()
	_belt_skin.shader = preload("res://factory_belt.gdshader")
	deck.material_override = _belt_skin
	for z in [1.08,8.52]:
		_box(self, Vector3(138,0.49,z),Vector3(49.95,0.65,0.07),ENAMEL)
		_box(self, Vector3(138,0.71,z),Vector3(49.95,0.075,0.09),COPPER)
		for x in range(114,163,2):
			_drum(self,Vector3(x,0.48,z+0.045),0.115,0.115,0.1,COPPER).rotation.x = PI/2
	# Long shallow boarding ramp on the visitor side. Top edge meets the belt flush.
	var run := 3.0
	var angle := atan2(1.1,run)
	var normal := Vector3(0,cos(angle),sin(angle))
	var ramp := _block(Vector3(138,0.55,10)-normal*0.10,Vector3(47,0.2,sqrt(run*run+1.21)),"65988a")
	ramp.rotation.x = angle
	for x in range(116,162,4):
		_box(ramp,Vector3(x-138,0.104,0),Vector3(0.09,0.008,2.5),MILK)

func _build_stations() -> void:
	var names := ["底饼  /  FEED", "注芯  /  FILL", "合盖  /  PRESS", "出品  /  PACK"]
	var centers := [117.0, CREAM_X, PRESS_X, 157.5]
	for i in centers.size():
		var x: float = centers[i]
		var housing := _block(Vector3(x,2.05,-1.7),Vector3(6.2,4.1,4.5),ENAMEL)
		_box(housing,Vector3(0,-1.8,0),Vector3(6.4,0.45,4.65),DARK)
		_box(housing,Vector3(0,1.94,0),Vector3(6.5,0.28,4.7),MILK)
		for dx in [-2.32,2.32]:
			_rod(self,Vector3(x+dx,4.05,-1),Vector3(x+dx,6.45,-1),0.2,COPPER)
			_rod(self,Vector3(x+dx,6.38,-1.1),Vector3(x+dx,6.38,3.65),0.19,COPPER)
		_box(self,Vector3(x,6.36,2.8),Vector3(5.5,0.36,2.2),DARK)
		_box(self,Vector3(x,6.55,3.97),Vector3(6.7,1.18,0.28),MILK)
		_box(self,Vector3(x-2.62,6.55,4.14),Vector3(1.12,1.05,0.09),RED)
		_label(self,Vector3(x-2.62,6.55,4.20),"%02d" % (i+1),0.58,MILK)
		_label(self,Vector3(x+0.55,6.56,4.14),names[i],0.57,DARK)
		# Analog pressure dial and a row of switchgear on the service cabinet.
		_drum(self,Vector3(x-1.6,3,0.67),0.65,0.65,0.2,COPPER).rotation.x = PI/2
		_drum(self,Vector3(x-1.6,3,0.79),0.54,0.54,0.08,MILK).rotation.x = PI/2
		_box(self,Vector3(x-1.50,3.13,0.85),Vector3(0.07,0.42,0.04),RED).rotation.z = -0.56
		for k in 9:
			var tick := (k-4)*0.50
			_box(self,Vector3(x-1.6+sin(tick)*0.43,3+cos(tick)*0.43,0.84),Vector3(0.042,0.11,0.035),DARK).rotation.z = -tick
		for j in 4:
			_box(self,Vector3(x+0.25+j*0.42,2.85,0.59),Vector3(0.18,0.62,0.15),DARK)
	# Gravity-fed magazine. Exposed wafer edges are visible between brass guides.
	for i in 7:
		_drum(self,Vector3(117,2.45+i*0.43,3.25),1.49,1.49,0.33,COCOA)
	for dx in [-1.55,1.55]:
		_rod(self,Vector3(117+dx,2.03,3.25),Vector3(117+dx,5.62,3.25),0.115,COPPER)
	_drum(self,Vector3(117,5.63,3.25),1.74,1.74,0.22,RED)
	# Spun dairy tank with jacket hoops, domed lid and delivery pipe.
	_drum(self,Vector3(CREAM_X,6.52,-1.72),2.15,2.15,4.72,MILK)
	for y in [4.34,7.85,8.74]:
		_drum(self,Vector3(CREAM_X,y,-1.72),2.21,2.21,0.16,COPPER)
	_drum(self,Vector3(CREAM_X,9.22,-1.72),2.15,0.6,0.92,ENAMEL)
	_drum(self,Vector3(CREAM_X,9.83,-1.72),0.44,0.44,0.34,COPPER)
	_rod(self,Vector3(CREAM_X,8.12,0.1),Vector3(CREAM_X,8.12,3.25),0.25,COPPER)
	_rod(self,Vector3(CREAM_X,8.12,3.25),Vector3(CREAM_X,6.2,3.25),0.25,COPPER)
	_injector = Node3D.new()
	add_child(_injector)
	_drum(_injector,Vector3(0,4.75,0),0.87,0.87,1.9,ENAMEL)
	_drum(_injector,Vector3(0,5.96,0),0.30,0.30,0.62,COPPER)
	for y in [3.92,5.49]:
		_drum(_injector,Vector3(0,y,0),0.89,0.89,0.12,COPPER)
	_drum(_injector,Vector3(0,3.36,0),0.19,0.84,0.91,COPPER)
	_stream = _drum(_injector,Vector3.ZERO,0.19,0.17,1,MILK)
	# Press carriage picks up a lid and lowers its platen onto the filled wafer.
	_press = Node3D.new()
	add_child(_press)
	_drum(_press,Vector3(0,1.82,0),0.27,0.27,3.5,COPPER)
	_drum(_press,Vector3(0,0.20,0),1.50,1.2,0.4,RED)
	_drum(self,Vector3(PRESS_X,5.67,3.25),0.82,0.82,1.02,ENAMEL)
	# A short receiving hood encloses the end of the moving product path.
	for z in [1.5,5.05]:
		_block(Vector3(160,2.75,z),Vector3(4.0,3.3,0.22),RED)
	_block(Vector3(160,4.43,3.275),Vector3(4.2,0.32,3.82),RED)
	_label(self,Vector3(160,3.25,5.18),"NL   /   04",0.66,MILK)
	# High-level service main ties the machines together behind the viewing aisle.
	_rod(self,Vector3(115,5.1,-5.4),Vector3(160,5.1,-5.4),0.26,COPPER)
	for x in centers:
		_rod(self,Vector3(x,5.1,-5.4),Vector3(x,3.4,-3.7),0.18,COPPER)

func _physics_process(dt: float) -> void:
	if _products.is_empty(): return
	_travel = fposmod(_travel + BELT_VELOCITY.x*dt, PITCH*4.0)
	_animate()

func _animate() -> void:
	_belt_skin.set_shader_parameter("travel", _travel)
	var fill_track := fposmod(_travel + PITCH*0.5, PITCH)-PITCH*0.5
	# Follow a passing carrier briefly, then return while the next biscuit approaches.
	var follow := fill_track * (1.0-smoothstep(1.0, 3.5, absf(fill_track)))
	_injector.position = Vector3(CREAM_X+follow,0,3.25)
	var fill := smoothstep(-1.0,1.0,fill_track)
	var surface_y := 1.1 + 0.425 + 0.35*fill
	_stream.visible = absf(fill_track) < 1.0
	_stream.position.y = (2.905+surface_y)*0.5
	_stream.scale.y = 2.905-surface_y
	var closed := smoothstep(-1.65,-0.12,fill_track) * (1.0-smoothstep(0.48,1.65,fill_track))
	_press.position = Vector3(PRESS_X+follow,lerpf(3.84,2.30,closed),3.25)
	for i in _products.size():
		var carrier := _products[i]
		var x := 117.0 + fposmod(_travel+i*PITCH,PITCH*4.0)
		carrier.position = Vector3(x,1.1,3.25)
		var base := carrier.get_child(0) as Node3D
		base.position.y = 0.215 + 0.93*(1.0-smoothstep(117,118.5,x))
		var cream := carrier.get_child(1) as Node3D
		var amount := smoothstep(CREAM_X-1.0,CREAM_X+1.0,x)
		cream.visible = amount > 0.005
		cream.scale = Vector3(1.85,1.85,1.85*maxf(amount,0.005))
		cream.position.y = 0.425+0.175*amount
		var lid := carrier.get_child(2) as Node3D
		lid.visible = x >= PRESS_X-1.65
		lid.position.y = 0.986 + 1.54*(1.0-smoothstep(PRESS_X-1.65,PRESS_X-0.12,x))

