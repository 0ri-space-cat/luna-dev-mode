extends "res://tests/test_meadows_notebook.gd"
var fps:=60
func frames(seconds:float):
	for i in ceili(seconds*fps):await physics_frame
	await process_frame
func _test():
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var w=Entry.instantiate()
	root.add_child(w)
	current_scene=w
	await frames(.3)
	w.actor.position=Vector2(590,444)
	w.actor.motion.reset_on_surface(w.actor.position,0.)
	assert(w.utility_artifacts.summons.spawn_plain("fox",8,{})==8)
	var foxes:Array=[]
	for id in w.entities.list_ids():
		var body=w.entities.get_entity(id)
		if body.record.category=="fox":
			body.set_parameter("ai_enabled",false)
			body.set_parameter("behavior_mode","IDLE")
			body.set_parameter("mass",1.)
			foxes.append(body)
	assert(foxes.size()==9)
	var b=w.notebook
	assert(w.hud.activate_tool("laptop"))
	for i in 3:
		_key(w,KEY_ENTER)
		b._open_example({"source":"EVERY 30 MIN THEN SET ACTOR.MASS = 2","target":"fox","title":"Паузы"})
		await _button(b,"code")
		var doc:="SCRIPT \"Отложенный пакет %d\"\nCARRIER NOTEBOOK\n"%i
		for row in range(1,6):
			doc+="RULE %d\n   TARGET WORLD fox\n   EVERY 30 MIN\n   THEN WAIT 3 SECONDS\n   AND SET MASS = 2\n   AND SET GRAVITY_SCALE = 0.8\n   AND SET SIZE = 0.8\n   AND SET IS_ASLEEP = ON\n"%row
		b._code.text=doc
		await _button(b,"done")
		assert(b.mode=="edit")
		await _button(b,"install")
		_key(w,KEY_ESCAPE)
		await frames(.1)
	assert(b.installed.size()==3)
	# Each real batch fits and creates 45 distinct waiting recipients.
	# Synchronize their remaining simulation times (as if timers ended on
	# the same clock boundary) to test the actual resumed queue.
	for head in b.installed.values():
		for row in b._rows(head):row.elapsed=29.999
		await frames(.12)
	assert(not w.script_recovery.busy() and b._waiting.size()==135 and b.runs==0)
	for state in b._waiting.values():state.remaining=.01
	await frames(.2)
	assert(w.script_recovery.active and w.script_recovery.serial==1)
	assert(w.script_recovery.history[0].cost==675 and w.script_recovery.history[0].scripts==3)
	assert(b._waiting.is_empty() and b.runs==0)
	for fox in foxes:assert(fox.get_parameter("mass")==1. and not fox.get_parameter("asleep"))
	for head in b.installed.values():assert(not head.enabled)
	await frames(10.2)
	assert(not w.script_recovery.busy() and b._waiting.is_empty() and b.runs==0)
	w.queue_free()
	await process_frame
	print("YUKI WAIT OVERLOAD OK: real suspended jobs, simultaneous suffix overflow, atomic rejection")
	quit(0)
