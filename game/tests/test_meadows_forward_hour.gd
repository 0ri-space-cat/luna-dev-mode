extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
var w:Node
var host:Node
var hz:=60
var events:Array[bool]=[]
var base_steps:int
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func press(code:Key,mouse:=false):
	for down:bool in [true,false]:
		var e:InputEvent
		if mouse:
			var m:=InputEventMouseButton.new()
			m.button_index=MOUSE_BUTTON_LEFT
			m.position=w.hud.tool_center()+(host.game_rect().position if is_instance_valid(host) else Vector2.ZERO)
			m.pressed=down
			e=m
		else:
			var k:=InputEventKey.new()
			k.keycode=code
			k.physical_keycode=code
			k.pressed=down
			e=k
		root.push_input(e,true)
func place(p:Vector2):
	w.actor.position=p
	w.actor.motion.reset_on_surface(p,0.)
	w.actor.velocity=Vector2.ZERO
	w.actor._impulse_velocity=Vector2.ZERO
	w.actor._sync_projection()
	w.reset_player_travel_trace()
func button(book:Node,id:String):
	book._controls[id].pressed.emit()
	await process_frame
	await process_frame
func engine_normal()->bool:
	return Engine.physics_ticks_per_second==hz and is_equal_approx(Engine.time_scale,1.0) and Engine.max_physics_steps_per_frame==base_steps
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	base_steps=Engine.max_physics_steps_per_frame
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var pace:=float(OS.get_environment("LUNA_ABSENCE_PACE"))
	if pace<=0.:pace=1.
	if OS.get_environment("LUNA_ABSENCE_HOST")=="1":
		host=Session.instantiate()
		host.profile_path="user://forward_hour_%d.json"%OS.get_process_id()
		host.display_path=host.profile_path+".cfg"
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
		if hz==30:host.set_display_mode("WINDOWED")
	else:
		w=Entry.instantiate()
		w.profile_path="user://forward_hour_%d.json"%OS.get_process_id()
		root.add_child(w)
		current_scene=w
	await frames(8)
	var hero=w.actor
	var fox=w._fox
	var u=w.utility_artifacts
	var f=u.time_forward
	f.qa_disable_episodes=true
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("speed",1.0))
	# Install an actual waiting, repeated notebook script through its UI.
	assert(w.hud.activate_tool("laptop"))
	press(KEY_ENTER)
	var book=w.notebook
	book._open_example({"source":"WHEN ACTOR.HURT THEN SET ACTOR.MOVE_SPEED += 0.2","target":"fox","title":"Час без игрока"})
	await button(book,"code")
	book._code.text="NAME \"Час без игрока\"\nBIND FOX = "+JSON.stringify(fox.entity_id)+"\nON NOTEBOOK\nWHEN FOX.HURT\n   REPEAT 2\n      WAIT 20 SECONDS\n      FOX.MOVE_SPEED + 0.2\n   END\nEND"
	await button(book,"done")
	assert(book.mode=="edit")
	await button(book,"install")
	press(KEY_ESCAPE)
	await frames(4)
	fox.take_nonlethal_damage(10)
	await frames(4)
	assert(book._waiting.size()==1)
	assert(w.hud.activate_tool("time-button"))
	u.time_direction="FORWARD"
	w.world_clock.set_pace_scale(pace)
	w.world_clock.affects_luna=hz==30
	var old_affects:bool=w.world_clock.affects_luna
	assert(w.world_clock.set_time_of_day(1410.0))
	place(Vector2(1128,335))
	await frames(ceili(1.2*hz/pace))
	var before_ids:Array=w.entities.list_ids()
	var bag:Array=w.backpack.items.duplicate()
	var h_id:String=hero.entity_id
	var day:float=w.world_clock.precise_minute_of_day()
	var history_before:float=w.world_history.now
	var historical:Dictionary=w.world_history.selection(.01)
	assert(not historical.is_empty() and historical.state.scripts.waiting.size()==1)
	var original_stamp:float=historical.stamp
	var path:String=w.profile_path
	assert(w.save_meadow_profile())
	var disk_before:=FileAccess.get_file_as_bytes(path)
	var snapshot:Dictionary=Profile.make(w,false)
	w.player_presence_changed.connect(func(p:bool):events.append(p))
	f._rng.seed=31
	var started:=Time.get_ticks_msec()
	press(KEY_Q,hz==30 and is_instance_valid(host))
	assert(f.active() and not w.player_is_present() and f.clock.active())
	assert(not engine_normal() and not f.qa_short_interval and f.remaining==60.)
	assert(not w.save_meadow_profile() and not w.restore_meadow_profile(snapshot))
	await frames(3)
	press(KEY_Q)
	assert(f.active() and events==[false])
	# Real temporary status is allowed to run its normal lifetime while
	# the player remains absent, rather than aborting the time transaction.
	assert(hero.apply_paralysis())
	await frames(5)
	assert(f.active() and hero.paralysis_remaining>0.0 and events==[false])
	while f.active():await physics_frame
	var ms:=Time.get_ticks_msec()-started
	print("forward hour ",f.last_result," elapsed ",f.elapsed_world," world delta ",w.world_history.now-history_before," calendar ",w.world_clock.precise_minute_of_day()," ticks ",f.clock.steps," max fixed dt ",f.clock.max_delta," real ms ",ms)
	assert(f.last_result=="COMPLETED" and absf(f.elapsed_world-60.)<=pace/float(hz)+.001)
	assert(f.clock.max_delta<=1.0/hz+.0001 and f.clock.steps>=floori(60./pace*hz)-2)
	assert(engine_normal() and w.player_is_present() and events==[false,true])
	var shifted:=fposmod(w.world_clock.precise_minute_of_day()-day,1440.)
	assert(absf(shifted-60.)<pace/float(hz)+.15)
	assert(absf(w.world_history.now-history_before-60.)<pace/float(hz)+.15)
	assert(w.world_clock.scale()==pace and w.world_clock.affects_luna==old_affects)
	assert(is_equal_approx(float(fox.get_parameter("speed")),1.4) and book._waiting.is_empty())
	assert(hero.paralysis_remaining==0.0)
	assert(w.actor==hero and w.actor.entity_id==h_id and w.entities.list_ids()==before_ids and w.backpack.items==bag)
	assert(hero.get_world_location_id()==Lake.ID)
	assert(FileAccess.get_file_as_bytes(path)==disk_before)
	var chosen:Dictionary=w.world_history.selection()
	assert(not chosen.is_empty() and chosen.stamp==original_stamp and chosen.state.scripts.waiting.size()==1)
	if "--qa-forward-rewind" in OS.get_cmdline_user_args():
		var was_hosted:=is_instance_valid(host)
		# A real jump after arrival must not consume the available rewind window.
		if hero.motion.grounded:
			press(KEY_SPACE)
			await frames(1)
		assert(not hero.motion.grounded)
		press(KEY_Q) # FORWARD is still refused while in the air.
		assert(not f.active())
		u.time_direction="REWIND"
		press(KEY_Q,hz==30 and was_hosted)
		await frames(ceili(.3*hz))
		assert(not is_instance_valid(w))
		var restored:Node=current_scene.world if was_hosted else current_scene
		assert(restored.actor.entity_id==h_id and restored.actor.get_world_location_id()==restored.LevelID)
		assert(restored.notebook._waiting.size()==1 and is_equal_approx(float(restored._fox.get_parameter("speed")),1.0))
		assert(engine_normal() and FileAccess.get_file_as_bytes(path)==disk_before)
		current_scene.queue_free()
		await process_frame
		for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
		print("MEADOWS FORWARD HOUR REWIND OK ",hz," ",pace)
		quit(0)
		return
	# Normal Escape cancels the scoped engine lease without changing hourglass.
	press(KEY_Q)
	assert(f.active())
	await frames(9)
	press(KEY_ESCAPE)
	assert(f.last_result=="INTERRUPTED" and f.elapsed_world<60. and engine_normal() and paused)
	w._resume_meadows()
	assert(not paused)
	w.world_clock.set_pace_scale(.01)
	press(KEY_Q)
	assert(f.last_result=="REFUSED" and not f.active() and engine_normal())
	w.world_clock.set_pace_scale(pace)
	# External pause also releases a lease (always-processing wall timer).
	press(KEY_Q)
	assert(f.active())
	paused=true
	for i in 200:
		await process_frame
		if not f.active():break
	assert(not f.active() and engine_normal())
	paused=false
	# Scene removal (exit) must restore engine settings even mid-transaction.
	press(KEY_Q)
	assert(f.active())
	current_scene.queue_free()
	await process_frame
	assert(engine_normal())
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("MEADOWS FORWARD HOUR OK ",hz," ",pace)
	quit(0)
