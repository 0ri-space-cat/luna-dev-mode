extends "res://tests/test_meadows_rift_ground.gd"
const BridgeFixture="res://tests/fixtures/meadow_fragile_bridge_catalog.json"
const Bridge="QA_JUMP_FRAGILE"
const Height=38.
func key(code:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		e.physical_keycode=code
		w._input(e)
func active()->bool:return w.observation_surfaces.active.has(Bridge)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=BridgeFixture
	host.profile_path="user://artifact_fragile.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5035,575))
	await frames(.15)
	key(KEY_SPACE)
	await frames(1.25)
	assert(active() and w.actor.motion.grounded and w.actor.motion.elevation==Height)
	# Exact real bridge contact, not a separate stable platform. The
	# permanent safe floor beneath stays unchanged even during the drop.
	for spec in [["camera",Vector2(5080,550)],["laptop",Vector2(5115,590)]]:
		assert(w.hud.activate_tool(spec[0]))
		w.cam.force_update_scroll()
		assert(w._tool_floor_clear(spec[0],spec[1],Height))
		await drag(w.hud.tool_center(),screen(spec[1]-Vector2(0,Height)))
		await frames(.65)
		var artifact:Dictionary=w._showcase_ground[spec[0]]
		assert(artifact.drop.grounded and artifact.drop.elevation==Height and artifact.drop._safe_elevation==0. and artifact.point.distance_to(spec[1])<.2)
	assert(active() and w.save_meadow_profile())
	var before:Dictionary=Profile.make(w)
	assert(before.ground.camera.motion.grounded and before.ground.camera.height==0.)
	# Take off from the actual bridge. Every occupant falls from its
	# current altitude, including non-Entity tools from the same top.
	key(KEY_SPACE)
	await frames(.06)
	assert(not active() and not w.actor.motion.grounded)
	var a:Dictionary=w._showcase_ground.camera
	var b:Dictionary=w._showcase_ground.laptop
	assert(not a.drop.grounded and not b.drop.grounded and a.drop.elevation>30. and b.drop.elevation>30.)
	assert(a.drop.vertical_speed<0. and b.drop.vertical_speed<0. and a.point.distance_to(Vector2(5080,550))<.2)
	var fall_height:float=a.drop.elevation
	var remaining:float=w.observation_surfaces.fragile_remaining[Bridge]
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	a=w._showcase_ground.camera
	b=w._showcase_ground.laptop
	assert(not active() and not a.drop.grounded and is_equal_approx(a.drop.elevation,fall_height) and is_equal_approx(w.observation_surfaces.fragile_remaining[Bridge],remaining))
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.5)
	assert(a.drop.elevation==fall_height and is_equal_approx(w.observation_surfaces.fragile_remaining[Bridge],remaining))
	assert(w.world_clock.set_pace_scale(1.))
	await frames(1.4)
	assert(a.drop.grounded and b.drop.grounded and a.drop.elevation==0. and b.drop.elevation==0. and not active())
	await frames(remaining)
	assert(active() and a.drop.elevation==0. and b.drop.elevation==0.,"Reformed top does not teleport the tools below it.")
	# Real low gravity and an actual lift use the reformed physical top.
	assert(w.hud.activate_tool("compass"))
	key(KEY_Q)
	key(KEY_Q)
	assert(w.utility_artifacts.gravity_index==2)
	assert(w.loose_tools.push(w,"camera",Vector2.ZERO,200.))
	await frames(3.)
	assert(a.drop.grounded and a.drop.elevation==Height and a.drop._safe_elevation==0.)
	assert(w.save_meadow_profile())
	# Ice is an actual temporary support too, but the longstanding
	# supported-hop rule forbids losing a unique artifact without a
	# genuine dry recovery point below it. A real ice tile over water
	# must not be mistaken for permanent dry land.
	key(KEY_Q)
	key(KEY_Q)
	place(w.actor,Vector2(5400,395))
	var ice:=Vector2(5490,395)
	var water:Vector3=w.ice_support.water_at(ice,Region)
	assert(water.is_finite() and w.ice_support.freeze(water,Region))
	w.actor.position=ice
	w.actor.motion.elevation=water.z+35.
	w.actor.motion.grounded=false
	w.actor.motion.vertical_speed=-30.
	w.actor._sync_projection()
	w.reset_player_travel_trace()
	await frames(.5)
	assert(w.actor.motion.grounded and is_equal_approx(w.actor.motion.elevation,water.z))
	var target:=Vector2(5510,395)
	assert(w.ice_support.frozen_at(target) and not is_finite(w.loose_tools.contact_anchor(w,target,water.z)))
	w.cam.force_update_scroll()
	assert(w.hud.activate_tool("remote"))
	await drag(w.hud.tool_center(),screen(target-Vector2(0,water.z)))
	assert(w.tool_is_carried("remote"),"No safe fallback means no permanent artifact is abandoned.")
	assert(w.ice_support.melt(water,Region))
	assert(not w.actor.motion.grounded)
	await frames(.2)
	assert(w.actor.motion.elevation<water.z and w.tool_is_carried("remote"))
	print("PASS F6 ARTIFACT FRAGILE: real placement, shared fall, exact midair save, pause, reformation, return and safe ice refusal ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
