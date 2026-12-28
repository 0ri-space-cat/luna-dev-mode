extends SceneTree
## The shipped F6 entry and ordinary meadow, no alternate location passport.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Drive=preload("res://scripts/meadows/meadow_volume_drive.gd")
const Route=preload("res://scripts/meadows/meadow_autonomous_route.gd")
var hz:=60
var w:Node
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.profile_path="user://default_flight_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var fox:Body=w._fox
	fox.set_parameter("ai_enabled",false)
	assert(Travel._place(w,fox,Vector2(550,390),0.,w.LevelID))
	assert(Travel._place(w,w.actor,Vector2(793,395),0.,w.LevelID))
	# Only the QA donor has a fixture wing; ordinary F6 has no created
	# winged species or free module. Use the actual finite bank transaction.
	var donor:Body=w.spawn_entity({"id":"QA_DEFAULT_WING_DONOR","category":"prop","label":"Скат","material":"FABRIC"},Vector2(734,440),0.)
	assert(is_instance_valid(donor))
	assert(donor.record.set_component("ABILITY_SET",{"instances":{"QA_DEFAULT_WING":{"ability_id":"FLY","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,donor.entity_id,"QA_DEFAULT_WING",true))
	assert(bank.move_instance(w.actor.entity_id,fox.entity_id,"QA_DEFAULT_WING",false))
	assert(fox.can_fly() and not donor.can_fly() and bank.amount(w.actor.entity_id,"FLY")==0)
	assert(fox.set_parameter("behavior_mode","CHASE") and fox.set_parameter("target_group","LUNA") and fox.set_parameter("sense_range",12.) and fox.set_parameter("ai_enabled",true))
	var original:=Route.at(fox)
	var max_height:=0.
	for i in hz*7:
		var prior:=Route.at(fox)
		await physics_frame
		assert(Route.at(fox).distance_to(prior)<15.)
		max_height=maxf(max_height,fox.motion.elevation)
		if fox.position.distance_to(w.actor.position)<90. and fox.motion.elevation>5.:break
	print("DEFAULT F6 physical flight ",original," -> ",Route.at(fox)," target ",Route.at(w.actor)," max ",max_height)
	assert(max_height>5. and fox.position.distance_to(w.actor.position)<90. and not fox.motion.grounded)
	# The real character keeps moving under normal player inputs; a flyer
	# recomputes its target from the world, not a QA position list.
	var before:=w.actor.position as Vector2
	w.set_test_input(Vector2.RIGHT)
	await frames(.35)
	w.set_test_input(Vector2.ZERO)
	assert(w.actor.position.distance_to(before)>20.)
	await frames(2.)
	assert(fox.position.distance_to(w.actor.position)<95. and fox.brain.last_target_id==w.actor.entity_id)
	assert(bank.move_instance(w.actor.entity_id,fox.entity_id,"QA_DEFAULT_WING",true))
	assert(not fox.can_fly() and bank.amount(w.actor.entity_id,"FLY")==1)
	await frames(1.)
	assert(fox.motion.grounded and not fox.thrust_requested and not fox.has_meta(Drive.CACHE))
	print("PASS F6 DEFAULT FLIGHT: original meadow, real bank transfer, moving player, extraction and physical landing ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
