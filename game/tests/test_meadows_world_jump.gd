extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Colors=preload("res://scripts/meadows/meadow_color_states.gd")
const History=preload("res://scripts/meadows/meadow_world_history.gd")
const Batch=preload("res://scripts/meadows/meadow_script_batch.gd")
var fps:=60

func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*fps):await physics_frame
	await process_frame

func press(w:Node,host:Node,mouse:=false,key:=KEY_Q)->void:
	if mouse:
		var pos:Vector2=w.hud.tool_center()
		if is_instance_valid(host):pos+=host.game_rect().position
		for down in [true,false]:
			var e:=InputEventMouseButton.new()
			e.position=pos
			e.button_index=MOUSE_BUTTON_LEFT
			e.pressed=down
			if is_instance_valid(host):root.push_input(e,true)
			else:w._input(e)
	else:
		for down in [true,false]:
			var e:=InputEventKey.new()
			e.keycode=key
			e.physical_keycode=key
			e.pressed=down
			if is_instance_valid(host):root.push_input(e,true)
			else:w._input(e)

func click_button(book:Node,id:String)->void:
	var button:Button=book._controls[id]
	assert(button.visible and not button.disabled)
	button.pressed.emit()
	await process_frame
	await process_frame

func _test():
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var path:="user://world_jump_%d_%d.json"%[fps,OS.get_process_id()]
	var host:Node
	var w:Node
	var shell_rect:=Rect2()
	var hosted:bool="--qa-history-host" in OS.get_cmdline_user_args()
	if hosted:
		host=Session.instantiate()
		host.profile_path=path
		host.display_path=path+".cfg"
		Prefs.write_mode("FULLSCREEN",host.display_path)
		root.add_child(host)
		current_scene=host
		await frames(.3)
		w=host.world
		if fps==30:
			host.set_display_mode("WINDOWED")
			host._window_extent=Vector2(650,420)
			host._window_offset=Vector2(-30,20)
			host._layout()
		shell_rect=host.game_rect()
	else:
		w=Entry.instantiate()
		w.profile_path=path
		root.add_child(w)
		current_scene=w
	await frames(.3)
	var history:RefCounted=w.world_history
	var hero=w.actor
	var fox=w._fox
	var past_id:String=hero.entity_id
	var past_fox:String=fox.entity_id
	assert(w.hud.activate_tool("time-button"))
	var old=current_scene
	# Insufficient history is an honest no-op, not the former mini-rewind.
	press(w,host)
	await frames(.12)
	assert(current_scene==old and not w.history_jump_pending and history.selection().is_empty())
	# A recent engine feature uses exactly the same save/restore pathway:
	# preserve a real waiting REPEAT program without a time-specific adapter.
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("mass",2.) and fox.set_parameter("speed",1.))
	assert(w.hud.activate_tool("laptop"))
	press(w,host,false,KEY_ENTER)
	var book=w.notebook
	book._open_example({"source":"WHEN ACTOR.HURT THEN SET ACTOR.MOVE_SPEED += 0.2","target":"fox","title":"Повтор в прошлом"})
	await click_button(book,"code")
	book._code.text="NAME \"Повтор в прошлом\"\nBIND FOX = "+JSON.stringify(fox.entity_id)+"\nON NOTEBOOK\nWHEN FOX.HURT\n   REPEAT 2\n      WAIT 6 SECONDS\n      FOX.MOVE_SPEED + 0.2\n   END\nEND"
	await click_button(book,"done")
	assert(book.mode=="edit")
	await click_button(book,"install")
	press(w,host,false,KEY_ESCAPE)
	await frames(.15)
	fox.take_nonlethal_damage(10)
	await frames(.15)
	assert(book._waiting.size()==1)
	assert(w.hud.activate_tool("time-button"))
	var button_drop:bool=fps==30
	if button_drop:
		assert(w._place_showcase_tool("time-button",hero.position+Vector2(-65,0),0.))
	assert(w.world_clock.set_time_of_day(9*60.))
	var stack_id:String=w.backpack.items[0]
	var stack=w.entities.get_entity(stack_id)
	assert(is_instance_valid(stack) and stack.set_parameter("portions",3))
	var past_ids:Array=w.entities.list_ids()
	assert(w._place_showcase_tool("stamp",hero.position+Vector2(64,0),0.))
	Colors.apply_dose(w,hero,[{"id":"COLOR","hue":.42,"value":15}],"REWIND_COLOR_QA")
	await frames(2.2)
	assert(w.save_meadow_profile())
	var file_before:=FileAccess.get_file_as_bytes(path)
	assert(not file_before.is_empty())
	var origin:Dictionary=history.selection(.2)
	assert(not origin.is_empty() and origin.state.scripts.waiting.size()==1)
	var stamp:float=origin.stamp
	var old_pos:Vector2=hero.position
	if button_drop:assert(w._pick_showcase_tool("time-button"))
	assert(w._pick_showcase_tool("stamp"))
	w.hud.slot_selected=0
	for down in [true,false]:
		var eat:=InputEventKey.new()
		eat.keycode=KEY_E
		eat.physical_keycode=KEY_E
		eat.pressed=down
		if hosted:root.push_input(eat,true)
		else:w._input(eat)
	assert(w.backpack.items[0]==stack_id and w.pocket_portions(stack_id)==2)
	w.hud.slot_selected=-1
	assert(fox.set_parameter("mass",5.))
	assert(w.utility_artifacts.summons.spawn_plain("fox",1,{})==1)
	assert(w.entities.list_ids().size()==past_ids.size()+1)
	await frames(.2)
	assert(Travel.move_to_address(w,hero,Lake.ID))
	assert(w.world_clock.set_time_of_day(23*60.))
	assert(w.world_clock.set_pace_scale(4.))
	while history.now<stamp+History.HOUR+.25:await physics_frame
	assert(not history.selection().is_empty() and is_equal_approx(history.selection().stamp,stamp))
	# Exercise the real recovery handler with one oversized queue of actual
	# recipient work; its technical event must survive the historical jump.
	var batch=Batch.new()
	batch.admit("QA_HISTORY_INCIDENT",{},fox,Batch.LIMIT+1)
	assert(batch.overflow)
	w.notebook._commit_batch(batch)
	assert(w.script_recovery.busy() and w.script_recovery.serial==1)
	while w.script_recovery.busy():await physics_frame
	assert(not w.script_recovery.busy())
	assert(w.hud.activate_tool("time-button"))
	# Corrupt the chosen in-memory data just for this negative test. An
	# envelope-valid duplicate entity must be rejected during staged restore;
	# the source scene, saved file and genuine history remain unchanged.
	var chosen:Dictionary=history.selection()
	assert(is_equal_approx(chosen.stamp,stamp))
	var record:Dictionary={}
	for row in history._records:
		if row.stamp==chosen.stamp:record=row
	assert(not record.is_empty())
	var genuine:PackedByteArray=record.encoded
	var bad:Dictionary=chosen.state.duplicate(true)
	bad.world.entities.append(bad.world.entities[0].duplicate(true))
	record.encoded=JSON.stringify(bad,"",true,true).to_utf8_buffer()
	var branch_before:int=history.branch
	press(w,host)
	await frames(.12)
	assert(current_scene==old and not w.history_jump_pending and not paused)
	assert(hero.location_id==Lake.ID and fox.get_parameter("mass")==5. and is_equal_approx(float(fox.get_parameter("speed")),1.4) and history.branch==branch_before)
	assert(FileAccess.get_file_as_bytes(path)==file_before)
	record.encoded=genuine
	# Re-query after failed staging. No unrelated disk restore; one real
	# click or key swaps the actual active world at the frame boundary.
	var real_choice:Dictionary=history.selection()
	assert(not real_choice.is_empty() and is_equal_approx(real_choice.stamp,stamp))
	press(w,host,fps==30)
	await frames(.3)
	assert(current_scene!=old and not is_instance_valid(old) and not paused)
	var next:Node=current_scene.world if hosted else current_scene
	assert(next.actor.entity_id==past_id and next.actor.location_id==next.LevelID and next.actor.position.distance_to(old_pos)<5.)
	assert(next.entities.get_entity(past_fox).get_parameter("mass")==2. and next.entities.list_ids()==past_ids)
	assert(next._showcase_ground.has("stamp") and not next.tool_is_carried("stamp"))
	assert(next.backpack.items[0]==stack_id and next.pocket_portions(stack_id)==3)
	assert(Colors.state(next.actor).static.source=="REWIND_COLOR_QA" and Colors.state(next.actor).static.remaining>10.)
	assert(next.moon._sprite.material.get_shader_parameter("temporary_pigment_enabled"))
	assert(next.tool_is_carried("time-button")!=button_drop)
	assert(next._showcase_ground.has("time-button")==button_drop)
	assert(absf(next.world_clock.precise_minute_of_day()-float(real_choice.state.clock.day_minute))<1. and next.world_clock.scale()==1.)
	assert(next.world_history==history and history.branch==branch_before+1 and history.selection().is_empty())
	assert(next.script_recovery.serial==1 and next.script_recovery.history.size()==1)
	var old_fox=next.entities.get_entity(past_fox)
	assert(is_equal_approx(float(old_fox.get_parameter("speed")),1.) and next.notebook._waiting.size()==1)
	var remaining:float=next.notebook._waiting.values()[0].remaining
	assert(remaining>0. and remaining<=6.)
	await frames(remaining+.15)
	assert(is_equal_approx(float(old_fox.get_parameter("speed")),1.2) and next.notebook._waiting.size()==1)
	await frames(6.1)
	assert(is_equal_approx(float(old_fox.get_parameter("speed")),1.4) and next.notebook._waiting.is_empty())
	assert(FileAccess.get_file_as_bytes(path)==file_before and not next.history_jump_pending)
	if hosted:
		assert(current_scene.game_rect().is_equal_approx(shell_rect))
		assert(current_scene.display_mode==("WINDOWED" if fps==30 else "FULLSCREEN"))
	# The new world continues writing genuine history and is playable.
	var now:float=history.now
	await frames(.6)
	assert(history.now>now and not paused)
	current_scene.queue_free()
	await process_frame
	for f in [path,path+".bak",path+".cfg"]:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("MEADOWS WORLD JUMP OK: real Q/HUD, empty/failed refusal, old region/objects/consumption/ownership, active world swap, preserved shell/incident/save, real REPEAT continuation")
	quit(0)
