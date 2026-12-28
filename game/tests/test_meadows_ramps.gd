extends SceneTree
# Standard native F6 host with a normal declarative two-incline passport.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Motion=Body.ElevationMotion
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Nav=preload("res://scripts/meadows/meadow_multilevel_navigation.gd")
const Fixture="res://tests/fixtures/meadow_ramp_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const START=Vector2(4975,550)
const HIGH=Vector2(5350,260)
var hz:=30
var host:Node
var w:Node
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(body:Body,p:Vector2,h:=0.):
	assert(Travel._place(w,body,p,h,Third))
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
func press(key:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=key
		e.physical_keycode=key
		e.pressed=down
		w._input(e)
func mouse(point:Vector2,down:bool):
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=point
	event.pressed=down
	w._input(event)
func drag(from:Vector2,to:Vector2):
	mouse(from,true)
	assert(not w._drag_id.is_empty(),str([from,w.hud.hit(from)]))
	var move:=InputEventMouseMotion.new()
	move.button_mask=MOUSE_BUTTON_MASK_LEFT
	move.position=to
	w._input(move)
	await frames(.95)
	mouse(to,false)
	await frames(.9)
	assert(w._drag_id.is_empty())
func screen_at(point:Vector2,height:float)->Vector2:
	return w.get_viewport().get_canvas_transform()*(point-Vector2(0,height))

func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router),space.last_error)
	var baseline:Dictionary=space.regions.duplicate(true)
	assert(space.regions[Third].ramps.size()==2)
	for kind in ["wrong_direction","too_steep","no_landing","gap","overlap","bad_floor","water","solid_seam"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.locations.back()
		var run:Dictionary=row.spatial.ramps[0]
		match kind:
			"wrong_direction":run.direction="DIAGONAL"
			"too_steep":run.to_height=180
			"no_landing":row.spatial.platforms=[]
			"gap":row.spatial.platforms[0].bounds=[5258,500,192,140]
			"overlap":row.spatial.ramps.append(run.duplicate())
			"bad_floor":row.spatial.entry_heights.mid_ramp=31.
			"water":row.spatial.water.append({"bounds":[5060,510,60,50],"bottom":-10,"surface":5})
			"solid_seam":row.spatial.terraces=[{"bounds":[5250,500,200,140],"height":60}]
		assert(router.import_catalog(bad))
		assert(not space.import_catalog(bad,router) and space.regions==baseline,kind)
func check_support(a:Body):
	assert(a.motion.grounded,str([a.position,a.motion.elevation,a.motion.vertical_speed]))
	assert(a.motion._has_support(a.position,a.motion.elevation,a.surfaces,false),str([a.position,a.motion.elevation]))
func click(target:Vector2,height:float):
	var a:Body=w.actor
	var screen:Vector2=w.get_viewport().get_canvas_transform()*(target-Vector2(0,height))
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=screen
		e.pressed=down
		w._input(e)
	assert(w.click_walk.active and w.click_walk._stair_path,str([target,screen,w.click_walk.destination]))
	var last:=a.position
	for i in hz*30:
		await physics_frame
		check_support(a)
		assert(last.distance_to(a.position)<16.,"pointer path cannot teleport")
		last=a.position
		if not w.click_walk.active:break
	print("CLICK ",target," final ",a.position," h ",a.motion.elevation)
	assert(not w.click_walk.active and a.position.distance_to(target)<6. and absf(a.motion.elevation-height)<1.6)
func _test():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://ramps_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.actor
	var fox:Body=w.entities.get_entity("LEVEL_RAMP_FOX")
	var turtle:Body=w.entities.get_entity("LEVEL_RAMP_TURTLE")
	assert(is_instance_valid(fox) and is_instance_valid(turtle))
	fox.set_parameter("ai_enabled",false)
	turtle.set_parameter("ai_enabled",false)
	assert(w.spatial.regions[Third].ramps.size()==2)
	# The real underside surface builder exposes the same projected
	# affine polygon, not a decorative flat rectangle.
	w._underside_view._sync_surfaces(w._surfaces)
	for ramp:Dictionary in w.spatial.regions[Third].ramps:
		var projected:=PackedVector2Array()
		for p in Motion.ramp_outline(ramp):projected.append(p-Vector2(0,Motion.surface_height(ramp,p)))
		assert(w._underside_view._polygons.has(projected))
	# Real gate from the ordinary starting screen, then legal scenario setup.
	w.set_test_input(Vector2.RIGHT)
	for i in hz*5:
		await physics_frame
		if a.position.x>=391.:break
	w.set_test_input(Vector2.ZERO)
	await frames(.12)
	press(KEY_E)
	await frames(.45)
	assert(a.location_id==Third,a.location_id)
	w.cam.position_smoothing_enabled=false
	place(a,START)
	await frames(.15)
	var heights:=PackedFloat32Array()
	w.set_test_input(Vector2.RIGHT)
	for i in hz*10:
		await physics_frame
		check_support(a)
		if heights.is_empty() or absf(a.motion.elevation-heights[-1])>.05:heights.append(a.motion.elevation)
		if a.position.x>5300:break
	w.set_test_input(Vector2.ZERO)
	print("ASCENT ",a.position," h ",a.motion.elevation," distinct ",heights.size())
	assert(a.position.x>5300 and is_equal_approx(a.motion.elevation,60.) and heights.size()>20)
	w.set_test_input(Vector2.LEFT)
	for i in hz*10:
		await physics_frame
		check_support(a)
		if a.position.x<4978:break
	w.set_test_input(Vector2.ZERO)
	assert(a.position.x<4978 and is_zero_approx(a.motion.elevation))
	# Projected actual high terrace and middle of the affine plane.
	await frames(.15)
	assert(w.hud.activate_tool("remote"))
	var nav:=Nav.new()
	assert(nav.setup(w,a,Third))
	var mid:=Vector3(5125,550,30)
	assert(nav.projected_candidates(Vector2(mid.x,mid.y-mid.z)).any(func(p):return p.is_equal_approx(mid)))
	var route:=nav.plan(Vector3(a.position.x,a.position.y,a.motion.elevation),Vector3(HIGH.x,HIGH.y,100))
	print("RAMP NAV ",route)
	assert(not route.is_empty() and is_equal_approx(route[-1].z,100.))
	await click(HIGH,100.)
	await click(Vector2(mid.x,mid.y),mid.z)
	var jump_base:=a.motion.elevation
	press(KEY_SPACE)
	var peak:=jump_base
	for i in hz*4:
		await physics_frame
		peak=maxf(peak,a.motion.elevation)
		if i>3 and a.motion.grounded:break
	assert(peak>jump_base+10. and a.motion.grounded and absf(a.motion.elevation-jump_base)<.002)
	await click(START,0.)
	# Moving off the true lateral edge falls to the distinct lower ground.
	assert(Travel.move_to_address(w,a,Third,"mid_ramp"))
	w.set_test_input(Vector2.DOWN)
	var fell:=false
	for i in hz*7:
		await physics_frame
		if not a.motion.grounded:fell=true
		if fell and a.motion.grounded and a.motion.elevation<.01:break
	w.set_test_input(Vector2.ZERO)
	assert(fell and a.motion.grounded and a.motion.elevation<.01)
	# Native visual audit uses the exact same scene and input, not a bespoke
	# animation system. Skip long patrol/history checks only for capture.
	if OS.get_cmdline_user_args().has("--qa-ramp-native"):
		# Verify the TRUE rendered underside by leaving an actual physical
		# wand outside the route and climbing both slopes again with keys.
		place(a,START)
		await frames(.15)
		assert(w.hud.activate_tool("wand"))
		await drag(w.hud.tool_center(),screen_at(Vector2(5000,460),0.))
		assert(not w.projection.carried)
		w.set_test_input(Vector2.RIGHT)
		for i in hz*12:
			await physics_frame
			check_support(a)
			if a.position.x>=5350.:break
		w.set_test_input(Vector2.ZERO)
		await frames(.2)
		w.set_test_input(Vector2.UP)
		for i in hz*12:
			await physics_frame
			check_support(a)
			if a.position.y<=265.:break
		w.set_test_input(Vector2.ZERO)
		await frames(.7)
		assert(a.motion.elevation>=99.9 and w._underside_view.phase>.5,str([a.position,a.motion.elevation,w._underside_view.phase]))
		print("NATIVE UNDERLAYER ",a.position," phase ",w._underside_view.phase)
		host.queue_free()
		await process_frame
		print("PASS native ramp walk/turn/jump/fall")
		quit()
		return
	# Two separately authored inhabitants walk the same physical inclines
	# automatically using the ordinary multi-height patrol service.
	place(a,Vector2(5100,465))
	fox.set_parameter("ai_enabled",true)
	turtle.set_parameter("ai_enabled",true)
	var fox_high:=false
	var turtle_high:=false
	for i in hz*55:
		await physics_frame
		check_support(fox)
		check_support(turtle)
		if fox.motion.elevation>=99.9:fox_high=true
		if turtle.motion.elevation>=59.9:turtle_high=true
		if fox_high and turtle_high:break
	print("PATROL ",fox.position," h ",fox.motion.elevation," / ",turtle.position," h ",turtle.motion.elevation)
	assert(fox_high and turtle_high,str([fox.position,fox.motion.elevation,turtle.position,turtle.motion.elevation,w.autonomous_routes.state(fox),w.autonomous_routes.state(turtle)]))
	fox.set_parameter("ai_enabled",false)
	turtle.set_parameter("ai_enabled",false)
	# Larger footprints have feet more than four height units apart while
	# occupying the same inclined surface. A real shove must still transfer.
	assert(fox.set_parameter("size",1.4) and turtle.set_parameter("size",1.4))
	place(fox,Vector2(5090,525),21.6)
	place(turtle,Vector2(5124,525),29.76)
	var turtle_before:=turtle.position
	assert(fox.apply_impulse(Vector2(175,0)*fox._total_mass()))
	await frames(.5)
	assert(turtle.position.x>turtle_before.x+1. and turtle.motion.grounded and absf(turtle.motion.elevation-Motion.surface_height(w.spatial.regions[Third].ramps[0],turtle.position))<.002,str([turtle_before,turtle.position,turtle.motion.elevation]))
	assert(fox.set_parameter("size",1.) and turtle.set_parameter("size",1.))
	place(fox,Vector2(5350,260),100.)
	# A real pocket item drops from the actual projected cursor to the
	# affine floor, then an ordinary impulse changes its height continuously.
	place(turtle,Vector2(5530,620),0.)
	place(a,Vector2(5035,550),8.4)
	await frames(.15)
	var slot:int=w.backpack.items.find("")
	assert(slot>=0)
	var item:Body=w.create_meadow_consumable("QA_RAMP_DONUT","DONUT",a.position,a.motion.elevation,slot)
	assert(is_instance_valid(item))
	w.hud.bag_open=true
	await frames(.12)
	await drag(w.hud.slot_visual_rect(slot).get_center(),screen_at(Vector2(5110,570),26.4))
	w.hud.bag_open=false
	assert(not item.stowed and item.motion.grounded and item.position.distance_to(Vector2(5110,570))<.2 and absf(item.motion.elevation-26.4)<.02,str([item.position,item.motion.elevation]))
	var old_h:=item.motion.elevation
	assert(item.apply_impulse(Vector2(90,0)*item._total_mass()))
	await frames(.4)
	assert(item.motion.grounded and item.motion.elevation>old_h and absf(item.motion.elevation-Motion.surface_height(w.spatial.regions[Third].ramps[0],item.position))<.002)
	# Held tool drop and its independent physical inertia use the exact
	# slope and cross the joined seam to the flat high landing.
	place(a,Vector2(5180,540),43.2)
	await frames(.15)
	assert(w.hud.activate_tool("scanner"))
	await drag(w.hud.tool_center(),screen_at(Vector2(5230,560),55.2))
	assert(not w.tool_is_carried("scanner"))
	var scanner:Dictionary=w._showcase_ground.scanner
	assert(scanner.drop.grounded and scanner.point.distance_to(Vector2(5230,560))<.25 and absf(scanner.drop.elevation-55.2)<.02,str([scanner.point,scanner.drop.elevation]))
	assert(w.loose_tools.push(w,"scanner",Vector2(180,0)))
	await frames(.9)
	print("SCANNER ",scanner.point," h ",scanner.drop.elevation)
	assert(scanner.drop.grounded and scanner.point.x>5250. and is_equal_approx(scanner.drop.elevation,60.),str([scanner.point,scanner.drop.elevation]))
	# Exact named address and full profile preserve the continuous height.
	assert(Travel.move_to_address(w,a,Third,"mid_north"))
	assert(is_equal_approx(a.motion.elevation,80.) and a.position==Vector2(5350,430))
	assert(w.save_meadow_profile())
	var path:String=host.profile_path
	assert(Profile.load_scene(host,path))
	await frames(.4)
	host=current_scene
	w=host.world
	assert(w.actor.location_id==Third and is_equal_approx(w.actor.motion.elevation,80.))
	item=w.entities.get_entity("QA_RAMP_DONUT")
	assert(is_instance_valid(item) and item.motion.grounded and item.motion.elevation>old_h)
	assert(not w.tool_is_carried("scanner") and is_equal_approx(w._showcase_ground.scanner.drop.elevation,60.))
	# Full native FORWARD uses real slope foot positions, then the ordinary
	# one-hour REWIND restores the exact former incline and tool identities.
	assert(w.world_clock.set_pace_scale(4.))
	await frames(.4)
	var original_actor:Vector2=w.actor.position
	var original_height:float=w.actor.motion.elevation
	var history_before:float=w.world_history.now
	assert(w.hud.activate_tool("time-button"))
	var f=w.utility_artifacts.time_forward
	f.qa_disable_episodes=true
	f._rng.seed=372
	w.utility_artifacts.time_direction="FORWARD"
	press(KEY_Q)
	assert(f.active())
	var moved:=false
	for i in 4000:
		await physics_frame
		if w.actor.position.distance_to(original_actor)>10.:moved=true
		if not f.active():break
	print("RAMP FORWARD ",f.last_result," elapsed ",f.elapsed_world," moved ",moved)
	assert(moved and f.last_result=="COMPLETED" and absf(w.world_history.now-history_before-60.)<.1)
	w.utility_artifacts.time_direction="REWIND"
	press(KEY_Q)
	await frames(.35)
	host=current_scene
	w=host.world
	assert(w.actor.position.distance_to(original_actor)<.02 and absf(w.actor.motion.elevation-original_height)<.02 and w.actor.location_id==Third)
	assert(not w.tool_is_carried("scanner") and is_equal_approx(w._showcase_ground.scanner.drop.elevation,60.))
	# An authored console uses the true floor at its own position.
	place(w.actor,Vector2(5220,550),52.8)
	await frames(.15)
	press(KEY_E)
	assert(w.ancient_console.eligible(),"physical incline console")
	press(KEY_ESCAPE)
	# Ordinary E threshold on the ramp is reachable from a slightly
	# different real height only because its connected surface permits it.
	place(w.actor,Vector2(5138,550),33.12)
	await frames(.15)
	press(KEY_E)
	await frames(.25)
	assert(w.actor.location_id==w.LevelID)
	print("PASS F6 RAMPS: real gate, smooth keyboard/point navigation, real jump/landing/edge, two-species patrol/contact, pocket/tool slope motion, exact full profile and FORWARD/REWIND ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
