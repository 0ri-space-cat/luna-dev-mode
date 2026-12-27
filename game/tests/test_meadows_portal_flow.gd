extends "res://tests/test_meadows_cursor_drag.gd"
const Pair=preload("res://scripts/meadows/meadow_portal_pair.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Thermal=preload("res://scripts/skeleton/thermal_reactions_2d.gd")
const Fixture="res://tests/fixtures/meadow_portal_flow_catalog.json"
const SOURCE="QA_SPATIAL_TEMPLATE"
const DEST="QA_FLOW_OUTLET"
const SOURCE_MOUTH:=Vector2(5542,400)
const OUTLET_MOUTH:=Vector2(6600,400)
const FOX_START:=Vector2(6635,400)
const ITEM_START:=Vector2(6638,400)
const BLOCKED:=Vector2(6730,400)
var p:Node

func at(body:Node,point:Vector2):
	place(body,point)
	body.location_id=w._entity_location(point)
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	if is_instance_valid(p):p.forget_traveler(body)
	w.sync_location_recovery(body)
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

func stream()->Dictionary:return p.flow.streams.get(0,{})

func source_water():
	for water in w._water_volumes:
		if water.bounds.has_point(Vector2(5480,400)):return water
	return null

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("FULLSCREEN",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	s.location_catalog_path=Fixture
	root.add_child(s)
	current_scene=s
	await frames(12)
	w=s.world
	p=w.utility_artifacts.portals
	var a=w.actor
	var fox=w._fox
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("behavior_mode","IDLE"))
	assert(Travel.move_to_address(w,a,SOURCE,"entry"))
	w.cam.position_smoothing_enabled=false
	at(a,SOURCE_MOUTH+Vector2(65,0))
	await frames(3)
	assert(w.hud.activate_tool("portal-gun"))
	fire_portal(SOURCE_MOUTH,0)
	assert(p.pair_mask()==1 and p.endpoint_location(0)==SOURCE,str(p._points))
	assert(stream().is_empty())
	assert(Travel.move_to_address(w,a,DEST,"entry"))
	at(a,OUTLET_MOUTH+Vector2(-65,30))
	await frames(3)
	fire_portal(OUTLET_MOUTH,1)
	assert(p.pair_mask()==3 and p.endpoint_location(1)==DEST,str(p._points))
	assert(not stream().is_empty() and not p.flow.streams.has(1),str(p.flow.streams))
	assert(stream().speed>90. and stream().end.x>6669. and stream().end.x<6670.1,str(stream()))
	var water_count:int=w._water_volumes.size()
	assert(Travel.move_to_address(w,a,w.LevelID,"entry"))
	assert(Travel.move_to_address(w,fox,DEST,"entry"))
	at(fox,FOX_START)
	var item=w.create_meadow_consumable("QA_FLOW_PORTAL_DONUT","RAINBOW_DONUT",BLOCKED,0.)
	assert(is_instance_valid(item))
	var record=item.record
	var ids=w.entities.list_ids()
	# The real source is on another screen. A wall protects the item behind
	# it even though it is within the unobstructed jet's calculated reach.
	Thermal.apply(fox,"PYRO",5)
	assert(fox.thermal_state.get("mode")=="burn")
	await seconds(.25)
	assert(stream().contact==fox.entity_id and fox.is_alchemically_wet(),str([stream(),fox.thermal_state]))
	assert(fox._impulse_velocity.x>0. and fox.position.x>FOX_START.x)
	assert(item.position.distance_to(BLOCKED)<.1 and item._impulse_velocity==Vector2.ZERO)
	at(fox,FOX_START+Vector2(0,67))
	await seconds(.12)
	assert(stream().contact=="" and stream().end.x<6670.1 and item.position.distance_to(BLOCKED)<.1,str(stream()))
	at(item,ITEM_START)
	await seconds(.5)
	assert(stream().contact==item.entity_id and item.position.x>ITEM_START.x+5.,str([stream(),item.position]))
	assert(item.position.x<6670. and item.record==record and w.entities.list_ids()==ids)
	assert(w._water_volumes.size()==water_count,"output is not a fabricated pool")
	# Local source ice, actual current orientation and cessation invalidate
	# the derived outlet, not the existing pair or permanent object.
	var wet=source_water()
	assert(wet!=null)
	var current:Vector2=wet.flow
	assert(w.ice_support.freeze(Vector3(5529,400,wet.surface),SOURCE))
	at(item,ITEM_START)
	await seconds(.35)
	assert(stream().is_empty() and item.position.distance_to(ITEM_START)<.1 and p.pair_mask()==3)
	assert(w.ice_support.melt(Vector3(5529,400,wet.surface),SOURCE))
	await seconds(.25)
	assert(not stream().is_empty() and item.position.x>ITEM_START.x)
	wet.flow=Vector2.ZERO
	at(item,ITEM_START)
	await seconds(.25)
	assert(stream().is_empty() and item.position.distance_to(ITEM_START)<.1)
	wet.flow=-current
	await seconds(.25)
	assert(stream().is_empty() and item.position.distance_to(ITEM_START)<.1)
	wet.flow=current
	# World STOP pauses actual pressure and wetting, even if a visible
	# ribbon is still present. No timer or hidden extra stream is created.
	assert(w.world_clock.set_pace_scale(0.))
	at(item,ITEM_START+Vector2(0,67))
	at(fox,FOX_START)
	fox.thermal_state={}
	await seconds(.4)
	assert(not stream().is_empty() and stream().contact==fox.entity_id)
	assert(fox.position.distance_to(FOX_START)<.1 and fox.thermal_state.is_empty() and fox._impulse_velocity==Vector2.ZERO)
	assert(w.world_clock.set_pace_scale(1.))
	await seconds(.2)
	assert(fox.is_alchemically_wet() and fox._impulse_velocity.x>0.)
	# Saved endpoint/terrain/body state is sufficient to derive the outlet.
	assert(w.save_meadow_profile())
	var active:Dictionary=Profile.make(w)
	var old_points=p._points.duplicate()
	press(KEY_X)
	await frames(3)
	assert(p.pair_mask()==0 and stream().is_empty())
	var empty:Dictionary=Profile.make(w)
	assert(w.restore_meadow_profile(active))
	p=w.utility_artifacts.portals
	assert(p._points==old_points and not stream().is_empty() and w._water_volumes.size()==water_count)
	assert(w.restore_meadow_profile(empty))
	assert(p.pair_mask()==0 and stream().is_empty(),"restoring a missing endpoint must remove a live aperture")
	assert(Profile.load_scene(s,s.profile_path))
	s=current_scene
	w=s.world
	p=w.utility_artifacts.portals
	fox=w.entities.get_entity(fox.entity_id) if is_instance_valid(fox) else w._fox
	item=w.entities.get_entity("QA_FLOW_PORTAL_DONUT")
	assert(p._points==old_points and not stream().is_empty() and w._water_volumes.size()==water_count)
	assert(fox.is_alchemically_wet() and item!=null and w.entities.list_ids()==ids)
	# Exact ordinary clock and immutable checkpoints still own the body
	# state. Full absent-player simulation continues remote pressure.
	assert(w.world_clock.set_time_of_day(9.*60.))
	await seconds(1.1)
	var history=w.world_history
	assert(not history.selection(.1).is_empty())
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	press(KEY_Q)
	assert(w.utility_artifacts.time_forward.active())
	for i in 4000:
		await physics_frame
		if not w.utility_artifacts.time_forward.active():break
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED")
	assert(not history.selection().is_empty() and not stream().is_empty())
	w.utility_artifacts.time_direction="REWIND"
	assert(w.request_history_jump())
	await frames(9)
	s=current_scene
	w=s.world
	p=w.utility_artifacts.portals
	assert(p._points==old_points and not stream().is_empty() and w._water_volumes.size()==water_count)
	assert(w.entities.list_ids()==ids and w.entities.get_entity("QA_FLOW_PORTAL_DONUT")!=null)
	# The same law works without crossing a location. Replacing the source
	# with a dry aperture removes the stream immediately, not the pair.
	assert(w.hud.activate_tool("portal-gun"))
	press(KEY_X)
	await frames(2)
	assert(p.pair_mask()==0)
	a=w.actor
	assert(Travel.move_to_address(w,a,SOURCE,"entry"))
	w.cam.position_smoothing_enabled=false
	at(a,SOURCE_MOUTH+Vector2(65,0))
	await frames(3)
	fire_portal(SOURCE_MOUTH,0)
	at(a,Vector2(5608,460))
	await frames(3)
	var local_mouth:=Vector2(5665,400)
	fire_portal(local_mouth,1)
	assert(p.pair_mask()==3 and p.endpoint_location(0)==SOURCE and p.endpoint_location(1)==SOURCE)
	assert(not stream().is_empty())
	var local_item=w.create_meadow_consumable("QA_LOCAL_FLOW_DONUT","DONUT",Vector2(5700,400),0.)
	assert(local_item!=null)
	var local_start:Vector2=local_item.position
	await seconds(.35)
	assert(local_item.position.x>local_start.x+3. and stream().contact==local_item.entity_id)
	at(a,Vector2(5550,550))
	await frames(3)
	fire_portal(Vector2(5490,520),0)
	assert(p.pair_mask()==3 and stream().is_empty() and not p.flow.streams.has(1),str(p._points))
	at(local_item,local_start)
	await seconds(.25)
	assert(local_item.position.distance_to(local_start)<.1 and w._water_volumes.size()==water_count)
	print("PASS F6 portal water pressure: local/remote floor mouths, real bodies, wall/ice/STOP, profile and FORWARD/REWIND ",hz)
	quit()
