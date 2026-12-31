extends StaticBody3D

# The grid fits the opening inside the bevel of the Blender cushion.
const COLS := 63
const ROWS := 23
const CELL := 0.625
const HALF := Vector2((COLS-1)*CELL,(ROWS-1)*CELL)*0.5
var heights := PackedFloat32Array()
var speeds := PackedFloat32Array()
var contact_shape := HeightMapShape3D.new()
var surface_texture: ImageTexture
var settling := false
var previous_contact := false
var previous_point := Vector2.ZERO
var previous_reach := 0.0
var previous_depth := 0.0

func _ready() -> void:
	collision_layer = 2
	heights.resize(COLS*ROWS)
	speeds.resize(COLS*ROWS)
	contact_shape.map_width = COLS
	contact_shape.map_depth = ROWS
	contact_shape.map_data = heights
	var hit := CollisionShape3D.new()
	hit.shape = contact_shape
	hit.scale = Vector3.ONE*CELL
	add_child(hit)
	var plane := PlaneMesh.new()
	plane.size = 2*HALF
	plane.subdivide_width = COLS-2
	plane.subdivide_depth = ROWS-2
	var renderer := MeshInstance3D.new()
	renderer.mesh = plane
	renderer.extra_cull_margin = 1.5
	var material := ShaderMaterial.new()
	material.shader = preload("res://cushion.gdshader")
	surface_texture = ImageTexture.create_from_image(height_image())
	material.set_shader_parameter("heights",surface_texture)
	material.set_shader_parameter("grid",Vector2(COLS,ROWS))
	material.set_shader_parameter("cell",CELL)
	material.set_shader_parameter("leather",preload("res://SurfaceFinish.gd").texture("leather"))
	material.set_shader_parameter("grain",preload("res://SurfaceFinish.gd").texture("leather",true))
	renderer.material_override = material
	add_child(renderer)

func height_image() -> Image:
	return Image.create_from_data(COLS,ROWS,false,Image.FORMAT_RF,heights.to_byte_array())

func surface_y(local: Vector3) -> float:
	var uv := (Vector2(local.x,local.z)+HALF)/CELL
	var x := clampi(floori(uv.x),0,COLS-2)
	var z := clampi(floori(uv.y),0,ROWS-2)
	var i := z*COLS+x
	var fx := clampf(uv.x-x,0,1)
	return CELL*lerpf(lerpf(heights[i],heights[i+1],fx),
		lerpf(heights[i+COLS],heights[i+COLS+1],fx),clampf(uv.y-z,0,1))

func step_pressure(dt: float, center: Vector3, bottom_offset: float, footprint: float, load_depth: float) -> void:
	var local := to_local(center)
	var inside := absf(local.x)<HALF.x and absf(local.z)<HALF.y
	var contact := false
	if inside:
		var gap := local.y-bottom_offset-surface_y(local)
		contact = gap>=-0.40 and gap<=0.18
	var reach := maxf(1.25,footprint*1.75)
	var point := Vector2(local.x,local.z)
	if not settling and contact == previous_contact:
		if not contact or (point.distance_squared_to(previous_point)<0.0001 and is_equal_approx(reach,previous_reach) and is_equal_approx(previous_depth,load_depth)):
			return
	previous_contact = contact
	previous_point = point
	previous_reach = reach
	previous_depth = load_depth
	var still_moving := false
	for z in range(1,ROWS-1):
		var dz := (z*CELL-HALF.y-local.z)/reach
		for x in range(1,COLS-1):
			var i := z*COLS+x
			var target := 0.0
			if contact:
				var dx := (x*CELL-HALF.x-local.x)/reach
				var rr := dx*dx+dz*dz
				if rr<5.0:
					var border := minf(minf(x,COLS-1-x),minf(z,ROWS-1-z))*CELL
					var edge := smoothstep(0,1.05,border)
					target = -load_depth*exp(-1.3*rr)*edge/CELL
			if target==0 and heights[i]==0 and speeds[i]==0:
				continue
			speeds[i] += (125*(target-heights[i])-18*speeds[i])*dt
			heights[i] += speeds[i]*dt
			if absf(target-heights[i])<0.00025 and absf(speeds[i])<0.001:
				heights[i] = target
				speeds[i] = 0
			else:
				still_moving = true
	# The raycast, rider and fallen rigid body all use the same profile as the mesh.
	contact_shape.map_data = heights
	surface_texture.update(height_image())
	settling = still_moving
