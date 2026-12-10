extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var wand


func _initialize() -> void:
	call_deferred("_test")


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _screen(point: Vector2) -> Vector2:
	return meadow.get_viewport().get_canvas_transform() * point


func _test() -> void:
	meadow = Entry.instantiate()
	root.add_child(meadow)
	await _frames(3)
	wand = meadow.fire
	var animal = meadow.spawn_entity({"id": "ICE_TEST_YETI", "category": "yeti",
		"label": "Проверка льда", "material": "FABRIC"}, Vector2(520, 378), 0.0)
	assert(is_instance_valid(animal))
	animal.reparent(meadow.layer, true)
	wand.add_target(animal, load(meadow.WORLD + "firewood_test.svg"))
	meadow.magic.select(1)
	assert(meadow.request_cast_at(_screen(Vector2(520, 356))))
	for i in 20:
		await physics_frame
		if wand.releases == 1:
			break
	assert(wand.releases == 1 and is_equal_approx(meadow.mana, 92.0))
	await _frames(45)
	assert(wand.last_receiver == &"ICE_TEST_YETI" and animal.thermal_state.get("mode") == "frozen")
	assert(not meadow.request_cast_at(_screen(Vector2(195, 440))))
	await _frames(35)
	assert(meadow.request_cast_at(_screen(Vector2(559, 492))))
	await _frames(65)
	assert(wand.last_receiver == wand.STONE)
	assert(meadow.entities.get_entity(String(wand.STONE)).thermal_state.is_empty())
	print("MEADOWS ICE OK: single debit, physical target, compatible freeze, no freeze on stone")
	meadow.queue_free()
	await process_frame
	quit(0)
