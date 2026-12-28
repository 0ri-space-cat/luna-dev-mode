extends SceneTree
# Standard F6, normal physical input, reciprocal actual water seams.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Fixture="res://tests/fixtures/meadow_swim_passage_catalog.json"
const A="QA_SPATIAL_TEMPLATE"
const B="QA_SWIM_TUNNEL_EXIT"
const FOX="LEVEL_SWIM_FOX"
const TURTLE="LEVEL_SWIM_TURTLE"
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
func row(id:String,data:Dictionary)->Dictionary:return data.world.entities.filter(func(e):return e.id==id)[0]
func snapshot()->Dictionary:return JSON.parse_string(JSON.stringify(Profile.make(w)))
func place(body:Body,p:Vector2,location:=A):
	assert(Travel._place(w,body,p,0.,location),str([body.entity_id,p]))
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
func grant(token:String,mount:Body):
	var donor:Body=w.utility_artifacts.reality_stamp.lamp
	assert(donor.record.set_component("ABILITY_SET",{"instances":{token:{"ability_id":"SWIM","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,donor.entity_id,token,true))
	assert(bank.move_instance(w.actor.entity_id,mount.entity_id,token,false))
func prepare(mount:Body):
	assert(mount.set_parameter("ai_enabled",false) and mount.set_parameter("behavior_mode","IDLE"))
	assert(mount.set_parameter("mass",3.) and mount.set_parameter("speed",1.3) and mount.set_parameter("rideable",true))
func attached(mount:Body):
	var a:Body=w.actor
	assert(a.is_riding() and a._carrier==mount and mount._rider==a and not a.can_swim())
	assert(a.position.is_equal_approx(mount.position) and a.location_id==mount.location_id)
	assert(is_equal_approx(a.motion.elevation,mount.motion.elevation+mount._attachment_height(false)))
	assert(not a.motion.grounded and a.fits_motion_walls_at(a.position,a.motion.elevation))
func authoring():
	var d:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(d) and space.import_catalog(d,router),space.last_error)
	assert(space.swim_passages.size()==2)
	var baseline:=space.swim_passages.duplicate(true)
	for kind in ["outside","dry","opposite","depth","width","access","blocked","loop","duplicate","opposing_current"]:
		var corrupt:Dictionary=d.duplicate(true)
		var p:Dictionary=corrupt.swim_passages[0]
		match kind:
			"outside":p.ends[1].point=[6400,480]
			"dry":p.ceiling=2.
			"opposite":p.ends[1].outward=[1,0]
			"depth":p.floor=-70
			"width":p.half_width=100
			"access":corrupt.locations.back().required_access=1
			"blocked":corrupt.locations.back().spatial.slabs=[{"bounds":[6605,450,30,85],"bottom":-45,"top":-20}]
			"loop":p.ends[1].location=A
			"duplicate":corrupt.swim_passages.append(p.duplicate(true))
			"opposing_current":corrupt.locations.back().spatial.water[0].flow=[-8,0]
		assert(router.import_catalog(corrupt),kind)
		assert(not space.import_catalog(corrupt,router) and space.swim_passages==baseline,kind+" "+space.last_error)
func board(mount:Body,point:Vector2,side:Vector2,location:=A):
	place(mount,point,location)
	place(w.actor,point-side*27.,location)
	w.moon.direction=&"east" if side.x>0 else &"west"
	await frames(.08)
	tap(KEY_R)
	attached(mount)
func dive(mount:Body,side:Vector2):
	key(KEY_SHIFT,true)
	w.set_test_input(side)
	for i in hz*6:
		await physics_frame
		if mount.motion.elevation<-58. and absf(mount.position.x-5310.)<80.:break
	w.set_test_input(Vector2.ZERO)
	await frames(.2)
	assert(mount.motion.elevation<-55.,str(at(mount)))
	attached(mount)
func swim_to(mount:Body,direction:Vector2,target:String):
	var crossed:=false
	w.set_test_input(direction)
	for i in hz*10:
		var old:=at(mount)
		var old_id:=mount.location_id
		await physics_frame
		attached(mount)
		if mount.location_id!=old_id:
			assert(mount.location_id==target and absf(at(mount).z-old.z)<7.)
			assert(absf(mount.position.y-old.y)<10.)
			assert(mount._current_water()!=null and w.actor._current_water()==mount._current_water())
			assert(mount.velocity.dot(direction)>0. and mount.motion._safe_position.x>0.)
			assert(w._entity_location(mount.motion._safe_position)==target and w._entity_location(w.actor.motion._safe_position)==target)
			crossed=true
			print("SEAM ",mount.entity_id," ",old_id," ",old," -> ",target," ",at(mount))
			break
	w.set_test_input(Vector2.ZERO)
	key(KEY_SHIFT,false)
	assert(crossed,str([mount.entity_id,at(mount),mount.location_id,w._profile_quiet(false,false,false,true,true)]))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	authoring()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://swim_passage_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var fox:Body=w.entities.get_entity(FOX)
	var turtle:Body=w.entities.get_entity(TURTLE)
	for b:Body in [fox,turtle,w._fox]:prepare(b)
	grant("QA_SEAM_FOX",fox)
	grant("QA_SEAM_TURTLE",turtle)
	await board(fox,Vector2(5145,493),Vector2.RIGHT)
	await dive(fox,Vector2.RIGHT)
	var source:=snapshot()
	assert(w.save_meadow_profile())
	# First crossing is normal held input, not a destination call.
	await swim_to(fox,Vector2.RIGHT,B)
	var dest:=snapshot()
	assert(w.save_meadow_profile())
	assert(row(FOX,dest).location_id==B and row(w.actor.entity_id,dest).location_id==B)
	assert(w.restore_meadow_profile(dest))
	fox=w.entities.get_entity(FOX)
	turtle=w.entities.get_entity(TURTLE)
	attached(fox)
	assert(fox.location_id==B and at(fox).distance_to(Vector3(row(FOX,dest).position[0],row(FOX,dest).position[1],row(FOX,dest).motion.elevation))<.2)
	# To return, turn around and actually cross the reciprocal plane.
	key(KEY_SHIFT,true)
	w.set_test_input(Vector2.RIGHT)
	await frames(.5)
	w.set_test_input(Vector2.ZERO)
	await swim_to(fox,Vector2.LEFT,A)
	# Another shape uses the exact same physical contract, with no free
	# module. Blocked destination does not relocate either body.
	assert(w.restore_meadow_profile(source))
	fox=w.entities.get_entity(FOX)
	turtle=w.entities.get_entity(TURTLE)
	attached(fox)
	# Make the other genuine body a non-swimmer at the destination mouth;
	# it sinks onto the same depth using real movement from the bank.
	assert(w.utility_artifacts.module_bank.move_instance(w.actor.entity_id,turtle.entity_id,"QA_SEAM_TURTLE",true))
	place(turtle,Vector2(6895,493),B)
	assert(turtle.set_parameter("size",1.8))
	assert(turtle.apply_impulse(Vector2(-440,0)*turtle._total_mass()))
	for i in hz*15:
		await physics_frame
		if turtle.motion.grounded and turtle.motion.elevation<-60. and turtle.position.x<6616.:break
	print("SEAM blocker ",at(turtle)," radii ",turtle.foot_radius()," ",fox.group_foot_radius())
	assert(turtle.location_id==B and not turtle.can_swim() and turtle.motion.elevation<-60. and turtle.position.x<6616.)
	# Far mouth is occupied by a real same-depth body. A genuine stroke
	# reaches the seam but cannot overlap it; holding movement retries.
	key(KEY_SHIFT,true)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*7:
		await physics_frame
		attached(fox)
		assert(fox.location_id==A)
		if fox.position.x>5419.8:break
	print("SEAM wait ",at(fox)," other ",at(turtle))
	assert(fox.position.x>5419. and fox.position.x<=5420.)
	await frames(.5)
	assert(fox.location_id==A and fox.position.x<=5420.)
	# Clearing the actual far mouth allows the next held stroke to pass.
	place(turtle,Vector2(6400,480),B)
	await swim_to(fox,Vector2.RIGHT,B)
	# Restore the source: swim outside the aperture with the same module.
	assert(w.restore_meadow_profile(source))
	fox=w.entities.get_entity(FOX)
	turtle=w.entities.get_entity(TURTLE)
	key(KEY_SHIFT,true)
	w.set_test_input(Vector2.DOWN)
	for i in hz*5:
		await physics_frame
		if fox.position.y>548.:break
	assert(fox.position.y>540.)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*6:
		await physics_frame
		assert(fox.location_id==A)
	w.set_test_input(Vector2.ZERO)
	key(KEY_SHIFT,false)
	assert(fox.position.x>5420. and fox.motion.elevation<-55.)
	# Restore the captured actual source state and test the second resident.
	assert(w.restore_meadow_profile(source))
	fox=w.entities.get_entity(FOX)
	turtle=w.entities.get_entity(TURTLE)
	# Return to dry bank for an ordinary dismount.
	key(KEY_SPACE,true)
	w.set_test_input(Vector2.LEFT)
	for i in hz*9:
		await physics_frame
		if fox.motion.grounded and fox._current_water()==null:break
	w.set_test_input(Vector2.ZERO)
	key(KEY_SPACE,false)
	await frames(.2)
	tap(KEY_R)
	assert(not w.actor.is_attached())
	place(fox,Vector2(5110,540))
	await board(turtle,Vector2(5145,493),Vector2.RIGHT)
	await dive(turtle,Vector2.RIGHT)
	w.world_history.reset()
	await frames(.2)
	await swim_to(turtle,Vector2.RIGHT,B)
	assert(turtle.can_swim() and not w.actor.can_swim())
	# Snapshot is wholly on the destination, exact original identity; no
	# transit lease/clone, no special inventory or extra time-state field.
	assert(w.entities.get_entity(TURTLE)==turtle and turtle.has_rider())
	# An actual hour of native fixed-step simulation, then the ordinary
	# rewind restores the original region and still attached real bodies.
	if OS.get_environment("LUNA_PASSAGE_HISTORY")=="1":
		assert(w.world_clock.set_pace_scale(4.))
		while w.world_history.now<60.45:await physics_frame
		var choice:Dictionary=w.world_history.selection()
		assert(not choice.is_empty() and row(TURTLE,choice.state).location_id==A)
		var before:Dictionary=row(TURTLE,choice.state)
		assert(w.hud.activate_tool("time-button"))
		w.utility_artifacts.time_direction="REWIND"
		var old:=current_scene
		assert(w.request_history_jump())
		for i in 16:
			await process_frame
			if current_scene!=old:break
		assert(current_scene!=old)
		w=current_scene.world
		turtle=w.entities.get_entity(TURTLE)
		attached(turtle)
		assert(turtle.location_id==A and at(turtle).distance_to(Vector3(before.position[0],before.position[1],before.motion.elevation))<8.)
		print("SEAM real history restored ",at(turtle)," ",turtle.location_id)
	print("PASS F6 reciprocal physical submerged seams, protected group, profile, two forms ",hz," ",root.size)
	quit()
