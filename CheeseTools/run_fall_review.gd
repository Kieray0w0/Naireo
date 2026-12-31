extends SceneTree
var game
var folder := ProjectSettings.globalize_path("res://../CheeseTools/stride_comparison")
func _initialize(): call_deferred("check")
func capture(name: String, target: Vector3, offset: Vector3) -> void:
	game.camera.position=target+offset
	game.camera.look_at(target,Vector3.UP)
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	image.resize(600,338,Image.INTERPOLATE_LANCZOS)
	image.save_png(folder+"/"+name+".png")
func check():
	game=load("res://Bakery.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for child in game.get_children():
		if child is CanvasLayer: child.hide()
	game.place_rider(Vector3(11,1.2,-64))
	var record := false
	var frames := 0
	for i in 175:
		await physics_frame
		var before: float=game.step_phase
		game.advance(1.0/60,Vector2.RIGHT if i>12 else Vector2.ZERO,false)
		if i>65 and game.step_phase<before: record=true
		if record:
			var strength := 0.0
			for name in game.RUN_POSES: strength+=game.milk_mesh.get_blend_shape_value(game.pose_indices[name])
			if strength<0.96: quit(1);return
			var target: Vector3=game.rider.position+Vector3(0,1.70,0)
			await capture("game-run-%02d" % frames,target,Vector3(1.4,.22,4.15))
			frames+=1
			if frames==25: break
	if frames!=25: quit(2);return
	game.place_rider(Vector3(11,1.15,-64),-PI/2)
	game.camera_yaw = 0
	game.camera_pitch=0.25
	game.update_camera(1)
	var show_frames := 0
	var saw_tears := false
	for i in 450:
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false,1.0 if i>15 and not game.fallen_cookie else 0.0)
		if i>=20 and i%2==0 and show_frames<81:
			var center: Vector3=game.mouse.global_position+Vector3.UP*0.72
			await capture("game-fall-%03d" % show_frames,center,Vector3(.4,.67,4.3))
			show_frames+=1
		if game.fallen_expression._effects.visible and game.milk_mesh.get_blend_shape_value(game.pose_indices[&"FallWail"])>0.8:
			saw_tears=true
	if not saw_tears or not game.fallen_cookie or game.seated_time<4: quit(3);return
	game.advance(1.0/60,Vector2.ZERO,true)
	for i in 55:
		await physics_frame
		game.advance(1.0/60,Vector2.ZERO,false)
	print('Full stride captured: ',frames,', crying seated: ',saw_tears,', stood up: ',not game.fallen_cookie)
	quit(0 if not game.fallen_cookie and not game.fallen_expression._effects.visible else 4)
