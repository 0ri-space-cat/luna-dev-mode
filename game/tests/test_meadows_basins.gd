extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Motion=Body.ElevationMotion
const Fixture="res://tests/fixtures/meadow_basin_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const Basin:=Rect2(5190,420,260,180)
const Second:=Rect2(5498,332,136,112)
var hz:=60
var host:Node
var w:Node
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	root.push_input(e,true)
func mouse(point:Vector2,button:MouseButton,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=point
	e.button_index=button
	e.pressed=down
	root.push_input(e,true)
func at(body:Body)->Vector3:return Vector3(body.position.x,body.position.y,body.motion.elevation)
func invalid_catalogs():
	var d:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(d) and space.import_catalog(d,router),space.last_error)
	var baseline:Dictionary=space.regions.duplicate(true)
	assert(baseline[Third].basins.size()==2 and baseline[Third].deck.holes.size()==2)
	for kind in ["type","too_deep","too_shallow","tiny","shore","overlap","destructive_entry","duplicate"]:
		var invalid:Dictionary=d.duplicate(true)
		var row:Dictionary=invalid.locations.back()
		var water:Dictionary=row.spatial.water[0]
		match kind:
			"type":water.basin="true"
			"too_deep":water.bottom=-100
			"too_shallow":water.bottom=-10
			"tiny":water.bounds[2]=30
			"shore":water.bounds=[4890,305,160,140]
			"overlap":row.spatial.water[1].bounds=[5400,420,160,120]
			"destructive_entry":row.entries.entry=[5300,500]
			"duplicate":row.spatial.water.append(water.duplicate(true))
		assert(router.import_catalog(invalid))
		assert(not space.import_catalog(invalid,router) and space.regions==baseline,kind)
func place(body:Body,p:Vector2,h:=0.):
	assert(Travel._place(w,body,p,h,Third),str([p,h]))
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://basins_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.actor
	w._fox.set_parameter("ai_enabled",false)
	w.entities.get_entity("LEVEL_SWIM_FOX").set_parameter("ai_enabled",false)
	w.entities.get_entity("LEVEL_SWIM_TURTLE").set_parameter("ai_enabled",false)
	assert(Travel.move_to_address(w,a,Third,"entry"))
	var region:Dictionary=w.spatial.regions[Third]
	assert(region.basins.size()==2 and region.basin_walls.size()==8)
	var floor:Dictionary={}
	var bed_count:=0
	for s:Dictionary in w._decks:
		if s.has("holes"):floor=s
		if s.get("basin_bed",false):bed_count+=1
	assert(bed_count==2 and floor.holes.size()==2)
	assert(not Motion.surface_contains(floor,Basin.get_center()))
	assert(not Motion.surface_contains(floor,Second.get_center()))
	assert(Motion.surface_contains(floor,Vector2(5600,568)),"legacy shallow water keeps its floor")
	assert(w.spatial.top_height(Vector2(5210,440))==-62.)
	assert(w.spatial.top_height(Second.get_center())==-42.)
	assert(w.spatial.top_height(Vector2(5600,568))==0.)
	# Exact Underlayer polygons have real cut-outs; fill pieces do not
	# treat internal clipping seams as physical contours.
	var area:=0.
	for piece:PackedVector2Array in floor.render_pieces:
		assert(not Geometry2D.is_point_in_polygon(Basin.get_center(),piece))
		assert(not Geometry2D.is_point_in_polygon(Second.get_center(),piece))
		area+=Motion._polygon_area(piece)
	assert(absf(area-(Motion._polygon_area(floor.outline)-Basin.get_area()-Second.get_area()))<1.,str(area))
	w._underside_view._sync_surfaces(w._surfaces)
	assert(w._underside_view._basin_sides.size()==2)
	# A real non-swimming physical consumable is pushed across the shore,
	# sinks and comes to rest on the real bed, never a fake Z=0 platform.
	var donut:Body=w.create_meadow_consumable("QA_BASIN_DONUT","DONUT",Vector2(5150,560),0.)
	assert(is_instance_valid(donut))
	var safe:Vector3=Vector3(donut.motion._safe_position.x,donut.motion._safe_position.y,donut.motion._safe_elevation)
	assert(donut.apply_impulse(Vector2(260,0)*donut._total_mass()))
	for i in hz*4:
		await physics_frame
		if donut.motion.grounded and donut.motion.elevation<-30.:break
	print("BASIN donut ",at(donut)," grounded ",donut.motion.grounded," anchor ",donut.motion.snapshot().anchor)
	assert(Basin.has_point(donut.position) and donut.motion.grounded and is_equal_approx(donut.motion.elevation,-62.))
	assert(donut.motion._safe_elevation==0. and not Basin.has_point(donut.motion._safe_position))
	assert(donut.fits_motion_walls_at(donut.position,donut.motion.elevation))
	# Force against the actual underwater bank: the ring's native mask
	# prevents passing through the side into unrelated solid terrain.
	assert(donut.apply_impulse(Vector2(-330,0)*donut._total_mass()))
	await frames(1.0)
	assert(Basin.has_point(donut.position) and donut.position.x>=Basin.position.x+donut.foot_radius()-.7 and donut.motion.elevation<0.)
	# Real temporary transfer from a QA-only donor, no permanent player
	# SWIM or artificial free ability in the level.
	var donor:Body=w.utility_artifacts.reality_stamp.lamp
	assert(donor.record.set_component("ABILITY_SET",{"instances":{"QA_WATER_GIFT":{"ability_id":"SWIM","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(a.entity_id,donor.entity_id,"QA_WATER_GIFT",true))
	var stamp=w.utility_artifacts.reality_stamp
	assert(stamp.load_template("QA_WATER_GIFT"))
	assert(w.hud.activate_tool("stamp"))
	place(a,Vector2(5145,485))
	w.cam.position_smoothing_enabled=false
	await frames(.3)
	var p:Vector2=w._hack_pick_rect(a).get_center()
	mouse(p,MOUSE_BUTTON_RIGHT,true)
	w._step_self_hack(3.21)
	mouse(p,MOUSE_BUTTON_RIGHT,false)
	assert(a.temporary_ability=="SWIM" and a.can_swim() and a.record.get_component("ABILITY_SET").is_empty())
	# Use the actual controlled movement and held Shift to dive while
	# entering. Then hold Space: no fake snap or free upward impulse.
	key(KEY_SHIFT,true)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*4:
		await physics_frame
		if a.position.x>Basin.position.x+60. and a.motion.elevation<-38.:break
	w.set_test_input(Vector2.ZERO)
	key(KEY_SHIFT,false)
	print("BASIN player dive ",at(a)," swimmer ",a.can_swim()," intent ",a.swim_intent)
	assert(Basin.has_point(a.position) and a.motion.elevation<-30.)
	var low:=a.motion.elevation
	key(KEY_SPACE,true)
	for i in hz*4:
		await physics_frame
		if a.motion.elevation>low+30.:break
	key(KEY_SPACE,false)
	print("BASIN player ascent ",at(a)," intent ",a.swim_intent)
	assert(a.motion.elevation>low+25. and a.motion.elevation<-1.)
	await frames(.04)
	assert(w.moon.visual_state=="swim" and is_equal_approx(w.moon._shadow_height,-62.),"real underwater pose and bed shadow")
	# A real airborne-underwater save and bed item use the common profile.
	var previous:=at(a)
	var forged:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w,false)))
	for row:Dictionary in forged.world.entities:
		if row.id=="QA_BASIN_DONUT":
			row.position=[5100.,560.]
			row.motion.grounded=false
			row.motion.elevation=-50.
	var rejected:=Session.instantiate()
	rejected.location_catalog_path=Fixture
	rejected.profile_path="user://rejected_basin_%d.json"%OS.get_process_id()
	rejected.display_path=rejected.profile_path+".cfg"
	root.add_child(rejected)
	assert(not rejected.world.restore_meadow_profile(forged),"cannot place saved body below intact dry floor")
	rejected.free()
	w.cam.make_current()
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	a=w.actor
	donut=w.entities.get_entity("QA_BASIN_DONUT")
	assert(at(a).distance_to(previous)<.1 and a.can_swim() and not w.swim_control.up and not w.swim_control.down)
	assert(is_instance_valid(donut) and donut.motion.elevation==-62. and donut.motion.grounded)
	# Surface and move onto dry ground with the same held controls.
	key(KEY_SPACE,true)
	w.set_test_input(Vector2.LEFT)
	for i in hz*6:
		await physics_frame
		if a.position.x<Basin.position.x-18. and a.motion.grounded:break
	key(KEY_SPACE,false)
	w.set_test_input(Vector2.ZERO)
	await frames(.35)
	print("BASIN player exit ",at(a)," grounded ",a.motion.grounded)
	assert(a.position.x<Basin.position.x-5. and a.motion.grounded and is_equal_approx(a.motion.elevation,0.) and a._current_water()==null)
	assert(a.motion._safe_elevation==0. and not Basin.has_point(a.motion._safe_position))
	print("PASS F6 BASINS: actual holes, separate beds, native shore, real stamp, controlled dive/ascend/exit, save ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
