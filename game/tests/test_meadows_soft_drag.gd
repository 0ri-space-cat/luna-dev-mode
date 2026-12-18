extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var scene: Node
var cursor := Node2D.new()
var index := 0
var frame_path := OS.get_environment("LUNA_TOOL_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _sample() -> void:
	await process_frame
	if not frame_path.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(frame_path.path_join("%04d.jpg"%index),.96)==OK)
		index += 1


func _move(point: Vector2, down: bool) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	cursor.position = point
	root.push_input(event,true)


func _button(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	cursor.position = point
	root.push_input(event,true)


func _drag(source: Vector2, target: Vector2) -> void:
	_move(source,false)
	_button(source,true)
	if scene._wand_press_age >= 0.0:
		for i in 34: await physics_frame
	for j in 17:
		var t := float(j+1)/17.
		var cursor_point := source.lerp(target,t) + Vector2(17.,8.)*sin(t*PI)
		_move(cursor_point,true)
		var residual: Vector2 = scene._drag_follow.current-cursor_point
		assert(residual.length()<=scene.hud.vitals_scale(root.get_visible_rect().size)*13.01)
		await _sample()
	assert(scene.hud.drag_world_blend>.85)
	_button(target,false)
	assert(scene.hud.dragged_item.is_empty())


func _dot() -> void:
	cursor.draw_circle(Vector2.ZERO,3.8,Color("#24233dad"),false,1.3,true)
	cursor.draw_circle(Vector2.ZERO,2.4,Color("#fffdf8"),true,-1.0,true)


func _test() -> void:
	root.size = Vector2i(1280,800)
	scene = Entry.instantiate()
	root.add_child(scene)
	if not frame_path.is_empty():
		var tags := CanvasLayer.new()
		tags.layer = 15
		scene.add_child(tags)
		tags.add_child(cursor)
		cursor.draw.connect(_dot)
	scene.actor.position = Vector2(594,465)
	scene.actor.motion.reset_on_surface(scene.actor.position,0.0)
	scene._fox.position = Vector2(806,391)
	scene._fox.motion.reset_on_surface(scene._fox.position,0.0)
	assert(scene._fox.set_parameter("behavior_mode","IDLE"))
	scene.cam.position_smoothing_enabled = false
	for i in 5: await physics_frame
	scene.hud.bag_open = true
	var t := root.get_canvas_transform()
	var wand := Vector2(670,410)
	var food := Vector2(512,424)
	var potion := Vector2(666,508)
	await _drag(scene.hud.tool_center(),t*wand)
	assert(not scene.projection.carried and scene.projection.ground_position.distance_to(wand)<.3)
	assert(not scene._wand_drop_motion.grounded and scene._wand_drop_motion.vertical_speed < 0.)
	var max_wand: float = scene._wand_drop_motion.elevation
	for i in 19: await _sample()
	assert(scene._wand_drop_motion.grounded and scene._wand_drop_motion.elevation < max_wand)
	var donut: Node = scene.entities.get_entity("DONUT")
	await _drag(scene.hud.slot_visual_rect(1).get_center(),t*food)
	assert(not donut.stowed and donut.position.distance_to(food)<.3 and donut.motion.vertical_speed<0.)
	var initial: float = donut.motion.elevation
	var peak_after_contact := 0.0
	var saw_contact := false
	for i in 20:
		await _sample()
		if donut.motion.landing_contact.is_finite() or donut.motion.grounded:
			saw_contact = true
			peak_after_contact = maxf(peak_after_contact,donut.motion.elevation)
	assert(saw_contact and peak_after_contact>0. and peak_after_contact<initial*.5)
	var drink: Node = scene.entities.get_entity("HEALTH_POTION")
	await _drag(scene.hud.slot_visual_rect(0).get_center(),t*potion)
	assert(not drink.stowed and drink.position.distance_to(potion)<.3 and drink.motion.vertical_speed<0.)
	for i in 26: await _sample()
	assert(drink.motion.grounded and donut.motion.grounded)
	assert(absf(donut.get_meta(&"loose_art").rotation)<.02)
	assert(absf(drink.get_meta(&"loose_art").rotation)<.02)
	_move(Vector2(19.,420.),false)
	for i in 12: await _sample()
	print("SOFT DRAG OK — bounded cursor lag, downward release, light rebound, three real supports")
	if frame_path.is_empty():
		cursor.free()
	scene.queue_free()
	await process_frame
	quit(0)
