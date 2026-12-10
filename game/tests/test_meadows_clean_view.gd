extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	_test.call_deferred()

func _test() -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	assert(not meadow.qa_maple_enabled and not meadow.qa_stone_enabled and not meadow.qa_wood_enabled)
	assert(not is_instance_valid(meadow.tree_visual))
	assert(meadow.entities.get_entity(String(meadow.fire.STONE)) == null)
	assert(meadow.entities.get_entity(String(meadow.fire.WOOD)) == null, "Wood only spawns when a test explicitly enables it")
	for wall in meadow._walls:
		assert(wall["bounds"] != meadow.TreeBase, "No invisible maple collision")
	meadow.actor.position = meadow.TREE_FOOT - Vector2(45, 0)
	await physics_frame
	await physics_frame
	await physics_frame
	assert(not meadow.map_points().has("tree"), "No pin for the absent maple")
	assert(meadow.world_hit(meadow.maple_screen()+Vector2(70,-85)) != "MEADOW_MAPLE")
	assert(meadow.target_schema("MEADOW_MAPLE").is_empty(), "No hidden editor target")
	print("MEADOWS CLEAN VIEW OK: no maple art, collision, map pin, hack target, test stone, or test wood")
	meadow.queue_free()
	await process_frame
	quit(0)
