extends "res://tests/test_meadows_player_controls.gd"
# A live F6 world can also be restored in place. Transient controls belong
# to the outgoing bodies, never to the incoming copy of the same entity ID.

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
	place(world.actor,Vector2(588,524))
	place(world._fox,Vector2(650,524))
	assert(world._fox.set_parameter("behavior_mode","IDLE"))
	await frames(5)
	var state := Profile.make(world)
	var start: Vector2 = world.actor.position
	key(KEY_R)
	assert(world.click_walk.active and world.click_walk.boarding_target==world._fox)
	assert(world.restore_meadow_profile(state))
	assert(not world.click_walk.active and world.click_walk.boarding_target==null)
	await frames(hz)
	assert(not world.actor.is_riding() and world.actor.position.distance_to(start)<.5)
	for interrupt in [true,false]:
		key(KEY_SPACE)
		for i in hz*2:
			await frames(1)
			# The faster approved jump may travel >9 units in its final
			# tick. Observe the actual descending pre-landing frame.
			if world.actor.motion.vertical_speed<0. and world.actor.motion.elevation<maxf(9.,absf(world.actor.motion.vertical_speed)/hz*1.6):break
		assert(not world.actor.motion.grounded)
		key(KEY_SPACE)
		assert(world._landing_jump_until>=Engine.get_physics_frames())
		if interrupt:
			world.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			assert(world._landing_jump_until<0,"Jump survived focus loss")
		await frames(roundi(.20*hz))
		assert(world.actor.motion.grounded==interrupt)
	await frames(hz)
	await equip("gravity-gun")
	place(world._fox,Vector2(712,524))
	await frames(2)
	var target: Vector2 = world._hack_pick_rect(world._fox).get_center()
	button(target,true)
	var tools: Node = world.utility_artifacts
	assert(tools.pull_held())
	var invalid := state.duplicate(true)
	invalid.gravity = -1
	assert(not world.restore_meadow_profile(invalid))
	assert(tools.pull_held() and tools._pull_body==world._fox,"Rejected save canceled a live pull")
	assert(world.restore_meadow_profile(state))
	assert(not tools.pull_held())
	button(target,false)
	await frames(3)
	var slot: Vector2 = world.hud.tool_center()
	var dest: Vector2 = world.get_viewport().get_canvas_transform()*(world.actor.position+Vector2(-68,10))
	button(slot,true)
	move_pointer(slot,dest,true)
	assert(not world._drag_id.is_empty())
	assert(world.restore_meadow_profile(state))
	assert(world._drag_id.is_empty() and world.hud.dragged_item.is_empty(),"Previous drag crossed restore")
	button(dest,false)
	assert(world.projection.carried and not world.hud.wheel_open)
	await equip("prism")
	var grip: Vector2 = Vector2(host.game_viewport.size)*Vector2(.485,.59)
	var to := grip+Vector2(70,-32)
	button(grip,true)
	assert(world._pane_motion.dragging)
	move_pointer(grip,to,true)
	await frames(3)
	move_pointer(to,grip,false)
	assert(not world._pane_motion.dragging,"Prism stayed attached to the cursor")
	await frames(hz)
	var pan := InputEventPanGesture.new()
	pan.position = outer(grip)
	pan.delta = Vector2(0,-.5)
	var zoom: Vector2 = world.cam.zoom
	var spell: int = world.magic.selected
	root.push_input(pan,true)
	assert(world._prism_zoom_target>1. and world._prism_zoom_target<1.22)
	assert(zoom==world.cam.zoom and spell==world.magic.selected)
	await equip("portal-gun")
	place(world._fox,Vector2(806,385))
	await frames(3)
	var canvas: Transform2D = world.get_viewport().get_canvas_transform()
	click(canvas*Vector2(532,444))
	click(canvas*Vector2(650,447),MOUSE_BUTTON_RIGHT)
	assert(tools.portals.pair_mask()==3)
	var pair := Profile.make(world)
	var overlap := pair.duplicate(true)
	overlap.portals[1]=overlap.portals[0].duplicate(true)
	var actor: Node = world.actor
	assert(not world.restore_meadow_profile(overlap),"Overlapping pair accepted")
	assert(world.actor==actor and tools.portals.pair_mask()==3)
	var wall := pair.duplicate(true)
	wall.portals[0].merge({"wall":true,"point":[678,180,0],"art":[678,146,0],"size":1.5},true)
	assert(not world.restore_meadow_profile(wall))
	assert(world.actor==actor)
	key(KEY_X)
	assert(world.restore_meadow_profile(pair))
	assert(tools.portals.pair_mask()==3 and tools.portals._points[0]!=tools.portals._points[1])
	print("PASS F6 resume controls ",root.size," @",hz)
	quit()
