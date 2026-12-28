extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Fixture="res://tests/fixtures/meadow_basin_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func tap(code:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		e.physical_keycode=code
		w._input(e)
func key(code:Key,pressed:bool):
	var e:=InputEventKey.new()
	e.pressed=pressed
	e.keycode=code
	e.physical_keycode=code
	root.push_input(e,true)
func place(body:Body,point:Vector2,location:String):
	assert(not body.is_attached() and not body.has_passenger())
	assert(Travel._place(w,body,point,0.,location),str([body.entity_id,point]))
func prepare(body:Body):
	assert(body.set_parameter("ai_enabled",false) and body.set_parameter("behavior_mode","IDLE"))
func reserve(body:Body,location:String):
	assert(body.location_id==location and w._entity_location(body.motion._safe_position)==location)
	assert(body.motion._has_support(body.motion._safe_position,body.motion._safe_elevation,w._decks,true))
	assert(body._is_dry(body.motion._safe_position,body.motion._safe_elevation))
	assert(w._entity_location(Vector2(body.emergency_anchor.x,body.emergency_anchor.y))==location)
func actual_fall(body:Body,old:Vector2,h:float,vertical:float,planar:Vector2,location:String):
	assert(not body.is_attached() and not body.motion.grounded)
	assert(body.position.distance_to(old)<40. and is_equal_approx(body.motion.elevation,h) and is_equal_approx(body.motion.vertical_speed,vertical),str([old,h,vertical,body.position,body.motion.elevation,body.motion.vertical_speed]))
	assert(body._impulse_velocity.is_equal_approx(planar),str([body._impulse_velocity,planar]))
	reserve(body,location)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://attachment_loss.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.actor
	var turtle:Body=w.entities.get_entity("LEVEL_SWIM_TURTLE")
	var fox:Body=w.entities.get_entity("LEVEL_SWIM_FOX")
	prepare(turtle)
	prepare(fox)
	assert(turtle.set_parameter("rideable",true) and turtle.set_parameter("mass",2.))
	place(a,Vector2(5033,480),Third)
	place(turtle,Vector2(5060,480),Third)
	place(fox,Vector2(5105,535),Third)
	w.moon.direction=&"east"
	await frames(.15)
	tap(KEY_R)
	assert(a.is_riding() and a._carrier==turtle)
	# The existing attachment restrictions remain transactional: a size
	# change or withdrawal of a used seat is not a new forced-loss event.
	assert(not turtle.set_parameter("size",1.3) and not a.set_parameter("size",1.3) and not turtle.can_apply_size_potion("GROW") and not a.can_apply_size_potion("SHRINK"))
	assert(not turtle.set_parameter("rideable",false) and a.is_riding())
	var old_anchor:Vector2=a.motion._safe_position
	assert(turtle.apply_impulse(Vector2(160,0)*turtle._total_mass(),420.*turtle._total_mass()))
	await frames(.3)
	assert(a.is_riding() and a.motion.elevation>65. and a.position.distance_to(old_anchor)>55.,str([a.position,old_anchor,a.motion.elevation]))
	assert(not a.try_dismount(),"no ordinary dry exit from this height")
	var old:Vector2=a.position
	var h:=a.motion.elevation
	var speed:=a.motion.vertical_speed
	var planar:=turtle.velocity
	turtle.take_fire_damage(900)
	assert(not turtle.get_parameter("alive") and not a.is_attached())
	actual_fall(a,old,h,speed,planar,Third)
	assert(a.motion._safe_position.distance_to(old)<50. and a.motion._safe_position.distance_to(old_anchor)>20.,"use a local new dry reserve, not the distant boarding spot")
	var ids:Array=w.entities.list_ids()
	var bag:Array=w.backpack.items.duplicate()
	# The physical release must be a normal saveable body in flight.
	assert(w.save_meadow_profile())
	var saved_p:=a.position
	var saved_h:=a.motion.elevation
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	a=w.actor
	turtle=w.entities.get_entity("LEVEL_SWIM_TURTLE")
	fox=w.entities.get_entity("LEVEL_SWIM_FOX")
	assert(a.position.is_equal_approx(saved_p) and is_equal_approx(a.motion.elevation,saved_h) and not a.is_attached() and not turtle.get_parameter("alive"))
	reserve(a,Third)
	assert(w.entities.list_ids()==ids and w.backpack.items==bag)
	await frames(.35)
	assert(not a.is_attached() and a.position.distance_to(old_anchor)>30.)
	# Another real carrier with a protected seat dies deep underwater.
	# Non-swimming Luna remains in the physical water, not on the shore.
	prepare(fox)
	assert(fox.set_parameter("mass",3.) and fox.set_parameter("rideable",true) and fox.set_parameter("speed",1.))
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"LOSS_SWIM":{"ability_id":"SWIM","enabled":true,"protected":false}}}))
	assert(fox.can_swim() and not a.can_swim())
	place(fox,Vector2(5145,493),Third)
	place(a,Vector2(5118,493),Third)
	w.moon.direction=&"east"
	await frames(.12)
	tap(KEY_R)
	assert(a.is_riding() and a._carrier==fox)
	key(KEY_SHIFT,true)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*7:
		await physics_frame
		if fox.position.x>5262. and fox.motion.elevation<-54.:break
	w.set_test_input(Vector2.ZERO)
	key(KEY_SHIFT,false)
	await frames(.14)
	assert(fox.motion.elevation<-50. and a._current_water()==fox._current_water() and a._current_water()!=null)
	assert(not a.try_dismount())
	old=a.position
	h=a.motion.elevation
	speed=a.motion.vertical_speed
	planar=fox.velocity
	assert(fox.set_parameter("alive",false))
	assert(not fox.get_parameter("alive"))
	actual_fall(a,old,h,speed,planar,Third)
	assert(a._current_water()!=null and a.motion.elevation<0.,"no false shore teleport")
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	a=w.actor
	await frames(.1)
	assert(a.location_id==Third and a._current_water()!=null and not a.is_attached())
	reserve(a,Third)
	# If Luna is the carrier and dies high in the air, a real passenger
	# cannot hold the ordinary biome recovery hostage. The passenger
	# remains in the original region and keeps its real identity.
	var carried:Body=w._fox
	prepare(carried)
	assert(carried.set_parameter("size",.6) and carried.set_parameter("mass",.8) and carried.set_parameter("pickable",true))
	place(a,Vector2(5060,510),Third)
	place(carried,Vector2(5083,510),Third)
	w.moon.direction=&"east"
	await frames(.12)
	tap(KEY_F)
	assert(carried.is_carried_by(a))
	await frames(1.2)
	var mark:Dictionary=w.world_history._records.back()
	var history:Dictionary=JSON.parse_string(mark.encoded.get_string_from_utf8())
	assert(history.world.entities.any(func(row):return row.id==carried.entity_id and row.attachment.carrier_id==a.entity_id and row.attachment.carried))
	assert(a.apply_impulse(Vector2(0,-120)*a._total_mass(),420.*a._total_mass()))
	await frames(.25)
	assert(a.motion.elevation>40. and carried.is_carried_by(a) and not a.try_drop())
	old=carried.position
	h=carried.motion.elevation
	speed=carried.motion.vertical_speed
	planar=a.velocity
	w.player_life.damage(a,900)
	assert(w.player_life.active() and not a.get_parameter("alive"))
	actual_fall(carried,old,h,speed,planar,Third)
	assert(not w.save_meadow_profile())
	await frames(1.2)
	assert(not w.player_life.active() and a.get_parameter("alive") and not a.has_passenger(),"Luna must recover from biome death without dragging the released passenger")
	assert(carried.location_id==Third and w.entities.get_entity(carried.entity_id)==carried)
	assert(w.entities.list_ids()==ids and w.backpack.items==bag)
	assert(w.world_clock.set_pace_scale(4.))
	while w.world_history.now<float(mark.stamp)+60.12:await physics_frame
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.hud.activate_tool("time-button"))
	assert(w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_Q)
	for i in 12:
		await process_frame
		if current_scene!=host:break
	assert(current_scene!=host)
	host=current_scene
	w=host.world
	a=w.actor
	carried=w._fox
	assert(a.get_parameter("alive") and carried.is_carried_by(a) and a.location_id==Third)
	assert(w.entities.list_ids()==ids and w.backpack.items==bag)
	await frames(.3)
	tap(KEY_F)
	for i in hz*3:
		if carried.motion.grounded:break
		await physics_frame
	assert(not carried.is_attached() and carried.motion.grounded)
	# A physical dynamic Catalog body can disappear through the real
	# registry/node cleanup even when the observer is in another screen.
	# Do not unlock the wand deletion menu for attached groups.
	place(a,Vector2(5060,510),Third)
	var summons=w.utility_artifacts.summons
	assert(w.hud.activate_tool("catalog"))
	assert(summons.begin({"id":"turtle","label":"Черепашка","studied":true,"available":true,"portrait":w.TURTLE_CELS[0]},"original",Vector2(5110,550)))
	var rain=summons.pending.get_child(0)
	rain.set_process(false)
	rain.advance(rain.LENGTH+.01)
	await frames(.15)
	var printed:Body=w.entities.get_entity(summons.live_id)
	assert(is_instance_valid(printed) and printed.record.category=="turtle")
	prepare(printed)
	assert(printed.set_parameter("rideable",true) and printed.set_parameter("mass",2.))
	place(printed,Vector2(5060,550),Third)
	place(carried,Vector2(5033,550),Third)
	await frames(.12)
	assert(printed.try_board(carried),"real independent fauna pair")
	assert(Travel.move_to_address(w,a,w.LevelID))
	assert(a.location_id==w.LevelID and carried.location_id==Third and carried.is_riding())
	assert(printed.apply_impulse(Vector2(0,-160)*printed._total_mass(),420.*printed._total_mass()))
	await frames(.28)
	assert(carried.is_riding() and carried.motion.elevation>65.)
	old=carried.position
	h=carried.motion.elevation
	speed=carried.motion.vertical_speed
	var removed_id:String=printed.entity_id
	var count:int=w.entities.list_ids().size()
	var at_exit:Dictionary={}
	var inherited:=printed.velocity
	printed.tree_exited.connect(func():
		at_exit.position=carried.position
		at_exit.height=carried.motion.elevation
		at_exit.speed=carried.motion.vertical_speed
		at_exit.impulse=carried._impulse_velocity
		at_exit.attached=carried.is_attached())
	summons._discard(printed)
	await process_frame
	await process_frame
	assert(not is_instance_valid(printed) and w.entities.get_entity(removed_id)==null)
	assert(not carried.is_attached() and not carried.motion.grounded and carried.location_id==Third)
	# Observe the exact exit-tree transition, before the next 30/60 Hz
	# gravity tick. Waiting process frames alone is rate-dependent.
	assert(not at_exit.is_empty() and not at_exit.attached and Vector2(at_exit.position).is_equal_approx(old) and is_equal_approx(at_exit.height,h) and is_equal_approx(at_exit.speed,speed) and Vector2(at_exit.impulse).is_equal_approx(inherited),str(at_exit))
	assert(carried.position.distance_to(old)<40. and carried.motion.elevation>40.)
	reserve(carried,Third)
	assert(w.entities.list_ids().size()==count-1 and w.entities.get_entity(carried.entity_id)==carried and a.location_id==w.LevelID)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	carried=w._fox
	assert(not carried.is_attached() and carried.location_id==Third and w.actor.location_id==w.LevelID and w.entities.get_entity(removed_id)==null)
	reserve(carried,Third)
	assert(w.entities.list_ids()==ids and w.backpack.items==bag)
	print("PASS F6 ATTACHMENT LOSS: actual airborne and submerged carrier death, player death with passenger, save/REWIND, offscreen physical removal ",hz," ",root.size)
	current_scene.queue_free()
	await process_frame
	quit()
