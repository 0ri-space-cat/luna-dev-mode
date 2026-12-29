extends SceneTree
# Loaded rider graph also moves through the autonomous F6 planner and
# common time history. The user entry remains the normal Session.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Nav=preload("res://scripts/meadows/meadow_volume_navigation.gd")
const Drive=preload("res://scripts/meadows/meadow_volume_drive.gd")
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
	assert(Travel._place(w,body,p,0.,Third))
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
func grant(token:String,body:Body,id:="SWIM"):
	var donor:Body=w.utility_artifacts.reality_stamp.lamp
	assert(donor.record.set_component("ABILITY_SET",{"instances":{token:{"ability_id":id,"enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,donor.entity_id,token,true))
	assert(bank.move_instance(w.actor.entity_id,body.entity_id,token,false))
func idle(body:Body):
	assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
func compound(mount:Body,rider:Body):
	assert(mount.has_rider() and rider._carrier==mount and not rider.can_swim())
	assert(rider.position.is_equal_approx(mount.position) and not rider.motion.grounded)
	assert(is_equal_approx(rider.motion.elevation,mount.motion.elevation+mount._attachment_height(false)))
	assert(mount.fits_motion_walls_at(mount.position,mount.motion.elevation) and rider.fits_motion_walls_at(rider.position,rider.motion.elevation))

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://water_ride_routes_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.actor
	var mount:Body=w.entities.get_entity(FOX)
	var rider:Body=w._fox
	var probe:Body=w.entities.get_entity(TURTLE)
	for b:Body in [mount,rider,probe]:idle(b)
	assert(Travel.move_to_address(w,a,Third,"entry"))
	place(a,Vector2(5492,550))
	assert(Travel.move_to_address(w,rider,Third,"entry"))
	assert(mount.set_parameter("mass",3.) and mount.set_parameter("rideable",true) and mount.set_parameter("speed",1.0))
	assert(rider.set_parameter("size",1.20))
	assert(rider.get_parameter("mass")<=mount.seat_snapshot().capacity)
	grant("QA_GROUP_SWIM",mount)
	# Autonomous pair, equivalent to a future NPC/passenger interaction.
	place(mount,Vector2(5145,475))
	place(rider,Vector2(5118,475))
	place(a,Vector2(5492,550))
	place(probe,Vector2(5500,480))
	assert(mount.try_board(rider))
	assert(mount.apply_impulse(Vector2(200,0)*mount._total_mass()))
	assert(a.apply_impulse(Vector2(-190,0)*a._total_mass()))
	await frames(2.)
	compound(mount,rider)
	assert(Basin.has_point(mount.position) and Basin.has_point(a.position))
	assert(mount.motion.grounded and a.motion.grounded and mount.motion.elevation==-62. and a.motion.elevation==-62.)
	var nav:=Nav.new()
	assert(nav.setup(w,mount,"SWIM"))
	assert(nav.footprint>=rider.foot_radius() and nav.head>=mount._attachment_height(false)+rider.body_height())
	# Target is the real Luna, with no free swimming capability.
	assert(mount.set_parameter("target_group","LUNA"))
	assert(mount.set_parameter("sense_range",8.) and mount.set_parameter("follow_distance",1.))
	assert(mount.set_parameter("behavior_mode","CHASE") and mount.set_parameter("ai_enabled",true))
	var before:=at(mount)
	var peak:=before.z
	var best:=mount.position.distance_to(a.position)
	for i in hz*8:
		var old:=at(mount)
		await physics_frame
		compound(mount,rider)
		assert(at(mount).distance_to(old)<30.)
		peak=maxf(peak,mount.motion.elevation)
		best=minf(best,mount.position.distance_to(a.position))
		if best <75.:break
	print("GROUP path ",before," -> ",at(mount)," peak ",peak," gap ",best," cache ",mount.get_meta(Drive.CACHE,{}).get("passenger",""))
	assert(at(mount).distance_to(before)>35. and best<before.distance_to(at(a))-35.)
	assert(mount.get_meta(Drive.CACHE,{}).get("passenger","")==rider.entity_id)
	# Real target movement upward by a gravity edit and finite impulse.
	# Its changed physical depth is observed by the loaded carrier.
	assert(a.set_parameter("gravity_scale",0.))
	assert(a.apply_impulse(Vector2.ZERO,55.*a._total_mass()))
	var vertical_peak:=mount.motion.elevation
	for i in hz*7:
		await physics_frame
		compound(mount,rider)
		vertical_peak=maxf(vertical_peak,mount.motion.elevation)
		if a.motion.elevation>-40. and vertical_peak>-43.:break
	print("GROUP vertical target ",at(a)," mount ",at(mount)," peak ",vertical_peak)
	assert(a.motion.elevation>-40. and vertical_peak>-43.)
	assert(a.set_parameter("gravity_scale",1.))
	# Contact law: another real body at rider altitude, while mount's
	# feet are lower. Use bounded overlap to stress the native resolver.
	idle(mount)
	w.volume_drive.release(mount)
	await frames(.8)
	var base:=mount.position
	probe.position=base+Vector2(8,0)
	probe.location_id=Third
	probe.motion.elevation=rider.motion.elevation+2.
	probe.motion.grounded=false
	probe.motion.vertical_speed=0.
	probe._impulse_velocity=Vector2.ZERO
	assert(probe.set_parameter("gravity_scale",0.))
	probe._sync_projection()
	var contact:Node=w._body_contacts
	assert(contact._volume_overlap(mount,probe,8.)>1.)
	# Real group-vs-body correction keeps the rider joined.
	await frames(.22)
	compound(mount,rider)
	assert(probe.position.distance_to(mount.position)>14.,str([probe.position,mount.position]))
	# Out of reach of either member at a different vertical interval.
	var above:=probe.motion.elevation
	probe.motion.elevation=mount.motion.elevation+mount.group_height()+3.
	assert(contact._volume_overlap(mount,probe,0.)==0.)
	probe.motion.elevation=above
	place(probe,Vector2(5500,480))
	assert(probe.set_parameter("gravity_scale",1.))
	# Keep the location and genuine pose through a full ordinary FORWARD.
	# Luna stands on the physical basin bed, with no artificial water ability.
	assert(a.motion.grounded)
	assert(mount.set_parameter("behavior_mode","FOLLOW") and mount.set_parameter("ai_enabled",true))
	assert(w.world_clock.set_pace_scale(4.))
	await frames(.4)
	assert(w.hud.activate_tool("time-button"))
	var f=w.utility_artifacts.time_forward
	f.qa_disable_episodes=true
	f._rng.seed=372
	w.utility_artifacts.time_direction="FORWARD"
	tap(KEY_E)
	assert(f.active())
	for i in 4000:
		await physics_frame
		if not f.active():break
	assert(not f.active() and f.last_result=="COMPLETED")
	compound(mount,rider)
	var history=w.world_history
	var choice:Dictionary=history.selection()
	assert(not choice.is_empty())
	var saved_mount:Dictionary=row(FOX,choice.state)
	var saved_rider:Dictionary=row(rider.entity_id,choice.state)
	assert(saved_rider.attachment.carrier_id==FOX and saved_rider.position==saved_mount.position)
	w.utility_artifacts.time_direction="REWIND"
	assert(w.request_history_jump())
	await frames(.3)
	w=current_scene.world
	mount=w.entities.get_entity(FOX)
	rider=w._fox
	compound(mount,rider)
	assert(mount.can_swim() and at(mount).distance_to(Vector3(saved_mount.position[0],saved_mount.position[1],saved_mount.motion.elevation))<20.)
	print("PASS F6 compound ride navigation, contacts and actual FORWARD/REWIND ",hz," ",root.size)
	quit()
