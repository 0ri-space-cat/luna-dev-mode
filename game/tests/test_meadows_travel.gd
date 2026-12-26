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
	var actor=w.actor
	var portals=w.utility_artifacts.portals
	var original:Vector2=actor.position
	var stock:Dictionary=fox.record.get_components().duplicate(true)
	assert(fox.set_parameter("behavior_mode","IDLE"))
	# At 30 Hz the fox can still be mid-pounce when the notebook opens.
	if not fox.motion.grounded:
		console._submit("TP LUNA FOX")
		assert(console.status_icon.text=="×" and original==actor.position)
		for i in hz*2:
			await physics_frame
			if fox.motion.grounded:break
	assert(fox.motion.grounded)
	for line in ["TP LUNA LUNA","TELEPORT LUNA UNKNOWN","TP LUNA ENTITY.FOX","TP LUNA META_WHITE_VOID","TP LUNA FOX THEN","SPAWN FOX AT UNKNOWN","TP FOX LUNA\nTP LUNA FOX"]:
		console._submit(line)
		assert(console.status_icon.text=="×" and original==actor.position,line)
	var old:Vector2=fox.position
	await submit(s,console,"tp luna fox")
	assert(console.status_icon.text=="✓",console.feedback.text)
	assert(original!=actor.position and actor==w.actor)
	assert(actor.position.distance_to(fox.position)>=actor.foot_radius()+fox.foot_radius())
	assert(actor.position.distance_to(fox.position)<120)
	assert(fox.position.distance_to(old)<4.0)
	var before:Vector2=actor.position
	fox.set_meta(&"temporal_discrete",true)
	console._submit("TP LUNA FOX")
	assert(console.status_icon.text=="×" and before==actor.position)
	fox.remove_meta(&"temporal_discrete")
	var decks=w._decks.duplicate()
	w._decks.clear()
	console._submit("TP FOX LUNA")
	assert(console.status_icon.text=="×" and fox.position.distance_to(old)<4.0)
	w._decks.assign(decks)
	portals._travelers[fox.get_instance_id()]={"point":old}
	fox._impulse_velocity=Vector2(120,0)
	console._submit("TELEPORT MEADOWS_FOX LUNA")
	assert(console.status_icon.text=="✓")
	assert(fox._impulse_velocity==Vector2.ZERO and not portals._travelers.has(fox.get_instance_id()))
	assert(w.entities.get_entity(fox.entity_id)==fox and fox.record.get_components()==stock)
	console._submit("SPAWN TURTLE 1 AT MEADOWS_FOX")
	assert(console.status_icon.text=="✓",console.feedback.text)
	var ids=bank.terminal.Scope.candidates(w,"turtle")
	assert(ids.size()==1)
	var turtle=w.entities.get_entity(ids[0])
	assert(turtle.position.distance_to(fox.position)<=109.0)
	console._submit("SPAWN FOX AT TURTLE")
	assert(console.status_icon.text=="✓")
	for line in ["TP LUNA FOX","TP FOX LUNA","SPAWN TURTLE AT FOX"]:
		console._submit(line)
		assert(console.status_icon.text=="×" and before==actor.position,line)
	console._submit("TP LUNA MEADOWS_FOX")
	assert(console.status_icon.text=="✓")
	assert(w._prev==actor.position and w._tool_last_player_position==actor.position)
	var saved:Vector2=actor.position
	book._close()
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(s,path))
	assert(current_scene.world.actor.position.distance_to(saved)<.01)
	await frames(10)
	var restored=current_scene.world
	assert(restored.actor.position.distance_to(saved)<2.0)
	assert(restored.entities.get_entity(ids[0])!=null)
	assert(restored._fox.record.get_components()==stock)
	# Actual passenger, independently of whether the notebook can open.
	var mount=restored._fox
	var rider=restored.actor
	assert(mount.set_parameter("rideable",true))
	mount.position=Vector2(470,417)
	rider.position=Vector2(449,417)
	for body in [mount,rider]:body.motion.reset_on_surface(body.position,0.0)
	assert(mount.try_board(rider))
	var travel=restored.notebook._language.terminal.Travel
	assert(not travel.available(restored,mount) and not travel.available(restored,rider))
	assert(not travel.move_near(restored,mount,restored.entities.get_entity(ids[0])))
	assert(mount.has_passenger() and rider.is_attached())
	for f in [path,path+".bak",cfg]:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS F6 travel: real console, placement, ambiguity, physical refusal, reload ",root.size," @",hz)
	quit()
