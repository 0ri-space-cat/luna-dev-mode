extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const FOX := &"MEADOWS_FOX"
var proof := OS.get_environment("MEADOWS_FOX_ALARM_PROOF")

func _initialize() -> void:
	call_deferred("_test")


func _shot(name: String) -> void:
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join(name + ".png")) == OK)


func _trial(slot: int) -> void:
	var scene = Entry.instantiate()
	root.add_child(scene)
	await physics_frame
	var fox = scene.entities.get_entity(FOX)
	assert(is_instance_valid(fox) and fox.get_parameter("ai_enabled"))
	fox._rest = 20.0 # Keep the scout at the contact point; AI remains enabled.
	scene.actor.position = Vector2(510,450)
	scene.actor.motion.reset_on_surface(scene.actor.position,0.0)
	fox.position = Vector2(708,453)
	fox.motion.reset_on_surface(fox.position,0.0)
	scene.cam.position_smoothing_enabled = false
	for i in 5:
		await physics_frame
	var start: Vector2 = fox.position
	assert(not scene.shows_creature_health(fox))
	fox.take_nonlethal_damage(1)
	assert(not scene.shows_creature_health(fox), "No reveal from ambient damage.")
	fox.heal_body(1)
	var health: int = fox.get_parameter("health")
	assert(scene.magic.select(slot))
	var motion := InputEventMouseMotion.new()
	motion.position = scene.get_viewport().get_canvas_transform() * (start + Vector2(0,-45))
	scene._input(motion)
	var cast := InputEventKey.new()
	cast.keycode = KEY_Q
	cast.pressed = true
	if slot == 0:
		await _shot("00-idle")
	var modifier:=InputEventKey.new()
	modifier.keycode=KEY_SHIFT
	modifier.physical_keycode=KEY_SHIFT
	modifier.pressed=true
	scene._input(modifier)
	scene._input(cast)
	cast.pressed=false
	scene._input(cast)
	modifier.pressed=false
	scene._input(modifier)
	for tick in 59:
		await physics_frame
		if fox.spell_fright_remaining > 0.0:
			break
	assert(fox.spell_fright_remaining > 0.0, "Reaction starts only after spell contact")
	for tick in 11:
		await physics_frame
	assert(scene._fox_cel._fox_material.get_shader_parameter("alarm") > .9)
	match slot:
		0, 2:
			assert(fox.get_parameter("health") < health and scene.shows_creature_health(fox))
			assert(fox.spell_flee_remaining > 0.0 and fox._panic_running)
			assert(scene._fox_cel.pose == "panic")
			assert(fox.position.x > start.x + 9.0)
			assert(fox.velocity.length() > 77.0, "Flight is noticeably faster than the former walk.")
		1:
			assert(fox.is_alchemically_frozen() and not fox._panic_running)
			assert(fox.position.is_equal_approx(start) and fox.get_parameter("health") == health)
		3:
			assert(not fox._panic_running and fox.spell_flee_remaining == 0.0)
			assert(fox.position.x > start.x + 6.0 and fox.get_parameter("health") == health)
	await _shot("%02d-contact" % [slot+1])
	for i in 119:
		await physics_frame
	assert(not fox._panic_running and fox.spell_fright_remaining == 0.0)
	assert(scene._fox_cel._fox_material.get_shader_parameter("alarm") == 0.0)
	scene.queue_free()
	await process_frame


func _test() -> void:
	root.content_scale_size = Vector2i(1280,720)
	root.size = Vector2i(1280,720)
	for slot in 4:
		await _trial(slot)
	print("MEADOWS FOX ALARM OK: all four real hits, scoped morph, fire/lightning escape, ice/wind and recovery")
	quit()
