extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Hint = preload("res://ui/meadows_slice/meadow_portal_hint.gd")


func _initialize() -> void:
	call_deferred("_test")


func _button(world: Node, point: Vector2, button: MouseButton, press := true) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = point
	event.pressed = press
	world._input(event)


func _key(world: Node, code: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.shift_pressed = shift
	world._input(event)


func _test() -> void:
	var test_path := "user://portal_controls_test_%s.cfg" % OS.get_process_id()
	var world := Entry.instantiate()
	root.add_child(world)
	var actor: Node = world.actor
	actor.position = Vector2(588,524)
	actor.motion.reset_on_surface(actor.position,0.0)
	world._fox.position = Vector2(806,385)
	world._fox.motion.reset_on_surface(world._fox.position,0.0)
	assert(world._fox.set_parameter("behavior_mode","IDLE"))
	world.cam.position_smoothing_enabled = false
	for i in 3: await physics_frame
	var portals: Node = world.utility_artifacts.portals
	var guide: Control = world._portal_hint
	guide.load_seen(test_path)
	assert(not guide.shown)
	assert(world.hud.activate_tool("portal-gun"))
	for i in 7: await process_frame
	assert(guide.shown and guide.visible and guide.remaining > 4.0 and guide.remaining <= 5.0)
	assert(guide.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	var output := OS.get_environment("LUNA_TOOL_PROOF")
	if not output.is_empty():
		var aim := InputEventMouseMotion.new()
		aim.position = root.get_canvas_transform()*Vector2(510,466)
		world._input(aim)
		for i in 18: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(output.path_join("Порталган — подсказка первого взятия.png"))==OK)
	var t: Transform2D = root.get_canvas_transform()
	var a := t*Vector2(532,444)
	var b := t*Vector2(650,447)
	var c := t*Vector2(647,462)
	_button(world,b,MOUSE_BUTTON_RIGHT)
	assert(portals.pair_mask()==2)
	var orange: Vector3 = portals._points[1]
	_button(world,a,MOUSE_BUTTON_LEFT)
	assert(portals.pair_mask()==3 and portals._points[1]==orange)
	var blue: Vector3 = portals._points[0]
	_button(world,c,MOUSE_BUTTON_RIGHT)
	assert(portals.pair_mask()==3 and portals._points[0]==blue and portals._points[1]!=orange)
	orange = portals._points[1]
	_button(world,a,MOUSE_BUTTON_RIGHT)
	assert(portals._points[1]==orange, "A right click on a blocked target may not move the orange portal")
	assert(portals._rejected_slot==1 and portals._aim.slots[0] and not portals._aim.slots[1])
	for i in 18:await physics_frame
	assert(portals._rejected_slot==-1 and portals._points[1]==orange)
	portals.aim_scale=portals.MAX_SCALE
	var wall := t*Vector2(708,92)
	assert(portals.adjust_aim(wall,1.) and portals._aim.wall)
	assert(portals._aim.size==portals.WALL_MAX_SCALE and portals.aim_scale==portals.MAX_SCALE)
	assert(not portals.adjust_aim(wall,NAN) and portals.aim_scale==portals.MAX_SCALE)
	assert(portals.adjust_aim(wall,-1.) and portals.aim_scale<portals.WALL_MAX_SCALE and not portals._aim.valid)
	portals.aim_scale=1.
	_button(world,world.hud.tool_center(),MOUSE_BUTTON_RIGHT)
	assert(portals._points[1]==orange)
	# Point at the actual icon and E clears; the legacy X remains a shortcut.
	var move:=InputEventMouseMotion.new()
	move.position=world.hud.tool_center()
	world._input(move)
	_key(world,KEY_E)
	assert(portals.pair_mask()==0)
	_button(world,a,MOUSE_BUTTON_LEFT)
	_button(world,b,MOUSE_BUTTON_RIGHT)
	assert(portals.pair_mask()==3)
	_key(world,KEY_X)
	assert(portals.pair_mask()==0)
	guide.present(true,true,Vector2(300,300),root.get_visible_rect().size,5.0)
	assert(not guide.visible)
	assert(world.hud.activate_tool("wand"))
	await process_frame
	assert(world.hud.activate_tool("portal-gun"))
	for i in 3: await process_frame
	assert(not guide.visible and guide.remaining==0.0)
	var other := Hint.new()
	root.add_child(other)
	other.load_seen(test_path)
	assert(other.shown)
	other.present(true,true,Vector2(300,300),root.get_visible_rect().size,.1)
	assert(not other.visible)
	other.queue_free()
	assert(DirAccess.remove_absolute(test_path)==OK)
	print("MEADOWS PORTAL CONTROLS OK — right first, replace by color, X, one-time five-second HUD")
	world.queue_free()
	await process_frame
	quit(0)
