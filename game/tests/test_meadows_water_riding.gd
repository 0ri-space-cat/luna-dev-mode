extends SceneTree
# Real F6 entry and the normal Ride/Space/Shift input; no replacement physics.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Fixture="res://tests/fixtures/meadow_basin_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const FOX="LEVEL_SWIM_FOX"
const TURTLE="LEVEL_SWIM_TURTLE"
const Basin:=Rect2(5190,420,260,180)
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
func tap(code:Key):
	key(code,true)
	key(code,false)
func at(body:Body)->Vector3:return Vector3(body.position.x,body.position.y,body.motion.elevation)
func row(id:String,data:Dictionary)->Dictionary:
	return data.world.entities.filter(func(e):return e.id==id)[0]
func snapshot()->Dictionary:return JSON.parse_string(JSON.stringify(Profile.make(w)))
func place(body:Body,p:Vector2):
	assert(Travel._place(w,body,p,0.,Third),str([body.entity_id,p]))
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
func grant(token:String,mount:Body):
	var donor:Body=w.utility_artifacts.reality_stamp.lamp
	assert(donor.record.set_component("ABILITY_SET",{"instances":{token:{"ability_id":"SWIM","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,donor.entity_id,token,true))
	assert(bank.move_instance(w.actor.entity_id,mount.entity_id,token,false))
	assert(mount.can_swim() and not w.actor.can_swim())
func prepare(mount:Body):
	assert(mount.set_parameter("ai_enabled",false))
	assert(mount.set_parameter("behavior_mode","IDLE"))
	assert(mount.set_parameter("mass",3.))
	assert(mount.set_parameter("speed",1.))
	assert(mount.set_parameter("rideable",true))
func attached(mount:Body):
	var a:Body=w.actor
	assert(a.is_riding() and a._carrier==mount and mount._rider==a and not a.can_swim())
	assert(a.position.is_equal_approx(mount.position))
	assert(is_equal_approx(a.motion.elevation,mount.motion.elevation+mount._attachment_height(false)))
	assert(not a.motion.grounded and a.fits_motion_walls_at(a.position,a.motion.elevation))
func authoring():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router),space.last_error)
	for basin:Dictionary in space.regions[Third].basins:
		assert(not basin.exits.is_empty() and not basin.ride_exits.is_empty())
	var base:=space.regions.duplicate(true)
	for kind in ["closed","capacity","type","extra","invalid_form"]:
		var corrupt:Dictionary=data.duplicate(true)
		var d:Dictionary=corrupt.locations.back()
		match kind:
			"closed":d.spatial.slabs=[{"bounds":[5167,397,306,226],"bottom":4,"top":12}]
			"capacity":d.entities[0].seat.capacity=-2
			"type":d.entities[0].seat.protected="yes"
			"extra":d.entities[0].seat.fake_swim=true
			"invalid_form":d.entities[0].form="donut"
		assert(router.import_catalog(corrupt),kind)
		assert(not space.import_catalog(corrupt,router) and space.regions==base,kind+" "+space.last_error)

func board_from(mount:Body,point:Vector2,side:Vector2):
	place(mount,point)
	place(w.actor,point-side*27.)
	w.moon.direction=&"east" if side.x>0 else &"west"
	await frames(.08)
	tap(KEY_R)
	attached(mount)
	await frames(.3)
	assert(w.moon.visual_state in ["ride","fox_ride"] and is_equal_approx(w.moon._sprite.scale.x,177.0/370.0*w.actor.body_size))

func dive(mount:Body,heading:Vector2):
	key(KEY_SHIFT,true)
	w.set_test_input(heading)
	for i in hz*7:
		await physics_frame
		if Basin.has_point(mount.position) and mount.position.distance_to(Basin.get_center())<58. and mount.motion.elevation<-54.:break
	w.set_test_input(Vector2.ZERO)
	key(KEY_SHIFT,false)
	await frames(.20)
	print("RIDE dive ",mount.entity_id," ",at(mount)," passenger ",at(w.actor)," controls ",mount.swim_intent)
	attached(mount)
	assert(Basin.has_point(mount.position) and mount.motion.elevation<-50.)
	assert(w.actor.motion.elevation+w.actor.body_height()<mount._current_water().surface)
	assert(w.actor._current_water()==mount._current_water())
	assert(not mount._rider.can_swim())
	assert(is_zero_approx(mount.swim_intent) and is_zero_approx(w.actor.swim_intent))

func leave_water(mount:Body,heading:Vector2):
	key(KEY_SPACE,true)
	w.set_test_input(heading)
	for i in hz*8:
		await physics_frame
		if not Basin.grow(40.).has_point(mount.position) and mount.motion.grounded:break
	w.set_test_input(Vector2.ZERO)
	key(KEY_SPACE,false)
	await frames(.15)
	print("RIDE exit ",mount.entity_id," ",at(mount)," passenger ",at(w.actor))
	attached(mount)
	assert(not Basin.has_point(mount.position) and mount.motion.elevation>=0.)
	tap(KEY_R)
	assert(not w.actor.is_attached() and not mount.has_passenger())
	await frames(.5)
	assert(w.actor.motion.grounded and w.actor._current_water()==null and mount._current_water()==null)

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	authoring()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://water_ride_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.actor
	var fox:Body=w.entities.get_entity(FOX)
	var turtle:Body=w.entities.get_entity(TURTLE)
	w._fox.set_parameter("ai_enabled",false)
	prepare(fox)
	prepare(turtle)
	assert(fox.seat_snapshot().protected and turtle.seat_snapshot().protected and not w._fox.seat_snapshot().protected)
	assert(not fox.can_swim() and not turtle.can_swim() and not a.can_swim())
	assert(Travel.move_to_address(w,a,Third,"entry"))
	w.cam.position_smoothing_enabled=false
	grant("QA_WATER_RIDE_FOX",fox)
	grant("QA_WATER_RIDE_TURTLE",turtle)
	await board_from(fox,Vector2(5145,493),Vector2.RIGHT)
	await dive(fox,Vector2.RIGHT)
	# Blind mashing R in the middle cannot abandon a non-swimming Luna.
	tap(KEY_R)
	attached(fox)
	var deep:=snapshot()
	assert(w.save_meadow_profile())
	var bad:=deep.duplicate(true)
	row(FOX,bad).seat.protected=false
	assert(not w.restore_meadow_profile(bad),"An ordinary seat cannot load a submerged non-swimmer")
	assert(w.actor.is_riding() and w.actor._carrier.entity_id==FOX and w.fire.bodies.has(fox) and w.fire.bodies.has(turtle))
	assert(w.restore_meadow_profile(deep))
	fox=w.entities.get_entity(FOX)
	turtle=w.entities.get_entity(TURTLE)
	attached(fox)
	assert(w.fire.bodies.has(fox) and w.fire.bodies.has(turtle))
	assert(is_equal_approx(fox.motion.elevation,float(row(FOX,deep).motion.elevation)))
	await leave_water(fox,Vector2.LEFT)
	place(fox,Vector2(5105,535))
	await board_from(turtle,Vector2(5492,493),Vector2.LEFT)
	await dive(turtle,Vector2.LEFT)
	var deep_turtle:=snapshot()
	# Loss of a real transferable module changes buoyancy/stroke. The
	# rider may step onto the physical bed only after the mount is stranded;
	# the wet bed does not become an anchor or grant swimming to either.
	assert(w.utility_artifacts.module_bank.move_instance(w.actor.entity_id,turtle.entity_id,"QA_WATER_RIDE_TURTLE",true))
	await frames(.4)
	assert(not turtle.can_swim() and turtle.motion.grounded)
	tap(KEY_R)
	await frames(.2)
	assert(not w.actor.is_riding() and w.actor.motion.grounded and is_equal_approx(w.actor.motion.elevation,-62.))
	assert(not w.actor.can_swim() and w.actor.motion._safe_elevation==0. and not Basin.has_point(w.actor.motion._safe_position))
	# An independently swimming passenger may later leave at the same
	# depth. Use the actual self-stamp while standing on the basin bed.
	var donor:Body=w.utility_artifacts.reality_stamp.lamp
	assert(donor.record.set_component("ABILITY_SET",{"instances":{"QA_RIDER_SWIM":{"ability_id":"SWIM","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,donor.entity_id,"QA_RIDER_SWIM",true))
	var stamp=w.utility_artifacts.reality_stamp
	assert(stamp.load_template("QA_RIDER_SWIM") and w.hud.activate_tool("stamp"))
	await frames(.08)
	# The rider and mount overlap in projection after stepping off.
	# Aim at the exposed lower part of Luna, not the turtle's rectangle;
	# the established context prioritizes an explicitly pointed animal.
	var hero_rect:Rect2=w._hack_pick_rect(w.actor)
	var pointer:Vector2=hero_rect.position+hero_rect.size*Vector2(.5,.82)
	assert(w._interaction_context(pointer)=="SELF_HOLD")
	var aim:=InputEventMouseMotion.new()
	aim.position=pointer
	root.push_input(aim,true)
	# The current contextual self-stamp gesture is a held E, not the
	# former RMB gesture (RMB is now a physical shove).
	key(KEY_E,true)
	w._step_self_hack(3.21)
	key(KEY_E,false)
	assert(w.actor.can_swim() and w.actor.temporary_ability=="SWIM")
	assert(bank.move_instance(w.actor.entity_id,turtle.entity_id,"QA_WATER_RIDE_TURTLE",false))
	# The borderless bed step used a real cardinal direction. Facing the
	# same target again is enough to mount, not a bespoke underwater key.
	var gap:Vector2=turtle.position-w.actor.position
	w.moon.direction=w.Visual.DIRECTIONS[posmod(roundi(gap.angle()/(PI/4.)),8)]
	tap(KEY_R)
	assert(w.actor.is_riding() and w.actor._carrier==turtle)
	tap(KEY_R)
	assert(not w.actor.is_attached() and w.actor.can_swim() and Basin.has_point(w.actor.position) and w.actor.motion.elevation<0. and not w.actor.motion.grounded)
	# Restore the truly underwater pair and verify the ordinary biome death
	# recovery cannot be blocked indefinitely by a protected wet seat.
	assert(w.restore_meadow_profile(deep_turtle))
	turtle=w.entities.get_entity(TURTLE)
	attached(turtle)
	assert(w.player_life.fatal_contact(w.actor)=="DEATH")
	await frames(2.)
	assert(not w.player_life.active() and w.actor.get_parameter("alive") and not w.actor.is_riding() and not turtle.has_passenger())
	assert(not Basin.has_point(w.actor.position) and w.actor.motion.grounded and not w.actor.can_swim())
	# The original ordinary (unprotected) saddle remains different.
	var ordinary:Body=w._fox
	place(w.actor,Vector2(5118,493))
	assert(Travel.move_to_address(w,ordinary,Third,"entry"))
	prepare(ordinary)
	grant("QA_ORDINARY_WATER_RIDE",ordinary)
	assert(not ordinary.seat_snapshot().protected)
	place(ordinary,Vector2(5145,493))
	place(w.actor,Vector2(5118,493))
	# The current R action intentionally finds a reachable nearby mount
	# regardless of the last facing direction. Verify both the ordinary
	# rear-side mount and the dry dismount, then reset the fixture.
	w.moon.direction=&"west"
	tap(KEY_R)
	attached(ordinary)
	tap(KEY_R)
	assert(not w.actor.is_riding())
	place(ordinary,Vector2(5145,493))
	place(w.actor,Vector2(5118,493))
	w.moon.direction=&"east"
	assert(ordinary.set_parameter("rideable",false))
	tap(KEY_R)
	assert(not w.actor.is_riding(),"RIDEABLE is an actual requirement")
	assert(ordinary.set_parameter("rideable",true))
	tap(KEY_R)
	attached(ordinary)
	key(KEY_SHIFT,true)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*4:
		await physics_frame
		attached(ordinary)
		var water=ordinary._current_water()
		if water!=null:assert(w.actor.motion.elevation+w.actor.body_height()>water.surface-.01)
		if Basin.has_point(ordinary.position) and ordinary.position.x>5260.:break
	w.set_test_input(Vector2.ZERO)
	await frames(.5)
	key(KEY_SHIFT,false)
	assert(Basin.has_point(ordinary.position) and ordinary.motion.elevation<0. and ordinary.motion.elevation>-62.)
	await leave_water(ordinary,Vector2.LEFT)
	print("PASS F6 protected water rides: two real mounts, ordinary seat, input, load, dry exit, stranded bed, recovery ",hz," ",root.size)
	quit()
