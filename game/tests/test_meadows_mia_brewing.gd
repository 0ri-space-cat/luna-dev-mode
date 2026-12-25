extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const HEAL := "ALC-R12"

func _initialize() -> void:
	call_deferred("_test")


func _key(world: Node, code: Key, down:=true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	world._input(event)


func _drag(source: Vector2, dest: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.position = source
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press,true)
	var travel := InputEventMouseMotion.new()
	travel.position = dest
	travel.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(travel,true)
	var release := InputEventMouseButton.new()
	release.position = dest
	release.button_index = MOUSE_BUTTON_LEFT
	root.push_input(release,true)


func _capture(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(path,.96) == OK)


func _test() -> void:
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var tools = world.utility_artifacts
	var lab: Control = tools.lab_panel
	var remote: Node = world.remote
	assert(not remote._can_print(HEAL))
	assert(world.hud.activate_tool("mia-lab"))
	_key(world,KEY_ENTER)
	assert(lab.visible and world.pause_world.mode == "editor" and lab._brew.disabled)
	var third = lab._slots[2]
	var drop := {"lab_rune":"Eterna","seat":-1,"owner":lab}
	assert(not third._can_drop_data(Vector2.ZERO,{"lab_rune":"wrong","owner":lab}))
	assert(third._can_drop_data(Vector2.ZERO,drop))
	third._drop_data(Vector2.ZERO,drop)
	assert(lab._seats == ["","","Eterna"] and not lab._brew.disabled)
	lab._slots[0]._drop_data(Vector2.ZERO,drop)
	assert(lab._seats == ["Eterna","",""])
	lab._remove(0)
	assert(lab._picks.is_empty() and lab._brew.disabled)
	lab._change("Flora")
	assert(lab._brew.disabled)
	lab._change("Eterna")
	assert(lab._result.text == "Зелье лечения" and not lab._brew.disabled)
	assert(not tools.recipe_brewed(HEAL) and not remote._can_print(HEAL))
	lab._brew.pressed.emit()
	assert(lab._mixing)
	_key(world,KEY_ESCAPE)
	for i: int in 43: await process_frame
	assert(not lab.visible and not tools.recipe_brewed(HEAL) and world.entities.get_entity("BREWED_VIAL_1") == null)
	_key(world,KEY_ENTER)
	assert(lab.visible and lab._picks.is_empty())
	lab._change("Eterna")
	var prior: Array = world.backpack.items.duplicate()
	for i: int in world.hud.items.size():
		if world.backpack.items[i].is_empty(): world.backpack.set_solid(i,false)
	lab._brew.pressed.emit()
	assert(not lab._mixing and lab._note.text == "Рюкзак полон" and world.backpack.items == prior)
	for i: int in world.hud.items.size():
		if world.backpack.items[i].is_empty(): world.backpack.set_solid(i,true)
	lab._place("Lumo",1)
	lab._place("Tempo",2)
	assert(lab._picks == ["Eterna","Lumo","Tempo"] and not lab._brew.disabled)
	world.actor.record.set_parameter("health",52)
	var hp := int(world.actor.get_parameter("health"))
	var proof := OS.get_environment("LUNA_TOOL_PROOF")
	if not proof.is_empty():
		for i: int in 7: await process_frame
		await _capture(proof.path_join("01-lab.jpg"))
	lab._brew.pressed.emit()
	lab._brew.pressed.emit()
	for i: int in 60:
		if not proof.is_empty():
			await _capture(proof.path_join("frame-%03d.jpg" % i))
		else: await process_frame
	assert(not lab.visible and world.pause_world.mode.is_empty())
	assert(tools.recipe_brewed(HEAL) and remote._can_print(HEAL))
	assert(world.backpack.items.count("BREWED_VIAL_1") == 1 and world.entities.get_entity("BREWED_VIAL_2") == null)
	var drink = world.entities.get_entity("BREWED_VIAL_1")
	assert(is_instance_valid(drink) and drink.stowed and drink.get_parameter("portions") == 1)
	var brewed_effects: Array = drink.food_effects.duplicate(true)
	assert(world.hud.bag_open and world.hud.slot_selected == world.backpack.items.find("BREWED_VIAL_1"))
	_key(world,KEY_E)
	_key(world,KEY_E,false)
	assert(int(world.actor.get_parameter("health")) == hp+25 and world.actor.alchemy_regen_remaining == 12.0)
	assert(not world.backpack.items.has("BREWED_VIAL_1") and world.entities.get_entity("BREWED_VIAL_1") == null)
	if not proof.is_empty():
		for i: int in range(60,102): await _capture(proof.path_join("frame-%03d.jpg" % i))
	assert(world.hud.activate_tool("remote"))
	assert(remote.unlocked_props().any(func(item): return item.id == HEAL))
	var was_bag:bool=world.hud.bag_open
	world.hud.bag_open=false
	world.hud.slot_selected=-1
	var screen := Vector2.INF
	for radius: float in [60.0,75.0,91.0]:
		for i: int in 20:
			var p: Vector2 = world.actor.position+Vector2.from_angle(i*TAU/20)*radius
			var target: Vector2 = root.get_canvas_transform()*p
			if remote._placement_ok(target,p,0) and remote._free_aim(target):
				screen = target
				break
		if screen.is_finite(): break
	assert(screen.is_finite())
	var move:=InputEventMouseMotion.new()
	move.position=screen
	world._input(move)
	_key(world,KEY_Q)
	for frame in 100:await physics_frame
	_key(world,KEY_Q,false)
	assert(remote.mode=="spawner")
	remote.begin_placement(HEAL)
	assert(remote.place_at(screen))
	for i: int in 108: await physics_frame
	var printed = world.entities.get_entity("REMOTE_VIAL_1")
	assert(is_instance_valid(printed) and not printed.stowed and printed.food_effects == brewed_effects)
	if not proof.is_empty(): await _capture(proof.path_join("02-printed.jpg"))
	# A printed bottle must be retrievable through the real bag gesture.
	# A blocked destination must not consume it or fabricate a new instance.
	world.hud.bag_open=was_bag
	assert(world.hud.bag_open)
	var slot: int = world.backpack.items.find("")
	assert(slot >= 0 and printed.motion.grounded)
	var drag_from: Vector2 = printed.get_meta(&"loose_art").get_global_transform_with_canvas().origin
	var bag_position: Vector2 = world.hud.slot_visual_rect(slot).get_center()
	assert(world.backpack.set_solid(slot,false))
	_drag(drag_from,bag_position)
	assert(not printed.stowed and world.backpack.items.count("REMOTE_VIAL_1")==0)
	assert(world.entities.get_entity("REMOTE_VIAL_1")==printed)
	assert(world.backpack.set_solid(slot,true))
	_drag(drag_from,bag_position)
	assert(printed.stowed and world.backpack.items.count("REMOTE_VIAL_1")==1)
	assert(world.entities.get_entity("REMOTE_VIAL_1")==printed)
	world.actor.record.set_parameter("health",41)
	world.hud.slot_selected = slot
	_key(world,KEY_E)
	_key(world,KEY_E,false)
	assert(int(world.actor.get_parameter("health"))==66 and world.actor.alchemy_regen_remaining==12.0)
	assert(not world.backpack.items.has("REMOTE_VIAL_1") and world.entities.get_entity("REMOTE_VIAL_1")==null)
	_key(world,KEY_E)
	_key(world,KEY_E,false)
	assert(int(world.actor.get_parameter("health"))==66, "An empty slot cannot use the printed potion twice")
	if not proof.is_empty(): await _capture(proof.path_join("03-used-printed-copy.jpg"))
	print("MEADOWS MIA OK — recipe gate, no split brew, no full-bag loss, healing and printer, blocked pickup preserves print, printed copy heals exactly once")
	world.queue_free()
	await process_frame
	quit(0)
