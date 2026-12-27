extends "res://tests/test_meadows_rift_ground.gd"
# Real placement -> real route -> same body on real exit, including
# corruption under a stationary body; no forced trace or fake cutscene.
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_portal_directed_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,450))
	var fox:Node=w._fox
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	place(fox,Vector2(5480,495))
	await frames(.2)
	await setup_tool("portal-gun")
	place(w.actor,Vector2(5180,450))
	var p=w.utility_artifacts.portals
	var start:Vector2=w.actor.position
	var fox_start:Vector2=fox.position
	var ids:Array=w.entities.list_ids()
	var seen_other:=false
	var seen_actor:=false
	var distinct:Dictionary={}
	var traversals:Array=[]
	p.traversed.connect(func(slot:int):traversals.append([slot,w.actor.position,fox.position]))
	print("CLIP_BEGIN portal ",Engine.get_process_frames())
	arm("portal-gun",7289)
	var finished:=false
	for i in hz*16:
		await physics_frame
		for point:Vector3 in p._points:
			if point.is_finite():distinct[point]=true
		if p._other_routes.has(fox.get_instance_id()):
			seen_other=true
			assert(fox.stowed and p._other_routes[fox.get_instance_id()].rift_open)
			assert(w.entities.get_entity(fox.entity_id)==fox)
		if p.phase==p.Phase.CROSSING and p._route.get("rift_open",false):
			seen_actor=true
		var seq:Dictionary=w.rift.states[Rift.tool_key("portal-gun")].get("sequence",{})
		if seen_other and seen_actor and traversals.size()>=2 and not p.has_pending_routes() and seq.is_empty():
			finished=true
			break
	assert(finished and distinct.size()>=5,str([seen_other,seen_actor,traversals,distinct,p.phase,w.rift.states[Rift.tool_key("portal-gun")]]))
	assert(w.actor.position.distance_to(start)>30. and fox.position.distance_to(fox_start)>30. and not fox.stowed)
	assert(w.entities.list_ids()==ids and fox==w.entities.get_entity(fox.entity_id))
	assert(w.actor.location_id==Region and fox.location_id==Region)
	assert(w.save_meadow_profile())
	print("CLIP_END portal ",Engine.get_process_frames())
	print("PASS F6 PORTAL CHOREOGRAPHY: ",distinct.size()," real mouth coordinates, ",traversals.size()," real crossings, same identities, arrival and save")
	host.queue_free()
	await process_frame
	quit()
