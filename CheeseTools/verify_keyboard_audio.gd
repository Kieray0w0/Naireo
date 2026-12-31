extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var kb = load("res://PianoKeyboard.gd").new()
	root.add_child(kb)
	AudioServer.set_bus_mute(0,true)
	var captures: Array[AudioEffectCapture] = []
	for i in kb.voices.size():
		AudioServer.add_bus()
		var bus = AudioServer.bus_count-1
		var channel = "Measure%d" % i
		AudioServer.set_bus_name(bus,channel)
		var effect = AudioEffectCapture.new()
		effect.buffer_length = 1.5
		AudioServer.add_bus_effect(bus,effect)
		kb.voices[i].bus = channel
		captures.append(effect)
	var rate = int(AudioServer.get_mix_rate())
	var count = int(rate * 0.70)
	var stream = FileAccess.open(ProjectSettings.globalize_path("res://../CheeseTools/piano_measurement.bin"),FileAccess.WRITE)
	stream.store_32(rate)
	stream.store_32(count)
	for first in range(21,109,8):
		for voice in kb.voices: voice.stop()
		await create_timer(0.08).timeout
		for c in captures: c.clear_buffer()
		for i in 8: kb.update_contact(first+i,0.0,0.65)
		var limit = Time.get_ticks_msec()+3000
		while captures[7].get_frames_available()<count:
			await process_frame
			if Time.get_ticks_msec()>limit:
				print("No capture ",captures[7].get_frames_available())
				quit(1)
				return
		for c in captures:
			stream.store_buffer(c.get_buffer(count).to_byte_array())
	stream.close()
	print("Captured 88 samples from the keyboard voice buses at ",rate," Hz")
	quit(0)
