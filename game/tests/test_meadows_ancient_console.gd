extends "res://tests/test_meadows_yuki_console.gd"
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")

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
	var bank=w.terminal_bank
	assert(bank==w.notebook._language)
	assert(not c.visible and c.points.has(w.LevelID))
	assert(w.access.set_wand_mode("ORDINARY"))
	w.hud.slot_selected=-1
	assert(w.hud.activate_tool("wand"))
	var avatar:int=w.access.avatar_access_level
	var start:Vector2=a.position
	var initial_time:int=w.world_clock.minute_of_day()
	var fox=w._fox
	var size:float=fox.get_parameter("size")
	var ids=w.entities.list_ids()
	# A closed console and wrong physical region cannot execute a command.
	c._submit("TIME_OF_DAY NIGHT")
	assert(w.world_clock.minute_of_day()==initial_time)
	var far:Vector2=Vector2(600,470)
	a.position=far
	a.motion.reset_on_surface(far,0)
	key(KEY_E)
	await frames(3)
	assert(not c.visible)
	a.position=start
	a.motion.reset_on_surface(start,0)
	key(KEY_E)
	await frames(5)
	assert(c.visible and c.eligible() and c.field.has_focus())
	assert(c.field.text.is_empty() and c.field.placeholder_text.is_empty())
	for letter in [KEY_V,KEY_M,KEY_I,KEY_E]:
		var event:=InputEventKey.new()
		event.keycode=letter
		event.physical_keycode=letter
		event.unicode=letter+32
		event.pressed=true
		root.push_input(event,true)
		event=event.duplicate()
		event.pressed=false
		root.push_input(event,true)
	await frames(3)
	assert(c.field.text=="vmie" and w.observer.luna_eyes_open and not w.hud.map_large)
	c.field.clear()
	# A normal terminal does not stop time like the hacked wand.
	var clock_before:int=w.world_clock.minute_of_day()
	await frames(hz*3)
	assert(w.world_clock.minute_of_day()>clock_before and w.pause_world.mode.is_empty())
	a.position=far
	a.motion.reset_on_surface(far,0)
	await frames(3)
	assert(not c.visible)
	c._submit("TIME NIGHT")
	assert(w.world_clock.minute_of_day()>clock_before)
	a.position=start
	a.motion.reset_on_surface(start,0)
	key(KEY_E)
	await frames(4)
	assert(c.eligible())
	for cmd:String in ["HELP","GAME_MODE WINDOWED","GET SIZE ENTITY.FOX","SET SIZE ENTITY.FOX 2","SET MASS ENTITY.FOX 3","GET GRAVITY_SCALE ENTITY.FOX","SET LUNA_RELATION ENTITY.FOX LOVE","SET WAND_LEVEL DEVELOPER","TP MEADOWS_FOX "+Lake.ID,"SPAWN FOX 2 AT LUNA","SPAWN FOX 21","SPAWN CAT","TELEPORT META_WHITE_VOID","TIME_OF_DAY BAD","TIME NIGHT\nSPAWN FOX"]:
		c._submit(cmd)
		assert(not c.last_ok and c.visible and a.location_id==w.LevelID,cmd)
	assert(w.access.wand_mode=="ORDINARY" and w.access.avatar_access_level==avatar and fox.get_parameter("size")==size and w.entities.list_ids()==ids)
	await submit(s,c,"time_of_day night")
	assert(c.last_ok and w.world_clock.minute_of_day()==0)
	assert(c.visible and c.field.text.is_empty())
	await submit(s,c,"SET DISPLAY_MODE WINDOWED")
	assert(c.last_ok and s.display_mode=="WINDOWED")
	await submit(s,c,"SET DISPLAY_MODE FULLSCREEN")
	assert(c.last_ok and s.display_mode=="FULLSCREEN")
	await submit(s,c,"SPAWN FOX")
	assert(c.last_ok and w.entities.list_ids().size()==ids.size()+1)
	var after=w.entities.list_ids()
	await submit(s,c,"SET TIME_SPEED 2")
	assert(c.last_ok and w.world_clock.scale()==2)
	key(KEY_ESCAPE)
	await frames(4)
	assert(not c.visible and not c.field.has_focus())
	c._submit("TIME DAY")
	assert(w.world_clock.minute_of_day()<5)
	key(KEY_E)
	await frames(5)
	assert(c.visible)
	w.route.locations[Lake.ID].access=3
	w.access.avatar_access_level=0
	await submit(s,c,"TELEPORT "+Lake.ID)
	assert(not c.last_ok and c.visible and a.location_id==w.LevelID)
	w.route.locations[Lake.ID].access=0
	w.access.avatar_access_level=avatar
	await submit(s,c,"TELEPORT "+Lake.ID)
	assert(c.last_ok and not c.visible and a.location_id==Lake.ID and w.duplication_lake.inside())
	assert(a==w.actor and w.entities.list_ids()==after)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(s,path))
	await frames(12)
	assert(current_scene.world.actor.location_id==Lake.ID and current_scene.world.entities.list_ids()==after)
	assert(not current_scene.world.ancient_console.visible and current_scene.world.access.wand_mode=="ORDINARY")
	for f in [path,path+".bak",cfg]:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS F6 ancient console: physical E, ordinary rights, isolated global grammar, real commands, exit, address and reload ",root.size," @",hz)
	quit()
