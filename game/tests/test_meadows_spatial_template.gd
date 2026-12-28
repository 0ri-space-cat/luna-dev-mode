extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Pair=preload("res://scripts/meadows/meadow_portal_pair.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Fixture:="res://tests/fixtures/meadow_spatial_catalog.json"
const ID:="QA_SPATIAL_TEMPLATE"
var w:Node
var host:Node
var hz:=60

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

func click_at(p:Vector2,button:MouseButton):
	var e:=InputEventMouseButton.new()
	e.button_index=button
	e.position=w.get_viewport().get_canvas_transform()*p
	e.pressed=true
	w._input(e)

func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b._sync_projection()

func shift_region(row:Dictionary,delta:Vector2i):
	for rect in [row.spatial.bounds]+row.spatial.water.map(func(water):return water.bounds):
		rect[0]+=delta.x
		rect[1]+=delta.y
	for point in row.spatial.outline+row.entries.values()+row.spatial.gates.map(func(gate):return gate.point)+[row.spatial.camera_anchor]:
		point[0]+=delta.x
		point[1]+=delta.y

func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router))
	var baseline:Dictionary=space.regions.duplicate()
	for kind in ["overlap","bad_outline","missing_art","wet_entry","unresolved_gate","special_pocket","black_void_pocket","missing_spatial","duplicate_gate","bad_sky","bad_water","edge_entry","bad_camera"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.locations.back()
		match kind:
			"overlap":shift_region(row,Vector2i(-4800,0))
			"bad_outline":row.spatial.outline=[row.spatial.outline[0],row.spatial.outline[1],row.spatial.outline[0]]
			"missing_art":row.spatial.plate="res://assets/meadows_slice/DOES_NOT_EXIST.webp"
			"wet_entry":row.entries.entry=[5450,380]
			"unresolved_gate":row.spatial.gates[0].door="UNKNOWN"
			"special_pocket":shift_region(row,Vector2i(-1460,3340))
			"black_void_pocket":shift_region(row,Vector2i(-13800,5000))
			"missing_spatial":row.erase("spatial")
			"duplicate_gate":row.spatial.gates[0].door="MEADOWS_LAKE_GATE"
			"bad_sky":row.spatial.portal_sky_uv=[.9,.9,.3,.3]
			"bad_water":row.spatial.water[0].drag=-1
			"edge_entry":row.entries.entry=[4882,287]
			"bad_camera":row.spatial.camera_anchor=[1700,700]
		assert(router.import_catalog(bad))
		assert(not space.import_catalog(bad,router) and space.regions==baseline,kind)

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	var normal=Entry.instantiate()
	root.add_child(normal)
	# The authored Rift sandbox is now an ordinary region too. Check the
	# production/fixture separation, not the obsolete two-region count.
	assert(normal.spatial.regions.has(Space.MEADOW_ID) and normal.spatial.regions.has(Lake.ID) and normal.spatial.regions.has("ET_RIFT_SANDBOX") and not normal.route.locations.has(ID))
	assert(normal.spatial.swim_passages.is_empty())
	assert(normal._entity_location(Vector2(1800,400)).is_empty())
	assert(normal.spatial.contains(Vector2(420,440)) and not normal.spatial.contains(Vector2(1800,400)))
	normal.queue_free()
	await process_frame
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://spatial_template_%d_%d.json"%[hz,root.size.x]
	host.display_path="user://spatial_display_%d_%d.cfg"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(w.spatial.regions.size()==3 and w.route.locations.size()==4)
	var a=w.actor
	var fox=w._fox
	var luna_id:String=a.entity_id
	var fox_id:String=fox.entity_id
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("control_source","NONE"))
	place(a,Vector2(420,440))
	await frames(.1)
	key(KEY_E)
	await frames(.3)
	assert(w.actor==a and a.location_id==ID and a.position.distance_to(Vector2(5100,480))<1.)
	assert(w.cam.limit_left==4800 and w.cam.limit_right==6000)
	assert(w.utility_artifacts.camera_locked)
	assert(w.hud.activate_tool("camera"))
	key(KEY_Q)
	assert(not w.utility_artifacts.camera_locked)
	assert(w.hud.map_art()==w.spatial.regions[ID].minimap)
	var marker:Vector2=w.hud.map_screen_point(a.position)
	assert(w.hud.minimap_world_at(marker).distance_to(a.position)<.2)
	assert(w.spatial.contains(a.position) and not w.spatial.contains(Vector2(4810,25)))
	assert(a.motion._has_support(a.position,0.,w._decks,true) and not a.motion._has_support(Vector2(4810,25),0.,w._decks,true))
	assert(a._is_dry(a.position,0.) and not a._is_dry(Vector2(5450,380),0.))
	var waters:Array=w._water_volumes.filter(func(v):return v.bounds.has_point(Vector2(5450,380)))
	assert(waters.size()==1 and waters[0].bottom==-18. and waters[0].surface==5. and waters[0].flow==Vector2(20,0) and waters[0].resistance==1.5)
	assert(not w.utility_artifacts.portals._arrival_safe(a,Vector2(5450,380),0.))
	# The discovered cursor law also works on this location's minimap, not
	# just the two old hard-coded map addresses. The real atlas is unchanged.
	assert(w.hud.activate_tool("wand"))
	assert(w.access.set_wand_mode("DEVELOPER"))
	w.window_limit=false
	w.hud.refresh_map_player()
	var grab:Vector2=w.hud._map_player_icon.get_rect().get_center()
	var target:=Vector2(5240,510)
	var end:Vector2=w.hud.map_screen_point(target)-(marker-grab)
	var down:=InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_LEFT
	down.pressed=true
	down.position=grab
	w._input(down)
	assert(w.map_drag.pending)
	var drag:=InputEventMouseMotion.new()
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	drag.position=end
	w._input(drag)
	assert(w.map_drag.dragging)
	down.pressed=false
	down.position=end
	w._input(down)
	assert(not w.map_drag.busy() and a.position.distance_to(target)<2.)
	place(a,Vector2(5100,480))
	w.window_limit=true
	await frames(.1)
	# Physical movement and the same original body.
	var initial:Vector2=a.position
	w.set_test_input(Vector2.RIGHT)
	await frames(.4)
	w.set_test_input(Vector2.ZERO)
	assert(a.position.x>initial.x+12 and a.location_id==ID)
	# The same generic region accepts real remote fauna and exact local travel.
	assert(Travel.move_to_address(w,fox,ID))
	assert(fox.location_id==ID and fox.get_world_location_id()==ID)
	var item=w.create_meadow_consumable("TEMPLATE_TEST_DONUT","DONUT",Vector2(5380,570),0.)
	assert(is_instance_valid(item) and item.location_id==ID)
	assert(w.hud.activate_tool("camera"))
	key(KEY_Q)
	assert(w.utility_artifacts.camera_locked)
	var fixed:Vector2=w.cam.position
	assert(w.hud.activate_tool("portal-gun"))
	for slot in [0,1]:
		var found:=false
		for x in range(-130,131,30):
			for y in range(-100,101,25):
				var point:Vector2=a.position+Vector2(x,y)
				var candidate:Dictionary=w.utility_artifacts.portals._candidate(w.get_viewport().get_canvas_transform()*point)
				if candidate.is_empty() or not candidate.slots[slot]:continue
				click_at(point,MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT)
				found=true
				break
			if found:break
		assert(found)
	assert(w.utility_artifacts.portals.pair_mask()==3)
	assert(w.utility_artifacts.portals._optics[0]._sky.texture==w.utility_artifacts.portals._optics[0]._authored_sky)
	assert(w._place_showcase_tool("camera",a.position+Vector2(0,70),0.))
	await frames(.8)
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	assert(saved.ground.has("camera"))
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.3)
	host=current_scene
	w=host.world
	assert(host.location_catalog_path==Fixture and w.spatial.regions.has(ID))
	assert(w.actor.entity_id==luna_id)
	assert(w.actor.location_id==ID and w.cam.limit_left==4800 and w.entities.get_entity(fox_id).location_id==ID)
	assert(w.utility_artifacts.camera_locked and w.cam.position.is_equal_approx(fixed))
	assert(w.utility_artifacts.portals.pair_mask()==3)
	assert(w.entities.get_entity("TEMPLATE_TEST_DONUT").location_id==ID and w._showcase_ground.has("camera"))
	# The ground camera remains a physical object and does not travel with Luna.
	place(w.actor,Vector2(5160,480))
	await frames(.12)
	key(KEY_E)
	await frames(.3)
	assert(w.actor.location_id==w.LevelID and w.actor.position.distance_to(Vector2(430,450))<1.)
	assert(w.cam.limit_left==w.CAMERA_ART.position.x and w.hud.map_art()==w.hud.MAP_ART)
	assert(w.entities.get_entity("TEMPLATE_TEST_DONUT").location_id==ID)
	# Cross-region physical transit, using the exact same portal pair.
	var p=w.utility_artifacts.portals
	assert(w.hud.activate_tool("portal-gun"))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(588,524))
	w._update_camera()
	w.cam.force_update_scroll()
	await frames(.12)
	click_at(Vector2(532,444),MOUSE_BUTTON_RIGHT)
	assert(p.endpoint_location(0)==ID and p.endpoint_location(1)==w.LevelID)
	assert(p._optics[1]._sky.texture==p._optics[1]._authored_sky)
	place(w.actor,Vector2(488,444))
	p.reset_traveler_trace()
	await frames(.1)
	w.set_test_input(Vector2.RIGHT)
	for i in hz:
		await physics_frame
		if p.phase==Pair.Phase.CROSSING:break
	w.set_test_input(Vector2.ZERO)
	assert(p.phase==Pair.Phase.CROSSING)
	for i in ceili(p.duration*hz)+15:
		await physics_frame
		if p.phase==Pair.Phase.FLOOR_FLIGHT:break
	assert(p.phase==Pair.Phase.FLOOR_FLIGHT and w.actor.location_id==ID and w.cam.limit_left==4800)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*3:
		await physics_frame
		if p.phase==Pair.Phase.READY:break
	w.set_test_input(Vector2.ZERO)
	assert(p.phase==Pair.Phase.READY and w.actor.entity_id==luna_id)
	key(KEY_X)
	place(w.actor,Vector2(5160,480))
	await frames(.12)
	key(KEY_E)
	await frames(.2)
	assert(w.actor.location_id==w.LevelID)
	# Existing authored lake keeps its own physical geometry and does not get
	# replaced by the new polygon or its camera.
	place(w.actor,Lake.MEADOW_GATE)
	await frames(.12)
	key(KEY_E)
	await frames(.3)
	assert(w.duplication_lake.inside() and w.cam.limit_left==Lake.ART.position.x)
	print("MEADOWS SPATIAL TEMPLATE OK: transactional authoring, actual third QA region, real gates, movement/water, map, save/reload, unchanged lake ",hz," FPS ",root.size)
	host.queue_free()
	await process_frame
	quit(0)
