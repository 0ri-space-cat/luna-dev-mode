extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Profile = preload("res://scripts/meadows/turtle_coat_profile.gd")

func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var scene = Entry.instantiate()
	scene.qa_turtle_palette_enabled = true
	root.add_child(scene)
	await physics_frame
	var panel = scene._turtle_palette_panel
	var art = scene._turtle_cel
	var body = scene._turtle
	assert(is_instance_valid(panel) and panel.apply_button.disabled)
	assert(art.coat_palette == &"original" and scene._fox_cel.coat_palette == &"original")
	assert(Profile.SPECTRUM.size() == 11)
	assert(Profile.swatches_at(0.0) == Profile.swatches_at(1.0))
	for i in Profile.SPECTRUM.size():
		var stop := Profile.spectrum_at(float(i)/float(Profile.SPECTRUM.size()-1))
		var exact: StringName = stop["to"] if float(stop["t"]) > .99 else stop["from"]
		assert(exact == Profile.SPECTRUM[i])
	assert(Profile.spectrum_at(NAN).is_empty())
	var emerald := 0.4
	var snow := 0.6
	var left := Profile.swatches_at(emerald)
	var right := Profile.swatches_at(snow)
	assert(right[4].get_luminance() > left[4].get_luminance())
	for value in [0.4,0.45,0.50,0.55,0.60,0.83]:
		panel.slider.value = value
		# Initial thumb is parked at 0.4 without auto-applying anything.
		if value == 0.4:
			panel.amount_changed.emit(value)
		assert(art.coat_palette == &"original", "Dragging only repaints the UI sample.")
		assert(panel.preview_material.get_shader_parameter(&"coat_enabled"))
		var swatches := Profile.swatches_at(value)
		for index in [1,4,7]:
			var slot: StringName = {1:&"fur_mid",4:&"accent_mid",7:&"trim_mid"}[index]
			var preview_col: Color = panel.preview_material.get_shader_parameter(slot)
			assert(preview_col.is_equal_approx(swatches[index]))
	assert(not panel.apply_button.disabled)
	var size_before: float = body.get_parameter("size")
	panel.apply_button.pressed.emit()
	var effect = scene._turtle_paint_fx
	assert(is_instance_valid(effect) and not effect.committed)
	assert(not scene._paint_turtle_spectrum(.26), "Reject a second concurrent edit.")
	effect.set_process(false)
	effect.advance(effect.paint_time()-.01)
	assert(art.coat_palette == &"original" and not effect.committed)
	effect.advance(.02)
	assert(effect.committed and art.coat_palette == &"blend")
	assert(is_equal_approx(size_before,body.get_parameter("size")), "The color panel does not change size.")
	var first_color: Color = art.material.get_shader_parameter(&"accent_mid")
	assert(first_color.is_equal_approx(Profile.swatches_at(.83)[4]))
	effect.advance(2.0)
	await process_frame
	await process_frame
	assert(not is_instance_valid(scene._turtle_paint_fx))
	scene._turtle_paint_rng.seed = 25
	var event := InputEventKey.new()
	event.physical_keycode = KEY_R
	event.ctrl_pressed = true
	event.shift_pressed = true
	event.pressed = true
	scene._input(event)
	var quick = scene._turtle_paint_fx
	assert(is_instance_valid(quick))
	quick.set_process(false)
	assert(is_equal_approx(size_before,body.get_parameter("size")))
	quick.advance(quick.paint_time() + .01)
	assert(not is_equal_approx(size_before,body.get_parameter("size")))
	assert(not first_color.is_equal_approx(art.material.get_shader_parameter(&"accent_mid")))
	assert(scene._fox_cel.coat_palette == &"original")
	assert(scene.entities.get_entity("MEADOWS_TURTLE") == body)
	print("MEADOWS TURTLE SPECTRUM OK: all hue stops, continuous preview, deferred print, random color/size, same entity")
	scene.queue_free()
	await process_frame
	quit(0)
