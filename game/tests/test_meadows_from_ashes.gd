extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const Ashes=preload("res://scripts/meadows/meadow_from_ashes.gd")
const ABILITY:="FROM_ASHES"
const FIRE:="FIRE_BREATH"
const TOKEN:="ASHES_TEST_TOKEN"
var w:Node
var fps:=60
var events:Array=[]
var charged:Array=[]

func _initialize():call_deferred("_test")
func frames(seconds:float)->void:
	for i in ceili(seconds*fps):await physics_frame
	await process_frame
func place(body:Node,point:Vector2)->void:
	body.position=point
	body.location_id=w._entity_location(point)
	body.motion.reset_on_surface(point,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	if body.get("spell_flee_remaining")!=null:
		body.spell_flee_remaining=0.
		body.spell_fright_remaining=0.
		body._panic_running=false
	body._sync_projection()
func module_row(ability:String)->Dictionary:
	return {"ability_id":ability,"enabled":true,"protected":false}
func cast(source:Node,target:Node)->void:
	assert(w.module_runtime.directed.request(source,FIRE,target))
	await frames(.45)
func new_world()->Node:
	var scene=Entry.instantiate()
	scene.qa_turtle_enabled=true
	scene.profile_path="user://ashes_%d_%d.json"%[fps,root.size.x]
	root.add_child(scene)
	return scene
func hold_self()->void:
	var at:Vector2=w._hack_pick_rect(w.actor).get_center()
	var move:=InputEventMouseMotion.new()
	move.position=at
	w._input(move)
	var e:=InputEventKey.new()
	e.keycode=KEY_E
	e.physical_keycode=KEY_E
	e.pressed=true
	w._input(e)
	w._step_self_hack(3.21)
	e.pressed=false
	w._input(e)

func _test()->void:
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	w=new_world()
	current_scene=w
	await frames(.2)
	var actor=w.actor
	var fox=w._fox
	var turtle=w._turtle
	var bank=w.utility_artifacts.module_bank
	var stamp=w.utility_artifacts.reality_stamp
	var ashes=w.module_runtime.ashes
	ashes.reborn.connect(func(id):events.append(id))
	ashes.recharged.connect(func(id):charged.append(id))
	for body in [fox,turtle]:
		assert(body.set_parameter("behavior_mode","IDLE"))
		assert(body.set_parameter("ai_enabled",false) and body.set_parameter("control_source","NONE"))
	assert(Runtime.supports(ABILITY))
	assert(fox.record.set_component("ABILITY_SET",{"instances":{TOKEN:module_row(ABILITY)}}))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{"ASHES_TEST_FIRE":module_row(FIRE)}}))
	place(actor,Vector2(490,420))
	place(fox,Vector2(635,450))
	place(turtle,Vector2(760,450))
	await frames(.1)
	var original_ids=w.entities.list_ids()
	# Nonlethal damage or manual IS_ALIVE never grants the recovery.
	fox.take_nonlethal_damage(500)
	assert(fox.get_parameter("health")==1 and not ashes.spent(fox))
	assert(fox.set_parameter("alive",false) and not ashes.spent(fox))
	assert(fox.set_parameter("alive",true))
	assert(fox.record.set_parameter("health",1))
	await cast(turtle,fox)
	assert(events==[fox.entity_id] and fox.get_parameter("alive") and ashes.spent(fox))
	assert(fox.get_parameter("health")==ceili(float(fox.get_parameter("max_health"))*.15) and fox.thermal_state.is_empty())
	assert(w.entities.list_ids()==original_ids and w.entities.get_entity(fox.entity_id)==fox)
	assert(fox.record.get_component("ABILITY_SET").instances.has(TOKEN))
	await frames(.65)
	# Reassigning the same token does not recharge the same individual.
	assert(bank.move_instance(actor.entity_id,fox.entity_id,TOKEN,true))
	assert(bank.move_instance(actor.entity_id,fox.entity_id,TOKEN,false) and ashes.spent(fox))
	assert(fox.set_parameter("asleep",true))
	await frames(1.)
	var progress:float=ashes.snapshot()[fox.entity_id]
	assert(progress>.8 and progress<1.2)
	assert(w.world_clock.set_pace_scale(0.))
	await frames(1.)
	assert(is_equal_approx(float(ashes.snapshot()[fox.entity_id]),progress))
	assert(w.world_clock.set_pace_scale(1.))
	assert(fox.set_parameter("asleep",false))
	await frames(.2)
	assert(ashes.snapshot()[fox.entity_id]==0.0)
	assert(fox.set_parameter("asleep",true))
	await frames(1.3)
	# A partly rested bearer and its consumed state survive a checkpoint.
	assert(w.save_meadow_profile())
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(data.from_ashes.has(fox.entity_id))
	var restored=new_world()
	assert(restored.restore_meadow_profile(data))
	var loaded=restored.entities.get_entity(fox.entity_id)
	assert(restored.module_runtime.ashes.spent(loaded))
	assert(is_equal_approx(float(restored.module_runtime.ashes.snapshot()[loaded.entity_id]),float(data.from_ashes[fox.entity_id])))
	var legacy:Dictionary=data.duplicate(true)
	legacy.erase("from_ashes")
	assert(restored.restore_meadow_profile(legacy))
	loaded=restored.entities.get_entity(fox.entity_id)
	assert(not restored.module_runtime.ashes.spent(loaded)) # legacy field absent
	var bad:Dictionary=data.duplicate(true)
	bad.from_ashes[fox.entity_id]=Ashes.REST+1.
	assert(not restored.module_runtime.ashes.restore(bad.from_ashes))
	restored.queue_free()
	w.cam.make_current()
	await frames(2.0)
	assert(not ashes.spent(fox) and charged==[fox.entity_id])
	assert(fox.set_parameter("asleep",false))
	# A second unattended lethal strike follows the actual ordinary death
	# path, not a second ash recovery.
	fox.take_fire_damage(1000)
	assert(fox.get_parameter("alive") and ashes.spent(fox) and events.size()==2)
	fox.take_fire_damage(1000)
	assert(not fox.get_parameter("alive") and fox.get_parameter("health")==0 and events.size()==2)
	assert(fox.set_parameter("alive",true))
	assert(ashes.spent(fox))
	# The same real module transferred to a different species has that
	# individual's own rest budget, with the original sprite and identity.
	assert(bank.move_instance(actor.entity_id,fox.entity_id,TOKEN,true))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,TOKEN,false))
	turtle.take_fire_damage(1000)
	assert(turtle.get_parameter("alive") and ashes.spent(turtle) and events.back()==turtle.entity_id)
	assert(ashes.spent(fox) and w.entities.list_ids()==original_ids)
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,TOKEN,true))
	assert(not bank.accepts(actor.entity_id,ABILITY))
	assert(stamp.load_template(TOKEN))
	assert(w.hud.activate_tool("stamp"))
	place(actor,Vector2(690,450))
	place(fox,Vector2(520,410))
	place(turtle,Vector2(770,450))
	w.cam.position_smoothing_enabled=false
	await frames(.2)
	hold_self()
	assert(actor.temporary_ability==ABILITY and stamp.current().id==TOKEN)
	assert(actor.record.set_parameter("health",1))
	await cast(turtle,actor)
	assert(actor.thermal_state.get("mode")=="burn")
	for i in fps*2:
		if ashes.spent(actor):break
		await physics_frame
	assert(actor.get_parameter("alive") and not w.player_life.active() and ashes.spent(actor) and events.back()==actor.entity_id)
	assert(actor.temporary_ability==ABILITY and actor.get_parameter("health")==ceili(float(actor.get_parameter("max_health"))*.15))
	assert(w.entities.list_ids()==original_ids)
	# No free extra life even if the stamp is still active.
	assert(actor.record.set_parameter("health",1))
	await frames(.7)
	await cast(turtle,actor)
	for i in fps*2:
		if w.player_life.active():break
		await physics_frame
	assert(w.player_life.active() and not actor.get_parameter("alive") and actor.get_parameter("health")==0 and events.size()==4)
	await frames(.7)
	assert(not paused and not w.player_life.active() and actor.get_parameter("alive") and events.size()==4)
	w.queue_free()
	await process_frame
	print("MEADOWS FROM ASHES OK: real lethal fire, independent bearers, sleep, pause, save, stamp and ordinary recovery")
	quit(0)
