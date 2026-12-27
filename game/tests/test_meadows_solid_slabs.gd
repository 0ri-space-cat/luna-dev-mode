extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Fixture:="res://tests/fixtures/meadow_slab_catalog.json"
const Third:="QA_SPATIAL_TEMPLATE"
var host:Node
var w:Node
var hz:=30
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(a:Body,p:Vector2,h:=0.):
	a.position=p
	a.location_id=Third
	a.motion.reset_on_surface(p,h)
	a.velocity=Vector2.ZERO
	a._impulse_velocity=Vector2.ZERO
	a.direction=Vector2.ZERO
	a._sync_projection()
	if a==w.actor:w.reset_player_travel_trace()
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router),space.last_error)
	var baseline:Dictionary=space.regions.duplicate(true)
	for kind in ["inverted","outside","overlap","blocked_entry","no_support","legacy"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.locations.back()
		match kind:
			"inverted":row.spatial.slabs[0].top=30
			"outside":row.spatial.slabs[0].bounds=[5900,720,400,100]
			"overlap":row.spatial.slabs.append({"bounds":[5280,480,100,80],"bottom":50,"top":80})
			"blocked_entry":row.entries.entry=[5140,395]
			"no_support":row.spatial.entry_heights.roof=55
			"legacy":bad.locations[0].spatial.slabs=row.spatial.slabs
		assert(router.import_catalog(bad))
		assert(not space.import_catalog(bad,router) and space.regions==baseline,kind)
func _test():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://solid_slabs_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var a:Body=w.actor
	w._fox.set_parameter("behavior_mode","IDLE")
	w._fox.set_parameter("ai_enabled",false)
	assert(w.spatial.regions[Third].slabs.size()==2 and a.solid_slabs.size()==2)
	assert(Travel.move_to_address(w,a,Third,"entry"))
	place(a,Vector2(5330,520))
	await frames(3)
	assert(a.motion.grounded)
	var limit:=48.-a.body_height()
	var peak:=0.
	a.jump()
	for i in hz*2:
		await physics_frame
		peak=maxf(peak,a.motion.elevation)
		assert(a.motion.elevation<=limit+.05)
	print("ceiling peak ",peak," limit ",limit)
	assert(peak>limit-.5 and a.motion.grounded and absf(a.motion.elevation)<.001)
	# A large body cannot be placed or grown into the solid volume, but
	# ordinary Luna gets under it and straight through.
	assert(not a.can_set_size(2.))
	var p:=a.position
	w.set_test_input(Vector2.RIGHT)
	await frames(hz)
	w.set_test_input(Vector2.ZERO)
	assert(a.position.x>p.x+55. and a.motion.grounded)
	# A normal body is too tall for low passage, small body walks through.
	place(a,Vector2(5045,395))
	await frames(3)
	w.set_test_input(Vector2.RIGHT)
	await frames(hz)
	w.set_test_input(Vector2.ZERO)
	print("normal passage x ",a.position.x)
	assert(a.position.x<5074. and a.motion.grounded)
	assert(a.set_parameter("size",.5))
	w.set_test_input(Vector2.RIGHT)
	await frames(hz)
	w.set_test_input(Vector2.ZERO)
	print("small passage x ",a.position.x)
	assert(a.position.x>5095. and a.motion.grounded)
	assert(not a.can_set_size(1.))
	assert(w.save_meadow_profile())
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w,false),"",true,true))
	assert(w.restore_meadow_profile(saved))
	a=w.actor
	assert(is_equal_approx(float(a.get_parameter("size")),.5) and not a.can_set_size(1.))
	# Move/jump diagonally through the boundary. No completed native tick
	# leaves the body clipped into a slab, even when head height and side
	# contact occur in the same tick.
	place(a,Vector2(5228,520))
	assert(a.set_parameter("size",1.))
	var reached_roof:=false
	for x:float in [5185.,5220.,5230.,5240.,5246.,5250.,5255.]:
		place(a,Vector2(x,520))
		await frames(2)
		a.jump()
		w.set_test_input(Vector2.RIGHT)
		for i in hz:
			await physics_frame
			assert(a.fits_walls_at(a.position,a.motion.elevation,a.foot_radius()),str(x," clipped at ",a.position,", ",a.motion.elevation))
		w.set_test_input(Vector2.ZERO)
		await frames(hz)
		assert(a.motion.grounded)
		if is_equal_approx(a.motion.elevation,60.):reached_roof=true
	assert(reached_roof,"Reach roof by physical jump")
	# Same authored geometry also catches a different creature.
	assert(Travel.move_to_address(w,w._fox,Third,"entry"),str(w._fox.position," ",w._fox.location_id," grounded ",w._fox.motion.grounded," alive ",w._fox.get_parameter("alive")," quiet ",w._profile_quiet()))
	var fox:Body=w._fox
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	place(fox,Vector2(5330,520))
	await frames(3)
	fox.jump()
	for i in hz:
		await physics_frame
		assert(fox.motion.elevation<=48.-fox.body_height()+.05)
	assert(fox.motion.grounded)
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"SLAB_FLIGHT":{"ability_id":"FLY","enabled":true,"protected":false}}}))
	assert(fox.set_parameter("ai_enabled",true))
	fox.autonomous_flight_target=Vector3(5330,520,120.)
	for i in hz*3:
		await physics_frame
		assert(fox.motion.elevation<=48.-fox.body_height()+.05)
	assert(fox.motion.elevation>10.)
	fox.autonomous_flight_target=Vector3.INF
	fox.set_parameter("ai_enabled",false)
	fox.thrust_requested=false
	await frames(hz)
	assert(fox.motion.grounded)
	# A ceiling has a separately usable real top with a declared address.
	assert(Travel.move_to_address(w,a,Third,"roof"))
	assert(a.motion.grounded and is_equal_approx(a.motion.elevation,60.))
	assert(a.set_parameter("size",1.))
	# Rays travel underneath/above the slab, not through the solid volume.
	assert(Body.segment_clears_walls(Vector3(5250,520,10),Vector3(5410,520,10),a.walls))
	assert(not Body.segment_clears_walls(Vector3(5250,520,54),Vector3(5410,520,54),a.walls))
	assert(Body.segment_clears_walls(Vector3(5250,520,70),Vector3(5410,520,70),a.walls))
	assert(not Body.segment_clears_walls(Vector3(5330,520,0),Vector3(5330,520,90),a.walls))
	var path:String=host.profile_path
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("MEADOWS SOLID SLABS OK ",hz," jump, small passage, growth, creature, roof address, ray and save")
	quit(0)
