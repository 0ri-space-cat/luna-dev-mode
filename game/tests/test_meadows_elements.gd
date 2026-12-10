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
	meadow.qa_wood_enabled = true
	meadow.qa_stone_enabled = true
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
	meadow.magic.select(2)
	var hp: int = animal.get_parameter("health")
	assert(meadow.request_cast_at(_screen(Vector2(520, 356))))
	await _frames(42)
	assert(wand.last_receiver == &"ICE_TEST_YETI")
	assert(animal.get_parameter("health") < hp and not animal.electric_charge.is_empty())
	assert(wand.fx.target_outline.size() >= 3, "gold contour follows a real contact")
	await _frames(94)
	assert(meadow.request_cast_at(_screen(Vector2(559, 492))))
	await _frames(37)
	assert(wand.last_receiver == wand.STONE and wand.fx.target_outline.is_empty())
	assert(meadow.entities.get_entity(String(wand.STONE)).electric_charge.is_empty())
	print("MEADOWS BOLT OK: conductive contact, no golden outline or charge on stone")
	await _frames(65)
	var light = _wind_body("WIND_TEST_LIGHT", Vector2(347, 416), 1.0)
	var heavy = _wind_body("WIND_TEST_HEAVY", Vector2(347, 469), 3.0)
	meadow.magic.select(3)
	meadow.mana = 100.0

	assert(meadow.request_cast_at(_screen(Vector2(545, 440))))
	for i in 20:
		await physics_frame
		if wand.terminal == &"gust":
			break
	assert(wand.terminal == &"gust" and is_equal_approx(meadow.mana, 94.0))
	await _frames(8)
	assert(light.position.x > heavy.position.x and heavy.position.x > 347.0)
	print("MEADOWS WIND OK: shared mana, genuine directional impulse scaled by mass")
	meadow.queue_free()
	await process_frame
	quit(0)

func _wind_body(identity: String, point: Vector2, mass: float) -> Node:
	var body = meadow.spawn_entity({"id": identity, "category": "prop", "label": "Проверка ветра",
		"material": "WOOD"}, point, 0.0)
	assert(is_instance_valid(body))
	assert(body.set_parameter("pickable", true) and body.set_parameter("mass", mass))
	return body
