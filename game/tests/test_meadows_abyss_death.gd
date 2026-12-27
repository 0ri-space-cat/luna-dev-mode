extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Fixture:="res://tests/fixtures/meadow_abyss_catalog.json"
const Third:="QA_SPATIAL_TEMPLATE"
const Meadow:="ET_MEADOWS_ART_TEST"
var hz:=30
var host:Node
var w:Node
var deaths:Array=[]
var recovered:Array=[]
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(p:Vector2,h:=0.):
	var a=w.actor
	a.position=p
	a.location_id=Third
	a.motion.reset_on_surface(p,h)
	a.velocity=Vector2.ZERO
	a._impulse_velocity=Vector2.ZERO
	a.direction=Vector2.ZERO
	a._sync_projection()
	w.reset_player_travel_trace()
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router))
	var baseline:Dictionary=space.regions.duplicate(true)
	for kind in ["unknown_biome","unknown_start","other_biome","wrong_entry","no_edge","overlap","legacy_abyss"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.locations.back()
		match kind:
			"unknown_biome":row.biome="UNKNOWN"
			"unknown_start":bad.biomes[0].start_location="UNKNOWN"
			"other_biome":bad.biomes[0].start_location="ET_DUPLICATION_LAKE_TEST"
			"wrong_entry":bad.biomes[0].start_entry="UNKNOWN"
			"no_edge":row.spatial.abyss_zones=[[5360,470,40,40]]
			"overlap":row.spatial.abyss_zones.append([5060,270,120,100])
			"legacy_abyss":bad.locations[0].spatial.abyss_zones=[[300,300,40,40]]
		assert(router.import_catalog(bad))
		assert(not space.import_catalog(bad,router) and space.regions==baseline,kind)
func _test():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://abyss_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var a=w.actor
	assert(w.spatial.biome_start(Third)=={"address":Meadow,"entry":"entry"},"Invalid biome catalog")
	assert(w.spatial.is_abyss_at(Third,Vector2(5145,350)))
	assert(not w.spatial.is_abyss_at(Third,Vector2(5035,350)))
	assert(w.spatial.biome_start("ET_DUPLICATION_LAKE_TEST").address=="ET_DUPLICATION_LAKE_TEST")
	w.player_life.died.connect(func(id):deaths.append([id,a.get_parameter("health"),a.get_parameter("alive")]))
	w.player_life.recovered.connect(func(id):recovered.append(id))
	assert(Travel.move_to_address(w,a,Third,"entry"))
	place(Vector2(5035,350))
	await frames(3)
	assert(a.motion.grounded)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*9:
		await physics_frame
		if a.position.x>5240:break
	w.set_test_input(Vector2.ZERO)
	await frames(3)
	print("crossed ",a.position," h ",a.motion.elevation," confidence ",a.hidden_bridge_confident)
	assert(a.position.x>5240 and a.motion.grounded and a.hidden_bridge_confident and deaths.is_empty(),"Walk across permanent physical void bridge")
	# In a QA-only stacked support, a fragile bridge disappears but the
	# real permanent support below catches the same body, even over void.
	place(Vector2(5145,350),38.)
	await frames(3)
	assert(a.motion.grounded and w.observation_surfaces.active.has("QA_UPPER_FRAGILE"))
	a.jump()
	await frames(2)
	assert(not w.observation_surfaces.active.has("QA_UPPER_FRAGILE"))
	await frames(hz*2)
	assert(a.motion.grounded and is_zero_approx(a.motion.elevation) and deaths.is_empty() and not w.player_life.abyss_falling())
	# A lower real surface is not an abyss.
	place(Vector2(5235,550),28.)
	await frames(3)
	w.set_test_input(Vector2.LEFT)
	await frames(hz)
	w.set_test_input(Vector2.ZERO)
	await frames(hz)
	assert(a.motion.grounded and is_zero_approx(a.motion.elevation) and deaths.is_empty())
	# Step off the very same cliff at a place with no support.
	place(Vector2(5035,405))
	await frames(3)
	assert(w.save_meadow_profile())
	var checkpoint:=FileAccess.get_file_as_bytes(host.profile_path)
	var ids=w.entities.list_ids()
	var bag=w.backpack.items.duplicate()
	var original_recoveries:int=a.recoveries
	assert(w._fox.set_parameter("mass",3.))
	w.set_test_input(Vector2.RIGHT)
	var saw_fall:=false
	for i in hz*4:
		await physics_frame
		if w.player_life.abyss_falling():
			saw_fall=true
			assert(not w.save_meadow_profile())
			w.set_test_input(Vector2.ZERO)
		if w.player_life.active():break
	w.set_test_input(Vector2.ZERO)
	print("fall ",a.position," h ",a.motion.elevation," falling ",saw_fall," deaths ",deaths)
	assert(saw_fall and w.player_life.active() and deaths==[[a.entity_id,0,false]])
	assert(a.recoveries==original_recoveries and not w.save_meadow_profile())
	await frames(hz)
	assert(not w.player_life.active() and a.get_parameter("alive") and a.location_id==Meadow)
	assert(a.position.distance_to(Vector2(240,440))<100. and a.is_physics_processing())
	assert(w.actor==a and w.entities.list_ids()==ids and w.backpack.items==bag and recovered==[a.entity_id])
	assert(is_equal_approx(float(w._fox.get_parameter("mass")),3.) and FileAccess.get_file_as_bytes(host.profile_path)==checkpoint)
	# A deliberate jump into the same empty gap is also fatal, without
	# automatic midair repositioning. Stop horizontal input over the void.
	assert(Travel.move_to_address(w,a,Third,"entry"))
	place(Vector2(5035,405))
	await frames(3)
	a.jump()
	assert(not a.motion.grounded and a.motion.vertical_speed>0.)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*2:
		await physics_frame
		if a.position.x>5110:break
	w.set_test_input(Vector2.ZERO)
	assert(a.position.x>5070 and a.position.x<5220)
	for i in hz*4:
		await physics_frame
		if w.player_life.active():break
	assert(w.player_life.active() and deaths.size()==2)
	await frames(hz)
	assert(a.get_parameter("alive") and a.location_id==Meadow and recovered.size()==2)
	# Other lethal events share the authored biome destination.
	assert(Travel.move_to_address(w,a,Third,"entry"))
	assert(w.player_life.fatal_contact(a)=="DEATH")
	await frames(hz)
	assert(a.get_parameter("alive") and a.location_id==Meadow and deaths.size()==3 and recovered.size()==3)
	# A genuine existing Phoenix module rescues the body once, without
	# granting general cliff immunity or changing the normal biome policy.
	assert(Travel.move_to_address(w,a,Third,"entry"))
	assert(a.record.set_component("ABILITY_SET",{"instances":{"QA_ABYSS_ASHES":{"ability_id":"FROM_ASHES","enabled":true,"protected":false}}}))
	place(Vector2(5035,405))
	await frames(3)
	var before_recoveries:int=a.recoveries
	w.set_test_input(Vector2.RIGHT)
	for i in hz*4:
		await physics_frame
		if w.player_life.abyss_falling():w.set_test_input(Vector2.ZERO)
		if a.recoveries>before_recoveries:break
	w.set_test_input(Vector2.ZERO)
	await frames(4)
	assert(a.recoveries==before_recoveries+1 and a.location_id==Third and a.motion.grounded)
	assert(a.get_parameter("alive") and w.module_runtime.ashes.spent(a) and deaths.size()==3)
	assert(a.get_parameter("health")==ceili(float(a.get_parameter("max_health"))*.15))
	var path:String=host.profile_path
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("MEADOWS ABYSS DEATH OK ",hz," genuine bridge, lower floor, terminal cliff, biome recovery, retained world")
	quit(0)
