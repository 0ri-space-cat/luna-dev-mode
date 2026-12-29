extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Clock=preload("res://scripts/runtime2d/world_clock_2d.gd")
const Store=preload("res://scripts/runtime2d/save_store_2d.gd")
var frames_per_second := 60
var profile_path := "user://three_time_laws_%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("_test")

func _frames(n: int) -> void:
	for i in n: await physics_frame
	await process_frame

func _capture(name: String) -> void:
	var directory := OS.get_environment("LUNA_TIME_PROOF")
	if directory.is_empty(): return
	for i in 35: await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(name+"_%dx%d_%d.png"%[root.size.x,root.size.y,frames_per_second]))==OK)

func _mouse(world: Node, point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=point
	event.pressed=down
	world._input(event)

func _click(world: Node, point: Vector2) -> void:
	_mouse(world,point,true)
	_mouse(world,point,false)

func _key(world: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.pressed=true
	world._input(event)

func _walk(world: Node, mode: String, affects: bool) -> Vector2:
	world.set_test_input(Vector2.ZERO)
	world.world_clock.set_mode(mode)
	world.world_clock.affects_luna=affects
	await _frames(3)
	world.actor.position=Vector2(490,450)
	world.actor.motion.reset_on_surface(world.actor.position,0)
	world.actor._impulse_velocity=Vector2.ZERO
	world.actor.velocity=Vector2.ZERO
	world.actor._sync_projection()
	world._gait=0.0
	world._prev=world.actor.position
	var start: Vector2=world.actor.position
	var water: float=world._water_seconds
	world.set_test_input(Vector2.RIGHT)
	await _frames(roundi(frames_per_second*.38))
	var moved: Vector2=world.actor.position-start
	var ambient: float=world._water_seconds-water
	world.set_test_input(Vector2.ZERO)
	await _frames(3)
	return Vector2(moved.x,ambient)

func _test() -> void:
	var fps_code:=OS.get_environment("LUNA_TIME_FPS")
	if fps_code in ["30","60"]: frames_per_second=int(fps_code)
	Engine.physics_ticks_per_second=frames_per_second
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_TIME_VIEWPORT")=="1024" else Vector2i(1280,800)
	var world=Entry.instantiate()
	world.profile_path=profile_path
	root.add_child(world)
	current_scene=world
	await _frames(5)
	assert(world.world_clock.affects_luna)
	world.world_clock.affects_luna=false
	# Old profiles and invalid time syntax do not change unrelated state.
	var check:=Clock.new()
	assert(check.restore({"mode":"FAST","day_minute":719.0}))
	assert(not check.affects_luna and check.luna_scale()==1.0 and check.scale()==2.0)
	assert(not check.restore({"mode":"NORMAL","day_minute":100,"affects_luna":1}))
	assert(check.mode=="FAST" and not check.affects_luna)
	assert(Clock.exact_time("23:59")==1439 and Clock.exact_time("00:00")==0)
	for bad in ["NIGHT","24:00","12:60","9:00","00:0a",123]: assert(Clock.exact_time(bad)<0)
	# Clock is an actual HUD control, invisible to ordinary/playful wands.
	assert(world.hud.activate_tool("wand"))
	var at: Vector2=world.hud.clock_rect().get_center()
	for mode in ["ORDINARY","PLAYFUL"]:
		assert(world.access.set_wand_mode(mode))
		_aim_action(at,KEY_H,world)
		assert(world._target.is_empty() and not world.editor.visible)
	assert(world.access.set_wand_mode("DEVELOPER"))
	world.world_clock.set_mode("FAST")
	_aim_action(at,KEY_H,world)
	assert(world._target=="CLOCK" and world.editor.visible and world.pause_world.mode=="editor")
	assert(world.editor.controls.keys()==["TIME"])
	var previous: Dictionary=world.world_clock.snapshot()
	var water: float=world._water_seconds
	await _frames(5)
	assert(world.world_clock.snapshot()==previous and world._water_seconds==water)
	assert(not world.commit_target("CLOCK",{"TIME":"24:00"}) and world.editor.visible)
	assert(not world.commit_target("CLOCK",{"MODE":"SLOW"}) and world.editor.visible)
	var input: LineEdit=world.editor.controls["TIME"]
	input.text="22:30"
	input.text_changed.emit(input.text)
	await _capture("01_clock")
	world.editor.submitted.emit("CLOCK",world.editor.pending.duplicate())
	assert(world._target.is_empty() and world.world_clock.minute_of_day()==1350 and world.world_clock.mode=="FAST")
	assert(not world.world_clock.affects_luna)
	# Normal artifact changes pace but cannot reveal the exemption field.
	assert(world.hud.activate_tool("hourglass"))
	_key(world,KEY_ENTER)
	assert(world.hud.hourglass_arc_visible() and not world.utility_artifacts.has_window())
	await _capture("02_pace")
	_click(world,world.hud.hourglass_arc_point(.5))
	assert(is_equal_approx(world.world_clock.scale(),.5) and not world.utility_artifacts.has_window())
	# Physically put the hourglass on a reachable dry area, then click with the wand.
	world.actor.position=Vector2(591,444)
	world.actor.motion.reset_on_surface(world.actor.position,0)
	world.actor._sync_projection()
	world.cam.position_smoothing_enabled=false
	world._update_camera()
	world.cam.force_update_scroll()
	var placed := false
	for delta in [Vector2(64,0),Vector2(-64,0),Vector2(0,55),Vector2(0,-55)]:
		if world._place_showcase_tool("hourglass",world.actor.position+delta,0):
			placed=true
			break
	assert(placed)
	await _frames(frames_per_second)
	var icon: Sprite2D=world._showcase_ground.hourglass.icon
	assert(world._hourglass_reachable())
	assert(world.hud.activate_tool("wand"))
	at=icon.get_global_transform_with_canvas()*icon.get_rect().get_center()
	assert(world._showcase_tool_at(at)=="hourglass")
	world.access.set_wand_mode("PLAYFUL")
	_aim_action(at,KEY_H,world)
	assert(world._target.is_empty())
	world.access.set_wand_mode("DEVELOPER")
	_aim_action(at,KEY_H,world)
	assert(world._target=="HOURGLASS" and world.editor.visible and world.pause_world.mode=="editor")
	assert(world.editor.controls.keys()==["AFFECTS_LUNA"])
	var displayed:Dictionary=world.target_schema("HOURGLASS")
	var row:Dictionary=displayed.tabs.values()[0][0]
	assert(row.label=="AFFECTS_LUNA" and row.caption_ru=="Влияет на Луну")
	assert(not world.commit_target("HOURGLASS",{"TIME":"12:00"}) and world.editor.visible)
	var check_button: CheckButton=world.editor.controls["AFFECTS_LUNA"]
	check_button.button_pressed=true
	await _capture("03_hourglass_hack")
	world.editor.submitted.emit("HOURGLASS",world.editor.pending.duplicate())
	assert(world._target.is_empty() and world.world_clock.affects_luna and world.world_clock.mode=="SLOW")
	await _frames(3)
	assert(is_equal_approx(world.actor.world_motion_scale,.5) and is_equal_approx(world._fox.world_motion_scale,.5))
	_aim_action(at,KEY_H,world)
	assert(world.editor.controls["AFFECTS_LUNA"].button_pressed)
	world.editor.controls["AFFECTS_LUNA"].button_pressed=false
	world.editor.submitted.emit("HOURGLASS",world.editor.pending.duplicate())
	await _frames(3)
	assert(not world.world_clock.affects_luna and is_equal_approx(world.actor.world_motion_scale,1.0))
	# Compare real motion and environmental animation per physics-second, rather than only testing the scale field.
	var off_slow:=await _walk(world,"SLOW",false)
	var off_fast:=await _walk(world,"FAST",false)
	var on_slow:=await _walk(world,"SLOW",true)
	var on_fast:=await _walk(world,"FAST",true)
	print("TIME RATES ",[off_slow,off_fast,on_slow,on_fast])
	assert(off_slow.x>5 and absf(off_slow.x-off_fast.x)<2.0)
	assert(off_fast.y>off_slow.y*3.6 and on_fast.y>on_slow.y*3.6)
	assert(on_fast.x>on_slow.x*3.0 and on_slow.x<off_slow.x*.8 and on_fast.x>off_fast.x*1.6)
	# Save/restore the selected pace, minute and exemption, while the actual hourglass remains on the ground.
	world.world_clock.set_time_of_day(1111.0)
	world.world_clock.set_mode("FAST")
	world.world_clock.affects_luna=true
	assert(world.save_meadow_profile())
	var saved: Dictionary=Store.new().read_snapshot(profile_path)
	assert(saved.clock.affects_luna and saved.clock.mode=="FAST" and int(saved.clock.day_minute)==1111)
	var fresh=Entry.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(saved))
	assert(fresh.world_clock.affects_luna and fresh.world_clock.mode=="FAST" and fresh.world_clock.minute_of_day()==1111)
	assert(not fresh.tool_is_carried("hourglass"))
	# Return through a separate door location and verify the pace/exemption
	# remain independent of the transition's temporary frozen exterior.
	assert(fresh._pick_showcase_tool("hourglass"))
	fresh.actor.position=Vector2(591,444)
	fresh.actor.motion.reset_on_surface(fresh.actor.position,0)
	fresh.actor._sync_projection()
	fresh._fox.position=Vector2(850,440)
	fresh._fox.motion.reset_on_surface(fresh._fox.position,0)
	assert(fresh.hud.activate_tool("luna-door"))
	assert(fresh._place_showcase_tool("luna-door",Vector2(668,455),0))
	await _frames(frames_per_second)
	assert(fresh.luna_door.enter())
	await _frames(roundi(frames_per_second*.8))
	assert(fresh.luna_door.in_room and fresh.world_clock.mode=="FAST" and fresh.world_clock.affects_luna)
	assert(fresh.luna_door.leave(true))
	await _frames(roundi(frames_per_second*.8))
	assert(not fresh.luna_door.running() and fresh.world_clock.mode=="FAST" and fresh.world_clock.affects_luna)
	assert(is_equal_approx(fresh.actor.world_motion_scale,2.0))
	fresh.queue_free()
	print("MEADOWS THREE TIME LAWS OK ",root.size," physics=",frames_per_second)
	world.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path))
	quit(0)

func _aim_action(point:Vector2,code:Key,world:Node)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	world._input(move)
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.physical_keycode=code
		key.pressed=down
		world._input(key)
