extends "res://tests/test_meadows_notebook.gd"
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
var fps:=60
func frames(seconds:float):
	for i in ceili(seconds*fps):await physics_frame
	await process_frame
func trigger(w:Node,entry:Dictionary):
	entry.elapsed=float(entry.program.trigger.minutes)-.001
	await frames(.12)
func _test():
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var path:="user://yuki_wait_%d_%d_%d.json"%[fps,root.size.x,OS.get_process_id()]
	var host:Node
	var w:Node
	if "--qa-wait-host" in OS.get_cmdline_user_args():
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
	var b=w.notebook
	var bank=b._language
	var fox=w._fox
	assert(w.utility_artifacts.summons.spawn_plain("fox",1,{})==1)
	var second:Node
	for id in w.entities.list_ids():
		var body=w.entities.get_entity(id)
		if body!=fox and body.record.category=="fox":second=body
	assert(is_instance_valid(second))
	for body in [fox,second]:
		assert(body.set_parameter("ai_enabled",false) and body.set_parameter("behavior_mode","IDLE") and body.set_parameter("speed",1.0))
	assert(Travel.move_to_address(w,second,Lake.ID))
	for bad in ["EVERY 5 MIN THEN WAIT 2 SECONDS","EVERY 5 MIN THEN SET ACTOR.MASS = 2 AND WAIT 0 SECONDS AND JUMP ACTOR","EVERY 5 MIN THEN WAIT 61 SECONDS AND JUMP ACTOR","EVERY 5 MIN THEN WAIT 1 SECONDS AND WAIT 2 SECONDS AND JUMP ACTOR","WHEN ACTOR.JUMPED THEN WAIT 2 SECONDS AND JUMP ACTOR"]:
		assert(b._validate_source(bad).is_empty(),bad)
	var p:Dictionary=b._validate_source("WHEN SELF.DROPPED THEN WAIT 2 SECONDS AND SET FOX.MASS = 2")
	assert(not p.is_empty() and p.action.target=="FOX" and p.action.kind=="WAIT" and b._validate_source(bank.format_program(p))==p)
	assert(w.hud.activate_tool("laptop"))
	_key(w,KEY_ENTER)
	b._open_example({"source":"EVERY 5 MIN THEN SET ACTOR.MASS = 2","target":"fox","title":"Пауза"})
	await _button(b,"code")
	var doc:="NAME \"Пауза\"\nON NOTEBOOK\nEVERY 5 MIN\n   IF WORLD(FOX).MASS < 2\n      WORLD(FOX).MASS = 3\n      WORLD(FOX).MOVE_SPEED = 1.5\n   ELSE\n      WORLD(FOX).MASS = 1\n      WORLD(FOX).MOVE_SPEED = 2\n   END\nEND"
	b._code.text=doc
	await _button(b,"done")
	assert(b.mode=="edit")
	# Place WAIT using cards, edit its actual position, then configure the
	# independent false branch in the exact same way.
	await _button(b,"plus_then")
	await _button(b,"field_wait")
	b._controls.slider.value=2
	await _button(b,"apply")
	p=b._validate_source(b.source)
	assert(bank.actions(p)[1].kind=="WAIT")
	b._field("wait")
	await _button(b,"wait_earlier")
	assert(b._validate_source(b.source).action.kind=="WAIT")
	b._field("wait")
	await _button(b,"wait_later")
	await _button(b,"toggle_branch")
	await _button(b,"plus_then")
	await _button(b,"field_wait")
	b._controls.slider.value=2
	await _button(b,"apply")
	p=b._validate_source(b.source)
	assert(bank.actions(p)[1].kind=="WAIT" and bank.otherwise(p)[1].kind=="WAIT")
	var signature:Array=b._draft_signature().duplicate(true)
	await _button(b,"code")
	assert(b._code.text.count("WAIT 2 SECONDS")==2)
	await _button(b,"done")
	assert(b._draft_signature()==signature)
	await _button(b,"install")
	_key(w,KEY_ESCAPE)
	var timer:Dictionary=b.installed.values()[0]
	assert(fox.set_parameter("mass",1.) and second.set_parameter("mass",3.))
	var before:int=b.runs
	await trigger(w,timer)
	assert(fox.get_parameter("mass")==3. and second.get_parameter("mass")==1.)
	assert(fox.get_parameter("speed")==1. and second.get_parameter("speed")==1.)
	assert(b._waiting.size()==2 and b.runs==before+2)
	# A second timer occurrence cannot stack another continuation while the
	# same rule/body is waiting. The branch is not re-evaluated at resume.
	await trigger(w,timer)
	assert(b._waiting.size()==2 and b.runs==before+2)
	var remaining:float=b._waiting.values()[0].remaining
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.6)
	assert(is_equal_approx(float(b._waiting.values()[0].remaining),remaining))
	assert(w.world_clock.set_pace_scale(.5))
	await frames(.6)
	var left:float=b._waiting.values()[0].remaining
	assert(absf(remaining-left-.3)<.03)
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	assert(saved.scripts.waiting.size()==2)
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(saved))
	var rb=restored.notebook
	assert(rb.profile_snapshot().waiting==saved.scripts.waiting)
	var rfox=restored.entities.get_entity(fox.entity_id)
	var rsecond=restored.entities.get_entity(second.entity_id)
	assert(rfox.get_parameter("speed")==1. and rsecond.get_parameter("speed")==1.)
	assert(restored.world_clock.set_pace_scale(1.))
	await frames(left-.15)
	assert(rfox.get_parameter("speed")==1. and rsecond.get_parameter("speed")==1.)
	await frames(.3)
	assert(is_equal_approx(float(rfox.get_parameter("speed")),1.5) and is_equal_approx(float(rsecond.get_parameter("speed")),2.))
	assert(rb._waiting.is_empty() and rb.runs==before+2)
	# Reject a forged instruction pointer rather than applying a partial load.
	var invalid:Dictionary=saved.scripts.duplicate(true)
	invalid.waiting[0].next=99
	var stable:Dictionary=rb.profile_snapshot()
	assert(not rb.restore_profile(invalid) and rb.profile_snapshot()==stable)
	# Explicit disable cancels pending tails. Re-enabling does not resurrect
	# an old event or add a new script invocation until another trigger.
	var rtimer:Dictionary=rb.installed.values()[0]
	await trigger(restored,rtimer)
	assert(rb._waiting.size()==2)
	assert(restored.hud.activate_tool("laptop"))
	_key(restored,KEY_ENTER)
	await _button(rb,"toggle_BOOK")
	assert(rb._waiting.is_empty())
	await _button(rb,"toggle_BOOK")
	_key(restored,KEY_ESCAPE)
	var speed_before:float=rfox.get_parameter("speed")
	await frames(2.3)
	assert(rfox.get_parameter("speed")==speed_before and rb._waiting.is_empty())
	# A real damaged creature can schedule healing without any prefix action.
	_key(restored,KEY_ENTER)
	await _button(rb,"toggle_BOOK")
	rb._open_example({"source":"WHEN ACTOR.HURT THEN HEAL ACTOR BY 5","target":"fox","title":"Отложенное лечение"})
	await _button(rb,"code")
	rb._code.text="NAME \"Отложенное лечение\"\nBIND FOX = "+JSON.stringify(rfox.entity_id)+"\nON NOTEBOOK\nWHEN FOX.HURT\n   WAIT 1 SECONDS\n   FOX.HEAL(10)\nEND"
	await _button(rb,"done")
	assert(rb.mode=="edit")
	await _button(rb,"install")
	_key(restored,KEY_ESCAPE)
	await frames(.15)
	var hp:int=rfox.get_parameter("health")
	rfox.take_nonlethal_damage(20)
	await frames(.2)
	assert(rfox.get_parameter("health")==hp-20 and rb._waiting.size()==1)
	rfox.take_nonlethal_damage(5)
	await frames(.2)
	assert(rb._waiting.size()==1 and rfox.get_parameter("health")==hp-25)
	await frames(.8)
	assert(rfox.get_parameter("health")==hp-15 and rb._waiting.is_empty())
	# Editing the actual rule cancels the last continuation rather than
	# running an instruction index against the replacement document.
	rfox.take_nonlethal_damage(10)
	await frames(.15)
	assert(rb._waiting.size()==1)
	var event_key:String=""
	for key in rb.installed:
		if rb.installed[key].program.trigger.get("event","")=="HURT":event_key=key
	assert(not event_key.is_empty())
	_key(restored,KEY_ENTER)
	rb._load_script(event_key)
	await _button(rb,"code")
	rb._code.text=rb._code.text.replace("WAIT 1 SECONDS","WAIT 2 SECONDS")
	await _button(rb,"done")
	await _button(rb,"install")
	_key(restored,KEY_ESCAPE)
	assert(rb._waiting.is_empty())
	var after_edit:int=rfox.get_parameter("health")
	await frames(1.2)
	assert(rfox.get_parameter("health")==after_edit)
	rfox.take_nonlethal_damage(5)
	await frames(.12)
	assert(rb._waiting.size()==1)
	# Deletion discards an outstanding invocation as well.
	_key(restored,KEY_ENTER)
	await _button(rb,"delete_"+event_key)
	_key(restored,KEY_ESCAPE)
	assert(rb._waiting.is_empty() and not rb.installed.has(event_key))
	await frames(2.2)
	assert(rfox.get_parameter("health")==after_edit-5)
	restored.queue_free()
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	print("YUKI WAIT OK: ordered cards, per-body branch, scaled delay, persisted continuation, no duplicate, cancel")
	quit(0)
