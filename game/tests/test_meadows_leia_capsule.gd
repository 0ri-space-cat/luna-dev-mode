extends SceneTree
const Scene = preload("res://scenes/meadows/interface_demo.tscn")
const Art = preload("res://scripts/meadows/leia_capsule_art.gd")


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	root.size = Vector2i(1280,800)
	var view = Scene.instantiate()
	view.qa_turtle_enabled = true
	root.add_child(view)
	await physics_frame
	if is_instance_valid(view._turtle_palette_panel):
		view._turtle_palette_panel.queue_free()
		view._turtle_palette_panel = null
	var fox = view._fox
	var turtle = view._turtle
	var capsule = view.utility_artifacts.capsule
	var care = view.utility_artifacts.tama_shell
	assert(view.hud.activate_tool("tamagotchi"))
	assert(Art.texture(true) == Art.texture(false))
	var off := Art.texture(false).get_image()
	var on := Art.texture(true).get_image()
	assert(off.get_size() == on.get_size() and off.get_used_rect() == on.get_used_rect())
	assert(off.get_data() == on.get_data())
	for y in off.get_height():
		for x in off.get_width():
			assert(off.get_pixel(x,y).a == on.get_pixel(x,y).a)
	var out := OS.get_environment("CAPSULE_PROOF")
	if not out.is_empty():
		assert(Art.texture(false).get_image().save_png(out.path_join("Покебол пустой.png")) == OK)
		assert(Art.texture(true).get_image().save_png(out.path_join("Покебол полный.png")) == OK)
	await _key(KEY_ENTER)
	assert(care.visible and not care._occupied and not care._create.visible and not care._toggle.visible)
	assert(not view.utility_artifacts.tama_creation.visible)
	await _proof("Покебол — пустой.png")
	await _key(KEY_ESCAPE)
	_walk_near(view,fox)
	assert(fox.set_parameter("ai_enabled",false))
	assert(fox.set_parameter("speed",1.28))
	assert(fox.record.set_parameter("health",50))
	var anchor: Vector2 = view._hack_pick_rect(fox).get_center()
	await _mouse(anchor)
	assert(capsule.aim(anchor) == fox)
	await _key(KEY_Q)
	assert(capsule.busy() and not capsule.occupied())
	await _key(KEY_Q)
	await create_timer(.40).timeout
	assert(capsule.occupied() and capsule.body == fox and fox.stowed and not fox.visible)
	assert(view.entities.get_entity(fox.entity_id) == fox)
	assert(view.hud.showcase_tool_art("tamagotchi") == Art.texture(true))
	await _proof("Покебол — после ловли.png")
	await _key(KEY_ENTER)
	assert(care.visible and care._occupied and not care._create.visible and not care._toggle.visible)
	assert(care._heading.text == fox.record.display_name and not care._title.visible and care._portrait.texture != null)
	assert(care._middle_meter_title.text == "Энергия" and not care._feedback.visible)
	assert(care.get_rect().size.y == 410.0)
	var starting_energy: float = capsule.care.energy
	var starting_mood: float = capsule.care.mood
	var initial_cap: float = fox.capsule_max_stamina()
	assert(fox.capsule_personal and not turtle.capsule_personal and not view.actor.capsule_personal)
	await _click(care._care.treat)
	assert(fox.get_parameter("health") == 60 and is_equal_approx(capsule.care.energy,starting_energy))
	assert(is_equal_approx(capsule.care.mood,starting_mood))
	await _click(care._care.wash)
	assert(is_equal_approx(capsule.care.energy,starting_energy+.15))
	assert(fox.capsule_max_stamina() > initial_cap and fox.get_parameter("health") == 60)
	await _click(care._care.sleep)
	assert(capsule.care.energy == 1.0 and fox.capsule_max_stamina() == 100.0)
	assert(capsule.care.mood == starting_mood)
	await _click(care._care.play)
	assert(capsule.care.mood > starting_mood and capsule.care.energy == 1.0 and not care._feedback.visible)
	await _proof("Покебол — уход.png")
	await _key(KEY_ESCAPE)
	# A click outside the playable world must not spend the captive.
	assert(not capsule.use(Vector2(-7,-7)) and capsule.occupied())
	var point: Vector2 = view.utility_artifacts.summons.find_support(fox.body_size)
	assert(point.is_finite())
	await _mouse(root.get_canvas_transform()*point)
	await _key(KEY_Q)
	await create_timer(.40).timeout
	assert(not capsule.occupied() and not fox.stowed and fox.visible)
	assert(view.entities.get_entity(fox.entity_id) == fox)
	assert(is_equal_approx(fox.get_parameter("speed"),1.28) and not fox.get_parameter("ai_enabled"))
	assert(fox.get_parameter("health") == 60 and view.hud.showcase_tool_art("tamagotchi") == Art.texture(false))
	assert(fox.capsule_personal and fox.capsule_max_stamina() == 100.0)
	var normal: float = fox.movement_multiplier()
	capsule.care.mood = .12
	capsule.tick(.01)
	assert(fox.movement_multiplier() < normal*.9)
	assert(is_equal_approx(fox.get_parameter("speed"),1.28) and not turtle.capsule_personal)
	fox.capsule_stamina = 10.0
	fox.jump()
	assert(fox.motion.grounded)
	fox.capsule_stamina = 50.0
	fox.jump()
	assert(not fox.motion.grounded and is_equal_approx(fox.capsule_stamina,34.0))
	fox.motion.reset_on_surface(fox.position,view.actor.motion.elevation)
	_walk_near(view,turtle)
	await _mouse(view._hack_pick_rect(turtle).get_center())
	await _key(KEY_Q)
	await create_timer(.40).timeout
	assert(capsule.occupied() and capsule.body == turtle and turtle.capsule_personal and not fox.capsule_personal)
	print("LEIA CAPSULE MEADOWS OK: empty, aimed Q, one exact creature, HUD states, care, safe release, edited fox and turtle")
	quit()


func _walk_near(view: Node, pet: Node) -> void:
	var point: Vector2 = pet.position-Vector2(65,0)
	view.actor.position = point
	view.actor.motion.reset_on_surface(point,pet.motion.elevation)
	view.actor.location_id = pet.location_id


func _mouse(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	root.push_input(event,true)
	await process_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	await process_frame


func _click(control: Control) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = control.get_global_rect().get_center()
	event.pressed = true
	root.push_input(event,true)
	var up := event.duplicate() as InputEventMouseButton
	up.pressed = false
	root.push_input(up,true)
	await process_frame


func _proof(file: String) -> void:
	var out := OS.get_environment("CAPSULE_PROOF")
	if out.is_empty(): return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out.path_join(file)) == OK)
