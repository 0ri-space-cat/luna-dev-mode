extends SceneTree
# Ordinary solo self-stamp and a real independent submerged crossing while
# the time button simulates an hour elsewhere; same engine and profile.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Fixture="res://tests/fixtures/meadow_swim_passage_catalog.json"
const A="QA_SPATIAL_TEMPLATE"
const B="QA_SWIM_TUNNEL_EXIT"
const ID="LEVEL_SWIM_FOX"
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
func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_RIGHT
	e.pressed=down
	root.push_input(e,true)
func at(body:Body)->Vector3:return Vector3(body.position.x,body.position.y,body.motion.elevation)
func row(id:String,data:Dictionary)->Dictionary:return data.world.entities.filter(func(e):return e.id==id)[0]
func grant(token:String,body:Body=null):
	var donor:Body=w.utility_artifacts.reality_stamp.lamp
	assert(donor.record.set_component("ABILITY_SET",{"instances":{token:{"ability_id":"SWIM","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,donor.entity_id,token,true))
	if body!=null:assert(bank.move_instance(w.actor.entity_id,body.entity_id,token,false))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://swim_passage_solo_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.actor
	var fox:Body=w.entities.get_entity(ID)
	for b:Body in [fox,w._fox,w.entities.get_entity("LEVEL_SWIM_TURTLE")]:assert(b.set_parameter("ai_enabled",false))
	var original:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(Travel.move_to_address(w,a,A,"entry"))
	assert(Travel._place(w,a,Vector2(5145,493),0.,A))
	grant("QA_SOLO_SWIM")
	var stamp=w.utility_artifacts.reality_stamp
	assert(stamp.load_template("QA_SOLO_SWIM") and w.hud.activate_tool("stamp"))
	await frames(.2)
	var screen:Vector2=w._hack_pick_rect(a).get_center()
	mouse(screen,true)
	w._step_self_hack(3.21)
	mouse(screen,false)
	assert(a.can_swim() and a.temporary_ability=="SWIM")
	w.set_test_input(Vector2.RIGHT)
	key(KEY_SHIFT,true)
	for i in hz*9:
		await physics_frame
		if a.location_id==B:break
	w.set_test_input(Vector2.ZERO)
	key(KEY_SHIFT,false)
	assert(a.location_id==B and a._current_water()!=null and a.motion.elevation<-30. and not a.is_attached())
	print("SEAM solo ",at(a)," ",a.temporary_ability)
	assert(w.save_meadow_profile())
	var solo:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.restore_meadow_profile(solo))
	a=w.actor
	assert(a.location_id==B and a.can_swim() and a.temporary_ability=="SWIM")
	var frozen:=at(a)
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.3)
	assert(at(a)==frozen)
	assert(w.world_clock.set_pace_scale(1.))
	# Restore the truly old normal profile, without introducing any new
	# extra field. The independent resident now physically swims elsewhere.
	assert(w.restore_meadow_profile(original))
	a=w.actor
	fox=w.entities.get_entity(ID)
	assert(not a.can_swim() and a.location_id!=A)
	assert(Travel._place(w,fox,Vector2(5145,493),0.,A))
	grant("QA_FORWARD_SEAM",fox)
	assert(fox.can_swim() and not a.can_swim())
	assert(fox.set_parameter("mass",3.))
	assert(fox.apply_impulse(Vector2(185,0)*fox._total_mass()))
	for i in hz*7:
		await physics_frame
		if fox.motion.grounded and fox.motion.elevation<-60.:break
	assert(fox.motion.elevation<-60. and fox.location_id==A and fox.position.x<5420.,str(at(fox)))
	# True history sample before the native crossing. The resident's
	# physical impulse persists during the real hour, not a QA relocation.
	assert(w.world_clock.set_pace_scale(4.))
	w.world_history.reset()
	await frames(.2)
	assert(fox.apply_impulse(Vector2(360,0)*fox._total_mass()))
	assert(w.hud.activate_tool("time-button"))
	var f=w.utility_artifacts.time_forward
	f.qa_disable_episodes=true
	f._rng.seed=372
	w.utility_artifacts.time_direction="FORWARD"
	tap(KEY_Q)
	assert(f.active())
	var saw_crossing:=false
	for i in 4000:
		await physics_frame
		if fox.location_id==B:saw_crossing=true
		if not f.active():break
	print("SEAM FORWARD ",f.last_result," at ",at(fox)," ",fox.location_id)
	assert(not f.active() and f.last_result=="COMPLETED" and saw_crossing and fox.location_id==B and fox.position.x>6640. and a.location_id!=B)
	var choice:Dictionary=w.world_history.selection()
	assert(not choice.is_empty() and row(ID,choice.state).location_id==A)
	var prior:Dictionary=row(ID,choice.state)
	w.utility_artifacts.time_direction="REWIND"
	var old:=current_scene
	assert(w.request_history_jump())
	for i in 16:
		await process_frame
		if current_scene!=old:break
	assert(current_scene!=old)
	w=current_scene.world
	fox=w.entities.get_entity(ID)
	assert(fox.location_id==A and fox.can_swim() and at(fox).distance_to(Vector3(prior.position[0],prior.position[1],prior.motion.elevation))<8.)
	print("PASS F6 solo self-stamp crossing, normal pause/profile, independent crossing during FORWARD and exact REWIND ",hz," ",root.size)
	quit()
