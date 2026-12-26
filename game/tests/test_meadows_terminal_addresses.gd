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
	var fox=w._fox
	var ids=w.entities.list_ids()
	var fox_id:String=fox.entity_id
	var meadow_id:String=w.LevelID
	var start:Vector2=w.route.resolve_address(meadow_id).position
	var lake:Vector2=w.route.resolve_address(Lake.ID).position
	var old:Vector2=a.position
	assert(w.hud.activate_tool("laptop"))
	key(KEY_ENTER)
	await frames(hz*4)
	var book=w.notebook
	click(s.game_rect().position+book._controls["desktop_console"].get_global_rect().get_center())
	await frames(18)
	var console=book._console
	assert(console._eligible())
	assert(w.access.set_wand_mode("ORDINARY"))
	for command:String in ["TELEPORT TYPO","TP FOX","TELEPORT MEADOWS_DOOR_TEST_SESSION","TELEPORT META_WHITE_VOID","TP LUNA META_WHITE_VOID","TELEPORT "+Lake.ID+" EXTRA","TP "+Lake.ID+"\nTP "+w.LevelID]:
		console._submit(command)
		assert(console.status_icon.text=="×" and a.position==old and a.location_id==w.LevelID,command)
	# Resolve access before touching anything, including a known address.
	w.route.locations[Lake.ID].access=3
	var avatar:int=w.access.avatar_access_level
	w.access.avatar_access_level=0
	console._submit("TP "+Lake.ID)
	assert(console.status_icon.text=="×" and a.position==old)
	w.route.locations[Lake.ID].access=0
	w.access.avatar_access_level=avatar
	# Exact target, never a guessed nearby point when occupied.
	fox.set_parameter("ai_enabled",false)
	var stock:Dictionary=fox.record.get_components().duplicate(true)
	fox.position=lake
	fox.location_id=Lake.ID
	fox.motion.reset_on_surface(lake,0.0)
	console._submit("TP "+Lake.ID)
	assert(console.status_icon.text=="×" and a.position==old)
	fox.position=Vector2(790,440)
	fox.location_id=w.LevelID
	fox.motion.reset_on_surface(fox.position,0.0)
	# A malformed catalog anchor does not create terrain.
	var entry:Vector2=w.route.locations[Lake.ID].entries.entry
	w.route.locations[Lake.ID].entries.entry=Vector2(250,440)
	console._submit("TP "+Lake.ID)
	assert(console.status_icon.text=="×" and a.position==old)
	w.route.locations[Lake.ID].entries.entry=entry
	await submit(s,console,"teleport "+Lake.ID.to_lower())
	assert(console.status_icon.text=="✓",console.feedback.text)
	assert(a==w.actor and a.position.distance_to(lake)<.1 and a.location_id==Lake.ID)
	assert(w.duplication_lake.inside() and a.emergency_anchor==Vector3(lake.x,lake.y,0.0))
	assert(w._prev==a.position and w._tool_last_player_position==a.position)
	assert(fox.location_id==w.LevelID and w.entities.list_ids()==ids)
	await submit(s,console,"TP LUNA "+w.LevelID)
	assert(console.status_icon.text=="✓" and a.location_id==w.LevelID and a.position.distance_to(start)<.1)
	assert(not w.duplication_lake.inside())
	# The explicit body form uses the same law, but does not move the camera.
	await submit(s,console,"TELEPORT MEADOWS_FOX "+Lake.ID)
	assert(console.status_icon.text=="✓",console.feedback.text)
	assert(a.location_id==w.LevelID and fox.location_id==Lake.ID and fox.position.distance_to(lake)<.1)
	assert(fox.emergency_anchor==Vector3(lake.x,lake.y,0.0) and fox.record.get_components()==stock)
	assert(fox.has_meta(&"meadow_foreign_patrol") and fox.get_meta(&"meadow_foreign_patrol"))
	console._submit("TELEPORT "+Lake.ID)
	assert(console.status_icon.text=="×" and a.location_id==w.LevelID)
	# Naming a body never bypasses the destination region's access policy.
	w.route.locations[Lake.ID].access=3
	w.access.avatar_access_level=0
	console._submit("TP LUNA "+fox_id)
	assert(console.status_icon.text=="×" and a.location_id==meadow_id)
	w.route.locations[Lake.ID].access=0
	w.access.avatar_access_level=avatar
	# A known exact body ID is resolved across the two loaded regions;
	# relative placement is physical and never copies that actor.
	await submit(s,console,"TP LUNA "+fox_id)
	assert(console.status_icon.text=="✓" and a.location_id==Lake.ID)
	assert(a.position.distance_to(fox.position)<120 and a.position.distance_to(fox.position)>=a.foot_radius()+fox.foot_radius())
	await submit(s,console,"TP LUNA "+meadow_id)
	assert(console.status_icon.text=="✓" and a.location_id==meadow_id)
	await submit(s,console,"TP "+fox_id+" LUNA")
	assert(console.status_icon.text=="✓" and fox.location_id==meadow_id)
	await submit(s,console,"TP "+fox_id+" "+Lake.ID)
	assert(console.status_icon.text=="✓" and fox.location_id==Lake.ID)
	book._close()
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(s,path))
	await frames(12)
	var restored=current_scene.world
	assert(restored.actor.location_id==meadow_id and restored.actor.position.distance_to(start)<2.0)
	var restored_fox=restored.entities.get_entity(fox_id)
	assert(restored_fox!=null and restored_fox.location_id==Lake.ID and restored_fox.position.distance_to(lake)<2.0)
	assert(restored.entities.list_ids()==ids)
	for f in [path,path+".bak",cfg]:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS F6 exact terminal address: real UI, ordinary rights, blocked address, actual body/region, recovery/reload ",root.size," @",hz)
	quit()
