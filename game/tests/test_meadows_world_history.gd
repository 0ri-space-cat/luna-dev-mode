extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
const History=preload("res://scripts/meadows/meadow_world_history.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var fps:=60

func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*fps):await physics_frame
	await process_frame

func _test():
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var path:="user://world_history_%d_%d.json"%[fps,OS.get_process_id()]
	var host:Node
	var w:Node
	if "--qa-history-host" in OS.get_cmdline_user_args():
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
	var history:RefCounted=w.world_history
	var hero=w.actor
	var fox=w._fox
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("mass",2.))
	assert(w.world_clock.set_time_of_day(9*60.))
	var past_ids:Array=w.entities.list_ids()
	var past_id:String=hero.entity_id
	var past_fox:String=fox.entity_id
	var past_location:String=hero.location_id
	await frames(2.2)
	assert(history.count()>=3 and history.selection().is_empty())
	var origin:Dictionary=history.selection(.2)
	assert(not origin.is_empty())
	var past_stamp:float=origin.stamp
	# Setting the clock is a calendar operation, not a physical hour.
	var t:float=history.now
	assert(w.world_clock.set_time_of_day(23*60.))
	assert(history.now==t and history.selection().is_empty())
	# STOP can still leave Luna controllable but has no advancing world
	# history; no fabricated timestamps are generated in that interval.
	assert(w.world_clock.set_pace_scale(0.))
	var before:int=history.count()
	await frames(1.0)
	assert(is_equal_approx(history.now,t) and history.count()==before)
	assert(w.world_clock.set_pace_scale(1.))
	assert(fox.set_parameter("mass",5.))
	assert(w.utility_artifacts.summons.spawn_plain("fox",1,{})==1)
	assert(w.entities.list_ids().size()==past_ids.size()+1)
	await frames(.2)
	assert(Travel.move_to_address(w,hero,Lake.ID))
	assert(hero.location_id==Lake.ID)
	# Advance the actual F6 world, not a manually incremented score. Pace
	# four reduces test runtime without changing the amount of lived time.
	assert(w.world_clock.set_pace_scale(4.))
	while history.now<past_stamp+History.HOUR+.25:
		await physics_frame
	assert(history.count()<=History.MAX_RECORDS and history.bytes<=History.MAX_BYTES and history.count()>30)
	assert(not FileAccess.file_exists(path))
	var choice:Dictionary=history.selection()
	assert(not choice.is_empty() and choice.age>=History.HOUR and choice.age<=History.HOUR+History.MAX_GAP)
	assert(is_equal_approx(choice.stamp,past_stamp))
	assert(Profile.valid_envelope(choice.state))
	# Caller mutation cannot poison the retained JSON.
	choice.state.world.entities.clear()
	choice=history.selection()
	assert(choice.state.world.entities.size()==past_ids.size())
	# Stage a real fresh F6 scene using the exact checkpoint, without
	# writing a save or modifying the still running source scene.
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(choice.state))
	assert(restored.actor.entity_id==past_id and restored.actor.location_id==past_location)
	assert(restored.entities.get_entity(past_fox).get_parameter("mass")==2.)
	assert(restored.entities.list_ids()==past_ids)
	assert(hero.location_id==Lake.ID and fox.get_parameter("mass")==5. and w.entities.list_ids().size()==past_ids.size()+1)
	assert(restored.world_clock.minute_of_day()<10*60 and restored.world_clock.scale()==1.)
	assert(restored.world_history.count()==0)
	var original_count:int=history.count()
	var invalid:=choice.duplicate(true)
	invalid.stamp+=.001
	assert(not history.commit_selection(invalid) and history.count()==original_count)
	assert(history.commit_selection(choice) and history.now==past_stamp and history.count()<original_count)
	assert(not history.commit_selection(choice) and history.selection().is_empty())
	# Retention, no fake sample across a long skipped interval, and
	# independent generation after a branch/reset.
	var ring:=History.new()
	for i in 100:ring.advance(1.,func():return {"value":i})
	assert(ring.count()<=History.MAX_RECORDS and ring.bytes<=History.MAX_BYTES)
	assert(not ring.selection().is_empty())
	ring.reset()
	ring.advance(1.,func():return {"value":1})
	for i in 62:ring.advance(1.,func():return {})
	assert(ring.selection().is_empty())
	restored.queue_free()
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	if FileAccess.file_exists(path+".cfg"):DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".cfg"))
	print("MEADOWS HISTORY OK: actual sampled state, two regions, clock/STOP/pace, immutable past, staged restore, branch/gaps/budget")
	quit(0)
