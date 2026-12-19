extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const FOX := "MEADOWS_FOX"

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var actor = meadow.actor
	var fox = meadow.entities.get_entity(FOX)
	actor.position = fox.position - Vector2(57,0)
	actor.motion.reset_on_surface(actor.position, 0.0)
	meadow.moon.direction = &"east"
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = meadow._hack_pick_rect(fox).get_center()
	meadow._input(click)
	assert(meadow._target == FOX and meadow.editor.visible)
	meadow.editor.show_tab("Физика")
	for key: String in ["size", "gravity_scale", "mass", "bounciness"]:
		var slider := meadow.editor.controls[key] as HSlider
		var original := slider.value
		slider.value += slider.step
		assert(absf(slider.value - original) < .11 and slider.value > original, key)
		if key == "mass":
			assert(slider.exp_edit and slider.ratio > .15 and slider.ratio < .6)
	var edits: Dictionary = meadow.editor.pending.duplicate()
	assert(meadow.commit_target(FOX, edits))
	for key: String in edits:
		assert(is_equal_approx(float(fox.get_parameter(key)), float(edits[key])), key)
	click.position = meadow._hack_pick_rect(fox).get_center()
	meadow._input(click)
	meadow.editor.show_tab("Поведение")
	var speed := meadow.editor.controls["speed"] as HSlider
	var old_speed := speed.value
	speed.value += speed.step
	var next_speed := speed.value
	assert(next_speed - old_speed < .11 and next_speed > old_speed)
	assert(meadow.commit_target(FOX, {"speed": next_speed, "behavior_mode": "CHASE", "target_group":"LUNA"}))
	assert(is_equal_approx(fox.get_parameter("speed"), next_speed))
	var starting_distance: float = actor.position.distance_to(fox.position)
	for i: int in 120: await physics_frame
	var stopped: Vector2 = fox.position
	var closed_distance: float = actor.position.distance_to(stopped)
	assert(closed_distance < starting_distance - 5.0, "Fox never approached")
	assert(closed_distance >= fox.foot_radius() + actor.foot_radius() + 5.0, "Fox reached Luna's feet")
	for i: int in 60:
		await physics_frame
		assert(fox.position.distance_to(stopped) < 1.5, "Fox jitters instead of holding space")
	actor.position -= Vector2(42,0)
	actor.motion.reset_on_surface(actor.position, 0.0)
	for i: int in 90: await physics_frame
	assert(fox.position.distance_to(stopped) > 10.0, "Fox must resume chase")
	print("MEADOWS FINE PARAMETERS AND STABLE CHASE OK")
	quit()
