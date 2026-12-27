extends "res://tests/test_meadows_yuki_console.gd"
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const RETIRED=["CREATIVE","SPECTATOR","ADVENTURE","SURVIVAL","HARDCORE"]

func _test():
	var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("FULLSCREEN",cfg)
	var s=Session.instantiate()
	s.display_path=cfg
	s.profile_path=path
	root.add_child(s)
	current_scene=s
	await frames(12)
	var w=s.world
	var a=w.actor
	var c=w.ancient_console
	assert(c.points.has(w.LevelID) and not a.can_fly())
	var avatar:int=w.access.avatar_access_level
	var gravity:float=a.get_parameter("gravity_scale")
	var modules:Dictionary=a.record.get_components().duplicate(true)
	assert(w._place_showcase_tool("catalog",Vector2(300,415),0.0))
	assert(w._place_showcase_tool("laptop",Vector2(300,475),0.0))
	var ids=w.entities.list_ids()
	w.hud.slot_selected=-1
	key(KEY_E)
	await frames(4)
	assert(c.eligible())
	for mode in RETIRED:
		await submit(s,c,"GAMEMODE "+mode)
		assert(not c.last_ok and not a.can_fly() and s.display_mode=="FULLSCREEN")
	assert(not w.tool_is_carried("catalog") and not w.tool_is_carried("laptop"))
	assert(w.entities.list_ids()==ids and a.record.get_components()==modules and w.access.avatar_access_level==avatar)
	key(KEY_ESCAPE)
	await frames(4)
	# Restore a normal carried laptop to exercise the other genuine terminal.
	var item:Dictionary=w._showcase_ground["laptop"]
	w._showcase_ground.erase("laptop")
	item.node.queue_free()
	assert(w.hud.activate_tool("laptop"))
	key(KEY_ENTER)
	await frames(hz*4)
	var book=w.notebook
	click(s.game_rect().position+book._controls["desktop_console"].get_global_rect().get_center())
	await frames(18)
	var console=book._console
	assert(console._eligible())
	for mode in RETIRED:
		await submit(s,console,"GAMEMODE "+mode)
		assert(console.status_icon.text=="×" and not a.can_fly() and w.moon.modulate.a==1.0)
	assert(not book._language.parse("EVERY 1 MIN THEN GAMEMODE CREATIVE").ok)
	await submit(s,console,"SET DISPLAY_MODE WINDOWED")
	assert(console.status_icon.text=="✓" and s.display_mode=="WINDOWED")
	await submit(s,console,"SET DISPLAY_MODE FULLSCREEN")
	assert(console.status_icon.text=="✓" and s.display_mode=="FULLSCREEN")
	await submit(s,console,"TELEPORT "+Lake.ID)
	assert(console.status_icon.text=="✓" and a.location_id==Lake.ID and not a.can_fly())
	await submit(s,console,"TELEPORT "+w.LevelID)
	assert(console.status_icon.text=="✓" and a.location_id==w.LevelID and not a.can_fly())
	key(KEY_ESCAPE)
	await frames(4)
	assert(a.get_parameter("gravity_scale")==gravity and a.record.get_components()==modules)
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	assert(not saved.has("game_mode"))
	for mode in ["CREATIVE","SPECTATOR","ADVENTURE","HARDCORE"]:
		var old:=saved.duplicate(true)
		old.game_mode=mode
		assert(Profile.valid_envelope(old))
		var file:=FileAccess.open(path,FileAccess.WRITE)
		assert(file!=null)
		file.store_string(JSON.stringify(old,"",true,true))
		file.close()
		assert(Profile.load_scene(s,path))
		await frames(12)
		s=current_scene
		w=s.world
		assert(not w.actor.can_fly() and w.moon.modulate.a==1.0 and not Profile.make(w).has("game_mode"))
		assert(not w.tool_is_carried("catalog") and w.tool_is_carried("laptop"))
	var invalid:=saved.duplicate(true)
	invalid.game_mode="INVALID"
	assert(not Profile.valid_envelope(invalid))
	for f in [path,path+".bak",cfg]:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS F6 RETIRED GAMEMODE: both terminals reject, tools unchanged, independent display/travel, legacy save migration")
	quit()
