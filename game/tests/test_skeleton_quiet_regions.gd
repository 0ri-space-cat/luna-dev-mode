extends SceneTree
## Walk new ordinary extensions of existing locations, then exercise the
## real profile migration and edit roundtrip without secret permissions.
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Quiet = preload("res://scripts/skeleton/quiet_regions_layout.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game = Scene.instantiate()
	game.profile_path = "user://luna_quiet_regions_%d.json" % OS.get_process_id()
	game.get_node("Home").keyboard = false
	root.add_child(game)
	await physics_frame
	var home = game.home
	assert(home.access.wand_mode == home.AccessState.ORDINARY)
	assert(not Quiet.LAKE.intersects(Island.AncientConsole.CLEARING))
	assert(not Quiet.LAKE.intersects(Island.Lake.POOL))
	assert(not Quiet.EDGE.intersects(Island.Coast.HOUSE_ROOM))
	assert(not Quiet.EDGE.intersects(Island.Edge.D5))
	# Entry positions are on pre-existing physical routes; the walks use input.
	# The Edge test starts inside the already discovered region, not on an L0 route.
	for region in Quiet.REGIONS:
		var entry: Vector2 = region["entry"]
		var view: Vector2 = region["view"]
		_place(home, entry)
		assert(home.actor.motion._has_support(entry, 0.0, home._decks, true))
		assert(home._entity_location(entry) == region["address"])
		assert(await _walk_to(home, view), str(region["address"]) + " outbound")
		assert(home.actor.location_id == region["address"])
		assert(home.actor.recoveries == 0)
		assert(await _walk_to(home, entry), str(region["address"]) + " return")
	assert(home.social.meetings.is_empty() and home.social.invitations.is_empty())
	assert(home.access.wand_mode == home.AccessState.ORDINARY)
	_place(home, Island.SPAWN)
	var old: Dictionary = JSON.parse_string(JSON.stringify(home.make_snapshot()))
	old["address_schema"] = 16
	old.erase("quiet_regions_layout")
	old["entities"] = old["entities"].filter(func(record): return not Quiet.FAUNA.has(record["id"]))
	assert(home.apply_snapshot(old))
	for identity in Quiet.FAUNA:
		var animal = home.get_natural_fauna(identity)
		assert(animal != null and animal.get_parameter("alive"))
		assert(animal.record.category == Quiet.FAUNA[identity]["category"])
		assert(animal.set_parameter("speed", 1.3))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(home.make_snapshot()))
	assert(saved["address_schema"] == Island.ADDRESS_SCHEMA and saved["quiet_regions_layout"] == Quiet.LAYOUT_VERSION)
	assert(home.apply_snapshot(saved))
	for identity in Quiet.FAUNA:
		assert(is_equal_approx(float(home.get_natural_fauna(identity).get_parameter("speed")), 1.3))
	assert(game.mark_safe_state())
	# The old W6 shore has no native wildlife. Keep the two saved bodies
	# and edits, and preserve a body the player already moved elsewhere.
	var shore := saved.duplicate(true)
	shore["quiet_regions_layout"] = 6
	var old_shore := Vector2(2630, 205)
	var moved_by_player := Vector2(2250, 399)
	for entry in shore["entities"]:
		if entry["id"] == "W_QUIET_LIZARD":
			entry["position"] = [old_shore.x, old_shore.y]
			entry["location_id"] = Island.Lake.LOCATION_ID
			entry["motion"]["anchor"] = [old_shore.x, old_shore.y, 0.0]
		elif entry["id"] == "W_QUIET_TURTLE":
			entry["position"] = [moved_by_player.x, moved_by_player.y]
			entry["location_id"] = Island.Valley.LOCATION_ID
			entry["motion"]["anchor"] = [moved_by_player.x, moved_by_player.y, 0.0]
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(shore))))
	var cave_lizard = home.get_natural_fauna("W_QUIET_LIZARD")
	assert(cave_lizard.position == Quiet.FAUNA["W_QUIET_LIZARD"]["point"])
	assert(home._entity_location(cave_lizard.position) == Island.Valley.LOCATION_ID)
	assert(is_equal_approx(float(cave_lizard.get_parameter("speed")), 1.3))
	assert(home.get_natural_fauna("W_QUIET_TURTLE").position == moved_by_player)
	assert(home.apply_snapshot(home.make_snapshot()))
	assert(home.get_natural_fauna("W_QUIET_TURTLE").position == moved_by_player)
	# The v1 profile keeps its edited animals and gains later residents.
	# Missing v1 residents still cause the record to be rejected.
	var v1 := saved.duplicate(true)
	v1["address_schema"] = 17
	v1["quiet_regions_layout"] = 1
	v1["entities"] = v1["entities"].filter(func(record):
		return record["id"] not in Quiet.V2_FAUNA_IDS and record["id"] != Quiet.SONGBIRD_NEIGHBOR and record["id"] not in Quiet.SootHouse.IDS)
	assert(home.apply_snapshot(v1))
	assert(is_equal_approx(float(home.get_natural_fauna("F_QUIET_FOX").get_parameter("speed")), 1.3))
	assert(home.get_natural_fauna("W_QUIET_LIZARD") != null)
	assert(home.get_natural_fauna(Quiet.SONGBIRD_NEIGHBOR) != null)
	var v3 := saved.duplicate(true)
	v3["quiet_regions_layout"] = 3
	v3["entities"] = v3["entities"].filter(func(record): return record["id"] not in Quiet.FROG_IDS and record["id"] not in Quiet.SootHouse.IDS)
	assert(home.apply_snapshot(v3))
	assert(is_equal_approx(float(home.get_natural_fauna("F_QUIET_FOX").get_parameter("speed")), 1.3))
	for identity: String in Quiet.FROG_IDS:
		assert(home.get_natural_fauna(identity) is Island.SquareFrog)
	var v4 := saved.duplicate(true)
	v4["quiet_regions_layout"] = 4
	v4["entities"] = v4["entities"].filter(func(record): return record["id"] not in Quiet.SootHouse.IDS)
	assert(home.apply_snapshot(v4))
	assert(is_equal_approx(float(home.get_natural_fauna("F_QUIET_FOX").get_parameter("speed")), 1.3))
	for identity: String in Quiet.SootHouse.IDS:
		assert(home.get_natural_fauna(identity) != null)
	var invalid_v5 := saved.duplicate(true)
	invalid_v5["entities"] = invalid_v5["entities"].filter(func(record): return record["id"] != Quiet.SootHouse.IDS[0])
	assert(not home.apply_snapshot(invalid_v5))
	var malformed := v1.duplicate(true)
	malformed["entities"] = malformed["entities"].filter(func(record): return record["id"] != "F_QUIET_FOX")
	assert(not home.apply_snapshot(malformed))
	var invalid := saved.duplicate(true)
	invalid["entities"] = invalid["entities"].filter(func(record): return record["id"] != "F_QUIET_FOX")
	assert(not home.apply_snapshot(invalid))
	assert(home.get_natural_fauna("F_QUIET_FOX") != null)
	# RE35: actual three existing bodies arranged on the dry M1 bank.
	var first = home.get_natural_fauna("M_QUIET_FOX_N")
	var second = home.get_natural_fauna("M_QUIET_FOX_S")
	var turtle = home.get_natural_fauna("M_QUIET_TURTLE_N")
	for animal in [first, second, turtle]:
		assert(animal.set_parameter("behavior_mode", "WANDER"))
		assert(animal.set_parameter("luna_relation", "NEUTRAL"))
		assert(animal.set_parameter("speed", 1.5))
	home._place_friend(turtle, Vector2(1470, 270), 0.0)
	home._place_friend(first, Vector2(1410, 270), 0.0)
	home._place_friend(second, Vector2(1350, 270), 0.0)
	var count: int = home.entities.list_ids().size()
	home._tick_fox_procession()
	assert(first.ambient_destination.is_finite() and second.ambient_destination.is_finite())
	assert(not first.autonomous_destination.is_finite() and not second.autonomous_destination.is_finite())
	var previous: Vector2 = first.position
	for tick in 45:
		if first.position.distance_to(previous) > 8.0:
			break
		await physics_frame
	assert(first.position.distance_to(previous) > 8.0 and first.motion.grounded and second.motion.grounded)
	assert(second.set_parameter("behavior_mode", "IDLE"))
	home._tick_fox_procession()
	assert(not first.ambient_destination.is_finite() and not second.ambient_destination.is_finite())
	# A separate authored goal is not owned by RE35 and must survive its tick.
	assert(second.set_parameter("behavior_mode", "WANDER"))
	var independent := Vector2(1450, 280)
	first.autonomous_destination = independent
	home._tick_fox_procession()
	assert(first.autonomous_destination == independent)
	assert(not first.ambient_destination.is_finite() and not second.ambient_destination.is_finite())
	assert(home.entities.list_ids().size() == count and home.social.meetings.is_empty())
	game.queue_free()
	await process_frame
	print("Quiet regional ground: six local walks, persistent fauna, both old layouts and recovery passed")
	quit()


func _place(home: Node, point: Vector2) -> void:
	home.actor.position = point
	home.actor.motion.reset_on_surface(point, 0.0)
	home.actor.location_id = home._entity_location(point)
	home.apply_player_input(Vector2.ZERO)


func _walk_to(home: Node, target: Vector2) -> bool:
	for tick in 250:
		var offset: Vector2 = target - home.actor.position
		if offset.length_squared() < 16.0:
			home.apply_player_input(Vector2.ZERO)
			return true
		home.apply_player_input(offset.normalized())
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	return false
