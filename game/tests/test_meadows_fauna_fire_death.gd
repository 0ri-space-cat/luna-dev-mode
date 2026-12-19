extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var fox
var capture := OS.get_environment("MEADOWS_FIRE_DEATH_CAPTURE")


func _initialize() -> void:
	call_deferred("_test")


func _place(body, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point, 0.0)


func _setup() -> void:
	meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	fox = meadow._fox
	assert(fox.set_parameter("ai_enabled",false))
	meadow.cam.position_smoothing_enabled = false
	_place(meadow.actor,Vector2(510,450))
	_place(fox,Vector2(708,453))
	for i in 5:
		await physics_frame


func _cast(slot: int) -> void:
	assert(meadow.magic.select(slot))
	var point: Vector2 = root.get_canvas_transform() * (fox.position + Vector2(0,-45))
	assert(meadow.request_cast_at(point))
	for i in 75:
		await physics_frame
		if not meadow.fire.terminal.is_empty():
			break
	assert(meadow.fire.last_receiver == &"MEADOWS_FOX")


func _shot(name: String) -> void:
	if capture.is_empty():
		return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(capture.path_join(name)) == OK)


func _test() -> void:
	root.size = Vector2i(1280,800)
	await _setup()
	fox.take_nonlethal_damage(99)
	assert(fox.get_parameter("health") == 1 and fox.get_parameter("alive"))
	await _cast(0)
	assert(fox.get_parameter("health") == 0 and not fox.get_parameter("alive"), "Real lethal fire contact must not leave the fox artificially at 1 HP")
	assert(fox.thermal_state.is_empty() and fox.is_in_early_revival_window() and fox.visible)
	var edges: Array[int] = []
	var last: bool = fox.visible
	for i in 250:
		await physics_frame
		if i == 7:
			await _shot("01-death-visible.png")
		if fox.visible != last:
			edges.append(i)
			last = fox.visible
		if i == 125:
			assert(fox.is_in_early_revival_window())
	assert(not fox.visible and not fox.is_in_early_revival_window())
	assert(edges.size() >= 16 and edges.front() < 21, str(edges))
	var early_interval := (edges[3] - edges[0]) / 3.0
	var middle_interval := (edges[11] - edges[8]) / 3.0
	var final_interval := (edges[edges.size()-1] - edges[edges.size()-4]) / 3.0
	assert(early_interval > middle_interval and middle_interval > final_interval, str(edges))
	await _shot("02-death-hidden.png")
	var dead_record: Dictionary = fox.life_snapshot()
	assert(dead_record["health"] == 0 and fox.restore_life(dead_record))
	var impossible := dead_record.duplicate()
	impossible["alive"] = true
	impossible["respawn_remaining"] = 0.0
	assert(not fox.restore_life(impossible), "An alive snapshot cannot carry zero HP")
	assert(not fox.set_parameter("alive",true), "The existing early revival deadline remains in effect")
	fox.death_remaining = .01
	await physics_frame
	await physics_frame
	assert(fox.get_parameter("alive") and fox.visible and fox.get_parameter("health") == fox.get_parameter("max_health"))

	meadow.queue_free()
	await process_frame
	await _setup()
	fox.take_nonlethal_damage(96)
	await _cast(0)
	assert(fox.get_parameter("alive") and fox.get_parameter("health") == 2, "Singe alone is not enough")
	for i in 100:
		if not fox.get_parameter("alive"):
			break
		await physics_frame
	assert(fox.get_parameter("health") == 0 and not fox.get_parameter("alive") and fox.thermal_state.is_empty(), "Ongoing burn can finish the fox too")
	assert(fox.set_parameter("alive",true) and fox.get_parameter("health") == 100)
	meadow.queue_free()
	await process_frame

	await _setup()
	fox.take_nonlethal_damage(99)
	await _cast(2)
	for i in 90:
		await physics_frame
	assert(fox.get_parameter("health") == 1 and fox.get_parameter("alive"), "Electricity stays on its existing nonlethal path")
	print("MEADOWS FIRE DEATH OK: lethal contact, lethal burn, quick progressive blink, same revival window and respawn; blink edges ", edges)
	quit()
