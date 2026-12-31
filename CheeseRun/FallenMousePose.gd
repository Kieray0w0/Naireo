extends RefCounted
## Call after the normal Sit weight is written. Root position, physics,
## facing, input and recovery all belong to Bakery.

# Frame 0 encodes zero delay; give its worried expression one short exposure.
# Frames 6..11 form two complete sobs; replay those after the first outburst.
const DURATIONS := [0.08, 0.08, 0.08, 0.13, 0.08, 0.13, 0.08, 0.08, 0.13, 0.08, 0.13, 0.08]
# Hands to chest, mouth opening / eye squeeze, extent of both tear streams.
const POSES := [
	Vector3(.17, .27, 0), Vector3(.84, .83, .13), Vector3(.86, .85, .48),
	Vector3(.90, .89, .92), Vector3(1, 1, 1), Vector3(.86, .83, 1),
	Vector3(.86, .83, 1), Vector3(1, 1, 1), Vector3(.86, .83, 1),
	Vector3(.86, .83, 1), Vector3(1, 1, 1), Vector3(.86, .83, 1)]
const CHEST := [.0, .34, .37, .46, 1., .13, .13, 1., .13, .13, 1., .13]
const WATER := Color(.49, .81, .93, .83)
const SEGMENTS := 20
const SIDES := 8

# Draw on the deformed mesh itself. All three regions use the same lip
# coordinates and depth test, including at grazing angles.
const MOUTH_SHADER := """
shader_type spatial;
varying vec3 face_point;
uniform vec3 lip;
uniform float half_span;
uniform float corner_drop;
uniform float opening;
uniform vec4 cavity : source_color = vec4(.34,.105,.11,1.);
uniform vec4 tongue : source_color = vec4(.76,.32,.33,1.);
uniform vec4 enamel : source_color = vec4(.98,.85,.70,1.);
void vertex() {
	face_point = VERTEX;
	// Bias the coplanar lip pass toward the camera in reversed-Z clip space.
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.);
	POSITION.z += .00002 * POSITION.w;
}
void fragment() {
	if (face_point.x < lip.x - half_span * .8) { discard; }
	float u = (face_point.z - lip.z) / (half_span * (1. + .80 * opening));
	float arch = lip.y - corner_drop * u*u;
	float v = (face_point.y - arch) / (half_span * (.055 + 1.08 * opening));
	// Rounded corners and a raised lower lip, as in the sobbing reference.
	if (pow(abs(u), 2.8) + pow(abs(v), 2.25) > 1.) { discard; }
	vec3 ink = cavity.rgb * mix(.55, 1., clamp(-v, 0., 1.));
	if (opening > .04) {
		vec2 tooth = vec2((abs(u) - .153) / .148, (v - 1.) / .40);
		if (pow(abs(tooth.x), 3.) + pow(abs(tooth.y), 3.) < 1.) {
			ink = enamel.rgb;
		}
		vec2 tip = vec2((u-.04) / .69, (v + .99) / .43);
		if (dot(tip, tip) < 1.) { ink = tongue.rgb; }
	}
	ALBEDO = ink;
	ROUGHNESS = .82;
	SPECULAR = .12;
}
"""

var _milk: MeshInstance3D
var _rest_transform := Transform3D.IDENTITY
var _effects: MeshInstance3D
var _geometry := ImmediateMesh.new()
var _mouth := ShaderMaterial.new()
var _previous_overlay: Material
# Center of the crease and its two tips, in mesh-local space.
var _lip := PackedVector3Array()
var _lip_deltas := {}
var _water_material := StandardMaterial3D.new()
var _drops: Array[MeshInstance3D] = []
var _indices := {}
var _active := false
var _frame := 0
var _elapsed := 0.0
var _water_phase := 0.0
var _chest := 0.0

func bind(mouse: Node3D, milk_mesh: MeshInstance3D) -> void:
	clear()
	if is_instance_valid(_effects):
		_effects.queue_free()
	_milk = milk_mesh
	_rest_transform = _milk.transform
	_indices.clear()
	for i in _milk.get_blend_shape_count():
		_indices[_milk.mesh.get_blend_shape_name(i)] = i
	_bind_lip()
	_water_material.vertex_color_use_as_albedo = true
	_water_material.vertex_color_is_srgb = true
	_water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_material.cull_mode = BaseMaterial3D.CULL_BACK
	_water_material.roughness = .19
	_effects = MeshInstance3D.new()
	_effects.name = "FallenMouseExpression"
	_effects.mesh = _geometry
	_effects.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mouse.add_child(_effects)
	_drops.clear()
	var bead := SphereMesh.new()
	bead.radius = 1
	bead.height = 2
	bead.radial_segments = 10
	bead.rings = 5
	var water := StandardMaterial3D.new()
	water.albedo_color = WATER
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = .27
	bead.material = water
	for i in 4:
		var drop := MeshInstance3D.new()
		drop.mesh = bead
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_effects.add_child(drop)
		_drops.append(drop)
	_effects.hide()

func begin() -> void:
	clear()
	_active = true

func clear() -> void:
	_active = false
	_frame = 0
	_elapsed = 0.0
	_water_phase = 0.0
	_chest = 0.0
	_hide_mouth()
	if is_instance_valid(_milk):
		_milk.transform = _rest_transform
	if is_instance_valid(_effects):
		_effects.transform = Transform3D.IDENTITY
		_effects.hide()
		_geometry.clear_surfaces()
	_weight(&"FallClutch", 0)
	_weight(&"FallWail", 0)
	_weight(&"FallBlink", 0)
	_weight(&"FallHeave", 0)

func _weight(key: StringName, value: float) -> void:
	if is_instance_valid(_milk) and _indices.has(key):
		_milk.set_blend_shape_value(_indices[key], value)

func advance(dt: float, seated: float) -> void:
	if not _active or not is_instance_valid(_effects):
		return
	if seated <= 0:
		_hide_mouth()
		return
	var sit := clampf(seated, 0, 1)
	_lift_face(sit)
	_elapsed += maxf(dt, 0)
	while _elapsed >= DURATIONS[_frame]:
		_elapsed -= DURATIONS[_frame]
		_frame = _next_frame()
	var next := _next_frame()
	var mix_amount := smoothstep(.42, 1.0, _elapsed / float(DURATIONS[_frame]))
	var pose: Vector3 = POSES[_frame].lerp(POSES[next], mix_amount) * sit
	_weight(&"FallClutch", pose.x)
	_weight(&"FallWail", pose.y)
	var blink := lerpf(.53, 1., smoothstep(.05,.72,_elapsed / float(DURATIONS[0]))) if _frame == 0 else 1.
	_weight(&"FallBlink", blink * smoothstep(0., .42, sit))
	_chest = lerpf(CHEST[_frame], CHEST[next], mix_amount) * sit
	_weight(&"FallHeave", _chest)
	_water_phase = fposmod(_water_phase + maxf(dt, 0) * 3.45, 1.0)
	_geometry.clear_surfaces()
	_effects.visible = pose.y > .015
	_update_mouth(pose.y if _effects.visible else 0.0)
	if not _effects.visible:
		return
	for side: float in [-1.0, 1.0]:
		_update_drops(side, pose.z, sit)
	if pose.z > .005:
		_geometry.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_water_material)
		for side: float in [-1.0,1.0]:
			_tear(side,pose.z,sit)
		_geometry.surface_end()

func _next_frame() -> int:
	return _frame + 1 if _frame + 1 < POSES.size() else 6

func _lift_face(sit: float) -> void:
	var camera := _milk.get_viewport().get_camera_3d()
	if not camera:
		return
	# Rock back on the seated haunches as the viewer looks down. The tears
	# and lip keep the same registration as the mesh during the sob.
	var actor := _effects.get_parent_node_3d()
	var sight := actor.to_local(camera.global_position) - Vector3(0, .8, 0)
	var elevation := atan2(sight.y, Vector2(sight.x, sight.z).length())
	var tilt := clampf(elevation - .35, 0., .72) * sit
	var turn := Basis(Vector3.BACK, tilt)
	var hip := Vector3(-.12, .17, 0)
	var rock := Transform3D(turn, hip - turn * hip)
	_milk.transform = rock * _rest_transform
	_effects.transform = rock

# Cross sections measured on the subdivided GLB every .04 from height .90.
# Components are front depth, fore/aft radius, and lateral radius.
const FACE_ROWS := [
	Vector3(.46531,.43684,.490), Vector3(.48675,.43218,.470),
	Vector3(.50733,.43491,.455), Vector3(.52437,.44281,.445),
	Vector3(.53546,.43717,.432), Vector3(.53953,.43020,.421),
	Vector3(.53726,.41881,.410), Vector3(.52886,.40819,.401),
	Vector3(.51637,.39771,.393), Vector3(.49996,.38637,.385)]

func _face(y: float, z: float, sit: float, offset: float) -> Vector3:
	var sample := clampf((y-.90)/.04, 0, FACE_ROWS.size()-1)
	var row := mini(floori(sample), FACE_ROWS.size()-2)
	var ring: Vector3 = FACE_ROWS[row].lerp(FACE_ROWS[row+1], sample-row)
	var x := ring.x + ring.y * (sqrt(maxf(0, 1.0 - (z/ring.z)*(z/ring.z))) - 1.0)
	return Vector3(x + offset - .028*smoothstep(.65,1.3,y)*sit,
		y - .32*smoothstep(.06,1.1,y)*sit, z) + Vector3(-.023,.048,0)*_chest

func _bind_lip() -> void:
	_lip.clear()
	_lip_deltas.clear()
	# The headless dummy renderer does not retain blend-shape surface arrays.
	if DisplayServer.get_name() == "headless":
		return
	var mesh := _milk.mesh as ArrayMesh
	if mesh == null:
		return
	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface)
		if material == null or material.resource_name != "Mouth crease":
			continue
		var points: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		var bounds := AABB(points[0], Vector3.ZERO)
		for p in points:
			bounds = bounds.expand(p)
		var shapes := mesh.surface_get_blend_shape_arrays(surface)
		for z: float in [bounds.get_center().z, bounds.position.z, bounds.end.z]:
			var ring := PackedInt32Array()
			for i in points.size():
				if absf(points[i].z - z) < bounds.size.z * .025:
					ring.append(i)
			_lip.append(_ring_center(points, ring))
			for i in shapes.size():
				var target := _ring_center(shapes[i][Mesh.ARRAY_VERTEX], ring)
				if mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED:
					target -= _lip[-1]
				if not target.is_zero_approx():
					if not _lip_deltas.has(i):
						_lip_deltas[i] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
					_lip_deltas[i][_lip.size()-1] = target
		if _mouth.shader == null:
			_mouth.shader = Shader.new()
			_mouth.shader.code = MOUTH_SHADER
		return

func _ring_center(points: PackedVector3Array, ring: PackedInt32Array) -> Vector3:
	var center := Vector3.ZERO
	for index in ring:
		center += points[index]
	return center / ring.size()

func _update_mouth(opening: float) -> void:
	if opening <= 0 or _lip.is_empty():
		_hide_mouth()
		return
	var posed := _lip.duplicate()
	for i: int in _lip_deltas:
		var weight := _milk.get_blend_shape_value(i)
		for j in posed.size():
			posed[j] += _lip_deltas[i][j] * weight
	_mouth.set_shader_parameter("lip", posed[0])
	_mouth.set_shader_parameter("half_span", (posed[2].z - posed[1].z) * .5)
	_mouth.set_shader_parameter("corner_drop", posed[0].y - (posed[1].y + posed[2].y) * .5)
	_mouth.set_shader_parameter("opening", opening)
	if _milk.material_overlay != _mouth:
		_previous_overlay = _milk.material_overlay
		_milk.material_overlay = _mouth

func _hide_mouth() -> void:
	if is_instance_valid(_milk) and _milk.material_overlay == _mouth:
		_milk.material_overlay = _previous_overlay
	_previous_overlay = null

func _tear(side: float, extent: float, sit: float) -> void:
	# Begin at the outer eyelid, flare sideways, then pour down beside the feet.
	var previous := PackedVector3Array()
	var previous_normals := PackedVector3Array()
	for i in SEGMENTS + 1:
		var f := float(i) / SEGMENTS
		var t := f * extent
		var origin := _face(1.241, side*.27, sit, .025)
		var center := origin + Vector3(.075*t, .37*t - 1.23*t*t, side*.74*t)
		center.y += .039*t*sin(TAU*(_water_phase - 1.6*t))
		var tangent := Vector3(.075, .37 - 2.46*t, side*.74).normalized()
		var up := tangent.cross(Vector3.RIGHT).normalized()
		var front := up.cross(tangent).normalized()
		var wave := sin(TAU*(_water_phase - 1.6*t + .035*side))
		var radius := (.040 + .010*wave + .026*t)*smoothstep(0,.14,extent)
		radius *= lerpf(1, .07, smoothstep(.69,1,f))
		var ring := PackedVector3Array()
		var normals := PackedVector3Array()
		for j in SIDES:
			var a := TAU*j/SIDES
			var n := front*cos(a) + up*sin(a)
			ring.append(center + n*radius)
			normals.append(n)
		if i > 0:
			for j in SIDES:
				var k := (j+1)%SIDES
				_water_vertex(previous[j], previous_normals[j])
				_water_vertex(ring[j], normals[j])
				_water_vertex(ring[k], normals[k])
				_water_vertex(previous[j], previous_normals[j])
				_water_vertex(ring[k], normals[k])
				_water_vertex(previous[k], previous_normals[k])
		previous = ring
		previous_normals = normals

func _water_vertex(point: Vector3, normal: Vector3) -> void:
	var edge_light := smoothstep(.14,.82,normal.y*.56+normal.x*.73)
	_geometry.surface_set_color(WATER.lerp(Color(.86,.96,1,.90),edge_light*.72))
	_geometry.surface_set_normal(normal)
	_geometry.surface_add_vertex(point)

func _update_drops(side: float, extent: float, sit: float) -> void:
	var first := 0 if side < 0 else 2
	for i in 2:
		var drop := _drops[first+i]
		var t := fposmod(_water_phase + .27*i + .04*side, 1.0)
		drop.visible = extent > (.8 if i == 0 else .97)
		var size := .030*sin(PI*t)*smoothstep(.80,1,extent)
		drop.scale = Vector3(1,.78,1.42)*maxf(size,.0001)
		if i == 0:
			drop.position = _face(1.241, side*.27, sit, .025) + Vector3(0,.34*t-.32*t*t,side*(.12+.31*t))
		else:
			drop.position = Vector3(.32, .036+.36*t*(1-t), side*(.95+.16*t))
