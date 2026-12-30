extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const WandPolicy = preload("res://scripts/runtime2d/wand_edit_policy_2d.gd")
var scene
var hud
var proof := OS.get_environment("LUNA_INVENTORY_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _mouse(point: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.canceled = canceled
	event.position = point
	root.push_input(event, true)


func _click(point: Vector2) -> void:
	_mouse(point, true)
	_mouse(point, false)


func _capture(name: String) -> void:
	if not proof.is_empty():
		for i in 12:
			await physics_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join(name)) == OK)


func _test() -> void:
	scene = Entry.instantiate()
	root.add_child(scene)
	for i in 12:
		await physics_frame
	hud = scene.hud
	_click(hud.tool_center())
	await process_frame
	assert(hud.wheel_open, "The first click must not close the wheel on release.")
	await _capture("01-artifact-wheel.png")
	_click(hud.screen(hud.wheel_center()))
	await process_frame
	assert(hud.catalog_open and not hud.wheel_open)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	await process_frame
	assert(not hud.catalog_open)
	_click(hud.tool_center())
	await process_frame
	var picked := false
	for i in hud.WHEEL_PAGE_SIZE:
		var id: String = hud.wheel_tool(i)
		if id == "prism":
			_click(hud.screen(hud.wheel_slot(hud.wheel_center(),i)))
			picked = true
			break
	await process_frame
	assert(picked and not hud.wheel_open and hud.active_tool() == "prism")
	assert(hud.activate_tool("wand"))

	_click(hud.screen(hud.bag_rect().get_center()))
	await process_frame
	assert(hud.bag_open)
	var donut = scene.entities.get_entity("DONUT")
	assert(donut.stowed and not "MAP" in hud.items)
	await _capture("02-inventory-slots.png")
	var release_screen:=Vector2.INF
	var expected:=Vector2.INF
	var too_far:=Vector2.INF
	var height:float=scene.actor.motion.elevation
	var canvas:=root.get_canvas_transform()
	for i in 48:
		var direction:=Vector2.from_angle(i*TAU/48.)
		var point:Vector2=scene.actor.position+direction*(WandPolicy.REACH_PX+80.)
		var mouse:Vector2=canvas*(point-Vector2(0,height))
		if root.get_visible_rect().has_point(mouse) and hud.hit(mouse).is_empty() and not scene._reachable_pocket_drop(donut,point,height).is_finite():
			too_far=mouse
			break
	for i in 48:
		var point:Vector2=scene.actor.position+Vector2.from_angle(i*TAU/48.)*(WandPolicy.REACH_PX*.70)
		var mouse:Vector2=canvas*(point-Vector2(0,height))
		if root.get_visible_rect().has_point(mouse) and hud.hit(mouse).is_empty():
			var exact:Vector3=scene._reachable_pocket_drop(donut,point,height)
			if exact.is_finite():
				release_screen=mouse
				expected=point
				assert(exact.is_equal_approx(Vector3(point.x,point.y,height)))
				break
	assert(release_screen.is_finite() and too_far.is_finite())
	var previous_slot:int=hud.slot_selected
	_mouse(hud.slot_visual_rect(1).get_center(),true)
	_mouse(release_screen,false,true)
	assert(donut.stowed and hud.items[1]==donut.entity_id and hud.slot_selected==previous_slot)
	assert(scene._drag_id.is_empty() and hud.dragged_item.is_empty())
	# A long invalid release does not move to a surprising nearby point.
	_mouse(hud.slot_visual_rect(1).get_center(),true)
	_mouse(too_far,false)
	assert(donut.stowed and hud.items[1]==donut.entity_id and hud.slot_selected==previous_slot)
	_mouse(hud.slot_visual_rect(1).get_center(),true)
	await process_frame
	_mouse(release_screen,false)
	assert(not donut.stowed and hud.items[1].is_empty())
	assert(donut.position.distance_to(expected)<.05)
	await _capture("03-inventory-drop.png")
	print("MEADOWS INVENTORY CLICK/DROP OK: exact legal release, rejected unreachable/aborted drops, click-only wheel selection")
	quit()
