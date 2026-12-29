extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var hud
var proof := OS.get_environment("LUNA_POCKET_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = point
	root.push_input(event,true)


func _click(point: Vector2) -> void:
	_mouse(point,true)
	_mouse(point,false)


func _key(code: Key, shift := false, down:=true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	event.shift_pressed = shift
	root.push_input(event,true)


func _slot(i: int) -> Vector2:
	return hud.slot_visual_rect(i).get_center()


func _drag(from: Vector2, to: Vector2) -> void:
	_mouse(from,true)
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.relative = to - from
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	_mouse(to,false)


func _capture(name: String) -> void:
	if proof.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(proof.path_join(name + ".png")) == OK)


func _test() -> void:
	var compact := OS.has_environment("POCKET_COMPACT")
	root.size = Vector2i(1024,640) if compact else Vector2i(1280,800)
	meadow = Entry.instantiate()
	root.add_child(meadow)
	for i in 12:
		await physics_frame
	hud = meadow.hud
	var luna = meadow.actor
	var fox = meadow._fox
	luna.position = Vector2(625,474)
	luna.motion.reset_on_surface(luna.position,0.0)
	meadow.cam.position_smoothing_enabled = false
	fox.position = luna.position + Vector2(31,0)
	fox.motion.reset_on_surface(fox.position,0.0)
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("rideable",true))
	await physics_frame
	await physics_frame
	_click(hud.screen(hud.bag_rect().get_center()))
	assert(hud.bag_open and not hud.items.has("MAP"))
	var potion = meadow.entities.get_entity("HEALTH_POTION")
	var donut = meadow.entities.get_entity("DONUT")
	assert(potion.set_parameter("portions",3) and donut.set_parameter("portions",2))
	assert(meadow.pocket_portions("HEALTH_POTION") == 3)
	await _capture("01-порции")
	if not proof.is_empty():
		assert(potion.set_parameter("portions",16) and donut.set_parameter("portions",0))
		await _capture("00-пределы")
		assert(potion.set_parameter("portions",3) and donut.set_parameter("portions",2))
	_drag(_slot(0),_slot(1))
	assert(hud.items[1] == "HEALTH_POTION" and hud.items[0] == "DONUT")
	assert(meadow.backpack.set_solid(2,false))
	hud.locked_slots.assign(meadow.backpack.broken)
	_drag(_slot(1),_slot(2))
	assert(potion.stowed and hud.items[1] == "HEALTH_POTION" and hud.items[2].is_empty())
	var canvas := root.get_canvas_transform()
	_drag(_slot(1),canvas * luna.position)
	assert(potion.stowed and hud.items[1] == "HEALTH_POTION")
	# Pocket use gets priority over the rideable fox right in front of Luna.
	var hp: int = luna.get_parameter("health")
	luna.take_nonlethal_damage(55)
	meadow.moon.direction = &"east"
	assert(meadow._item_is_in_front(fox))
	_click(_slot(1))
	_key(KEY_E)
	_key(KEY_E,false,false)
	assert(not luna.is_riding() and potion.get_parameter("portions") == 2)
	assert(luna.get_parameter("health") == hp-30 and meadow.fire.clock < 0.0)
	var use_point: Vector2 = canvas * (luna.position + Vector2(80,0))
	_click(use_point)
	assert(potion.get_parameter("portions") == 2 and luna.get_parameter("health") == hp-30,
		"World click walks; it must not drink a selected potion.")
	_key(KEY_E)
	_key(KEY_E,false,false)
	assert(potion.get_parameter("portions") == 1 and luna.get_parameter("health") == hp-5)
	assert(potion.set_parameter("portions",0))
	_key(KEY_E)
	_key(KEY_E,false,false)
	assert(not luna.is_riding() and potion.stowed and luna.get_parameter("health") == hp-5)
	assert(meadow.pocket_portions("HEALTH_POTION") == 0)
	assert(potion.set_parameter("portions",1))
	# Both original assets move to the world as physical bodies and retain
	# their identity, portions and established natural world dimensions.
	for i in [0,1]:
		var body = donut if i==0 else potion
		var point := Vector2(543.0,508.0) if i==0 else Vector2(571.0,428.0)
		var art := body.get_meta("loose_art") as Sprite2D
		var initial_scale := art.scale
		var portions: int = body.get_parameter("portions")
		assert(meadow._can_drop_at(body,point,0.0))
		_drag(_slot(i),canvas*point)
		assert(not body.stowed and hud.items[i].is_empty())
		for j in 150:
			await physics_frame
			if body.motion.grounded:
				break
		assert(body.motion.grounded and body.recoveries == 0)
		assert(art.scale.is_equal_approx(initial_scale))
		assert(meadow.entities.get_entity(body.entity_id) == body and body.get_parameter("portions") == portions)
	await _capture("02-на-земле")
	for i in [0,1]:
		var body = donut if i==0 else potion
		var art := body.get_meta("loose_art") as Sprite2D
		var on_world := art.get_global_transform_with_canvas().origin
		_drag(on_world,_slot(2))
		assert(not body.stowed and hud.items[2].is_empty())
		_drag(on_world,_slot(i))
		assert(body.stowed and hud.items[i] == body.entity_id)
	await _capture("03-снова-в-рюкзаке")
	var live: int = meadow.entities.count_live()
	_click(_slot(1))
	_key(KEY_E)
	_key(KEY_E,false,false)
	assert(hud.items[1].is_empty() and hud.slot_selected == -1)
	assert(meadow.entities.get_entity("HEALTH_POTION") == null and meadow.entities.count_live() == live-1)
	assert(not meadow._inventory_bodies.has("HEALTH_POTION") and not meadow._consumables.has("HEALTH_POTION"))
	await process_frame
	assert(not is_instance_valid(potion))
	print("MEADOWS POCKET OK: two physical drops, pick-up, blocked slots, portions, use parity, object cleanup")
	quit(0)
