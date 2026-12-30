extends "res://tests/test_meadows_cursor_drag.gd"
const Pair=preload("res://scripts/meadows/meadow_portal_pair.gd")
const MEADOW_MOUTH:=Vector2(531,470)
const LAKE_MOUTH:=Vector2(2650,650)
var p:Node

func at(body:Node,point:Vector2):
	place(body,point)
	body.location_id=w._entity_location(point)
	if is_instance_valid(p):p.forget_traveler(body)
	if body==w.actor:
		w._update_camera()
		w.cam.force_update_scroll()

func fire_portal(point:Vector2,slot:int):
	var local:Vector2=w.get_viewport().get_canvas_transform()*point
	var outer:Vector2=s.frame.position+local*s.frame.size/Vector2(s.game_viewport.size)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=outer
		e.button_index=MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT
		e.pressed=down
		root.push_input(e,true)

func local_screen(point:Vector2)->Vector2:
	return w.get_viewport().get_canvas_transform()*point

func aim_world(point:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=s.frame.position+local_screen(point)*s.frame.size/Vector2(s.game_viewport.size)
	root.push_input(e,true)

func snap(name:String):
	var d:=OS.get_environment("LUNA_CROSS_PORTAL_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	assert(root.get_texture().get_image().save_png(d.path_join(name+".png"))==OK)

func approach(point:Vector2):
	at(w.actor,point-Vector2(44,0))
	p.reset_traveler_trace()
	await frames(3)
	w.set_test_input(Vector2.RIGHT)
	for i in hz:
		await physics_frame
		if p.phase==Pair.Phase.CROSSING:break
	w.set_test_input(Vector2.ZERO)
	assert(p.phase==Pair.Phase.CROSSING,"real crossing should start")

func cross_to(destination:String):
	assert(not p.near_pair and p.duration>1.5 and p.duration<=5.0)
	var time:float=p.duration
	var old_location:String=w.actor.location_id
	await seconds(.6)
	assert(p.phase==Pair.Phase.CROSSING and not w.actor.visible and w.actor.location_id==old_location)
	assert(not w.save_meadow_profile())
	for i in ceili(time*hz)+10:
		await physics_frame
		if p.phase==Pair.Phase.FLOOR_FLIGHT:break
	assert(p.phase==Pair.Phase.FLOOR_FLIGHT and w.actor.location_id==destination and w.actor.visible)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*2:
		await physics_frame
		if p.phase==Pair.Phase.READY:break
	w.set_test_input(Vector2.ZERO)
	assert(p.phase==Pair.Phase.READY and w.actor.location_id==destination)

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
	p=w.utility_artifacts.portals
	var a=w.actor
	var fox=w._fox
	fox.set_parameter("ai_enabled",false)
	at(fox,Vector2(820,455))
	var ids=w.entities.list_ids()
	var items=w.backpack.items.duplicate()
	w.cam.position_smoothing_enabled=false
	at(a,MEADOW_MOUTH+Vector2(0,80))
	await frames(3)
	assert(w.hud.activate_tool("portal-gun"))
	fire_portal(MEADOW_MOUTH,0)
	assert(p.pair_mask()==1 and p.endpoint_location(0)==w.LevelID)
	# At an ordinary approach distance, an intentional orange shot
	# elsewhere is unchanged, and aiming at the genuine doorway
	# chooses E traversal. At the physical threshold it also works
	# with the existing stale pointer from the portal shot.
	at(a,Lake.MEADOW_GATE-Vector2(45,0));await frames(3)
	assert(w._interaction_context(local_screen(a.position-Vector2(120,0)))=="PORTAL_ORANGE")
	assert(w._interaction_context(local_screen(Lake.MEADOW_GATE-Vector2(0,24)))=="LAKE")
	at(a,Lake.MEADOW_GATE)
	await snap("01-meadow-arrival-gate")
	press(KEY_E)
	await frames(8)
	assert(a.location_id==Lake.ID and p.pair_mask()==1)
	await snap("02-lake-after-E")
	at(a,LAKE_MOUTH-Vector2(75,0))
	await frames(3)
	fire_portal(LAKE_MOUTH,1)
	assert(p.pair_mask()==3 and p.endpoint_location(1)==Lake.ID,str(p._points))
	assert(p._optics[0]._sky.texture==p._optics[0]._cave_roof)
	assert(p._optics[1]._sky.texture==p._optics[1]._meadow_sky)
	# Occupied exit prevents entry even across two physically separate places.
	at(fox,MEADOW_MOUTH)
	assert(p._arrival_size(a,1)<0.0)
	at(fox,Vector2(820,455))
	await approach(LAKE_MOUTH)
	await cross_to(w.LevelID)
	assert(w.cam.limit_right==w.CAMERA_ART.end.x and not w.duplication_lake._presenting_cave)
	assert(a==w.actor and w.entities.list_ids()==ids and w.backpack.items==items)
	await approach(MEADOW_MOUTH)
	await cross_to(Lake.ID)
	assert(w.cam.limit_left==int(Lake.ART.position.x) and w.duplication_lake._presenting_cave)
	assert(a.emergency_anchor.x>Lake.ART.position.x)
	at(a,Lake.ART.position+Vector2(810,700))
	await frames(3)
	# A loose item travels in the same simulation, no additional record or pocket
	# is created. Unlike Luna it does not take over the camera or block input.
	var item=w.create_meadow_consumable("PORTAL_CROSS_DONUT","DONUT",MEADOW_MOUTH-Vector2(44,0),0.0)
	assert(is_instance_valid(item))
	item.set_parameter("gravity_scale",.6)
	var record=item.record
	var count=w.entities.list_ids().size()
	p.reset_traveler_trace()
	await frames(3)
	assert(item.apply_impulse(Vector2(148,0)*item._total_mass(),0.0))
	for i in hz:
		await physics_frame
		if p._other_routes.has(item.get_instance_id()):break
	assert(p._other_routes.has(item.get_instance_id()) and item.stowed and not p.takes_input())
	assert(not w.save_meadow_profile())
	await seconds(.5)
	assert(item.location_id==w.LevelID and item.stowed)
	var item_trip:Dictionary=p._other_routes[item.get_instance_id()]
	await seconds(float(item_trip.remaining)+.1)
	assert(not item.stowed and item.location_id==Lake.ID and item.record==record and w.entities.list_ids().size()==count)
	assert(item.position.distance_to(LAKE_MOUTH)<22 and item._impulse_velocity.x>0)
	# A newly occupied exit during a fox crossing returns the same body.
	at(item,Lake.ART.position+Vector2(880,620))
	at(fox,MEADOW_MOUTH-Vector2(44,0))
	var fox_record=fox.record
	var fox_components:Dictionary=fox.record.get_components().duplicate(true)
	assert(fox.set_parameter("gravity_scale",.8))
	p.reset_traveler_trace()
	await frames(3)
	assert(fox.apply_impulse(Vector2(165,0)*fox._total_mass(),0.0))
	for i in hz:
		await physics_frame
		if p._other_routes.has(fox.get_instance_id()):break
	assert(fox.stowed and p._other_routes.has(fox.get_instance_id()))
	at(a,LAKE_MOUTH)
	var fox_trip:Dictionary=p._other_routes[fox.get_instance_id()]
	await seconds(float(fox_trip.remaining)+.15)
	assert(not fox.stowed and fox.location_id==w.LevelID and not p.has_pending_routes())
	at(a,Lake.ART.position+Vector2(810,700))
	at(fox,MEADOW_MOUTH-Vector2(44,0))
	p.reset_traveler_trace()
	await frames(3)
	assert(fox.apply_impulse(Vector2(165,0)*fox._total_mass(),0.0))
	for i in hz:
		await physics_frame
		if p._other_routes.has(fox.get_instance_id()):break
	assert(fox.stowed and p._other_routes.has(fox.get_instance_id()))
	fox_trip=p._other_routes[fox.get_instance_id()]
	await seconds(float(fox_trip.remaining)+.1)
	assert(not fox.stowed and fox.location_id==Lake.ID and fox.record==fox_record and fox.record.get_components()==fox_components)
	assert(absf(float(fox.get_parameter("gravity_scale"))-.8)<.001 and fox.get_meta(&"meadow_foreign_patrol",false))
	# Deletion of the pair during the reverse trip returns her to the
	# cave, not the meadow, and never deletes the item or living creature.
	at(fox,LAKE_MOUTH-Vector2(44,0))
	p.reset_traveler_trace()
	await frames(3)
	assert(fox.apply_impulse(Vector2(165,0)*fox._total_mass(),0.0))
	for i in hz:
		await physics_frame
		if p._other_routes.has(fox.get_instance_id()):break
	assert(fox.stowed and p._other_routes.has(fox.get_instance_id()))
	press(KEY_X)
	await frames(3)
	assert(not fox.stowed and fox.location_id==Lake.ID and not p.has_pending_routes() and p.pair_mask()==0)
	assert(w.entities.get_entity(fox.entity_id)==fox and w.entities.get_entity(item.entity_id)==item)
	at(fox,Lake.ART.position+Vector2(720,675))
	# Reconnect physically in both locations, save and validate both endpoint IDs.
	at(a,LAKE_MOUTH-Vector2(75,0))
	await frames(3)
	fire_portal(LAKE_MOUTH,1)
	at(a,Lake.CAVE_GATE+Vector2(45,0))
	await frames(3)
	aim_world(Lake.CAVE_GATE-Vector2(0,24))
	assert(w._interaction_context(local_screen(Lake.CAVE_GATE-Vector2(0,24)))=="LAKE")
	press(KEY_E)
	await frames(8)
	assert(a.location_id==w.LevelID)
	await snap("03-meadow-return-E")
	at(a,MEADOW_MOUTH+Vector2(0,80))
	await frames(3)
	fire_portal(MEADOW_MOUTH,0)
	assert(p.pair_mask()==3)
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	assert(saved.portals[0].location_id==w.LevelID and saved.portals[1].location_id==Lake.ID)
	var bad:=saved.duplicate(true)
	bad.portals[1].location_id=w.LevelID
	assert(not Profile._portals_valid(bad.portals,p))
	var migrated:=saved.duplicate(true)
	for row in migrated.portals:row.erase("location_id")
	assert(Profile._portals_valid(migrated.portals,p))
	var fresh=Entry.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(migrated))
	assert(fresh.utility_artifacts.portals.endpoint_location(1)==Lake.ID)
	assert(fresh.entities.get_entity(item.entity_id).location_id==Lake.ID)
	var restored_fox=fresh.entities.get_entity(fox.entity_id)
	assert(restored_fox.location_id==Lake.ID and restored_fox.get_meta(&"meadow_foreign_patrol",false))
	assert(restored_fox.emergency_anchor.x>Lake.ART.position.x)
	assert(restored_fox.set_parameter("alive",false))
	restored_fox.death_remaining=0.0
	await frames(2)
	assert(restored_fox.get_parameter("alive") and restored_fox.location_id==w.LevelID and not restored_fox.get_meta(&"meadow_foreign_patrol",true))
	assert(restored_fox.record.get_components()==fox_components)
	fresh.queue_free()
	await process_frame
	w.cam.make_current()
	# Actual remote crossing cancellation has the established fall/recovery
	# pathway; no stranded observer or camera in the other location.
	await approach(MEADOW_MOUTH)
	press(KEY_X)
	assert(p.phase==Pair.Phase.DISCONNECTED and not w.save_meadow_profile())
	p.tick(Pair.WORLD_DISCONNECT+.01)
	assert(p.phase==Pair.Phase.FALL and not w.hud.visible)
	press(KEY_ESCAPE)
	await frames(3)
	assert(a.visible and a.location_id==w.LevelID and w.cam.limit_right==w.CAMERA_ART.end.x and p.phase==Pair.Phase.READY)
	print("MEADOWS CROSS PORTALS OK: actual gate placement, both crossings, independent item/fox, cancellation and profile")
	quit()
