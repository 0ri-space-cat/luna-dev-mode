extends "res://tests/test_meadows_yuki_wait.gd"

func click_control(b:Control,id:String,host:Node)->void:
	var button:Button=b._controls[id]
	assert(button.is_visible_in_tree() and not button.disabled)
	await frames(.08)
	var rect:=button.get_global_rect()
	assert(rect.size.x>20 and rect.size.y>=20 and b.get_viewport_rect().encloses(rect),str(rect))
	# Test through the same virtual viewport pointer routing as a player.
	if is_instance_valid(host):
		var pos:Vector2=host.game_rect().position+rect.get_center()
		var move:=InputEventMouseMotion.new()
		move.position=pos
		root.push_input(move,true)
		for down in [true,false]:
			var e:=InputEventMouseButton.new()
			e.position=pos
			e.button_index=MOUSE_BUTTON_LEFT
			e.pressed=down
			root.push_input(e,true)
		await frames(.1)
	else:
		await _button(b,id)

func _test():
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var path:="user://yuki_repeat_%d_%d_%d.json"%[fps,root.size.x,OS.get_process_id()]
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
	for bad in [
		"EVERY 5 MIN THEN REPEAT 0 AND SET ACTOR.MASS += 1",
		"EVERY 5 MIN THEN REPEAT 11 AND SET ACTOR.MASS += 1",
		"EVERY 5 MIN THEN REPEAT 2 AND REPEAT 3 AND SET ACTOR.MASS += 1",
		"EVERY 5 MIN THEN REPEAT 3",
		"EVERY 5 MIN THEN REPEAT 3 AND WAIT 1 SECONDS",
		"EVERY 5 MIN THEN REPEAT 3 AND SPAWN CAT",
		"WHEN ACTOR.JUMPED THEN REPEAT 3 AND WAIT 1 SECONDS AND JUMP ACTOR",
	]:
		assert(b._validate_source(bad).is_empty(),bad)
	var p:Dictionary=b._validate_source("EVERY 5 MIN THEN REPEAT 3 AND SET ACTOR.MASS += 1")
	assert(not p.is_empty() and bank.repetitions(p)==3 and bank.expanded_actions(p).size()==3 and b._validate_source(bank.format_program(p))==p)
	var one:Dictionary=b._validate_source("EVERY 5 MIN THEN REPEAT 1 AND SET ACTOR.MASS += 1")
	assert(not one.has("repeat") and bank.repetitions(one)==1)
	# V2 rejects nested, empty, unfinished or partial blocks.
	var prefix:="NAME \"Недопустимый\"\nON NOTEBOOK\nEVERY 5 MIN\n"
	for suffix in [
		"REPEAT 3\nREPEAT 2\nWORLD(FOX).MASS + 1\nEND\nEND\nEND",
		"REPEAT 3\nEND\nEND",
		"REPEAT 3\nWORLD(FOX).MASS + 1\nEND",
		"REPEAT 3\nWORLD(FOX).MASS + 1\nEND\nWORLD(FOX).SPEED + 1\nEND",
		"WORLD(FOX).MASS + 1\nREPEAT 3\nWORLD(FOX).SPEED + 1\nEND\nEND",
		"REPEAT 3\nSPAWN(CAT, 1)\nEND\nEND",
	]:
		assert(not b._document.decode(prefix+suffix,b._validate_source,b.MAX_RULES,fox.entity_id).ok,suffix)
	assert(w.hud.activate_tool("laptop"))
	_key(w,KEY_ENTER)
	b._open_example({"source":"EVERY 30 MIN THEN SET ACTOR.MASS = 2","target":"fox","title":"Повторение"})
	await _button(b,"code")
	var doc:="NAME \"Повторение\"\nON NOTEBOOK\nEVERY 30 MIN\n   IF WORLD(FOX).MASS < 2\n      WORLD(FOX).MASS + 1\n      WAIT 1 SECONDS\n      WORLD(FOX).MOVE_SPEED + 0.2\n   ELSE\n      WAIT 1 SECONDS\n      WORLD(FOX).MASS - 0.5\n   END\nEND"
	b._code.text=doc
	await _button(b,"done")
	assert(b.mode=="edit")
	await click_control(b,"repeat_count",host)
	await click_control(b,"repeat_3",host)
	assert(bank.repetitions(b._validate_source(b.source))==3)
	await _button(b,"toggle_branch")
	await _button(b,"repeat_count")
	await _button(b,"repeat_2")
	p=b._validate_source(b.source)
	assert(bank.repetitions(p)==3 and bank.repetitions(p,false)==2)
	assert(bank.expanded_actions(p).size()==9 and bank.expanded_actions(p,false).size()==4)
	# The actual card picker may reset a branch without changing the other.
	await _button(b,"repeat_count")
	await _button(b,"repeat_1")
	assert(bank.repetitions(b._validate_source(b.source),false)==1)
	await _button(b,"repeat_count")
	await _button(b,"repeat_2")
	var signature:Array=b._draft_signature().duplicate(true)
	await _button(b,"code")
	assert(b._code.text.count("REPEAT 3")==1 and b._code.text.count("REPEAT 2")==1)
	await _button(b,"done")
	assert(b._draft_signature()==signature)
	await _button(b,"install")
	_key(w,KEY_ESCAPE)
	var timer:Dictionary=b.installed.values()[0]
	assert(fox.set_parameter("mass",1.) and second.set_parameter("mass",5.))
	var before:int=b.runs
	await trigger(w,timer)
	assert(fox.get_parameter("mass")==2. and second.get_parameter("mass")==5.)
	assert(b._waiting.size()==2 and b.runs==before+1)
	await trigger(w,timer)
	assert(fox.get_parameter("mass")==2. and b._waiting.size()==2)
	await frames(.88)
	assert(fox.get_parameter("mass")==3. and second.get_parameter("mass")==4.5)
	assert(is_equal_approx(float(fox.get_parameter("speed")),1.2) and b._waiting.size()==2)
	# Save in the second iteration: continuation indices now address the
	# expanded branch, not just the first authored WAIT.
	var seen_second:=false
	for state in b._waiting.values():
		if state.id==fox.entity_id:
			assert(state.next==5 and state.counted)
			seen_second=true
	assert(seen_second and b.runs==before+2)
	var remaining:float=b._waiting.values()[0].remaining
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.5)
	assert(is_equal_approx(float(b._waiting.values()[0].remaining),remaining))
	assert(w.save_meadow_profile())
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(saved.scripts.waiting.size()==2)
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(saved))
	var rb=restored.notebook
	var rfox=restored.entities.get_entity(fox.entity_id)
	var rsecond=restored.entities.get_entity(second.entity_id)
	assert(rfox.get_parameter("mass")==3. and rsecond.get_parameter("mass")==4.5)
	var stable:Dictionary=rb.profile_snapshot()
	var invalid:Dictionary=stable.duplicate(true)
	invalid.waiting[0].next=99
	assert(not rb.restore_profile(invalid) and rb.profile_snapshot()==stable)
	assert(restored.world_clock.set_pace_scale(.5))
	await frames((remaining-.1)*2.)
	assert(rfox.get_parameter("mass")==3.)
	assert(restored.world_clock.set_pace_scale(1.))
	await frames(.25)
	assert(rfox.get_parameter("mass")==4. and rsecond.get_parameter("mass")==4.)
	assert(is_equal_approx(float(rfox.get_parameter("speed")),1.4) and rb._waiting.size()==1)
	await frames(1.1)
	assert(rfox.get_parameter("mass")==4. and rsecond.get_parameter("mass")==4.)
	assert(is_equal_approx(float(rfox.get_parameter("speed")),1.6) and rb._waiting.is_empty() and rb.runs==before+2)
	# Changing only the repeat count invalidates the previously suspended
	# invocation: no old instruction pointer may address a different plan.
	assert(rfox.set_parameter("mass",1.) and rsecond.set_parameter("mass",5.))
	var rtimer:Dictionary=rb.installed.BOOK
	await trigger(restored,rtimer)
	assert(rb._waiting.size()==2 and rfox.get_parameter("mass")==2.)
	var after_cancel:int=rb.runs
	assert(restored.hud.activate_tool("laptop"))
	_key(restored,KEY_ENTER)
	rb._load_script("BOOK")
	await _button(rb,"repeat_count")
	await _button(rb,"repeat_2")
	await _button(rb,"install")
	_key(restored,KEY_ESCAPE)
	assert(rb._waiting.is_empty())
	await frames(1.25)
	assert(rfox.get_parameter("mass")==2. and rsecond.get_parameter("mass")==5. and is_equal_approx(float(rfox.get_parameter("speed")),1.6) and rb.runs==after_cancel)
	# One real event, finite immediate repetitions in legacy document form.
	_key(restored,KEY_ENTER)
	await _button(rb,"toggle_BOOK")
	rb._open_example({"source":"WHEN ACTOR.HURT THEN HEAL ACTOR BY 5","target":"fox","title":"Лечение"})
	await _button(rb,"code")
	rb._code.text="SCRIPT \"Тройное лечение\"\nCARRIER NOTEBOOK\nRULE 1\nTARGET ENTITY "+JSON.stringify(rfox.entity_id)+"\nWHEN HURT\nTHEN REPEAT 3\nAND HEAL BY 5"
	await _button(rb,"done")
	assert(rb.mode=="edit")
	await _button(rb,"install")
	_key(restored,KEY_ESCAPE)
	await frames(.15)
	var hp:int=rfox.get_parameter("health")
	rfox.take_nonlethal_damage(20)
	await frames(.2)
	assert(rfox.get_parameter("health")==hp-5 and rb._waiting.is_empty() and rb.runs==after_cancel+1)
	restored.queue_free()
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	for f in [path,path+".bak",path+".cfg"]:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("YUKI REPEAT OK: actual cards, both branches, bounded grammar, repeat+WAIT, second iteration save, cancellation, same real event")
	quit(0)
