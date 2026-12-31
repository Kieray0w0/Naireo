extends SceneTree
## godot --path CheeseRun --resolution 480x480 --script <this script> -- <output folder>
var game
var output: String
var center: Vector3
var camera: Camera3D
func _initialize(): call_deferred("capture")
func shot(label: String, angle := 12.0):
	var a := deg_to_rad(angle)
	camera.position = center + game.mouse.global_basis.orthonormalized()*Vector3(cos(a), .095, sin(a))*5
	camera.look_at(center)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var side := mini(image.get_width(),image.get_height())
	image = image.get_region(Rect2i((image.get_width()-side)/2,(image.get_height()-side)/2,side,side))
	image.resize(400,400,Image.INTERPOLATE_LANCZOS)
	if image.save_png(output.path_join(label+".png")) != OK: quit(1)
func capture():
	output = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	game = load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for child in game.get_children():
		if child is CanvasLayer: child.hide()
	game.place_rider(Vector3(11,1.15,-64),0)
	var actor: Node3D = game.mouse
	var mesh: MeshInstance3D = game.milk_mesh
	for i in 330:
		await physics_frame
		game.advance(1./60,Vector2.ZERO,false,1. if i>15 and not game.fallen_cookie else 0.)
	if not game.fallen_cookie or game.seated_time<1.:
		quit(2)
		return
	game.fallen_cookie.freeze = true
	actor.rotation.y = -PI/2
	game.fallen_expression.clear()
	camera = game.camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = 2.03*actor.global_basis.get_scale().y
	center = actor.global_position + Vector3.UP*.79*actor.global_basis.get_scale().y
	var p = game.fallen_expression
	for i in mesh.get_blend_shape_count(): mesh.set_blend_shape_value(i,0)
	await shot("standing")
	game.set_pose(&"Sit",1)
	p.begin()
	var times := [0.,.08,.16,.24,.37,.45,.58,.66,.74,.87,.95,1.08]
	var prev := 0.
	for i in times.size():
		p.advance(times[i]-prev + (.000001 if i==0 else 0.),1.)
		prev = times[i]
		await shot("cry-%02d"%i)
	await shot("side",80.)
	p.begin()
	for i in 58:
		p.advance(0. if i==0 else .02,1.)
		await shot("motion-%02d"%i)
	p.begin()
	p.advance(times[-1]+.000001,1.)
	var overlay := mesh.material_overlay
	mesh.material_overlay = null
	await shot("no-overlay")
	var hidden := ShaderMaterial.new()
	hidden.shader = Shader.new()
	hidden.shader.code = "shader_type spatial; void fragment(){discard;}"
	var hidden_indices := []
	for i in mesh.mesh.get_surface_count():
		if mesh.mesh.surface_get_material(i).resource_name in ["Eye reflection","Sage green iris","Deep olive pupil","Mouth crease"]:
			hidden_indices.append(i)
			mesh.set_surface_override_material(i,hidden)
	await shot("no-face")
	for i in hidden_indices: mesh.set_surface_override_material(i,null)
	mesh.material_overlay = overlay
	var saved := {}
	for i in mesh.mesh.get_surface_count():
		var skin := mesh.get_active_material(i) as StandardMaterial3D
		if skin and skin.normal_enabled:
			saved[i] = mesh.get_surface_override_material(i)
			var flat := skin.duplicate() as StandardMaterial3D
			flat.normal_enabled = false
			mesh.set_surface_override_material(i, flat)
	await shot("no-normal-map")
	for i in saved:
		var hard := mesh.get_active_material(i).duplicate() as StandardMaterial3D
		hard.normal_enabled = true
		hard.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
		mesh.set_surface_override_material(i, hard)
	await shot("standard-diffuse")
	for i in saved: mesh.set_surface_override_material(i, saved[i])
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	await shot("no-cast")
	for light: DirectionalLight3D in game.find_children("*","DirectionalLight3D",true,false):
		light.shadow_enabled = false
	await shot("lights-no-shadows")
	p.clear()
	game.set_pose(&"Sit",0)
	await shot("standing-no-cast")
	quit()






