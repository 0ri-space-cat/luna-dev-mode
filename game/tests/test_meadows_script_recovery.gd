extends "res://tests/test_meadows_notebook.gd"
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
const Batch=preload("res://scripts/meadows/meadow_script_batch.gd")
var fps:=60
func frames(seconds:float):
	for i in ceili(seconds*fps):await physics_frame
	await process_frame

func add_program(w:Node,index:int,event_mode:=false):
	var book=w.notebook
	_key(w,KEY_ENTER)
	book._open_example({"source":"EVERY 30 MIN THEN SET ACTOR.MASS = 2","target":"fox","title":"Queue test"})
	await _button(book,"code")
	var doc:="SCRIPT \"Batch %d\"\n"%index
	doc+="CARRIER ENTITY \"DONUT\"\n" if event_mode else "CARRIER NOTEBOOK\n"
	var trigger:="WHEN DROPPED" if event_mode else "EVERY 30 MIN"
	for rule in range(1,6):
		doc+="RULE %d\n   TARGET WORLD fox\n   %s\n   THEN SET MASS = 2\n   AND SET GRAVITY_SCALE = 0.8\n   AND SET SIZE = 0.8\n   AND SET IS_ASLEEP = ON\n"%[rule,trigger]
	book._code.text=doc
	await _button(book,"done")
	assert(book.mode=="edit" and book._draft_rows.size()==5,"mode="+book.mode)
	await _button(book,"install")
	_key(w,KEY_ESCAPE)
	await frames(.1)
	assert(not book.has_focus_mode())

func _test():
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var path:="user://script_recovery_%d_%d_%d.json"%[fps,root.size.x,OS.get_process_id()]
	var host:Node
	var w:Node
	if "--qa-recovery-host" in OS.get_cmdline_user_args():
		host=Session.instantiate()
		host.profile_path=path
		host.display_path=path+".cfg"
		Prefs.write_mode("FULLSCREEN",host.display_path)
		root.add_child(host)
		current_scene=host
		await frames(.3)
		w=host.world
	else:
		w=Entry.instantiate()
		w.profile_path=path
		root.add_child(w)
		current_scene=w
	await frames(.3)
	var book=w.notebook
	var recovery=w.script_recovery
	# Exercise the same registered body spawning used by the actual terminal.
	w.actor.position=Vector2(590,444)
	w.actor.motion.reset_on_surface(w.actor.position,0.)
	assert(w.utility_artifacts.summons.spawn_plain("fox",8,{})==8)
	var foxes:Array=[]
	for id in w.entities.list_ids():
		var body=w.entities.get_entity(id)
		if body.record.category=="fox":foxes.append(body)
	assert(foxes.size()==9)
	var boundary:=Batch.new()
	boundary.admit("test",{},foxes[0],Batch.LIMIT)
	assert(not boundary.overflow and boundary.jobs.size()==1 and recovery.serial==0)
	boundary.admit("test",{},foxes[0],1)
	assert(boundary.overflow and boundary.jobs.is_empty() and recovery.serial==0)
	for fox in foxes:
		assert(fox.set_parameter("ai_enabled",false))
		assert(fox.set_parameter("behavior_mode","IDLE"))
	assert(w.hud.activate_tool("laptop"))
	for i in 3:await add_program(w,i)
	assert(book.installed.size()==3)
	w.world_clock.set_mode("NORMAL")
	var first:Dictionary=book.installed.values()[0]
	for row in book._rows(first):row.elapsed=29.999
	await frames(.2)
	assert(not recovery.busy() and recovery.serial==0 and book.runs==45)
	for fox in foxes:
		assert(fox.get_parameter("mass")==2. and fox.get_parameter("asleep"))
		assert(fox.set_parameter("mass",1.))
	var before_runs:int=book.runs
	var before_entities:Array=w.entities.list_ids()
	var before_bag:Array=w.backpack.items.duplicate()
	assert(w.save_meadow_profile())
	var previous_save:=FileAccess.get_file_as_string(w.profile_path)
	for entry in book.installed.values():
		for row in book._rows(entry):row.elapsed=29.999
	await frames(.2)
	assert(recovery.active and recovery.serial==1 and w.pause_world.mode=="recovery")
	assert(recovery.history[0].cost==675 and recovery.history[0].scripts==3)
	assert(book.runs==before_runs and w.entities.list_ids()==before_entities and w.backpack.items==before_bag)
	for fox in foxes:
		assert(fox.get_parameter("mass")==1. and fox.get_parameter("asleep"))
	for entry in book.installed.values():
		for row in book._rows(entry):assert(not row.enabled)
	assert(not w.save_meadow_profile() and FileAccess.get_file_as_string(w.profile_path)==previous_save)
	var frozen_minute:float=w.world_clock._day_minute
	var frozen_pos:Vector2=w.actor.position
	var frozen_fox:Vector2=foxes[0].position
	var frozen_time:float=recovery.active_seconds
	w.set_test_input(Vector2.RIGHT)
	await frames(3.)
	assert(recovery.active and w.world_clock._day_minute==frozen_minute and recovery.active_seconds==frozen_time)
	assert(w.actor.position==frozen_pos and foxes[0].position==frozen_fox and book.runs==before_runs)
	w.set_test_input(Vector2.ZERO)
	await frames(7.2)
	assert(not recovery.busy() and w.pause_world.mode.is_empty())
	assert(not recovery._label.visible and recovery.serial==1)
	await frames(.6)
	assert(w.world_clock._day_minute!=frozen_minute and book.runs==before_runs)
	w.set_test_input(Vector2.RIGHT)
	await frames(.3)
	w.set_test_input(Vector2.ZERO)
	assert(w.actor.position.distance_to(frozen_pos)>5.)
	# Restoring the saved world preserves the scripts, disabled state and
	# the incident exactly once. No pending suspension survives loading.
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	assert(saved.script_recovery.serial==1 and saved.script_recovery.instability>19.9)
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(saved))
	assert(restored.script_recovery.snapshot()==saved.script_recovery and not restored.script_recovery.busy())
	assert(restored.notebook.installed.size()==3 and restored.notebook.runs==before_runs)
	for entry in restored.notebook.installed.values():
		for row in restored.notebook._rows(entry):assert(not row.enabled)
	var old:Dictionary=saved.duplicate(true)
	old.erase("script_recovery")
	assert(restored.restore_meadow_profile(old) and restored.script_recovery.serial==0)
	for bad in [{"serial":1,"active_seconds":0,"instability":20,"history":[]},{"serial":0,"active_seconds":0,"instability":20,"history":[]},{"serial":1,"active_seconds":0,"instability":20,"history":[{"id":1,"time":0,"cost":512,"scripts":3}]}]:
		var malformed:Dictionary=saved.duplicate(true)
		malformed.script_recovery=bad
		assert(not Profile.valid_envelope(malformed))
	restored.queue_free()
	await process_frame
	# The independent physical item event uses the identical finite batch.
	# It is generated by a real drag from the bag and a landing in the world.
	assert(w.hud.activate_tool("laptop"))
	for i in 3:await add_program(w,i+3,true)
	assert(book.installed.size()==6)
	var donut=w.entities.get_entity("DONUT")
	w.actor.position=Vector2(430,455)
	w.actor.motion.reset_on_surface(w.actor.position,0.)
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await frames(.1)
	w.hud.bag_open=true
	var at:=_drop_point(w,donut)
	assert(at.is_finite())
	_drop(w,donut,at)
	w.hud.bag_open=false
	for i in fps*3:
		await physics_frame
		if recovery.active:break
	assert(recovery.active and recovery.serial==2 and recovery.history.back().cost==675,str([recovery.active,recovery.serial,recovery.history,donut.stowed,donut.motion.grounded,donut.position,book.runs]))
	assert(not donut.stowed and book.runs==before_runs and w.entities.get_entity("DONUT")==donut)
	for fox in foxes:assert(fox.get_parameter("mass")==1.)
	await frames(10.8)
	assert(donut.motion.grounded)
	assert(not recovery.busy() and recovery.serial==2)
	# Use the real script toggle to re-enable one of the quarantined timers.
	assert(w.hud.activate_tool("laptop"))
	_key(w,KEY_ENTER)
	await _button(book,"toggle_BOOK")
	_key(w,KEY_ESCAPE)
	for row in book._rows(first):row.elapsed=29.999
	await frames(.2)
	assert(not recovery.busy() and recovery.serial==2 and book.runs==before_runs+45)
	for fox in foxes:assert(fox.get_parameter("mass")==2.)
	# The ordinary creation limit still safely declines excess bodies.
	# It must not masquerade as a confirmed execution-queue overload.
	var count:int=w.utility_artifacts.summons.spawn_plain("fox",20,{})
	assert(count<20 and w.entities.count_live()<=w._entity_limit())
	await frames(.15)
	assert(recovery.serial==2 and not recovery.busy())
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	print("MEADOWS SCRIPT RECOVERY OK: real queue capacity, all-or-none batch, frozen simulation, safe profile")
	quit(0)
