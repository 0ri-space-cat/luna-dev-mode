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
			body.set_parameter("speed",1.)
			foxes.append(body)
	assert(foxes.size()==9)
	var b=w.notebook
	assert(w.hud.activate_tool("laptop"))
	_key(w,KEY_ENTER)
	b._open_example({"source":"EVERY 30 MIN THEN SET ACTOR.MASS = 2","target":"fox","title":"Повторы"})
	await _button(b,"code")
	var doc:="NAME \"Пакет повторов\"\nON NOTEBOOK\n"
	for row in range(1,6):
		doc+="EVERY 30 MIN\n   REPEAT 10\n      WORLD(FOX).MASS + 0.2\n      WORLD(FOX).MOVE_SPEED + 0.1\n   END\nEND\n"
	b._code.text=doc
	await _button(b,"done")
	assert(b.mode=="edit")
	await _button(b,"install")
	_key(w,KEY_ESCAPE)
	var head:Dictionary=b.installed.values()[0]
	assert(b._rows(head).size()==5)
	for row in b._rows(head):row.elapsed=29.999
	await frames(.2)
	assert(w.script_recovery.active and w.script_recovery.serial==1)
	assert(w.script_recovery.history[0].cost==945 and w.script_recovery.history[0].scripts==1)
	assert(b.runs==0 and b._waiting.is_empty() and not head.enabled)
	for fox in foxes:assert(fox.get_parameter("mass")==1. and fox.get_parameter("speed")==1.)
	await frames(10.2)
	assert(not w.script_recovery.busy())
	# Fix it from the real script editor and re-enable, retaining the same
	# original entities. Five rules x two repetitions x nine recipients fit.
	_key(w,KEY_ENTER)
	b._load_script("BOOK")
	await _button(b,"code")
	b._code.text=b._code.text.replace("REPEAT 10","REPEAT 2")
	await _button(b,"done")
	await _button(b,"install")
	assert(not b.installed.BOOK.enabled)
	_key(w,KEY_ESCAPE)
	await frames(.1)
	_key(w,KEY_ENTER)
	await _button(b,"toggle_BOOK")
	_key(w,KEY_ESCAPE)
	head=b.installed.BOOK
	for row in b._rows(head):row.elapsed=29.999
	await frames(.2)
	assert(not w.script_recovery.busy() and w.script_recovery.serial==1 and b.runs==45)
	for fox in foxes:
		assert(is_equal_approx(float(fox.get_parameter("mass")),3.) and is_equal_approx(float(fox.get_parameter("speed")),2.))
	w.queue_free()
	await process_frame
	print("YUKI REPEAT OVERLOAD OK: full expanded reservation refused atomically, corrected rules run on real bodies")
	quit(0)
