extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)


func _mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)


func _begin_drag(from: Vector2, to: Vector2) -> void:
	_mouse(from,true)
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.relative = to-from
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)


func _drag(from: Vector2, to: Vector2, cancel := false) -> void:
	_begin_drag(from,to)
	if cancel:
		_key(KEY_ESCAPE)
	_mouse(to,false)


func _trial(id: String, cancel: bool) -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var hud = meadow.hud
	var luna = meadow.actor
	var fox = meadow._fox
	var body = meadow.entities.get_entity(id)
	assert(body.set_parameter("portions",2))
	assert(fox.set_parameter("behavior_mode","IDLE"))
	meadow.cam.position_smoothing_enabled = false
	meadow.set_test_input(Vector2.ZERO)
	luna.position = Vector2(746,193)
	fox.position = Vector2(746,166)
	for actor in [luna,fox]:
		actor.motion.reset_on_surface(actor.position,0.0)
	for i in 6:
		await physics_frame
	_key(KEY_I)
	assert(hud.bag_open and hud.slot_selected == -1)
	var slot: int = hud.items.find(id)
	var source: Vector2 = hud.slot_visual_rect(slot).get_center()
	var beyond := Vector2(746,105)
	var target := root.get_canvas_transform() * beyond
	assert(root.get_visible_rect().has_point(target) and hud.hit(target).is_empty())
	assert(not meadow._reachable_pocket_drop(body,beyond,0.0).is_finite())
	_drag(source,target,cancel)
	assert(body.stowed and hud.items[slot] == id and meadow._drag_id.is_empty() and hud.bag_open)
	var selected: int = hud.slot_selected
	var click: Vector2 = root.get_canvas_transform() * (luna.position + Vector2(110,40))
	_mouse(click,true)
	_mouse(click,false)
	print(id," Esc=",cancel," selected=",selected," portions after world click=",body.get_parameter("portions"))
	assert(meadow.fire.clock < 0.0)
	var modifier_1:=InputEventKey.new()
	modifier_1.keycode=KEY_SHIFT
	modifier_1.physical_keycode=KEY_SHIFT
	modifier_1.pressed=true
	root.push_input(modifier_1,true)
	_key(KEY_Q)
	modifier_1.pressed=false
	root.push_input(modifier_1,true)
	assert(selected == -1 and body.get_parameter("portions") == 2 and meadow.fire.clock >= 0.0)
	meadow.fire.cancel_windup()
	# A cancelled drag must also preserve an explicit prior selection.
	var other: Vector2 = hud.slot_visual_rect(1-slot).get_center()
	_mouse(other,true)
	_mouse(other,false)
	assert(hud.slot_selected == 1-slot)
	_drag(source,target,cancel)
	assert(hud.slot_selected == 1-slot)
	_key(KEY_ESCAPE)
	assert(not hud.bag_open)
	# Step back from the fox to leave room for a throw on the same ray.
	meadow.set_test_input(Vector2.DOWN)
	for i in 70:
		await physics_frame
		if luna.position.y > 241.0:
			break
	meadow.set_test_input(Vector2.ZERO)
	await physics_frame
	_key(KEY_I)
	target = root.get_canvas_transform() * beyond
	assert(hud.bag_open and hud.hit(target).is_empty())
	_drag(source,target)
	assert(body.stowed and hud.items[slot]==id,"Blocked distant endpoint must not snap to a nearer place.")
	# Find the same previously legal nearby corridor, but deliberately
	# release at its actual point rather than relying on implicit clamping.
	var legal:=Vector2.INF
	for f in [.32,.4,.48,.56,.64,.72]:
		var point:Vector2=luna.position.lerp(fox.position,f)
		var cursor:Vector2=root.get_canvas_transform()*point
		if hud.hit(cursor).is_empty() and meadow._reachable_pocket_drop(body,point,0.).is_finite():
			legal=point
			break
	assert(legal.is_finite())
	_drag(source,root.get_canvas_transform()*legal)
	assert(not body.stowed and hud.items[slot].is_empty() and hud.slot_selected == -1 and body.position.distance_to(legal)<.05)
	for i in 90:
		await physics_frame
		if body.motion.grounded:
			break
	assert(body.motion.grounded and body.recoveries == 0 and meadow.Ground.contains(body.position))
	assert(body.position.y > fox.position.y and body.position.y < luna.position.y)
	var art := body.get_meta(&"loose_art") as Sprite2D
	_drag(art.get_global_transform_with_canvas().origin,source)
	assert(body.stowed and hud.items[slot] == id and meadow.backpack.items.count(id) == 1)
	assert(meadow.entities.get_entity(id) == body and body.get_parameter("portions") == 2)
	_key(KEY_I)
	var start: Vector2 = luna.position
	meadow.set_test_input(Vector2.RIGHT)
	for i in 12:
		await physics_frame
	assert(not hud.bag_open and luna.position.x > start.x+2.0)
	meadow.queue_free()
	await process_frame


func _map_interrupt(release_on_map: bool) -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	for i in 6:
		await physics_frame
	var hud = meadow.hud
	_key(KEY_I)
	var source: Vector2 = hud.slot_visual_rect(1).get_center()
	var dest: Vector2 = hud.slot_visual_rect(0).get_center()
	var items: Array = meadow.backpack.items.duplicate()
	_begin_drag(source,dest)
	assert(hud.dragged_item == "DONUT")
	_key(KEY_M)
	assert(hud.map_large and meadow._drag_id.is_empty() and hud.dragged_item.is_empty())
	if release_on_map:
		_mouse(dest,false)
	_key(KEY_ESCAPE if release_on_map else KEY_M)
	if not release_on_map:
		_mouse(dest,false)
	assert(not hud.map_large and hud.bag_open)
	var point := root.get_visible_rect().get_center()
	_mouse(point,true)
	_mouse(point,false)
	print("Release on map=",release_on_map," drag=",meadow._drag_id," items=",hud.items," cast=",meadow.fire.clock)
	assert(meadow.fire.clock < 0.0)
	var modifier_2:=InputEventKey.new()
	modifier_2.keycode=KEY_SHIFT
	modifier_2.physical_keycode=KEY_SHIFT
	modifier_2.pressed=true
	root.push_input(modifier_2,true)
	_key(KEY_Q)
	modifier_2.pressed=false
	root.push_input(modifier_2,true)
	assert(meadow._drag_id.is_empty() and hud.dragged_item.is_empty() and hud.slot_selected == -1)
	assert(meadow.backpack.items == items and hud.items == items and meadow.fire.clock >= 0.0)
	meadow.fire.cancel_windup()
	_drag(source,dest)
	assert(hud.items[0] == "DONUT" and hud.items[1] == "HEALTH_POTION")
	_key(KEY_I)
	var start: Vector2 = meadow.actor.position
	meadow.set_test_input(Vector2.RIGHT)
	for i in 12:
		await physics_frame
	assert(not hud.bag_open and meadow.actor.position.x > start.x+2.0)
	meadow.queue_free()
	await process_frame


func _test() -> void:
	root.size = Vector2i(1024,640) if OS.has_environment("POCKET_COMPACT") else Vector2i(1280,800)
	for id in ["DONUT","HEALTH_POTION"]:
		await _trial(id,true)
		await _trial(id,false)
	await _map_interrupt(true)
	await _map_interrupt(false)
	print("MEADOWS BAG EDGE OK")
	quit()
