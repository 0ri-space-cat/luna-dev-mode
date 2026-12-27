extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Pair=preload("res://scripts/meadows/meadow_portal_pair.gd")
const Fixture:="res://tests/fixtures/meadow_terrace_catalog.json"
const ID:="QA_SPATIAL_TEMPLATE"
var hz:=60
var w:Node
var host:Node

func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func key(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		w._input(e)
func place(body:Node,at:Vector2,height:float):
	body.position=at
	body.motion.reset_on_surface(at,height)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func click_at(point:Vector2,height:float,button:MouseButton):
	var e:=InputEventMouseButton.new()
	e.position=w.get_viewport().get_canvas_transform()*(point-Vector2(0,height))
	e.button_index=button
	e.pressed=true
	w._input(e)
func drag(source:Vector2,target:Vector2):
	for down in [true,false]:
		if not down:
			var motion:=InputEventMouseMotion.new()
			motion.position=target
			motion.button_mask=MOUSE_BUTTON_MASK_LEFT
			w._input(motion)
		var e:=InputEventMouseButton.new()
		e.position=source if down else target
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		w._input(e)

func move(direction:Vector2,seconds:float):
	w.set_test_input(direction)
	await frames(seconds)
	w.set_test_input(Vector2.ZERO)
	await frames(.1)
func jump_toward(direction:Vector2,height:float):
	var a=w.actor
	w.set_test_input(direction)
	key(KEY_SPACE)
	var crossed:=false
	for i in hz*2:
		await physics_frame
		if a.motion.grounded and is_equal_approx(a.motion.elevation,height):
			crossed=true
			break
	w.set_test_input(Vector2.ZERO)
	await frames(.1)
	assert(crossed,"Jump did not land on height %s: %s z=%s"%[height,a.position,a.motion.elevation])

func invalid_catalogs():
	var doc:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(doc) and space.import_catalog(doc,router),space.last_error)
	var original:Dictionary=space.regions.duplicate()
	var bodies:Dictionary=space.population.duplicate(true)
	for kind in ["outside","tiny","water","partial_overlap","wrong_nesting","equal_nesting","thin_ledge","bad_height","wrong_field","buried_entry","buried_gate","buried_body","wrong_body_height","patrol_off_top","too_many_bands","legacy"]:
		var bad:Dictionary=doc.duplicate(true)
		var row:Dictionary=bad.locations.back()
		var t:Array=row.spatial.terraces
		match kind:
			"outside":t[0].bounds=[4800,10,100,100]
			"tiny":t[1].bounds=[5480,540,10,10]
			"water":t[0].bounds=[5300,330,370,320]
			"partial_overlap":t[1].bounds=[5550,520,200,90]
			"wrong_nesting":t[1].height=20
			"equal_nesting":t[1].height=28
			"thin_ledge":t[1].bounds=[5310,500,170,93]
			"bad_height":t[0].height=300
			"wrong_field":t[0].fake_collision=true
			"buried_entry":row.entries.entry=[5340,530]
			"buried_gate":row.spatial.gates[0].point=[5340,530]
			"buried_body":row.entities[0].height=0
			"wrong_body_height":row.entities[0].height=29
			"patrol_off_top":row.entities[1].patrol=[[5630,550]]
			"too_many_bands":
				t.clear()
				for i in 9:t.append({"bounds":[5000+float(i)*87.,500,48,48],"height":10+i})
			"legacy":bad.locations[0].spatial.terraces=t.duplicate(true)
		assert(router.import_catalog(bad))
		assert(not space.import_catalog(bad,router),kind)
		assert(space.regions==original and space.population==bodies,kind)
	assert(router.import_catalog(doc) and space.import_catalog(doc,router))

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://terraces_%d_%d.json"%[hz,root.size.x]
	host.display_path="user://terraces_display_%d_%d.cfg"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a=w.actor
	var region:Dictionary=w.spatial.regions[ID]
	assert(region.terraces.size()==2 and region.terraces[0].layer!=region.terraces[1].layer)
	var fox=w.entities.get_entity("LEVEL_QA_FOX")
	var turtle=w.entities.get_entity("LEVEL_QA_TURTLE")
	var donut=w.entities.get_entity("LEVEL_QA_DONUT")
	assert(fox.motion.elevation==28. and turtle.motion.elevation==52. and donut.motion.elevation==28.)
	assert(fox.motion.grounded and turtle.motion.grounded and donut.motion.grounded)
	assert(fox.get_meta("meadow_ground_contact").position.y < -20.)
	assert(donut.get_meta("loose_contact").position.y < -20.)
	var start:Vector2=turtle.position
	await frames(1.8)
	assert(turtle.position.distance_to(start)>3. and turtle.motion.elevation==52.)
	for b in [fox,turtle]:
		assert(b.set_parameter("ai_enabled",false) and b.set_parameter("control_source","NONE"))
	assert(a.motion._has_support(Vector2(5340,540),28.,w._decks,true))
	assert(not a.motion._has_support(Vector2(5310,540),28.,w._decks,true))
	assert(not a.fits_walls_at(Vector2(5340,540),0.,a.foot_radius()))
	assert(a.fits_walls_at(Vector2(5340,540),28.,a.foot_radius()))
	assert(not a.fits_walls_at(Vector2(5480,540),28.,a.foot_radius()))
	assert(a.fits_walls_at(Vector2(5480,540),52.,a.foot_radius()))
	place(a,Vector2(420,440),0.)
	await frames(.15)
	key(KEY_E)
	await frames(.2)
	assert(a.location_id==ID)
	assert(w.hud.activate_tool("camera"))
	key(KEY_Q)
	w.cam.position_smoothing_enabled=false
	place(a,Vector2(5250,540),0.)
	await frames(.1)
	await move(Vector2.RIGHT,.65)
	assert(a.position.x<=5300-a.foot_radius()+1. and a.motion.elevation==0.,str(a.position))
	await jump_toward(Vector2.RIGHT,28.)
	assert(a.position.x>5314 and a.position.x<5420)
	assert(is_equal_approx(w.moon._shadow_height,28.))
	# Existing pickup/drop law projects to the same raised floor.
	place(a,Vector2(5350,540),28.)
	await frames(.15)
	w.cam.force_update_scroll()
	w.hud.bag_open=true
	await frames(.1)
	var empty:int=w.backpack.items.find("")
	assert(empty>=0)
	drag(donut.get_meta("loose_art").get_global_transform_with_canvas().origin,w.hud.slot_visual_rect(empty).get_center())
	assert(donut.stowed and w.backpack.items[empty]==donut.entity_id)
	var landing:=Vector2(5380,600)
	drag(w.hud.slot_visual_rect(empty).get_center(),w.get_viewport().get_canvas_transform()*(landing-Vector2(0,28.)))
	await frames(1.3)
	assert(not donut.stowed and donut.position.distance_to(landing)<1. and donut.motion.grounded and donut.motion.elevation==28.)
	assert(donut.get_meta("loose_contact").position.y < -20.)
	w.hud.bag_open=false
	await move(Vector2.RIGHT,.95)
	assert(a.position.x<=5420-a.foot_radius()+1. and a.motion.elevation==28.,str(a.position))
	await jump_toward(Vector2.RIGHT,52.)
	assert(a.position.x>5434 and a.position.x<5590)
	assert(w.moon._shadow_height==52.)
	# Walking back off a higher platform is a natural fall, not a teleport.
	var seen_air:=false
	w.set_test_input(Vector2.LEFT)
	for i in hz*2:
		await physics_frame
		if not a.motion.grounded and a.motion.elevation<52.:seen_air=true
		if a.motion.grounded and a.motion.elevation==28.:break
	w.set_test_input(Vector2.ZERO)
	await frames(.1)
	assert(seen_air and a.motion.elevation==28. and a.motion.grounded)
	# On a wider ledge the map's meta movement chooses the visible top.
	w.window_limit=false
	assert(w.hud.activate_tool("wand"))
	assert(w.access.set_wand_mode("DEVELOPER"))
	assert(Travel.move_to_map_point(w,a,Vector2(5550,555)))
	assert(a.motion.elevation==52. and a.motion.grounded)
	assert(not Travel.move_to_map_point(w,a,Vector2(5422,540)))
	assert(a.motion.elevation==52.)
	w.window_limit=true
	await frames(.15)
	assert(w.moon._shadow_height==52.)
	assert(w.hud.activate_tool("portal-gun"))
	var portals=w.utility_artifacts.portals
	# Same portal placement contract as before, real projected coordinates
	# from the supported floor (not the backdrop pixel).
	w.cam.force_update_scroll()
	var high:=Vector2(5460,540)
	var candidate:Dictionary=portals._candidate(w.get_viewport().get_canvas_transform()*(high-Vector2(0,52)))
	assert(not candidate.is_empty() and candidate.slots[0],str(candidate))
	click_at(high,52.,MOUSE_BUTTON_LEFT)
	assert(portals.pair_mask()==1)
	# Descend all the way from the lower platform through normal physics.
	place(a,Vector2(5330,550),28.)
	await frames(.1)
	await move(Vector2.LEFT,1.0)
	assert(a.motion.grounded and a.motion.elevation==0.)
	place(a,Vector2(5210,550),0.)
	await frames(.1)
	w.cam.force_update_scroll()
	var low:=Vector2(5240,450)
	candidate=portals._candidate(w.get_viewport().get_canvas_transform()*low)
	assert(not candidate.is_empty() and candidate.slots[1],str(candidate))
	click_at(low,0.,MOUSE_BUTTON_RIGHT)
	assert(portals.pair_mask()==3)
	assert(portals._points[0].z==52. and portals._points[1].z==0.)
	# Actual floor transit upward. Preserve physical identity and supported height.
	place(a,low-Vector2(48,0),0.)
	await frames(.1)
	portals.reset_traveler_trace()
	w.set_test_input(Vector2.RIGHT)
	for i in hz:
		await physics_frame
		if portals.phase==Pair.Phase.CROSSING:break
	w.set_test_input(Vector2.ZERO)
	assert(portals.phase==Pair.Phase.CROSSING)
	for i in ceili(portals.duration*hz)+20:
		await physics_frame
		if portals.phase==Pair.Phase.FLOOR_FLIGHT:break
	assert(portals.phase==Pair.Phase.FLOOR_FLIGHT)
	# The real destination has a raised floor. No return to base height.
	w.set_test_input(Vector2.RIGHT)
	for i in hz*3:
		await physics_frame
		if portals.phase==Pair.Phase.READY:break
	w.set_test_input(Vector2.ZERO)
	await frames(.1)
	assert(portals.phase==Pair.Phase.READY and a.motion.grounded and a.motion.elevation==52.,str(a.position)+" "+str(a.motion.elevation))
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.3)
	host=current_scene
	w=host.world
	a=w.actor
	assert(a.location_id==ID and a.motion.elevation==52. and a.motion.grounded)
	assert(w.utility_artifacts.portals.pair_mask()==3)
	assert(w.utility_artifacts.portals._points[0].z==52.)
	assert(w.entities.get_entity("LEVEL_QA_TURTLE").birth_height==52.)
	assert(w.entities.get_entity("LEVEL_QA_DONUT").motion.elevation==28.)
	assert(w.moon._shadow_height==52.)
	print("MEADOWS TERRACES OK: nested real solids, jump, fall, raised residents/shadows, map, actual portal, save ",hz," FPS ",root.size)
	host.queue_free()
	await process_frame
	quit()
