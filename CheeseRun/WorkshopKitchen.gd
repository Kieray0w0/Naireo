extends Node3D
## Assemble layers over local z = [0, depth], with the first contact face at zero.
## Call frame_stack after changing the depth or the selected face.

const Finish := preload("res://SurfaceFinish.gd")
const WORLD_FLOOR := Vector3(-42, 0, 86)
const TOP_HEIGHT := 1.8
const TABLE_SIZE := Vector3(7.0, 0.24, 4.2)
const TABLE_CENTER_Z := -0.36
const PLATE_TOP := 0.085
const MOUSE_SEAT := Vector3(-1.65, 0, -0.57)
const STACK_X := 0.49
var layer_root := Node3D.new()
var _pivot := Node3D.new()
var _spectator_seat := Node3D.new()
var _camera: Camera3D
var _preview_light: DirectionalLight3D
var _mounted := false
var _previous_camera: Camera3D
var _right_panel_fraction := 0.0
var _depth := 0.0
var _materials := {}

func setup(loader: Callable, standalone := true) -> void:
	if _pivot.get_parent() != null:
		return
	add_child(_pivot)
	_pivot.add_child(layer_root)
	layer_root.name = "Layers"
	if standalone:
		_create_camera()
		_camera.environment = Environment.new()
		_camera.environment.background_mode = Environment.BG_COLOR
		_camera.environment.background_color = Color("687771")
		_camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_camera.environment.ambient_light_color = Color.WHITE
		_camera.environment.ambient_light_energy = 0.38
		_preview_light = DirectionalLight3D.new()
		add_child(_preview_light)
		_preview_light.rotation_degrees = Vector3(-52, -32, 0)
		_preview_light.light_energy = 0.65
		_preview_light.shadow_enabled = true
		_preview_light.directional_shadow_max_distance = 16
	_counter()
	_props()
	add_child(_spectator_seat)
	_spectator_seat.visible = standalone
	_spectator_seat.position = MOUSE_SEAT
	_spectator_seat.rotation.y = -atan2(-MOUSE_SEAT.z, STACK_X - MOUSE_SEAT.x)
	var mouse: Node3D = loader.call(_spectator_seat, "MilkMouse", Vector3.ZERO)
	for player: AnimationPlayer in mouse.find_children("*", "AnimationPlayer", true, false):
		player.stop()
		player.active = false
	for body: MeshInstance3D in mouse.find_children("*", "MeshInstance3D", true, false):
		if body.find_blend_shape_by_name(&"Sit") >= 0:
			body.transform = Transform3D.IDENTITY
			for i in body.get_blend_shape_count():
				body.set_blend_shape_value(i, 1.0 if body.mesh.get_blend_shape_name(i) == &"Sit" else 0.0)
	frame_stack(0.0, false)

func mount_world(parent: Node3D) -> void:
	if _mounted:
		return
	_spectator_seat.hide()
	if is_instance_valid(_preview_light):
		_preview_light.free()
	if is_instance_valid(_camera):
		_camera.free()
	if get_parent() == null:
		parent.add_child(self)
	elif get_parent() != parent:
		reparent(parent, false)
	position = WORLD_FLOOR + Vector3.UP * TOP_HEIGHT
	_mounted = true
	var body := StaticBody3D.new()
	body.name = "WorkbenchCollider"
	body.collision_layer = 2
	body.collision_mask = 0
	add_child(body)
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(TABLE_SIZE.x, TOP_HEIGHT, TABLE_SIZE.z)
	hit.shape = shape
	body.add_child(hit)
	hit.position = Vector3(0, -TOP_HEIGHT * 0.5, TABLE_CENTER_Z)

func return_position() -> Vector3:
	return to_global(Vector3(0, -TOP_HEIGHT, TABLE_CENTER_Z + TABLE_SIZE.z * 0.5 + 5.0))

func _create_camera() -> void:
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(_camera)
	_camera.make_current()

func enter_view() -> bool:
	if not _mounted or is_instance_valid(_camera):
		return false
	_previous_camera = get_viewport().get_camera_3d()
	_create_camera()
	_frame_camera()
	_spectator_seat.show()
	return true

func frame_beside_panel(panel_fraction: float) -> void:
	_right_panel_fraction = clampf(panel_fraction, 0.0, 0.85)
	_frame_camera()

func exit_view() -> bool:
	if not _mounted or not is_instance_valid(_camera):
		return false
	_spectator_seat.hide()
	if is_instance_valid(_previous_camera) and _previous_camera.is_inside_tree():
		_previous_camera.make_current()
	_camera.free()
	_previous_camera = null
	return true

func frame_stack(depth: float, flipped: bool) -> void:
	_depth = maxf(depth, 0.0)
	_pivot.position = Vector3(STACK_X, PLATE_TOP + _depth * 0.5, 0)
	_pivot.rotation.x = PI * 0.5 if flipped else -PI * 0.5
	layer_root.position.z = -_depth * 0.5
	_frame_camera()

func _enter_tree() -> void:
	if get_viewport() is SubViewport:
		get_viewport().msaa_3d = Viewport.MSAA_2X
	get_viewport().size_changed.connect(_frame_camera)
	_frame_camera.call_deferred()

func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_frame_camera)

func _frame_camera() -> void:
	if not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return
	var size_px := get_viewport().get_visible_rect().size
	var aspect := size_px.x / maxf(1, size_px.y)
	var subject_height := maxf(1.58, PLATE_TOP + _depth)
	var target := Vector3(-0.30, subject_height * 0.52, -0.22)
	var direction := Vector3(0.24, 0.69, 1.0).normalized()
	_camera.position = target + direction * (7.0 + _depth)
	_camera.look_at_from_position(_camera.global_position, to_global(target), global_basis.y.normalized())
	_camera.size = maxf(5.12 / maxf(aspect * (1.0 - _right_panel_fraction), 0.01), 1.70 + subject_height * 0.78)
	_camera.h_offset = _camera.size * aspect * _right_panel_fraction * 0.5
	_camera.far = maxf(32, _depth * 2.0 + 20.0)

func _mat(color: String) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(color)
		material.roughness = 0.67
		_materials[color] = material
	return _materials[color]

func _item(parent: Node3D, mesh: Mesh, pos: Vector3, color: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _mat(color)
	parent.add_child(node)
	node.position = pos
	return node

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _item(parent, mesh, pos, color)

# Turn a ceramic cross-section (radius, height) from the foot to the inside floor.
func _pot(pos: Vector3, profile: PackedVector2Array, color: String) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var p := profile[i]
		var q := profile[i + 1]
		var normal := Vector2(q.y - p.y, p.x - q.x).normalized()
		for j in 64:
			for corner in [0, 1, 2, 2, 1, 3]:
				var a := TAU * (j + (int(corner) % 2)) / 64.0
				var point := p if int(corner) < 2 else q
				surface.set_normal(Vector3(cos(a)*normal.x, normal.y, sin(a)*normal.x))
				surface.add_vertex(Vector3(cos(a)*point.x, point.y, sin(a)*point.x))
	_item(self, surface.commit(), pos, color)

func _stick(parent: Node3D, start: Vector3, end: Vector3, radius: float, color: String) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = start.distance_to(end)
	var node := _item(parent, mesh, (start + end) * 0.5, color)
	node.quaternion = Quaternion(Vector3.UP, start.direction_to(end))

func _counter() -> void:
	Finish.apply(_mat("9f7855"), "walnut", 0.55, 0.28, 0.9)
	_box(self, Vector3(0,-TABLE_SIZE.y*.5,TABLE_CENTER_Z), TABLE_SIZE, "9f7855")
	var base_height := TOP_HEIGHT - TABLE_SIZE.y
	_box(self, Vector3(0,-TABLE_SIZE.y-base_height*.5,TABLE_CENTER_Z),
		Vector3(TABLE_SIZE.x-.18,base_height,TABLE_SIZE.z-.18), "586e67")

func _props() -> void:
	var plate := Vector3(STACK_X,0,0)
	_pot(plate, PackedVector2Array([Vector2(.70,0),Vector2(.87,.035),Vector2(1.08,.104),Vector2(1.09,.12),Vector2(1.045,.126),Vector2(.87,PLATE_TOP),Vector2(0,PLATE_TOP)]), "9db6a9")
	var linen := Node3D.new()
	add_child(linen)
	linen.position = Vector3(1.68,0.014,-1.01)
	linen.rotation.y = -0.29
	Finish.apply(_mat("ded6b9"), "weave", 2.8, 0.35, 0.9)
	_box(linen, Vector3.ZERO, Vector3(1.62,.028,1.3), "ded6b9")
	for x in [-.67,-.62,.62,.67]:
		_box(linen,Vector3(x,.015,0),Vector3(.022,.003,1.30),"6b8c83")
	var axis := Vector3(.96,0,-.27).normalized()
	var pin := Vector3(.28,.17,-1.42)
	_stick(self,pin-axis*.92,pin+axis*.92,.058,"995d3b")
	_stick(self,pin-axis*.61,pin+axis*.61,.168,"ca9567")
	_pot(Vector3(1.95,.028,-1.02), PackedVector2Array([Vector2(.23,0),Vector2(.25,.045),Vector2(.39,.125),Vector2(.48,.26),Vector2(.51,.36),Vector2(.49,.38),Vector2(.455,.35),Vector2(.405,.22),Vector2(.28,.105),Vector2(.15,.074),Vector2(0,.074)]),"668b83")
	var crock := Vector3(-2.75,0,-1.18)
	_pot(crock,PackedVector2Array([Vector2(.24,0),Vector2(.28,.04),Vector2(.30,.58),Vector2(.31,.63),Vector2(.27,.64),Vector2(.25,.59),Vector2(.23,.09),Vector2(0,.09)]),"b99178")
	for tip in [Vector3(-.24,1.16,.04), Vector3(.13,1.28,-.07)]:
		_stick(self,crock+Vector3(0,.24,0),crock+tip,.032,"9a714c")
		var spoon := _item(self,SphereMesh.new(),crock+tip,"ae8054")
		spoon.scale = Vector3(.20,.33,.074)
		spoon.rotation.z = -tip.x
