extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Colors=preload("res://scripts/meadows/meadow_color_states.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
var world:Node
var fps:=60
func _initialize()->void:call_deferred("_test")
func frames(seconds:float)->void:
	for i in ceili(seconds*fps):await physics_frame
	await process_frame
func key(code:Key)->void:
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		world._input(e)
func click(at:Vector2)->void:
	for down:bool in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=at
		e.pressed=down
		world._input(e)
func move(point:Vector2)->void:
	world.actor.position=point
	world.actor.motion.reset_on_surface(point,0.)
	world.actor.velocity=Vector2.ZERO
	world.actor._impulse_velocity=Vector2.ZERO
	world.actor._sync_projection()
	world.cam.position_smoothing_enabled=false
	world._update_camera()
	world.cam.force_update_scroll()

func hack(mode:String)->void:
	assert(world.hud.activate_tool("wand"))
	if world.tool_is_carried("time-button"):
		assert(world._place_showcase_tool("time-button",world.actor.position+Vector2(65,0),0.))
	await frames(1.)
	var icon:Sprite2D=world._showcase_ground["time-button"].icon
	var at:=icon.get_global_transform_with_canvas()*icon.get_rect().get_center()
	assert(world._showcase_tool_at(at)=="time-button")
	for rights in ["ORDINARY","PLAYFUL"]:
		assert(world.access.set_wand_mode(rights))
		_hack_at(at)
		assert(world._target.is_empty() and not world.editor.visible)
	assert(world.access.set_wand_mode("DEVELOPER"))
	_hack_at(at)
	assert(world._target=="TIME_BUTTON" and world.editor.visible and world.pause_world.mode=="editor")
	assert(world.editor.controls.keys()==["TIME_DIRECTION"])
	assert(not world.commit_target("TIME_BUTTON",{"TIME_DIRECTION":"INVALID"}) and world.editor.visible)
	var box:OptionButton=world.editor.controls.TIME_DIRECTION
	var index:=0 if mode=="REWIND" else 1
	assert(box.get_item_metadata(index)==mode)
	box.select(index)
	box.item_selected.emit(index)
	world.editor.submitted.emit("TIME_BUTTON",world.editor.pending.duplicate())
	assert(world._target.is_empty() and world.utility_artifacts.time_direction==mode)
	assert(world._pick_showcase_tool("time-button"))
	assert(world.hud.activate_tool("time-button"))

func _test()->void:
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	world=Entry.instantiate()
	world.profile_path="user://forward_%d_%d.json"%[fps,root.size.x]
	root.add_child(world)
	current_scene=world
	await frames(.15)
	world.world_clock.set_mode("NORMAL")
	world.world_clock.affects_luna=false
	move(Vector2(590,444))
	var u=world.utility_artifacts
	u.time_forward.qa_short_interval=true
	assert(u.time_direction=="REWIND")
	await hack("FORWARD")
	var actor=world.actor
	var control:Dictionary=actor.control_snapshot()
	var behavior=actor.get_parameter("behavior_mode")
	# A second controlled entity must not receive Luna's automated drive.
	var fox=world._fox
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("control_source","PLAYER"))
	fox.position=Vector2(310,360)
	fox.motion.reset_on_surface(fox.position,0.)
	fox.velocity=Vector2.ZERO
	var fox_at:Vector2=fox.position
	var ids:Array=world.entities.list_ids()
	var bag:Array=world.backpack.items.duplicate()
	var before:Vector2=actor.position
	var day:float=world.world_clock.precise_minute_of_day()
	Colors.apply_dose(world,actor,[{"id":"RAINBOW","value":3}],"FORWARD_COLOR_QA")
	assert(Colors.state(actor).has("rainbow"))
	# Actual activation via the ordinary interaction key.
	_time_action()
	assert(u.time_forward.active() and not world._can_use_scene_controls())
	assert(not world.save_meadow_profile())
	var distance:=0.
	var hopped:=false
	var prev:=before
	for i in 45:
		await frames(.13)
		distance+=prev.distance_to(actor.position)
		hopped=hopped or actor.motion.elevation>3.
		prev=actor.position
		# A repeated click, Q or movement event cannot replace the session.
		if i==2:
			var left:float=u.time_forward.remaining
			key(KEY_E)
			key(KEY_SPACE)
			click(world.hud.tool_center())
			assert(u.time_forward.remaining==left)
		if u.time_forward.active():
			assert(actor.control_snapshot()==control and actor.get_parameter("behavior_mode")==behavior)
			assert(actor.get_world_location_id()==world.LevelID)
			assert(actor.fits_walls_at(actor.position,actor.motion.elevation,actor.foot_radius()))
	await frames(.3)
	print("autonomous distance ",distance," time delta ",world.world_clock.precise_minute_of_day()-day)
	assert(not u.time_forward.active() and distance>30. and hopped)
	assert(Colors.state(actor).is_empty() and not world.moon._sprite.material.get_shader_parameter("temporary_pigment_enabled"))
	assert(world.actor==actor and world.entities.list_ids()==ids and world.backpack.items==bag)
	assert(fox.position.distance_to(fox_at)<2. and fox.get_parameter("control_source")=="PLAYER")
	assert(fox.set_parameter("control_source","NONE") and fox.set_parameter("ai_enabled",true))
	assert(actor.control_snapshot()==control and actor.get_parameter("behavior_mode")==behavior)
	assert(world.world_clock.mode=="NORMAL" and not world.world_clock.affects_luna)
	assert(world.world_clock.precise_minute_of_day()-day>5. and world.world_clock.precise_minute_of_day()-day<8.)
	# Zero world time refuses forward; it never changes the pace by itself.
	assert(world.world_clock.set_pace_scale(0.))
	_time_action()
	assert(not u.time_forward.active() and world.world_clock.scale()==0.)
	assert(world.world_clock.set_pace_scale(1.))
	# Clicking the held icon now opens the wheel, never changes time.
	click(world.hud.tool_center())
	assert(world.hud.wheel_open and not u.time_forward.active())
	key(KEY_TAB)
	_time_action()
	assert(u.time_forward.active())
	await frames(.45)
	key(KEY_ESCAPE)
	assert(not u.time_forward.active() and paused and world._pause_menu.visible)
	world._resume_meadows()
	assert(not paused)
	assert(world.save_meadow_profile())
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(world),"",true,true))
	assert(saved.time_direction=="FORWARD")
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(saved))
	restored.utility_artifacts.time_forward.qa_short_interval=true
	assert(restored.utility_artifacts.time_direction=="FORWARD" and not restored.utility_artifacts.time_forward.active())
	# Actual second region, same saved button and body, not a meadow-only path.
	assert(Travel.move_to_address(restored,restored.actor,"ET_DUPLICATION_LAKE_TEST"))
	assert(restored.hud.activate_tool("time-button"))
	var shore:Vector2=restored.actor.position
	assert(restored.utility_artifacts.press_time_button() and restored.utility_artifacts.time_forward.active())
	await frames(.8)
	assert(restored.actor.position.distance_to(shore)>2. and restored.actor.get_world_location_id()=="ET_DUPLICATION_LAKE_TEST")
	restored.utility_artifacts.time_forward.stop()
	var old:Dictionary=saved.duplicate(true)
	old.erase("time_direction")
	var older=Entry.instantiate()
	root.add_child(older)
	assert(older.restore_meadow_profile(old) and older.utility_artifacts.time_direction=="REWIND")
	var malformed=saved.duplicate(true)
	malformed.time_direction="INVALID"
	assert(not Profile.valid_envelope(malformed))
	older.queue_free()
	restored.queue_free()
	# Restore the ordinary direction through the authentic wand editor.
	move(Vector2(590,444))
	await hack("REWIND")
	assert(not u.time_forward.active())
	# No new mode, body, tool or time setting appeared during the cycle.
	assert(world.entities.list_ids()==ids and world.backpack.items==bag)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(world.profile_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(world.profile_path+".bak"))
	world.queue_free()
	await process_frame
	print("MEADOWS TIME FORWARD OK ",fps," ",root.size)
	quit(0)

func _hack_at(point:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=point
	world._input(e)
	key(KEY_H)

func _time_action()->void:
	var e:=InputEventMouseMotion.new()
	e.position=world.hud.tool_center()
	world._input(e)
	key(KEY_E)
