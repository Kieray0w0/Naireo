extends Node3D

const KEY_PITCH := 0.149
const NATURAL_DEPTH := 0.94
const SHARP_DEPTH := 0.60
const SHARP_WIDTH := 0.084
const REAR := 1.655
# Offsets from the join between two naturals leave evenly spaced stems in each group.
const SHARP_OFFSETS := {1:-0.014,3:0.014,6:-0.021,8:0.0,10:0.021}
const WHITE_TOP := 4.16
const BLACK_TOP := 4.235
var keys := {}
var pressed := -1
var moving := {}
var samples := {}
var voices: Array[AudioStreamPlayer] = []
var next_voice := 0
var last_voice: AudioStreamPlayer
var dampers := {}

# Cross sections narrow toward the top of each key, catching light along its lip.
func key_mesh(size: Vector3, sharp: bool, left_cut: float, right_cut: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[PackedVector3Array] = []
	var bevel := 0.006 if sharp else 0.004
	for band in 4:
		var inset: float = [bevel,0.0,0.0,bevel][band]
		if sharp and band >= 2:
			inset += 0.005
		var half_x := size.x/2-inset
		var half_z := size.z/2-inset
		var cut := 0.005
		var y: float = [-size.y/2,-size.y/2+bevel,size.y/2-bevel,size.y/2][band]
		var row := PackedVector3Array()
		var shoulder := -size.z/2+SHARP_DEPTH+0.004+inset
		var outline := PackedVector2Array([Vector2(-half_x+left_cut,-half_z),Vector2(half_x-right_cut,-half_z)])
		if right_cut > 0:
			outline.append(Vector2(half_x-right_cut,shoulder))
			outline.append(Vector2(half_x,shoulder))
		outline.append_array(PackedVector2Array([Vector2(half_x,half_z-cut),
			Vector2(half_x-cut,half_z),Vector2(-half_x+cut,half_z),Vector2(-half_x,half_z-cut)]))
		if left_cut > 0:
			outline.append(Vector2(-half_x,shoulder))
			outline.append(Vector2(-half_x+left_cut,shoulder))
		for p in outline:
			row.append(Vector3(p.x,y,p.y))
		rows.append(row)
	for i in rows[0].size():
		var j := (i+1)%rows[0].size()
		for band in 3:
			for v: Vector3 in [rows[band][i],rows[band][j],rows[band+1][i],
				rows[band][j],rows[band+1][j],rows[band+1][i]]:
				tool.add_vertex(v)
	for band in [0,3]:
		var polygon := PackedVector2Array()
		for point: Vector3 in rows[band]:
			polygon.append(Vector2(point.x,point.z))
		var indices := Geometry2D.triangulate_polygon(polygon)
		if band == 0:
			indices.reverse()
		for index in indices:
			tool.add_vertex(rows[band][index])
	tool.generate_normals()
	return tool.commit()

func _ready() -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("f0e4c9")
	white.roughness = 0.34
	var black := StandardMaterial3D.new()
	black.albedo_color = Color("2e2827")
	black.roughness = 0.29
	var finish := preload("res://SurfaceFinish.gd")
	finish.apply(white,"keytop",2.3,0.44,0.79)
	finish.apply(black,"walnut",1.55,0.32,0.71)
	var sharp_size := Vector3(SHARP_WIDTH,0.09,SHARP_DEPTH)
	var natural_size := Vector3(KEY_PITCH-0.003,0.18,NATURAL_DEPTH)
	var meshes := {}
	var white_count := 0
	for note in range(21,109):
		var sharp := SHARP_OFFSETS.has(note%12)
		var x := (white_count-26.0)*KEY_PITCH
		var top := BLACK_TOP if sharp else WHITE_TOP
		var size := sharp_size if sharp else natural_size
		var left_cut := 0.0
		var right_cut := 0.0
		if sharp:
			x += float(SHARP_OFFSETS[note%12])
		else:
			x += KEY_PITCH/2
			white_count += 1
			if note > 21 and SHARP_OFFSETS.has((note-1)%12):
				left_cut = SHARP_WIDTH/2+float(SHARP_OFFSETS[(note-1)%12])+0.002
			if note < 108 and SHARP_OFFSETS.has((note+1)%12):
				right_cut = SHARP_WIDTH/2-float(SHARP_OFFSETS[(note+1)%12])+0.002
		var key := AnimatableBody3D.new()
		key.sync_to_physics = false
		key.collision_layer = 2
		key.set_meta("midi",note)
		add_child(key)
		key.position = Vector3(x,top-size.y/2,REAR+size.z/2)
		key.set_meta("rest_y",key.position.y)
		key.set_meta("depth",size.z)
		if sharp:
			add_key_hit(key,size,Vector3.ZERO)
		else:
			var back_depth := SHARP_DEPTH+0.004
			add_key_hit(key,Vector3(size.x,size.y,size.z-back_depth),Vector3(0,0,back_depth/2))
			add_key_hit(key,Vector3(size.x-left_cut-right_cut,size.y,back_depth),
				Vector3((left_cut-right_cut)/2,0,(back_depth-size.z)/2))
		var face := MeshInstance3D.new()
		var profile := Vector3(left_cut,right_cut,size.z)
		if not meshes.has(profile):
			meshes[profile] = key_mesh(size,sharp,left_cut,right_cut)
		face.mesh = meshes[profile]
		face.material_override = black if sharp else white
		key.add_child(face)
		keys[note] = key
	for root in range(21,109,12):
		samples[root] = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path("res://sounds/note_%d.wav" % root))
	for i in 8:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voice.volume_db = -9
		voices.append(voice)

func add_key_hit(key: AnimatableBody3D, size: Vector3, offset: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var hit := CollisionShape3D.new()
	hit.shape = shape
	key.add_child(hit)
	hit.position = offset

func update_contact(note: int, dt: float, strength := 0.45, load_factor := 1.0) -> void:
	var held_angle := 0.030*load_factor
	if note >= 0 and note == pressed and not is_equal_approx(keys[note].rotation.x,held_angle) and not moving.has(note):
		moving[note] = 0.0
	if note != pressed:
		if pressed >= 0:
			if not moving.has(pressed):
				moving[pressed] = 0.0
			if last_voice:
				dampers[last_voice] = 0.0
		pressed = note
		if note >= 0:
			if not moving.has(note):
				moving[note] = 0.0
			var root := 21+12*floori((note-21)/12.0)
			var voice := voices[next_voice]
			next_voice = (next_voice+1)%voices.size()
			dampers.erase(voice)
			voice.volume_db = lerpf(-16,-4,strength)
			voice.stream = samples[root]
			voice.pitch_scale = pow(2.0,(note-root)/12.0)
			voice.play()
			last_voice = voice
	for voice: AudioStreamPlayer in dampers.keys():
		voice.volume_db -= 38.0*dt
		if not voice.playing or voice.volume_db < -55:
			voice.stop()
			dampers.erase(voice)
	for n: int in moving.keys():
		var key: AnimatableBody3D = keys[n]
		var target := held_angle if n == pressed else 0.0
		var angle := key.rotation.x
		var speed := float(moving[n])
		var omega := 33.0 if n == pressed else 24.0
		speed += ((target-angle)*omega*omega-1.68*omega*speed)*dt
		angle += speed*dt
		if absf(angle-target)<0.00014 and absf(speed)<0.002:
			angle = target
			moving.erase(n)
		else:
			moving[n] = speed
		key.rotation.x = angle
		key.position.y = float(key.get_meta("rest_y"))-sin(angle)*float(key.get_meta("depth"))/2
