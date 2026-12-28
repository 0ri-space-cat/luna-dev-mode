extends SceneTree
# Standard F6 Session: nature uses real ground, cut-out banks and strokes.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Shore=preload("res://scripts/meadows/meadow_shore_drive.gd")
const Fixture="res://tests/fixtures/meadow_basin_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const FOX="LEVEL_SWIM_FOX"
const TURTLE="LEVEL_SWIM_TURTLE"
const First:=Rect2(5190,420,260,180)
const Second:=Rect2(5498,332,136,112)
var hz:=60
var host:Node
var w:Node

func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func at(body:Body)->Vector3:return Vector3(body.position.x,body.position.y,body.motion.elevation)
func row(id:String,data:Dictionary)->Dictionary:return data.world.entities.filter(func(e):return e.id==id)[0]
func tap(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		w._input(e)
func place(body:Body,p:Vector2):
	assert(Travel._place(w,body,p,0.,Third),str([body.entity_id,p]))
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
func grant(token:String,body:Body):
	var donor:Body=w.utility_artifacts.reality_stamp.lamp
	assert(donor.record.set_component("ABILITY_SET",{"instances":{token:{"ability_id":"SWIM","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,donor.entity_id,token,true))
	assert(bank.move_instance(w.actor.entity_id,body.entity_id,token,false))
func idle(body:Body):
	assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
func behavior(body:Body,mode:String):
	assert(body.set_parameter("control_source","NONE") and body.set_parameter("behavior_mode",mode) and body.set_parameter("target_group","LUNA"))
	assert(body.set_parameter("sense_range",12.) and body.set_parameter("follow_distance",1.) and body.set_parameter("ai_enabled",true))
func verify(body:Body,old:Vector3):
	assert(at(body).distance_to(old)<35.,str([old,at(body)]))
	assert(body.location_id==Third)
	assert(body.fits_motion_walls_at(body.position,body.motion.elevation),str([body.entity_id,at(body)]))
	assert(body.motion.elevation>=-62.01)
	if body.motion.elevation<-.02:assert(First.has_point(body.position) or Second.has_point(body.position))
	if body.has_rider():
		var rider:=body._rider
		assert(rider.position.is_equal_approx(body.position) and is_equal_approx(rider.motion.elevation,body.motion.elevation+body._attachment_height(false)))
		assert(rider.fits_motion_walls_at(rider.position,rider.motion.elevation))
func basin(body:Body,rect:Rect2)->bool:
	return rect.has_point(body.position) and body.motion.elevation<-4. and body._current_water()!=null
func trace(body:Body,seconds:float,end:Callable)->Dictionary:
	var phases:Dictionary={}
	var dry:=false
	var first:=false
	var second:=false
	var start:=at(body)
	for i in ceili(seconds*hz):
		var old:=at(body)
		await physics_frame
		verify(body,old)
		var cache:Dictionary=body.get_meta(Shore.CACHE,{})
		if not cache.get("path",[]).is_empty():phases[cache.path[0].kind]=true
		if body.motion.grounded and body._current_water()==null and not First.has_point(body.position) and not Second.has_point(body.position):dry=true
		first=first or basin(body,First)
		second=second or basin(body,Second)
		if end.call():
			print("SHORE ",body.entity_id," ",start," -> ",at(body)," ",phases)
			return {"ok":true,"phases":phases,"dry":dry,"first":first,"second":second}
	print("SHORE stalled ",body.entity_id," ",start," -> ",at(body)," actor ",at(w.actor)," route ",body.get_meta(Shore.CACHE,{})," plan ",body.get_meta(&"meadow_volume_drive",{}))
	return {"ok":false,"phases":phases,"dry":dry,"first":first,"second":second}
func push_into(body:Body,rect:Rect2,impulse:Vector2):
	assert(body.apply_impulse(impulse*body._total_mass()))
	for i in hz*4:
		await physics_frame
		if basin(body,rect) and body.motion.grounded:break
	assert(basin(body,rect) and body.motion.grounded,str([body.entity_id,at(body)]))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://shore_routes_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.actor
	var fox:Body=w.entities.get_entity(FOX)
	var turtle:Body=w.entities.get_entity(TURTLE)
	var ordinary:Body=w._fox
	for b:Body in [fox,turtle,ordinary]:idle(b)
	assert(Travel.move_to_address(w,a,Third,"entry"))
	place(a,Vector2(5492,550))
	assert(Travel.move_to_address(w,ordinary,Third,"entry"))
	place(ordinary,Vector2(5145,435))
	place(fox,Vector2(5145,485))
	place(turtle,Vector2(5500,480))
	assert(fox.set_parameter("speed",1.3) and turtle.set_parameter("speed",1.3))
	grant("QA_AMPHIB_FOX",fox)
	grant("QA_AMPHIB_TURTLE",turtle)
	await push_into(a,First,Vector2(-190,0))
	# Ordinary land body must not chase through a floor hole.
	behavior(ordinary,"CHASE")
	behavior(fox,"CHASE")
	var entered:=await trace(fox,12.,func():return basin(fox,First) and fox.position.distance_to(a.position)<85.)
	assert(entered.ok and entered.phases.has("ENTER") and not ordinary.can_swim() and ordinary.motion.elevation>=0.)
	idle(ordinary)
	idle(fox)
	# Dry-only creatures also route around real cut-outs; they must not
	# acquire SWIM merely because a target is on the other side.
	place(a,Vector2(5492,550))
	place(ordinary,Vector2(5145,435))
	assert(ordinary.set_parameter("speed",1.3))
	behavior(ordinary,"CHASE")
	var around:=await trace(ordinary,18.,func():return ordinary.position.distance_to(a.position)<85.)
	assert(around.ok and around.dry and not around.first and not around.second and not ordinary.can_swim())
	idle(ordinary)
	place(ordinary,Vector2(5105,435))
	# The target is independently relocated on real dry ground for the
	# next scenario, then physically sinks into a different basin.
	place(a,Vector2(5550,480))
	await push_into(a,Second,Vector2(0,-185))
	behavior(fox,"CHASE")
	var crossed:=await trace(fox,16.,func():return basin(fox,Second))
	assert(crossed.ok and crossed.dry and crossed.phases.has("EXIT") and crossed.phases.has("ENTER"),str(crossed))
	idle(fox)
	# Another real shape enters the same second pool from land.
	behavior(turtle,"CHASE")
	var other:=await trace(turtle,10.,func():return basin(turtle,Second))
	assert(other.ok and other.phases.has("ENTER") and turtle.has_meta(Shore.CACHE))
	# No shortcut on wet geometry when the module is extracted.
	var before:=at(turtle)
	assert(w.utility_artifacts.module_bank.move_instance(a.entity_id,turtle.entity_id,"QA_AMPHIB_TURTLE",true))
	await frames(.8)
	assert(not turtle.can_swim() and not turtle.has_meta(Shore.CACHE) and Second.has_point(turtle.position) and at(turtle).distance_to(before)<70.)
	idle(turtle)
	# A wet swimmer pursues a dry target; actual rising/crossing of the
	# physical bank, then a walk to the goal.
	place(a,Vector2(5500,480))
	behavior(fox,"CHASE")
	var exit:=await trace(fox,12.,func():return fox.motion.grounded and fox._current_water()==null and not Second.has_point(fox.position) and fox.position.distance_to(a.position)<85.)
	assert(exit.ok and exit.phases.has("EXIT"))
	# FLEE uses a real escape on land, not an underwater approach to
	# the threat's basin. The ordinary AI remains in charge of the target.
	idle(fox)
	place(fox,Vector2(5145,485))
	place(a,Vector2(5492,550))
	await push_into(fox,First,Vector2(190,0))
	var from_gap:=fox.position.distance_to(a.position)
	behavior(fox,"FLEE")
	var fled:=await trace(fox,14.,func():return fox.motion.grounded and fox._current_water()==null and fox.position.distance_to(a.position)>from_gap+35.)
	assert(fled.ok and fled.phases.has("EXIT"),str(fled))
	# Interrupted genuinely supported rim: the actor pushes the
	# swimmer to shallow foot contact, before it can drop into the cutout.
	idle(fox)
	place(fox,Vector2(5145,485))
	place(a,Vector2(5492,550))
	await push_into(a,First,Vector2(-190,0))
	assert(fox.apply_impulse(Vector2(160,0)*fox._total_mass()))
	for i in hz*2:
		await physics_frame
		if w.volume_drive.shore.rim_contact(fox)!=null:break
	assert(w.volume_drive.shore.rim_contact(fox)!=null,str(at(fox)))
	fox._impulse_velocity=Vector2.ZERO
	fox.velocity=Vector2.ZERO
	behavior(fox,"CHASE")
	var rim:=await trace(fox,10.,func():return basin(fox,First) and fox.motion.elevation<-30.)
	assert(rim.ok and rim.phases.has("ENTER"))
	# Compound route uses the same bank, full passenger clearance and
	# loaded stroke. An unpowered passenger does not become a swimmer.
	idle(fox)
	idle(ordinary)
	assert(fox.set_parameter("mass",3.) and fox.set_parameter("rideable",true))
	place(fox,Vector2(5145,485))
	place(ordinary,Vector2(5118,485))
	place(a,Vector2(5492,550))
	assert(fox.try_board(ordinary) and not ordinary.can_swim())
	await push_into(a,First,Vector2(-190,0))
	behavior(fox,"CHASE")
	var pair_enter:=await trace(fox,14.,func():return basin(fox,First) and fox.motion.elevation<-30.)
	assert(pair_enter.ok and pair_enter.phases.has("ENTER") and fox.has_rider() and not ordinary.can_swim())
	place(a,Vector2(5145,485))
	var pair_exit:=await trace(fox,14.,func():return fox.motion.grounded and fox._current_water()==null and fox.position.distance_to(a.position)<85.)
	assert(pair_exit.ok and pair_exit.phases.has("EXIT") and fox.has_rider() and ordinary.position.is_equal_approx(fox.position))
	# Actual profile and history represent the body, not a fictional
	# route. The initial proof has all three media transitions.
	print("SHORE planner max usec ",w.volume_drive.shore.max_plan_usec," plans ",w.volume_drive.shore.plan_count)
	print("PASS F6 amphibious social routes: dry to first, first to second via dry, independent entry, loss, dry exit, FLEE and loaded pair ",hz," ",root.size)
	quit()
