extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Pair=preload("res://scripts/meadows/meadow_portal_pair.gd")
const Fixture:="res://tests/fixtures/meadow_bridge_catalog.json"
const ID:="QA_SPATIAL_TEMPLATE"
const TURTLE:="LEVEL_QA_BRIDGE_TURTLE"
const DONUT:="LEVEL_QA_BRIDGE_DONUT"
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
func place(b:Node,p:Vector2,h:float):
	b.position=p
	b.motion.reset_on_surface(p,h)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b._sync_projection()
func click_at(point:Vector2,height:float,button:MouseButton):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=w.get_viewport().get_canvas_transform()*(point-Vector2(0,height))
		e.button_index=button
		e.pressed=down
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
func jump_to(height:float):
	var a=w.actor
	key(KEY_SPACE)
	var airborne:=false
	for i in hz*2:
		await physics_frame
		if not a.motion.grounded:airborne=true
		if airborne and a.motion.grounded:break
	assert(airborne and a.motion.grounded and a.motion.elevation==height,"landing z="+str(a.motion.elevation))

func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router),space.last_error)
	var geometry:Dictionary=space.regions.duplicate()
	var bodies:Dictionary=space.population.duplicate()
	assert(space.resolve_entry(router,ID,0,"bridge").height==52.)
	for kind in ["outside","tiny","submerged","buried","duplicate","bad_height","bad_type","unknown_field","missing_support","wet_ground_body","wet_ground_entry","bad_patrol","legacy"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.locations.back()
		var platforms:Array=row.spatial.platforms
		match kind:
			"outside":platforms[0].bounds=[4800,10,220,80]
			"tiny":platforms[0].bounds=[5300,360,20,20]
			"submerged":row.spatial.water[0].surface=30
			"buried":platforms[0].height=20
			"duplicate":platforms.append(platforms[0].duplicate(true))
			"bad_height":platforms[1].height=181
			"bad_type":row.spatial.platforms={}
			"unknown_field":platforms[0].solid=true
			"missing_support":row.spatial.entry_heights.bridge=53
			"wet_ground_body":row.entities[1].height=0
			"wet_ground_entry":row.spatial.entry_heights.bridge=0
			"bad_patrol":row.entities[0].patrol=[[5445,465]]
			"legacy":bad.locations[0].spatial.platforms=platforms.duplicate(true)
		assert(router.import_catalog(bad))
		assert(not space.import_catalog(bad,router),kind)
		assert(space.regions==geometry and space.population==bodies,kind)
	assert(router.import_catalog(data) and space.import_catalog(data,router))

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://bridges_%d_%d.json"%[hz,root.size.x]
	host.display_path="user://bridges_display_%d_%d.cfg"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a=w.actor
	var turtle=w.entities.get_entity(TURTLE)
	var donut=w.entities.get_entity(DONUT)
	var region:Dictionary=w.spatial.regions[ID]
	assert(region.platforms.size()==2)
	assert(turtle.motion.elevation==28. and donut.motion.elevation==28.)
	assert(donut._is_dry(donut.position,28.) and not donut._is_dry(donut.position,0.))
	var sample:=Vector2(5500,399)
	assert(a.motion._has_support(sample,0.,w._decks,true))
	assert(a.motion._has_support(sample,28.,w._decks,true))
	assert(a.motion._has_support(sample,52.,w._decks,true))
	assert(a.fits_walls_at(sample,0.,a.foot_radius()) and a.fits_walls_at(sample,28.,a.foot_radius()))
	assert(not a._is_dry(sample,0.) and a._is_dry(sample,28.) and a._is_dry(sample,52.))
	# The authored turtle genuinely crosses from the solid terrace onto the
	# overlapping bridge deck, walks above water and passes under the upper deck.
	var crossed:=false
	for i in hz*12:
		await physics_frame
		if turtle.position.x>5545.:
			crossed=true
			break
		assert(turtle.motion.grounded and turtle.motion.elevation==28.)
	assert(crossed,"Turtle stopped at "+str(turtle.position))
	assert(turtle.get_meta("meadow_ground_contact").position.y < -20.)
	assert(turtle.set_parameter("ai_enabled",false) and turtle.set_parameter("control_source","NONE"))
	assert(Travel.move_to_address(w,turtle,w.LevelID,"from_east"))
	# Start at the real geographic gate. No public new level is added.
	place(a,Vector2(420,440),0.)
	await frames(.1)
	key(KEY_E)
	await frames(.2)
	assert(a.location_id==ID and a.motion.elevation==0.)
	assert(w.hud.activate_tool("camera"))
	key(KEY_Q)
	w.cam.position_smoothing_enabled=false
	# Ground is independent below the bridge. Dry ground and the actual water
	# are reachable without being raised automatically to the upper deck.
	place(a,Vector2(5370,395),0.)
	await frames(.2)
	assert(a.motion.elevation==0. and w.moon._shadow_height==0.)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*3:
		await physics_frame
		if a._current_water()!=null:break
	w.set_test_input(Vector2.ZERO)
	await frames(.12)
	assert(a._current_water()!=null and a.motion.elevation<28.)
	# Existing one-way contact law: upward jump passes through the deck,
	# downward landing uses the first supported surface.
	place(a,Vector2(5370,395),0.)
	await frames(.1)
	await jump_to(28.)
	await frames(.08)
	assert(w.moon._shadow_height==28.)
	# Walk continuously across all the different floor pieces, under the
	# next one-way deck, without entering water or snapping to its top.
	place(a,Vector2(5300,380),28.)
	await frames(.1)
	w.set_test_input(Vector2.RIGHT)
	var walked:=false
	for i in hz*8:
		await physics_frame
		assert(a.motion.grounded and a.motion.elevation==28. and a._current_water()==null)
		if a.position.x>5650.:
			walked=true
			break
	w.set_test_input(Vector2.ZERO)
	await frames(.12)
	assert(walked,"Bridge crossing stopped at "+str(a.position))
	# Same continuous deck is usable by cursor locomotion as well.
	assert(w.hud.activate_tool("wand"))
	w.cam.force_update_scroll()
	var click_goal:=Vector2(5350,380)
	click_at(click_goal,28.,MOUSE_BUTTON_LEFT)
	assert(w.click_walk.active)
	for i in hz*7:
		await physics_frame
		assert(a.motion.elevation==28. and a.motion.grounded)
		if not w.click_walk.active:break
	assert(a.position.distance_to(click_goal)<13. and not w.click_walk.active)
	# Real inventory drag on a bridge over water. The dropped body remains
	# supported above water and its contact shadow follows the lower deck.
	place(a,Vector2(5410,392),28.)
	await frames(.15)
	w.cam.force_update_scroll()
	w.hud.bag_open=true
	await frames(.1)
	var empty:int=w.backpack.items.find("")
	assert(empty>=0)
	drag(donut.get_meta("loose_art").get_global_transform_with_canvas().origin,w.hud.slot_visual_rect(empty).get_center())
	assert(donut.stowed and w.backpack.items[empty]==DONUT)
	var landing:=Vector2(5475,415)
	drag(w.hud.slot_visual_rect(empty).get_center(),w.get_viewport().get_canvas_transform()*(landing-Vector2(0,28.)))
	await frames(1.3)
	assert(not donut.stowed and donut.motion.grounded and donut.motion.elevation==28. and donut._current_water()==null)
	assert(donut.position.distance_to(landing)<1. and donut.get_meta("loose_contact").position.y < -20.)
	w.hud.bag_open=false
	# The lower bridge's edge leads to a physical fall into the real water.
	place(a,Vector2(5495,411),28.)
	await frames(.1)
	w.set_test_input(Vector2.DOWN)
	for i in hz:
		await physics_frame
		if a.position.y>=439.:break
	w.set_test_input(Vector2.ZERO)
	await frames(.8)
	assert(a.motion.elevation<28. and a._current_water()!=null,str(a.position)+" z="+str(a.motion.elevation))
	# Same planar coordinates on two levels. Never activate the gate above.
	place(a,sample,28.)
	await frames(.1)
	key(KEY_E)
	await frames(.1)
	assert(a.location_id==ID and a.motion.elevation==28.)
	await jump_to(52.)
	key(KEY_E)
	await frames(.25)
	assert(a.location_id==w.LevelID and a.motion.elevation==0.)
	assert(Travel.move_to_address(w,a,ID,"bridge"))
	assert(a.motion.elevation==52. and a.position.distance_to(Vector2(5520,399))<1.)
	# Map pin chooses the highest supported surface, including over water.
	w.window_limit=false
	assert(w.access.set_wand_mode("DEVELOPER") and w.hud.activate_tool("wand"))
	assert(Travel.move_to_map_point(w,a,Vector2(5500,399)))
	assert(a.motion.elevation==52.)
	w.window_limit=true
	# Place actual floor portals on the independent layers over water.
	place(a,Vector2(5390,390),28.)
	await frames(.15)
	assert(w.hud.activate_tool("portal-gun"))
	w.cam.force_update_scroll()
	var low:=Vector2(5450,390)
	var high:=Vector2(5540,399)
	var portals=w.utility_artifacts.portals
	var c:Dictionary=portals._candidate(w.get_viewport().get_canvas_transform()*(low-Vector2(0,28)))
	assert(not c.is_empty() and c.slots[0],str(c))
	click_at(low,28.,MOUSE_BUTTON_LEFT)
	assert(portals.pair_mask()==1)
	place(a,Vector2(5490,399),28.)
	await frames(.1)
	await jump_to(52.)
	w.cam.force_update_scroll()
	c=portals._candidate(w.get_viewport().get_canvas_transform()*(high-Vector2(0,52)))
	assert(not c.is_empty() and c.slots[1],str(c))
	click_at(high,52.,MOUSE_BUTTON_RIGHT)
	assert(portals.pair_mask()==3 and portals._points[0].z==28. and portals._points[1].z==52.)
	# Actual floor flight from a bridge into the higher overlapping deck.
	place(a,low-Vector2(48,0),28.)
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
	w.set_test_input(Vector2.LEFT)
	for i in hz*3:
		await physics_frame
		if a.position.x<=high.x-49.:w.set_test_input(Vector2.ZERO)
		if portals.phase==Pair.Phase.READY:break
	w.set_test_input(Vector2.ZERO)
	await frames(.1)
	assert(portals.phase==Pair.Phase.READY and a.motion.grounded and a.motion.elevation==52. and a._current_water()==null,str(a.position)+" z="+str(a.motion.elevation))
	# Save/reload both elevations and the physical instance above water.
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.3)
	host=current_scene
	w=host.world
	a=w.actor
	assert(a.location_id==ID and a.motion.elevation==52. and a.motion.grounded)
	assert(w.utility_artifacts.portals._points[0].z==28. and w.utility_artifacts.portals._points[1].z==52.)
	donut=w.entities.get_entity(DONUT)
	assert(donut.motion.elevation==28. and donut.motion.grounded and donut._current_water()==null)
	assert(w.moon._shadow_height==52.)
	print("MEADOWS BRIDGES OK: real lower water, one-way upper decks, AI crossing, dry raised items and portals, exact heights and save ",hz," FPS ",root.size)
	host.queue_free()
	await process_frame
	quit()
