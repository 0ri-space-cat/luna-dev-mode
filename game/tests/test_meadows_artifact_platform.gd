extends "res://tests/test_meadows_rift_ground.gd"
# A one-way upper deck can catch a hopping tool over a marginal contact.
# Its actual resting height and last full-footprint anchor are different
# physical facts; neither can replace the other in the profile/history.
func key(code:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		e.physical_keycode=code
		w._input(e)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_ramp_catalog.json"
	host.profile_path="user://artifact_platform.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	assert(w.actor.set_parameter("size",.5))
	place(w.actor,Vector2(5300,460))
	await frames(.15)
	assert(w._place_showcase_tool("camera",Vector2(5300,505),0.))
	assert(w._place_showcase_tool("laptop",Vector2(5330,525),0.))
	place(w.actor,Vector2(5420,460))
	await frames(.12)
	w.cam.force_update_scroll()
	assert(w.hud.activate_tool("wand"))
	await drag(w.hud.tool_center(),screen(Vector2(5420,505)))
	assert(not w.projection.carried and w.projection.ground_position.distance_to(Vector2(5420,505))<.2)
	await frames(.7)
	assert(w.hud.activate_tool("compass"))
	key(KEY_Q)
	key(KEY_Q)
	assert(w.utility_artifacts.gravity_index==2)
	# Exercise the identical real vertical impulse used by the gravity gun.
	for id in ["camera","laptop","wand"]:
		assert(w.loose_tools.push(w,id,Vector2.ZERO,200.))
	await frames(2.5)
	var camera:Dictionary=w._showcase_ground.camera
	var laptop:Dictionary=w._showcase_ground.laptop
	assert(camera.drop.grounded and camera.drop.elevation==60. and camera.drop._safe_elevation==0.)
	assert(laptop.drop.grounded and laptop.drop.elevation==60. and laptop.drop._safe_elevation==60.)
	assert(w._wand_drop_motion.grounded and w._wand_drop_motion.elevation==60. and w._wand_drop_motion._safe_elevation==0.,str([w.projection.ground_position,w._wand_drop_motion.snapshot(),w.utility_artifacts.gravity_index]))
	var saved:=Profile.make(w)
	assert(saved.ground.camera.height==0. and saved.ground.camera.motion.grounded and saved.ground.camera.motion.elevation==60.)
	assert(saved.ground.laptop.height==60. and not saved.ground.laptop.has("motion"))
	assert(saved.wand_height==0. and saved.wand_motion.grounded and saved.wand_motion.elevation==60.)
	var invalid:=saved.duplicate(true)
	invalid.ground.camera.motion.elevation=65.
	assert(not Profile._preflight(w,invalid,host.profile_path),"Grounded in unsupported air must be rejected.")
	# An earlier compact profile could only record the actual upper
	# contact, with no recovery anchor. Restore that position exactly.
	var legacy:=saved.duplicate(true)
	legacy.ground.camera.height=60.
	legacy.ground.camera.erase("motion")
	var trial:Node=load(Profile.ENTRY).instantiate()
	Profile.copy_world_blueprint(w,trial)
	root.add_child(trial)
	assert(trial.restore_meadow_profile(legacy))
	assert(trial._showcase_ground.camera.drop.elevation==60. and trial._showcase_ground.camera.drop._safe_elevation==0. and trial._showcase_ground.camera.point==camera.point)
	trial.free()
	w.cam.make_current()
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	camera=w._showcase_ground.camera
	laptop=w._showcase_ground.laptop
	assert(camera.drop.elevation==60. and camera.drop._safe_elevation==0. and camera.drop.grounded)
	assert(laptop.drop.elevation==60. and laptop.drop._safe_elevation==60. and laptop.drop.grounded)
	assert(w._wand_drop_motion.elevation==60. and w._wand_drop_motion._safe_elevation==0. and w._wand_drop_motion.grounded)
	# Establish an immutable real world checkpoint of the marginal perch.
	await frames(1.2)
	var mark:Dictionary=w.world_history._records.back()
	var saved_mark:=float(mark.stamp)
	var historic:Dictionary=JSON.parse_string(mark.encoded.get_string_from_utf8())
	assert(historic.ground.camera.motion.grounded and historic.ground.camera.motion.elevation==60.)
	# Re-launch from the actual height, not the lower fallback, and take
	# an ordinary in-flight snapshot before landing on the same margin.
	assert(w.loose_tools.push(w,"camera",Vector2.ZERO,90.))
	assert(camera.drop.elevation==60. and not camera.drop.grounded)
	await frames(.12)
	assert(camera.drop.elevation>60. and camera.drop._safe_elevation==0.)
	assert(w.save_meadow_profile())
	await frames(1.5)
	assert(camera.drop.grounded and camera.drop.elevation==60.)
	# A physical shove toward the interior must not be stopped by the
	# first two pixels of marginal support. It upgrades the safe anchor
	# only when the complete fixed footprint actually fits.
	assert(w.loose_tools.push(w,"camera",Vector2(0,120),0.))
	await frames(.8)
	assert(camera.point.y>514. and camera.drop.grounded and camera.drop._safe_elevation==60.)
	assert(w.save_meadow_profile())
	# The normal button restores exactly the earlier real marginal state.
	assert(w.world_clock.set_pace_scale(4.))
	while w.world_history.now<saved_mark+60.12:await physics_frame
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.hud.activate_tool("time-button"))
	assert(w.world_history.selection().stamp==saved_mark)
	w.utility_artifacts.time_direction="REWIND"
	key(KEY_Q)
	await frames(.35)
	assert(current_scene!=host)
	host=current_scene
	w=host.world
	camera=w._showcase_ground.camera
	assert(camera.point.distance_to(Vector2(5300,505))<.1 and camera.drop.grounded and camera.drop.elevation==60. and camera.drop._safe_elevation==0.)
	assert(w._wand_drop_motion.grounded and w._wand_drop_motion.elevation==60.)
	print("PASS F6 ARTIFACT PLATFORM: actual edge/top contacts, independent safe anchor, wand, relaunch, inward creep, save/load and real historical restore ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
