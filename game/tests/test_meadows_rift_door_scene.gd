extends "res://tests/test_meadows_rift_ground.gd"
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var doc:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(doc) and space.import_catalog(doc,router))
	assert(space.rift_destinations()==[Lake.ID,"ET_MEADOWS_ART_TEST"])
	# A secret/unnamed polygon cannot opt into this accidental route.
	var bad:Dictionary=doc.duplicate(true)
	for row:Dictionary in bad.locations:
		if row.id==Region:row.spatial.rift_destination=true
	assert(router.import_catalog(bad) and not space.import_catalog(bad,router))
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_door_directed_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,450))
	await frames(.15)
	if "--qa-door-framing" in OS.get_cmdline_user_args():
		await dip("luna-door")
		place(w.actor,Vector2(5330,635))
		await frames(.15)
		w.cam.force_update_scroll()
		assert(w._tool_floor_clear("luna-door",Vector2(5400,560),0.))
		await drag(w.hud.tool_center(),screen(Vector2(5400,560)))
		await frames(1.)
		assert(not w.tool_is_carried("luna-door") and w.hud.activate_tool("time-button"))
	else:
		await setup_tool("luna-door")
	var door=w.luna_door
	var address=door.addresses
	var root_location:String=address.root_row().location
	var initial_target:String=address.root_target()
	var id:String=w.actor.entity_id
	var ids:Array=w.entities.list_ids()
	assert(root_location==Region and initial_target==door.ROOM_ID and door.near_home())
	print("CLIP_BEGIN door ",Engine.get_process_frames())
	var base_z:int=w.actor.z_index
	var base_scale:Vector2=w.moon.scale
	var entry_walk:=false
	var exit_walk:=false
	var entry_inside:=false
	var exit_inside:=false
	arm("luna-door",1)
	for i in hz*4:
		await physics_frame
		if address.busy():
			assert(w.moon.scale==base_scale,"no character shrinking during door passage")
			if w.actor.location_id==Region:
				entry_walk=entry_walk or w.moon.visual_state=="walk"
				entry_inside=entry_inside or (is_instance_valid(address._foreground) and w.moon.direction==&"north")
			else:
				exit_walk=exit_walk or w.moon.visual_state=="walk"
				exit_inside=exit_inside or (is_instance_valid(address._foreground) and w.moon.direction==&"south")
			assert(address._vanishing.is_empty(),"exit must not vanish before walking out")
		if w.actor.location_id!=Region and not door.running():break
	assert(entry_walk and exit_walk and entry_inside and exit_inside,str([entry_walk,exit_walk,entry_inside,exit_inside]))
	assert(w.actor.z_index==base_z and w.moon.scale==base_scale and is_equal_approx(w.moon.modulate.a,1.))
	assert(w.actor.location_id==Lake.ID and not address.active() and address.ends.is_empty())
	assert(w.actor.entity_id==id and w.entities.list_ids()==ids)
	assert(address.nearest().is_empty() and not w.tool_is_carried("luna-door"))
	assert(not w.route.door_destinations.has(address.PREFIX+"1"))
	assert(address._vanishing.size()==1)
	print("DOOR LAKE reached ",w.actor.position," exit glitch started")
	await frames(.65)
	assert(address.root_target()==initial_target and address._vanishing.is_empty())
	assert(not door.enter()) # the exit genuinely ceased to exist
	print("CLIP_END door ",Engine.get_process_frames())
	# Full profile validates compiled public destinations but cannot bring
	# back a disappeared exit. The original deployed root still exists.
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	door=w.luna_door
	address=door.addresses
	assert(w.actor.location_id==Lake.ID and not address.active() and address.nearest().is_empty())
	assert(not door.enter() and address.root_row().location==Region and not w.tool_is_carried("luna-door"))
	assert(w.entities.list_ids()==ids and address.root_target()==initial_target)
	# Ordinary geography remains traversable; test cleanup uses the same
	# authored travel entry instead of recreating the vanished end.
	assert(Travel.move_to_address(w,w.actor,Region))
	assert(address.root_row().location==Region)
	print("PASS F6 RIFT DOOR: actual public lake travel, one-way exit deregistration + shared glitch, saved absence, original door and bodies intact")
	host.queue_free()
	await process_frame
	quit()
