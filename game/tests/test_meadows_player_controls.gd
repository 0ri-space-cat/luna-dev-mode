extends SceneTree
# Drive the actual session's viewport, including the tool wheel and pointer priority.
const Profile = preload("res://scripts/meadows/meadow_profile.gd")
const Session = preload("res://scenes/meadows/meadow_session.tscn")
var host: Node
var world: Node
var hz := 60

# Physical movement in the real current layout, not a legacy GUI action.
func _physical_movement(code:Key,down:bool)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _initialize():
	call_deferred("_test")

func frames(count: int):
	for i in count: await physics_frame
	await process_frame

func key(code: Key):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.pressed = down
		e.keycode = code
		e.physical_keycode = code
		root.push_input(e,true)

func outer(at: Vector2) -> Vector2:
	return host.frame.position + at * host.frame.size / Vector2(host.game_viewport.size)

func button(at: Vector2, down: bool, side := MOUSE_BUTTON_LEFT, ctrl := false):
	var e := InputEventMouseButton.new()
	e.position = outer(at)
	e.button_index = side
	e.ctrl_pressed = ctrl
	e.pressed = down
	root.push_input(e,true)

func click(at: Vector2, side := MOUSE_BUTTON_LEFT, ctrl := false):
	button(at,true,side,ctrl)
	button(at,false,side,ctrl)

func move_pointer(start: Vector2, end: Vector2, held: bool):
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	e.position = outer(end)
	e.relative = outer(end) - outer(start)
	root.push_input(e,true)


func drag(start: Vector2, end: Vector2):
	button(start,true)
	move_pointer(start,end,true)
	button(end,false)

func equip(id: String):
	var hud: Node = world.hud
	click(hud.tool_center())
	await frames(2)
	assert(hud.wheel_open)
	var hub: Vector2 = hud.wheel_center()
	var slot: int = hud.favorites.find(id)
	assert(slot >= 0)
	click(hud.screen(hub)+(hud.wheel_slot(hub,slot)-hub)*hud.compass_scale())
	await frames(2)
	assert(not hud.wheel_open and hud.active_tool()==id)
	# Selecting the tool no longer puts an icon in Luna's hand.
	assert(not world._equipped_art.visible)
	if id in ["portal-gun", "gravity-gun"]:
		var original: StringName = world.moon.direction
		for facing in [&"west", &"east"]:
			# Geometric contract of the same renderer used in action.
			world.moon.show_pose(Vector2.ZERO,0.,false,0.,Vector2.LEFT if facing==&"west" else Vector2.RIGHT)
			var socket: Vector2 = world._render_registered_tool(id)
			var gun: Sprite2D = world._equipped_art
			assert(gun.visible and gun.flip_h == (facing == &"east"))
			var center := gun.get_global_transform_with_canvas().origin
			assert(center.x > socket.x if gun.flip_h else center.x < socket.x)
		world.moon.direction = original
		world._present_equipped_art()
		assert(not world._equipped_art.visible)

func check_grip(id: String):
	var luna: Node = world.moon
	var held: Sprite2D = world._equipped_art
	var previous: StringName = luna.direction
	for i in 8:
		var heading := Vector2.from_angle(i*PI/4.)
		luna.show_pose(Vector2.ZERO,0.,false,0.,heading)
		if id=="remote":luna.present_handheld_idle(0.)
		world._render_registered_tool(id)
		assert(luna.handheld_on_palm()==(id=="remote" and i in [1,2]))
		assert(held.visible)
		if id in ["remote","compass"]:assert(held.position.is_equal_approx(luna.right_hand_grip()))
		var point := held.position
		luna.show_pose(Vector2.ZERO,0.,false,24.,heading)
		if id=="remote":luna.present_handheld_idle(24.)
		world._render_registered_tool(id)
		assert(held.position.is_equal_approx(point-Vector2(0,24)))
		for sprint in [false,true]:
			var seen := {}
			for frame in 64:
				luna.show_pose(heading,4.0,sprint,0.)
				if seen.has(luna._hand_frame):continue
				var socket: Vector2 = world._render_registered_tool(id)
				assert(held.visible)
				var grip: Vector2 = luna.right_hand_grip()
				if id=="remote":
					assert(not held.flip_h and held.position.is_equal_approx(grip))
					assert(held.offset.y < -held.texture.get_height()*.4)
				else:
					assert(held.offset==Vector2.ZERO and held.rotation==0.)
					assert(held.get_rect().has_point(held.transform.affine_inverse()*grip))
					if id=="compass":assert(held.position.is_equal_approx(grip))
					assert(socket.is_equal_approx(luna.get_global_transform_with_canvas()*grip))
				var cel: Sprite2D = luna._sprite
				var local := cel.transform.affine_inverse()*grip
				assert(cel.get_rect().has_point(local))
				var src := cel.texture.get_image()
				if cel.flip_h:local.x = src.get_width()-1-local.x
				assert(src.get_pixelv(Vector2i(local)).a > 0.3,str([luna.source_key,luna._hand_frame,local]))
				seen[luna._hand_frame]=held.position
			assert(seen.size()==4 and seen[0].distance_to(seen[1])+seen[0].distance_to(seen[2])>1.0,str([luna.source_key,seen]))
	if id=="remote":
		luna.show_weightless(.02,12.)
		world._render_registered_tool(id)
		assert(not held.visible)
	luna.direction=previous
	luna.show_pose(Vector2.ZERO,0.,false,0.)
	world._present_equipped_art()
	assert(not held.visible)


func place(body: Node, at: Vector2):
	body.position = at
	body.motion.reset_on_surface(at,0.)
	body._sync_projection()

func _test():
	hz = 30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second = hz
	root.size = Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host = Session.instantiate()
	host.profile_path = "user://controls_%d.json" % OS.get_process_id()
	host.display_path = "user://controls_%d.cfg" % OS.get_process_id()
	root.add_child(host)
	current_scene = host
	await frames(12)
	world = host.world
	var actor: Node = world.actor
	var fox: Node = world._fox
	var tools: Node = world.utility_artifacts
	assert(fox.get_parameter("rideable"))
	assert(fox.set_parameter("behavior_mode","IDLE"))
	place(fox,Vector2(650,524))
	place(actor,Vector2(588,524))
	key(KEY_R)
	assert(world.click_walk.active and not actor.is_riding())
	_physical_movement(KEY_LEFT,true)
	await frames(3)
	_physical_movement(KEY_LEFT,false)
	assert(not world.click_walk.active and not actor.is_riding())
	key(KEY_R)
	await frames(hz)
	assert(actor.is_riding() and not world.click_walk.active)
	key(KEY_R)
	place(fox,Vector2(614,524))
	place(actor,Vector2(588,524))
	key(KEY_R)
	assert(actor.is_riding())
	var before: Vector2 = fox.position
	_physical_movement(KEY_LEFT,true)
	await frames(hz/3)
	_physical_movement(KEY_LEFT,false)
	assert(fox.position.x < before.x-3.)
	key(KEY_R)
	assert(not actor.is_riding())
	place(actor,Vector2(588,524))
	place(fox,Vector2(806,385))
	await frames(hz)
	await equip("remote")
	check_grip("remote")
	await equip("portal-gun")
	check_grip("portal-gun")
	assert(world._equipped_art.offset==Vector2.ZERO and world._equipped_art.rotation==0.)
	var t: Transform2D = world.get_viewport().get_canvas_transform()
	click(t*Vector2(532,444))
	click(t*Vector2(650,447),MOUSE_BUTTON_RIGHT)
	assert(tools.portals.pair_mask()==3)
	click(t*Vector2(647,462),MOUSE_BUTTON_LEFT,true)
	assert(tools.portals._points[1].distance_to(Vector3(647,462,0))<1.)
	var pair: Array = tools.portals._points.duplicate()
	click(t*Vector2(532,444),MOUSE_BUTTON_RIGHT)
	assert(tools.portals._rejected_slot==1 and tools.portals._points==pair)
	assert(not world.click_walk.active)
	key(KEY_X)
	assert(tools.portals._rejected_slot==-1 and tools.portals.pair_mask()==0)
	await equip("gravity-gun")
	check_grip("gravity-gun")
	click(t*Vector2(480,490))
	assert(world.click_walk.active)
	place(fox,Vector2(712,524))
	await frames(1)
	var target: Vector2 = world._hack_pick_rect(fox).get_center()
	# A valid pull target now claims primary LMB; free ground above
	# still chooses movement. The pointer release ends its own capture.
	button(target,true)
	assert(tools.pull_held() and not world.click_walk.active)
	button(target,false)
	assert(not tools.pull_held() and not world.click_walk.active)
	# The real gun applies its normal impulse and a short cooldown.
	await frames(roundi(.5*hz))
	place(fox,Vector2(712,524))
	await frames(2)
	target=world._hack_pick_rect(fox).get_center()
	move_pointer(target,target,false)
	key(KEY_F)
	assert(tools.pull_held() and not world.click_walk.active)
	move_pointer(target,target+Vector2(6,0),false)
	assert(tools.pull_held(),"A latched F pull follows ordinary cursor motion")
	key(KEY_F)
	assert(not tools.pull_held())
	# F still toggles; focus loss releases the latched pull.
	await frames(hz)
	place(fox,Vector2(712,524))
	await frames(1)
	target=world._hack_pick_rect(fox).get_center()
	move_pointer(target,target,false)
	key(KEY_F)
	assert(tools.pull_held())
	world.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not tools.pull_held())
	await frames(hz)
	var drop_at: Vector2 = world.get_viewport().get_canvas_transform() * (actor.position+Vector2(-68,10))
	var source: Vector2 = world.hud.tool_center()
	button(source,true)
	move_pointer(source,drop_at,true)
	assert(not world._drag_id.is_empty())
	move_pointer(drop_at,drop_at+Vector2.ONE,false)
	assert(world._drag_id.is_empty() and world.hud.dragged_item.is_empty())
	assert(world.tool_is_carried("gravity-gun") and not world.hud.wheel_open)
	drag(source,drop_at)
	assert(not world.tool_is_carried("gravity-gun"))
	await frames(hz)
	var item: Dictionary = world._showcase_ground["gravity-gun"]
	assert(item.drop.grounded)
	var hover := InputEventMouseMotion.new()
	hover.position = outer(item.icon.get_global_transform_with_canvas()*item.icon.get_rect().get_center())
	root.push_input(hover,true)
	key(KEY_E)
	assert(world.tool_is_carried("gravity-gun"))
	await equip("compass")
	check_grip("compass")
	key(KEY_SPACE)
	await frames(3)
	assert(not actor.motion.grounded)
	key(KEY_E)
	assert(tools.gravity_index==1)
	var hud: Node = world.hud
	var k: float = hud.compass_scale()
	var center: Vector2 = hud.tool_center()+hud.COMPASS_CENTER*k
	var heavy := center+Vector2(0,66)*k
	button(center,true)
	move_pointer(center,heavy,true)
	assert(tools.compass_dragging and tools.gravity_index==5)
	assert(Profile.make(world).gravity==1)
	world.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not tools.compass_dragging and tools.gravity_index==1,"Interrupted compass change must roll back")
	move_pointer(heavy,center,false)
	assert(tools.gravity_index==1)
	button(center,true)
	move_pointer(center,heavy,true)
	key(KEY_ESCAPE)
	button(heavy,false)
	assert(not tools.compass_dragging and tools.gravity_index==1 and not world.get_tree().paused)
	button(center,true)
	move_pointer(center,heavy,true)
	move_pointer(heavy,center,false)
	assert(not tools.compass_dragging and tools.gravity_index==1,"Lost release must not turn hover into a drag")
	drag(center,center-Vector2(0,66)*k)
	await frames(2)
	assert(actor.world_gravity_multiplier==0.)
	await equip("wand")
	assert(actor.world_gravity_multiplier==0. and not tools.compass_dragging)
	await equip("compass")
	drag(center,heavy)
	await frames(hz*2)
	assert(actor.world_gravity_multiplier==5. and actor.motion.grounded and not actor.accepts_player_input())
	var pinned := Profile.make(world)
	assert(pinned.gravity==5)
	# The first movement off the lower stop starts the rise animation.
	# Keep tracking the hand until release, even while movement is blocked.
	button(heavy,true)
	move_pointer(heavy,center+Vector2(0,32)*k,true)
	await frames(2)
	move_pointer(center+Vector2(0,32)*k,center,true)
	button(center,false)
	await frames(hz)
	assert(actor.world_gravity_multiplier==1. and actor.accepts_player_input())
	assert(world.restore_meadow_profile(pinned))
	await frames(hz)
	assert(tools.gravity_index==5 and not tools.compass_dragging)
	assert(not world.actor.accepts_player_input())
	key(KEY_E)
	await frames(hz)
	assert(world.actor.world_gravity_multiplier==1. and world.actor.accepts_player_input())
	var free: int = hud.favorites.find("")
	assert(free>=0)
	var hub: Vector2 = hud.wheel_center()
	var plus: Vector2 = hud.screen(hub)+(hud.wheel_slot(hub,free)-hub)*hud.compass_scale()
	for cancel in [true,false]:
		click(hud.tool_center())
		click(plus)
		assert(hud.catalog_open and not hud.wheel_open)
		if cancel:
			key(KEY_ESCAPE)
			assert(not hud.catalog_open and hud.favorites[free]=="")
			continue
		var tile: Rect2 = hud.catalog_tile(hud.available_tools.find("mia-lab"))
		var size: Vector2 = hud.get_viewport_rect().size
		click(size*.5+(tile.get_center()-hud.DESIGN*.5)*hud.vitals_scale(size))
		assert(not hud.catalog_open and hud.active_tool()=="mia-lab" and hud.favorites[free]=="mia-lab")
	key(KEY_ENTER)
	await frames(2)
	assert(tools.lab_panel.visible)
	key(KEY_ESCAPE)
	await frames(2)
	assert(not tools.lab_panel.visible)
	await equip("wand")
	key(KEY_TAB)
	assert(hud.wheel_open)
	key(KEY_TAB)
	assert(not hud.wheel_open)
	key(KEY_2)
	var modifier:=InputEventKey.new()
	modifier.keycode=KEY_SHIFT
	modifier.physical_keycode=KEY_SHIFT
	modifier.pressed=true
	root.push_input(modifier,true)
	key(KEY_Q)
	modifier.pressed=false
	root.push_input(modifier,true)
	assert(world.fire.clock>=0.)
	print("PASS F6 player controls ",root.size," @",hz)
	quit()
