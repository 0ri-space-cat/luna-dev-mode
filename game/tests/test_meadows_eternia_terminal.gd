extends "res://tests/test_meadows_yuki_console.gd"

func _test():
	var hz:=int(OS.get_environment("LUNA_MODULE_FPS"))
	if hz not in [30,60]:hz=60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("FULLSCREEN",cfg)
	var s=Session.instantiate()
	s.display_path=cfg
	s.profile_path=path
	root.add_child(s)
	current_scene=s
	await frames(10)
	var w=s.world
	var book=w.notebook
	var bank=book._language
	var fox=w._fox
	assert(w.hud.activate_tool("laptop"))
	key(KEY_ENTER)
	await frames(hz*4)
	click(s.game_rect().position+book._controls["desktop_console"].get_global_rect().get_center())
	await frames(18)
	var console=book._console
	assert(console._eligible())
	await submit(s,console,"timespeed 2")
	assert(w.world_clock.scale()==2.0)
	for line in ["TIME NIGHT\n","TIMESPEED 0","SET TIME_SPEED 9","SET TIME_SPEED NaN","TIME 20:75","SET GAME_MODE WINDOWED","HELP","SET SPEED FOX 2","SET SIZE ENTITY.FOX -1","SET SEE_INVISIBLE ENTITY.FOX ON","SPAWN CAT","SPAWN FOX 21","TP LUNA YUKI","GAMEMODE UNKNOWN","GAME_MODE WINDOWED"]:
		console._submit(line)
		assert(console.status_icon.text=="×",line)
	assert(w.world_clock.scale()==2.0)
	# HARDCORE is implemented now; retain an explicit successful round trip.
	console._submit("GAMEMODE HARDCORE")
	assert(console.status_icon.text=="✓" and w.game_mode.mode=="HARDCORE")
	console._submit("GAMEMODE ADVENTURE")
	assert(console.status_icon.text=="✓" and w.game_mode.mode=="ADVENTURE")
	console._submit("SET TIME_SPEED NORMAL")
	assert(w.world_clock.scale()==1.0)
	console._submit("SET DISPLAY_MODE WINDOWED")
	assert(s.display_mode=="WINDOWED")
	console._submit("SET DISPLAY_MODE FULLSCREEN")
	assert(s.display_mode=="FULLSCREEN")
	assert(not bank.parse("EVERY 1 MIN THEN SET ACTOR.TIME_SPEED = 2").ok)
	assert(not bank.parse("EVERY 1 MIN THEN SET ACTOR.SIZE = 1 AND SET ACTOR.SCALE = 2").ok)
	console._submit("SET BODY_SIZE ENTITY.FOX 1.2")
	assert(is_equal_approx(fox.get_parameter("size"),1.2))
	console._submit("SET SPEED ENTITY.FOX 1")
	assert(is_equal_approx(fox.get_parameter("speed"),1.0))
	console._submit("SPAWN FOX(2)")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/F6-console-%d-%d.png"%[root.size.x,hz])
	assert(console.status_icon.text=="✓")
	var ids=bank.terminal.Scope.candidates(w,"fox")
	assert(ids.size()==3)
	for id in ids:
		var body=w.entities.get_entity(id)
		assert(is_equal_approx(body.get_parameter("speed"),1.0) and is_equal_approx(body.get_parameter("size"),1.2))
		assert(is_instance_valid(w._visual_for_target(id)))
	console._submit("GET SCALE ENTITY.FOX")
	assert(console.feedback.text=="OK    SIZE = 1.2",console.feedback.text)
	var other_id:String=ids[1] if ids[1]!=fox.entity_id else ids[0]
	var other=w.entities.get_entity(other_id)
	var last=w.entities.get_entity(ids.back())
	last.set_meta(&"temporal_discrete",true)
	console._submit("SET MOVE_SPEED ENTITY.FOX 0.5")
	assert(console.status_icon.text=="×" and is_equal_approx(fox.get_parameter("speed"),1.0))
	last.remove_meta(&"temporal_discrete")
	console._submit("SET MOVE_SPEED ENTITY.FOX 0.5")
	for id in ids:assert(is_equal_approx(w.entities.get_entity(id).get_parameter("speed"),.5))
	# Real code → blocks → event with a live condition. Repeating a relative
	# assignment reads the current field and tests the guard again.
	book._toggle_desktop_app("scripts")
	book._new_script()
	book._open_code()
	var source:='NAME "Проверка"\nBIND FOX = %s\nON NOTEBOOK\nWHEN LUNA.JUMP\n    IF FOX.SPEED < 1\n        FOX.SPEED + 0.5\n    END\nEND\n'%JSON.stringify(fox.entity_id)
	source=source.replace("ON NOTEBOOK","BIND OTHER = "+JSON.stringify(other_id)+"\nON NOTEBOOK")
	source+="WHEN OTHER.JUMP\n    FOX.SPEED + 0.1\nEND\n"
	book._code.text=source.replace(" + 0.5"," / 0")
	book._accept_code()
	assert(book.mode=="code" and not book._error.text.is_empty())
	book._code.text=source
	book._accept_code()
	assert(book.mode=="edit",book._error.text)
	book._install()
	assert(book.installed.has("BOOK"))
	var snapshot=book.profile_snapshot()
	assert(book.restore_profile(snapshot))
	book._script_name="stale"
	book._install()
	assert(book.profile_snapshot()==snapshot)
	book._load_script("BOOK")
	var bad=snapshot.duplicate(true)
	bad.installed.BOOK.name="partial"
	bad.leases["INVALID"]={}
	assert(not book.restore_profile(bad) and book.profile_snapshot()==snapshot)
	bad=snapshot.duplicate(true)
	bad.installed.BOOK.rows[0].target="INVALID"
	assert(not book.restore_profile(bad) and book.profile_snapshot()==snapshot)
	book._close()
	await frames(6)
	console._submit("SET SPEED ENTITY.FOX 2")
	assert(is_equal_approx(fox.get_parameter("speed"),.5))
	w.actor.jumped.emit()
	assert(is_equal_approx(fox.get_parameter("speed"),1.0))
	w.actor.jumped.emit()
	assert(is_equal_approx(fox.get_parameter("speed"),1.0))
	var capsule=w.utility_artifacts.capsule
	var point:Vector2=other.position
	assert(capsule._capture(other))
	other.jumped.emit()
	assert(is_equal_approx(fox.get_parameter("speed"),1.0))
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(s,path))
	await frames(12)
	var restored=current_scene.world
	assert(restored.notebook.installed.has("BOOK"))
	assert(restored.notebook._language.terminal.defaults.fox.speed==.5)
	assert(restored._fox.set_parameter("speed",.2))
	restored.actor.jumped.emit()
	assert(is_equal_approx(restored._fox.get_parameter("speed"),.7))
	var pet=restored.entities.get_entity(other_id)
	var container=restored.utility_artifacts.capsule
	assert(container.occupied() and container.body==pet)
	assert(container._release(pet,container._landing(pet,point,0.0),0.0))
	assert(restored.notebook._language.apply(restored,pet,"hop",true))
	assert(is_equal_approx(restored._fox.get_parameter("speed"),.8))
	for f in [path,path+".bak",cfg]:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS F6 terminal, species, code, guards, rejected restore and reload ",root.size," @",hz)
	quit()
