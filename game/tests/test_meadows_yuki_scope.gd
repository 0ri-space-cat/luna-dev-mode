extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Scope = preload("res://scripts/meadows/yuki_target_scope.gd")


func _initialize() -> void:
	call_deferred("_test")


func _row(cards: Array[Dictionary], category: String) -> Dictionary:
	for card in cards:
		if card.species == category:
			return card
	return {}


func _test() -> void:
	root.content_scale_size = Vector2i(1280,720)
	root.size = Vector2i(1280,720)
	var world := Entry.instantiate()
	world.qa_placeholder_cat = true
	root.add_child(world)
	await physics_frame

	var cards := Scope.catalog(world)
	assert(_row(cards, "cat").ids.is_empty() and _row(cards, "cat").one.is_empty())
	assert(_row(cards, "cat").all == "Все кошки в Этернии")
	assert(_row(cards, "turtle").is_empty(), "A reserved QA animal is not added as content.")
	assert(_row(cards, "player").all.is_empty())
	assert(Scope.species_of(world, "DONUT") == "", "The initially stowed donut is not in the world.")
	assert(_row(cards, "fox").ids == [world.FOX_ID])

	assert(world.notebook._spawn_cat("SCOPE_CAT_B"))
	assert(world.notebook._spawn_cat("SCOPE_CAT_A"))
	var other = world.entities.get_entity("SCOPE_CAT_B")
	var local = world.entities.get_entity("SCOPE_CAT_A")
	other.location_id = "TEST_OTHER_LOCATION"
	var all := {"species": "cat", "scope": "world"}
	var screen := {"species": "cat", "scope": "screen"}
	var one := {"species": "cat", "scope": "one", "id": "SCOPE_CAT_A"}
	assert(Scope.resolve(world, all) == ["SCOPE_CAT_A", "SCOPE_CAT_B"])
	assert(Scope.resolve(world, screen) == ["SCOPE_CAT_A"])
	assert(Scope.resolve(world, one) == ["SCOPE_CAT_A"])
	assert(Scope.catalog(world, "creatures").filter(func(row): return row.species == "cat")[0].one == ["SCOPE_CAT_A"])
	assert(Scope.resolve(world, all, func(id): return id.ends_with("_B")) == ["SCOPE_CAT_B"])
	assert(Scope.label(world, one) == "Кошка")
	assert(Scope.label(world, screen) == "Все кошки на экране")
	assert(not Scope.matches(world, screen, other.entity_id))
	assert(Scope.matches(world, all, other.entity_id))

	var before: Vector2 = local.position
	local.position += Vector2(10000, 0)
	assert(Scope.candidates(world, "cat", "one").is_empty(), "The single-body picker only offers visible bodies.")
	assert(Scope.resolve(world, one) == ["SCOPE_CAT_A"], "The binding does not retarget just because the cat is off-camera.")
	local.position = before
	other.set_stowed(true)
	assert(Scope.resolve(world, all) == ["SCOPE_CAT_A"])
	other.set_stowed(false)
	world.entities.unregister_entity(local.entity_id)
	assert(Scope.resolve(world, one).is_empty(), "A removed entity never aliases another cat.")
	assert(Scope.resolve(world, all) == ["SCOPE_CAT_B"])
	assert(Scope.resolve(world, {"species": "fox", "id": "SCOPE_CAT_B", "scope": "one"}).is_empty())
	assert(Scope.resolve(world, {"species": "cat", "scope": "unknown"}).is_empty())

	print("YUKI TARGET SCOPE OK: catalogue, screen, global registry, exact ID, predicate, viewport, stow and removal.")
	world.queue_free()
	await process_frame
	quit(0)
