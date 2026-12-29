extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Door = preload("res://scripts/meadows/meadow_luna_door.gd")
var world
var door
func _initialize(): call_deferred("_test")
func _frames(n: int):
	for i in n: await physics_frame
	await process_frame
func _key(k: Key):
	var e := InputEventKey.new()
	e.physical_keycode=k
	e.keycode=k
	e.pressed=true
	root.push_input(e,true)
	e=InputEventKey.new()
	e.physical_keycode=k
	e.keycode=k
	root.push_input(e,true)
func _click(p: Vector2):
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=p
		e.pressed=down
		root.push_input(e,true)
func _drag(a: Vector2,b: Vector2):
	var e := InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	e.position=a
	root.push_input(e,true)
	var m:=InputEventMouseMotion.new()
	m.position=b
	m.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(m,true)
	e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=b
	root.push_input(e,true)
func _screen(p:Vector2):
	return root.get_canvas_transform()*p
func _test():
	root.size=Vector2i(1280,800)
	world=Entry.instantiate()
	root.add_child(world)
	await _frames(8)
	door=world.luna_door
	var actor=world.actor
	var fox=world._fox
	var anchor:=Vector2(591,444)
	actor.position=anchor
	actor.motion.reset_on_surface(anchor,0.0)
	fox.position=Vector2(850,440)
	fox.motion.reset_on_surface(fox.position,0.0)
	fox.set_parameter("behavior_mode","IDLE")
	world.cam.position_smoothing_enabled=false
	await _frames(4)
	assert(world.hud.activate_tool(Door.ID))
	# Out-of-range placement and a click on Luna are no-ops.
	_interact_at(_screen(Vector2(1100,400)))
	assert(world.tool_is_carried(Door.ID))
	_interact_at(_screen(anchor))
	assert(world.tool_is_carried(Door.ID))
	var point:=Vector2(668,455)
	_interact_at(_screen(point))
	assert(not world.tool_is_carried(Door.ID) and world._showcase_ground.size()==1)
	var appearance=world._showcase_ground[Door.ID]["appearance"]
	assert(not appearance.ready_to_use() and not door.near_home())
	var real_foot: Vector2=world._showcase_ground[Door.ID]["point"]
	var start_y:float=world._showcase_ground[Door.ID]["icon"].position.y
	await _frames(12)
	assert(not appearance.ready_to_use() and appearance.progress>0.0 and appearance.progress<1.0)
	assert(world._showcase_ground[Door.ID]["point"]==real_foot)
	assert(world._showcase_ground[Door.ID]["icon"].position.y<start_y)
	assert(not door.enter() and not world._pick_showcase_tool(Door.ID))
	await _frames(45)
	assert(appearance.ready_to_use() and appearance.progress==1.0)
	var node:Node=world._showcase_ground[Door.ID]["node"]
	var icon:Sprite2D=world._showcase_ground[Door.ID]["icon"]
	assert(world._showcase_ground[Door.ID]["drop"].grounded)
	assert(is_equal_approx(icon.texture.get_height()*icon.scale.y,Door.DOOR_HEIGHT))
	assert(Door.DOOR_HEIGHT >= world.Visual.IDLE_HEIGHT_WORLD and Door.DOOR_HEIGHT <= world.Visual.IDLE_HEIGHT_WORLD*1.10)
	assert(icon.texture.get_width()*icon.scale.x < Door.DOOR_HEIGHT*.70)
	assert(is_equal_approx(icon.position.y + Door.DOOR_HEIGHT*.5,0.0))
	assert(icon.material.get_shader_parameter("reveal")==1.0)
	var records: Array=world.entities.list_ids()
	var exterior: Vector2=fox.position
	var time: int=world.world_clock.minute_of_day()
	var old_surfaces: Array=world._surfaces.duplicate(true)
	var old_walls: Array=world._walls.duplicate(true)
	_key(KEY_E)
	assert(door.phase==Door.Phase.LEAVING)
	await _frames(40)
	assert(door.phase==Door.Phase.IN_ROOM and door.in_room)
	assert(world.actor==actor and world.entities.get_entity(actor.entity_id)==actor)
	assert(actor.get_world_location_id()==Door.ROOM_ID)
	assert(world.entities.list_ids()==records and world._showcase_ground[Door.ID]["node"]==node)
	assert(world._surfaces==old_surfaces and world._walls==old_walls and fox.surfaces==old_surfaces)
	assert(not world.hud.visible and door._room_art.visible)
	# Return doesn't work from a distant point; actual locomotion in the
	# empty room goes to the same floating endpoint. Exterior doesn't advance.
	_key(KEY_E)
	assert(door.phase==Door.Phase.IN_ROOM)
	_key(KEY_ESCAPE)
	assert(paused and door.phase==Door.Phase.IN_ROOM)
	_key(KEY_ESCAPE)
	await process_frame
	assert(not paused and door.phase==Door.Phase.IN_ROOM)
	var before:Vector2=actor.position
	_click(_screen(door.RETURN_DOOR-Vector2(12,0)))
	assert(world.click_walk.active)
	await _frames(80)
	await _frames(3)
	assert(actor.position.x>before.x+25 and door.near_exit())
	assert(fox.position==exterior and world.world_clock.minute_of_day()==time)
	_key(KEY_SPACE)
	await _frames(2)
	assert(not actor.motion.grounded)
	await _frames(70)
	assert(actor.motion.grounded)
	# A real click on the far endpoint (not a HUD button) returns.
	_key(KEY_E)
	assert(door.phase==Door.Phase.RETURNING)
	await _frames(40)
	assert(not door.running() and not door.in_room and world.hud.visible)
	assert(actor.position.distance_to(anchor)<2.0 and actor.get_world_location_id()==world.LevelID)
	assert(world.entities.list_ids()==records and fox.is_physics_processing())
	assert(world._surfaces==old_surfaces and world._walls==old_walls and actor.surfaces==old_surfaces)
	assert(world._showcase_ground[Door.ID]["node"]==node and not world.tool_is_carried(Door.ID))
	# Relocate, then click the original door to enter again. Home is an
	# explicit safe return even after moving away from the endpoint.
	var relocated:=Vector2(530,487)
	_drag(icon.get_global_transform_with_canvas().origin,_screen(relocated))
	await _frames(45)
	assert(world._showcase_ground[Door.ID]["node"]==node)
	assert(world._showcase_ground[Door.ID]["point"].distance_to(relocated)<.5)
	assert(world.hud.activate_tool("camera"))
	_interact_at(world.hud.tool_center())
	assert(world.utility_artifacts.camera_locked)
	var original_camera: Vector2=world.cam.position
	assert(actor.set_parameter("size",1.4))
	_interact_at(icon.get_global_transform_with_canvas().origin)
	await _frames(40)
	assert(door.phase==Door.Phase.IN_ROOM)
	assert(is_equal_approx(float(actor.get_parameter("size")),1.4))
	_key(KEY_HOME)
	await _frames(40)
	assert(not door.running() and actor.position.distance_to(anchor)<2.0)
	assert(world.utility_artifacts.camera_locked and world.cam.position==original_camera)
	assert(actor.set_parameter("size",1.0))
	# A drag into the ring picks up the single original door.
	_drag(icon.get_global_transform_with_canvas().origin,world.hud.tool_center())
	await _frames(2)
	assert(world.tool_is_carried(Door.ID) and world._showcase_ground.is_empty())
	assert(world.hud.active_tool()==Door.ID and world.entities.list_ids()==records)
	print("MEADOWS LUNA DOOR OK: real placement, refusal, same body & inventory, movement/jump in separate room, exact return, relocation, second transit and pickup")
	world.queue_free()
	await process_frame
	quit()

func _interact_at(screen:Vector2)->void:
	var event:=InputEventMouseMotion.new()
	event.position=screen
	world._input(event)
	_key(KEY_E)
