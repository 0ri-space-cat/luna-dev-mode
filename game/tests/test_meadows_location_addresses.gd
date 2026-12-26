extends "res://tests/test_meadows_cursor_drag.gd"

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("FULLSCREEN",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	root.add_child(s)
	current_scene=s
	await frames(12)
	w=s.world
	var a=w.actor
	var fox=w._fox
	var label=w.hud.location_banner
	var route=w.route
	var cave=w.duplication_lake
	var ids=w.entities.list_ids()
	assert(route.resolve_address(w.LevelID).ok and route.resolve_address(Lake.ID).ok)
	assert(not route.resolve_address("UNREGISTERED").ok)
	assert(label.visible and label.text=="Большие луга" and not label.flash_id and not label._overlay.visible and label._captures.is_empty())
	assert(absf(label.position.x+label.size.x*.5-w.get_viewport_rect().size.x*.5)<4)
	assert(label.position.y> w.get_viewport_rect().size.y*.85)
	await seconds(3.2)
	assert(not label.visible)
	# Malformed catalog is rejected atomically.
	var bad={"locations":[{"id":"BAD","scene":Entry.resource_path,"entries":{"entry":[240,440]},"display_name":7}],"doors":[]}
	assert(not route.import_catalog(bad) and route.locations.has(Lake.ID))
	# Door address points to actual cave; blocking the destination must
	# not move the source, leak a title or remove a registered body.
	fox.set_parameter("ai_enabled",false)
	place(fox,Lake.ENTRY)
	fox.location_id=Lake.ID
	place(a,Lake.MEADOW_GATE)
	var before:Vector2=a.position
	press(KEY_E)
	await frames(3)
	assert(a.location_id==w.LevelID and a.position.distance_to(before)<2.0)
	assert(not label.visible)
	place(fox,Vector2(790,440))
	fox.location_id=w.LevelID
	# Even if a bad route appears in memory it cannot turn into a new room.
	route.door_destinations[cave.GATE_TO_LAKE]="TYPO"
	assert(not cave.travel(true))
	route.door_destinations[cave.GATE_TO_LAKE]=Lake.ID
	press(KEY_E)
	await frames(6)
	assert(a.location_id==Lake.ID and a.position.distance_to(Lake.ENTRY)<2.0)
	assert(label.visible and label.text=="Озеро дубликатов" and not label.flash_id)
	assert(w.entities.list_ids()==ids)
	await seconds(3.2)
	assert(not label.visible)
	place(a,Lake.CAVE_GATE)
	press(KEY_E)
	await frames(6)
	assert(a.location_id==w.LevelID and a.position.distance_to(Lake.MEADOW_RETURN)<2.0)
	assert(label.text=="Большие луга" and label.flash_id)
	while label.age<.90:await frames(1)
	assert(label.visible and label.text=="Большие луга" and label._overlay.visible)
	assert(label._wave.shader==label.Glitch.Wave and label._wave.get_shader_parameter("phase")>=0.0)
	assert(label._captures.size()==2 and label._overlay.texture==label._captures[false].get_texture())
	assert(label.self_modulate.a==0.0 and label._captures[false].size.x>50)
	while label.age<1.07:await frames(1)
	assert(label.visible and label.text==w.LevelID and label._overlay.visible and label._overlay.texture==label._captures[true].get_texture())
	assert(label._overlay.material.shader==label.ID_CHROMATIC and label._id_ink.get_shader_parameter("cel")==0.0)
	var fixed_origin:Vector2=label._overlay.position
	while label.age<1.35:await frames(1)
	assert(label.visible and label.text==w.LevelID and label._overlay.visible and label.self_modulate.a==0.0)
	assert(label._overlay.material.shader==label.ID_CHROMATIC and label._id_ink.get_shader_parameter("cel")>=1.0)
	assert(label._overlay.position==fixed_origin)
	assert(label._fit_id_size("A".repeat(96),17,1024)<17)
	var fit:int=label._fit_id_size("A".repeat(96),17,1024)
	assert(label.PIXEL.get_string_size("A".repeat(96),HORIZONTAL_ALIGNMENT_CENTER,-1,fit).x+24<=1024*.94)
	while label.age<1.90:await frames(1)
	assert(label.visible and label.text==w.LevelID and label._overlay.visible)
	while label.age<2.22:await frames(1)
	assert(label.visible and label.text=="Большие луга" and not label._overlay.visible)
	await seconds(1.0)
	assert(not label.visible and label._captures.is_empty() and label._overlay.texture==null)
	# Reentry into the cave uses its real address too, and no extra entity.
	place(a,Lake.MEADOW_GATE)
	press(KEY_E)
	await frames(6)
	await seconds(1.1)
	assert(label.visible and label.text==Lake.ID and w.entities.list_ids()==ids)
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	var fresh=Entry.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(saved))
	await frames(2)
	assert(fresh.actor.location_id==Lake.ID and fresh.hud.location_banner.text=="Озеро дубликатов")
	fresh.queue_free()
	await process_frame
	# The portable Door's isolated pocket records where Luna actually came
	# from. A cave entry must not be rewritten as meadow on save/return.
	w.cam.make_current()
	var door=w.luna_door
	place(a,Lake.ART.position+Vector2(490,650))
	await frames(5)
	assert(w.hud.activate_tool(door.ID))
	var drop:Vector2=a.position+Vector2(78,0)
	var screen:Vector2=w.get_viewport().get_canvas_transform()*drop
	click(s.frame.position+screen*s.frame.size/Vector2(s.game_viewport.size))
	await seconds(1.0)
	assert(door.near_home() and not w.tool_is_carried(door.ID))
	var return_at:Vector2=a.position
	press(KEY_E)
	await seconds(.66)
	assert(door.in_room and a.location_id==door.ROOM_ID)
	assert(not label.visible and not door._safe_home(Vector2(490,445),0.0))
	assert(w.save_meadow_profile())
	var room_save:Dictionary=Profile.make(w)
	var room_row:Dictionary=room_save.world.entities.filter(func(row):return row.id==a.entity_id)[0]
	assert(room_row.location_id==Lake.ID)
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(room_save))
	assert(restored.luna_door.in_room and restored.luna_door._return_location==Lake.ID)
	assert(restored.luna_door.leave(true))
	restored.luna_door.tick(1.0)
	assert(restored.actor.position.distance_to(return_at)<2 and restored.actor.location_id==Lake.ID)
	restored.queue_free()
	await process_frame
	print("MEADOWS LOCATION ADDRESSES OK: real routed gates, blocked/missing destination, timed title and true ID, persistence")
	quit()
