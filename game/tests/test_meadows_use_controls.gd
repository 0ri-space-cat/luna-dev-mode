extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var hud


func _initialize() -> void:
	call_deferred("_test")


func _mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = point
	meadow._input(event)


func _key(code: Key, down: bool = true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	meadow._input(event)


func _slot(i: int) -> Vector2:
	return hud.screen(hud.slot_rect(i).get_center())


func _test() -> void:
	meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	await physics_frame
	hud = meadow.hud
	var bag: Vector2 = hud.screen(hud.bag_rect().get_center())
	var world: Vector2 = root.get_canvas_transform() * (meadow.actor.position + Vector2(70, 0))

	_key(KEY_ENTER)
	assert(meadow.tool_window.visible and meadow.pause_world.mode.is_empty())
	_mouse(world, true)
	assert(meadow.fire.clock < 0.0, "window must consume world uses")
	meadow.tool_window.spell_selected.emit(2)
	assert(meadow.magic.selected == 2)
	_key(KEY_ESCAPE)
	assert(not meadow.tool_window.visible)
	meadow.projection.carried = false
	_key(KEY_ENTER)
	assert(not meadow.tool_window.visible)
	meadow.projection.carried = true

	_mouse(bag, true)
	_mouse(bag, false)
	assert(hud.bag_open)
	_mouse(_slot(0), true)
	_mouse(_slot(0), false)
	assert(hud.slot_selected == 0 and meadow.fire.clock < 0.0)
	meadow.actor.take_nonlethal_damage(50)
	_key(KEY_E)
	assert(meadow.actor.get_parameter("health") == 50, "drink press waits so a held key may throw")
	_key(KEY_E,false)
	assert(meadow.actor.get_parameter("health") == 75 and meadow.actor.alchemy_regen_remaining == 12.0)
	assert(hud.items[0].is_empty() and hud.slot_selected == -1 and meadow.fire.clock < 0.0)

	var donut = meadow.entities.get_entity("DONUT")
	assert(donut.stowed)
	_mouse(_slot(1), true)
	_mouse(_slot(3), false)
	assert(hud.items[1].is_empty() and hud.items[3] == "DONUT" and donut.stowed)
	_mouse(_slot(3), true)
	_mouse(world, false)
	assert(hud.items[3].is_empty() and not donut.stowed)
	assert(meadow.entities.get_entity("DONUT") == donut and not donut.motion.grounded)
	assert(meadow._pending_item_landings.has("DONUT") and not meadow._body_reachable(donut))
	var rebound := false
	var fell := false
	var peak := 0.0
	for tick: int in 115:
		await physics_frame
		peak = maxf(peak,donut.motion.elevation)
		if donut.motion.vertical_speed < -25.0: fell = true
		if fell and donut.motion.vertical_speed > 20.0: rebound = true
		if donut.motion.grounded and not meadow._pending_item_landings.has("DONUT"): break
	assert(peak > 7.0 and rebound and donut.motion.grounded)
	assert(not meadow._pending_item_landings.has("DONUT") and donut.recoveries == 0)
	meadow.moon.direction = &"west"
	_key(KEY_I) # With the bag closed, clicks on loose objects edit, not drag.
	var aimed_donut: Vector2 = meadow._hack_pick_rect(donut).get_center()
	_aim_key(aimed_donut,KEY_Z)
	assert(meadow._target == "DONUT", "Wand targeting does not require facing the object")
	meadow.close_target()
	meadow.projection.carried = false
	meadow.moon.direction = &"east"
	_aim_key(aimed_donut,KEY_Z)
	assert(meadow._target.is_empty())
	meadow.projection.carried = true
	_aim_key(aimed_donut,KEY_Z)
	assert(meadow._target == "DONUT" and meadow.editor.visible)
	assert(not meadow.commit_target("DONUT", {"material": "WOOD"}))
	assert(meadow.commit_target("DONUT", {"portions": 2}))
	assert(donut.get_parameter("portions") == 2 and meadow.pause_world.mode.is_empty())
	_key(KEY_I)
	var dropped_art := donut.get_meta("loose_art") as Sprite2D
	_mouse(dropped_art.get_global_transform_with_canvas().origin, true)
	_mouse(_slot(4), false)
	assert(donut.stowed and hud.items[4] == "DONUT")
	_mouse(world, true)
	_mouse(world, false)
	assert(donut.get_parameter("portions") == 2)
	_key(KEY_E)
	assert(donut.get_parameter("portions") == 1 and meadow.fire.clock < 0.0)
	_key(KEY_E,false)
	assert(donut.get_parameter("portions") == 1, "do not consume twice on mouse release")
	var tool: Vector2 = hud.tool_center()
	var drop: Vector2 = root.get_canvas_transform() * (meadow.actor.position + Vector2(63, 63))
	hud.slot_selected=-1
	_key(KEY_E)
	_key(KEY_E,false)
	assert(meadow.projection.carried, "E must not drop a tool")
	_mouse(tool, true)
	for i in 34: await physics_frame
	_mouse(drop, false)
	assert(not meadow.projection.carried and meadow._ground_wand.visible and not meadow._wand_drop_motion.grounded)
	var wand_peak := 0.0
	for tick: int in 70:
		await physics_frame
		wand_peak = maxf(wand_peak,meadow._wand_drop_motion.elevation)
		if meadow._wand_drop_motion.grounded: break
	assert(wand_peak > 5.0 and wand_peak < peak and meadow._wand_drop_motion.grounded)
	_key(KEY_ENTER)
	assert(not meadow.tool_window.visible)
	_key(KEY_E)
	assert(meadow.fire.clock < 0.0)
	_mouse(meadow._ground_wand.get_global_transform_with_canvas().origin, true)
	_mouse(tool, false)
	assert(meadow.projection.carried and not meadow._ground_wand.visible)
	print("MEADOWS CONTROLS OK: Enter, contextual E and independent LMB walking, real item/wand drag and aimed click")
	quit()

func _aim_key(point:Vector2,code:Key)->void:
	var e:=InputEventMouseMotion.new()
	e.position=point
	root.push_input(e,true)
	_key(code)
	_key(code,false)
