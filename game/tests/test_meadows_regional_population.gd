extends SceneTree
# Public F6 host; 60 actual authored residents in five ordinary screens.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Store=preload("res://scripts/runtime2d/save_store_2d.gd")
const Fixture="res://tests/fixtures/meadow_regional_population_catalog.json"
const CONTACT_TURTLE="LEVEL_SCALE_2_TURTLE"
const CONTACT_FOX="LEVEL_SCALE_2_FOX"
const DISTANT_TURTLE="LEVEL_SCALE_4_TURTLE"
var hz:=60
var w:Node

# Same 84-body real load fixture; optional derivatives add a single distant
# static or source-bound airflow, generated from the same base by QA tooling.
func fixture_path()->String:
	for mode in ["static","breath"]:
		if "--regional-air="+mode in OS.get_cmdline_user_args():
			return "res://tests/fixtures/meadow_regional_air_"+mode+"_generated.json"
	return Fixture

func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame

func place(body:Body,at:Vector2):
	body.position=at
	body.location_id=w._entity_location(at)
	body.motion.reset_on_surface(at,0.)
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
	w.sync_location_recovery(body)

func check_catalog():
	var catalog:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(fixture_path()))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(catalog) and space.import_catalog(catalog,router),space.last_error)
	assert(space.population.size()==60 and space.regions.size()==7)
	var baseline:Dictionary=space.population.duplicate(true)
	var local:Dictionary=catalog.duplicate(true)
	local.locations.back().entities.append({"id":"LEVEL_LOCAL_OVER","form":"donut","point":[7350,-600]})
	assert(router.import_catalog(local) and not space.import_catalog(local,router))
	assert(space.last_error.contains("screen budget") and space.population==baseline)
	var total:Dictionary=catalog.duplicate(true)
	var row:Dictionary=total.locations.back().duplicate(true)
	row.id="QA_POP_06"
	row.entries={"entry":[7980,-520]}
	row.spatial.bounds=[7800,-1000,1200,800]
	row.spatial.outline=[[7880,-760],[8900,-760],[8900,-300],[7880,-300]]
	row.spatial.camera_anchor=[8400,-570]
	row.spatial.erase("air_fields")
	row.entities=[{"id":"LEVEL_WORLD_OVER","form":"donut","point":[8100,-400]}]
	total.locations.append(row)
	assert(router.import_catalog(total) and not space.import_catalog(total,router))
	assert(space.last_error.contains("world budget") and space.population==baseline)
	assert(router.import_catalog(catalog) and space.import_catalog(catalog,router))

# The cached floor is a hint, not an ownership lease. Compare the old
# integrator directly after a support moves, disappears or is replaced.
func compare_stationary_path():
	var slow:=Body.ElevationMotion.new()
	var fast:=Body.ElevationMotion.new()
	fast.fast_stationary=true
	var at:=Vector2(50,50)
	var floor:Dictionary={"bounds":Rect2(0,0,100,100),"height":0.0}
	var top:Dictionary={"bounds":Rect2(20,20,60,60),"height":40.0,"safe":false}
	var supports:Array[Dictionary]=[floor,top]
	for motion in [slow,fast]:
		motion.reset_on_surface(at,0.)
		motion.elevation=40.
	for i in 80:
		if i==5:supports.reverse() # cache index now refers to a different surface
		if i==10:top.height=30. # carrier moves down before body moves
		if i==20:supports.erase(top) # actual removal, no stale support
		for motion in [slow,fast]:
			motion.step(at,at,1./60.,-620.,supports)
		assert(slow.snapshot()==fast.snapshot(),str([i,slow.snapshot(),fast.snapshot()]))
	assert(slow.grounded and slow.elevation==0.0)
	for motion in [slow,fast]:motion.step(at,at,.1,80.,supports)
	assert(not fast.grounded and slow.snapshot()==fast.snapshot())
	var stair:Dictionary={"bounds":Rect2(55,20,45,60),"height":5.,"walk_up":true,"stair_step":true}
	supports.append(stair)
	for motion in [slow,fast]:
		motion.reset_on_surface(at,0.)
		motion.step(at,Vector2(70,50),.15,-620.,supports)
	assert(slow.elevation==5. and slow.snapshot()==fast.snapshot())

# A moving body receives the exact same support exit and recovery anchor
# as the old union solver. Concave floors and gaps may never shortcut.
func compare_moving_convex_path():
	var slow:=Body.ElevationMotion.new()
	var fast:=Body.ElevationMotion.new()
	fast.fast_stationary=true
	var convex:=PackedVector2Array([Vector2(0,0),Vector2(100,0),Vector2(90,100),Vector2(10,100)])
	var concave:=PackedVector2Array([Vector2(0,0),Vector2(100,0),Vector2(100,100),Vector2(60,100),Vector2(60,40),Vector2(40,40),Vector2(40,100),Vector2(0,100)])
	var star:=PackedVector2Array([Vector2(0,0),Vector2(100,100),Vector2(0,100),Vector2(100,0)])
	assert(Body.ElevationMotion.verified_convex_outline(convex))
	assert(not Body.ElevationMotion.verified_convex_outline(concave) and not Body.ElevationMotion.verified_convex_outline(star))
	var a:Dictionary={"bounds":Rect2(0,0,100,100),"height":0.0,"outline":convex,"convex_outline":true}
	var b:Dictionary={"bounds":Rect2(110,0,100,100),"height":0.0}
	var supports:Array[Dictionary]=[a,b]
	for motion in [slow,fast]:motion.reset_on_surface(Vector2(30,26),0.)
	for i in 70:
		var from:=Vector2(30.+i*.75,26.+i*.65)
		var to:=from+Vector2(.75,.65)
		if i==15:supports.reverse() # cache points to a different actual floor
		for motion in [slow,fast]:motion.step(from,to,1./60.,-620.,supports)
		assert(slow.snapshot()==fast.snapshot(),str([i,slow.snapshot(),fast.snapshot()]))
	# A concave shape cannot span the missing strip, nor can a gap.
	a.outline=concave
	a.erase("convex_outline")
	# The old integrator hung when t=0 landed on the same concave
	# polygon after leaving its first lobe. F6 must fall through the gap.
	for pair in [[Vector2(25,70),Vector2(75,70)],[Vector2(75,70),Vector2(25,70)]]:
		fast.reset_on_surface(pair[0],0.)
		fast.step(pair[0],pair[1],.15,-620.,supports)
		assert(not fast.grounded and is_equal_approx(fast.elevation,-3.41775),str(fast.snapshot()))
	for motion in [slow,fast]:
		motion.reset_on_surface(Vector2(80,20),0.)
		motion.step(Vector2(80,20),Vector2(120,20),.15,-620.,supports)
	assert(slow.snapshot()==fast.snapshot() and not fast.grounded)

# The compact mask changes neither native collision bits nor the analytic
# wall rectangles. Compare dynamically at different heights, including
# same-frame replacement and private room geometry.
func compare_native_mask(body:Body):
	var provider:=body.motion_mask_provider
	assert(provider.is_valid())
	var rules:Array[Dictionary]=w.native_mask_rules(body)
	assert(rules.size()<w._walls.size()/5,str([rules.size(),w._walls.size()]))
	var original:=body.walls
	var gate:Dictionary={"bounds":Rect2(12000,12000,20,20),"height":30.0,"layer":64,"ghost_permeable":true}
	var slab:Dictionary={"bounds":Rect2(12000,12000,20,20),"bottom":45.0,"height":80.0,"layer":128}
	for wall in [gate,slab]:
		w._walls.append(wall)
		w.invalidate_native_mask_rules()
		for ghost in [false,true]:
			body.ghost_phased=ghost
			for feet in [-10.,0.,30.,50.,80.,250.,260.]:
				body.motion_mask_provider=provider
				body._update_wall_mask(feet)
				var compressed:=body.collision_mask
				body.motion_mask_provider=Callable()
				body._update_wall_mask(feet)
				assert(compressed==body.collision_mask,str([feet,ghost,compressed,body.collision_mask]))
		w._walls.erase(wall)
		w.invalidate_native_mask_rules()
	body.ghost_phased=false
	body.motion_mask_provider=provider
	var private:Array[Dictionary]=[gate]
	body.walls=private
	assert(w.native_mask_rules(body)==private)
	body.walls=original
	body._update_wall_mask(body.motion.elevation)

# Optional reproducible comparison of actual physical profile rows before,
# after the complete FORWARD and after REWIND, not a synthetic replay.
func proof_snapshot(path:String,stage:String)->void:
	if path.is_empty():return
	var state:=Profile.make(w)
	assert(not state.is_empty())
	var file:=FileAccess.open(path+"_"+stage+".json",FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"world":state.world,"regeneration":state.regeneration,"clock":w.world_clock.snapshot()}, "",true,true))

func _test():
	var proof:=OS.get_environment("LUNA_REGIONAL_STATE_PROOF")
	if not proof.is_empty():seed(123456)
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	check_catalog()
	compare_stationary_path()
	compare_moving_convex_path()
	print("QA exact support and gap laws OK")
	var host:=Session.instantiate()
	host.location_catalog_path=fixture_path()
	host.profile_path="user://scale_%d_%d.json"%[OS.get_process_id(),hz]
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(w.spatial.population.size()==60 and w._entity_limit()==84)
	assert(w.entities.count_live()>60 and w.actor.location_id==w.LevelID)
	compare_native_mask(w.actor)
	print("QA native mask compact rules: ",w.native_mask_rules(w.actor).size(),"/",w._walls.size())
	var fox:Body=w.entities.get_entity(CONTACT_FOX)
	var turtle:Body=w.entities.get_entity(CONTACT_TURTLE)
	var distant:Body=w.entities.get_entity(DISTANT_TURTLE)
	for b:Body in [fox,turtle]:
		assert(b.set_parameter("ai_enabled",false) and b.set_parameter("behavior_mode","IDLE"))
	var origin:=Vector2(8250,445)
	place(fox,origin)
	place(turtle,origin+Vector2(26.,0.))
	var start:=turtle.position
	var distant_start:=distant.position
	assert(fox.apply_impulse(Vector2(160,0)*fox._total_mass()))
	await frames(.65)
	assert(turtle.position.x>start.x+2.,"offscreen native body contact did not transfer force")
	assert(fox.position.distance_to(turtle.position)>=fox.foot_radius()+turtle.foot_radius()-1.6)
	await frames(2.)
	assert(distant.position.distance_to(distant_start)>2.,"other region's AI must not sleep because camera is away")
	var compared:int=w._body_contacts.last_contacts_considered
	var all:int=w._body_contacts.last_all_pairs
	assert(all>1500 and compared<all/5,str([compared,all]))
	# Keep the normal reserve for inventory/copies etc. Fill it with actual
	# items at legal dry placements in separate regions and reject overflow.
	var made:=0
	var extras: Array[Vector2]=[]
	for location in w.spatial.regions:
		var region:Dictionary=w.spatial.regions[location]
		if region.kind!="POLYGON":continue
		for i in 12:
			extras.append(region.bounds.position+Vector2(300+i*60,430))
	for at in extras:
		if w.entities.count_live()==w._entity_limit():break
		var b:Body=w.create_meadow_consumable("QA_SCALE_ITEM_%d"%made,"DONUT",at,0.)
		if b!=null:made+=1
	assert(made>5 and w.entities.count_live()==84,str(w.entities.count_live()))
	assert(w.create_meadow_consumable("QA_SCALE_OVER","DONUT",Vector2(8650,660),0.)==null)
	await frames(.15)
	compared=w._body_contacts.last_contacts_considered
	all=w._body_contacts.last_all_pairs
	assert(all>3000 and compared<all/5,str([compared,all]))
	# Resting food and drinks use one exact ground step at high pace, but
	# a real new impulse revokes the optimization immediately offscreen.
	var food:Body=w.entities.get_entity("LEVEL_SCALE_1_ITEM_0")
	var drink:Body=w.entities.get_entity("LEVEL_SCALE_1_ITEM_1")
	assert(food._can_coalesce_resting_consumable() and drink._can_coalesce_resting_consumable())
	var item_start:=food.position
	assert(w.world_clock.set_pace_scale(4.))
	assert(food.apply_impulse(Vector2(70,0)*food._total_mass()))
	assert(not food._can_coalesce_resting_consumable())
	await frames(.15)
	assert(food.position.x>item_start.x+7. and food.motion.grounded)
	assert(w.world_clock.set_pace_scale(1.))
	# Exact address move does not evict, slow down or recreate the resident.
	var ids:Array=w.entities.list_ids()
	assert(Travel.move_to_address(w,fox,w.LevelID,"from_template") and fox.location_id==w.LevelID)
	assert(w.entities.list_ids()==ids)
	assert(w.world_clock.set_time_of_day(1079.))
	await frames(.2)
	var past_mass:=3.0
	assert(fox.set_parameter("mass",past_mass))
	assert(w.save_meadow_profile())
	var saved:=Store.new().read_snapshot(host.profile_path)
	assert(saved.world.entities.size()==84)
	var over:Dictionary=saved.duplicate(true)
	var extra:Dictionary=over.world.entities.back().duplicate(true)
	extra.id="QA_FORGED_EXTRA_BODY"
	over.world.entities.append(extra)
	assert(not w.restore_meadow_profile(over) and w.entities.list_ids()==ids)
	var encoded:=JSON.stringify(saved,"",true,true).to_utf8_buffer().size()
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.3)
	host=current_scene
	w=host.world
	assert(w.entities.list_ids()==ids and w.entities.get_entity(CONTACT_FOX).location_id==w.LevelID)
	assert(w.entities.get_entity(CONTACT_FOX).get_parameter("mass")==past_mass)
	assert(w.world_clock.set_time_of_day(1079.))
	# A complete ordinary hour remains in the bounded history even with
	# all 84 live bodies. Sustained pace uses the real simulation.
	await frames(1.05)
	var history=w.world_history
	assert(history.count()>=2)
	var past:Dictionary=history.selection(.05)
	assert(not past.is_empty())
	var stamp:float=past.stamp
	assert(w.world_clock.set_pace_scale(4.))
	while history.now<stamp+60.2:
		await physics_frame
	assert(history.count()>55 and not history.selection().is_empty(),str([history.count(),history.bytes,encoded]))
	var history_bytes:int=history.bytes
	print("QA full ordinary history: ",history.count()," records / ",history_bytes," bytes")
	assert(w.entities.list_ids()==ids)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="REWIND"
	assert(w.request_history_jump())
	await frames(.3)
	w=current_scene.world
	assert(w.entities.list_ids()==ids and w.entities.get_entity(CONTACT_FOX).location_id==w.LevelID)
	assert(w.entities.get_entity(CONTACT_FOX).get_parameter("mass")==past_mass)
	assert(w.world_clock.minute_of_day()<1083)
	# FORWARD also uses the actual remote bodies and clock. As intended,
	# new checkpoints are suppressed during the absent-player transaction.
	history=w.world_history
	var forward_pace:=float(OS.get_environment("LUNA_REGIONAL_FORWARD_PACE"))
	if forward_pace<=0.:forward_pace=4.
	assert(w.world_clock.set_pace_scale(forward_pace))
	await frames(.4)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	if not proof.is_empty():w.utility_artifacts.time_forward._rng.seed=234567
	proof_snapshot(proof,"before")
	var start_minute:float=w.world_clock.minute_of_day()
	var forward_start:=Time.get_ticks_msec()
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=KEY_E
		e.physical_keycode=KEY_E
		e.pressed=down
		w._input(e)
	assert(w.utility_artifacts.time_forward.active())
	for i in 4000:
		await physics_frame
		if not w.utility_artifacts.time_forward.active():break
	assert(not w.utility_artifacts.time_forward.active())
	if w.utility_artifacts.time_forward.last_result!="COMPLETED":
		push_error("QA regional FORWARD "+w.utility_artifacts.time_forward.last_result+" after "+str(Time.get_ticks_msec()-forward_start)+" ms")
		quit(1)
		return
	print("QA actual FORWARD wall msec: ",Time.get_ticks_msec()-forward_start," pace ",forward_pace)
	assert(w.world_clock.minute_of_day()-start_minute>=59.)
	assert(w.entities.list_ids()==ids and not history.selection().is_empty())
	proof_snapshot(proof,"after")
	w.utility_artifacts.time_direction="REWIND"
	assert(w.request_history_jump())
	await frames(.3)
	w=current_scene.world
	assert(w.entities.list_ids()==ids and w.entities.get_entity(CONTACT_FOX).location_id==w.LevelID)
	assert(w.world_clock.minute_of_day()<1085)
	proof_snapshot(proof,"rewind")
	print("PASS F6 regional population: 84 live bodies, contact pairs ",compared,"/",all,", profile bytes ",encoded,", full history bytes ",history_bytes,", ",hz," Hz")
	quit()
