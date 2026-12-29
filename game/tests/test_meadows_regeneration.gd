extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Properties=preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const ABILITY:="REGENERATION"
const TOKEN:="REGEN_TEST_TOKEN"
var fps:=60
var w:Node

func _initialize()->void:call_deferred("_test")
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
	body._sync_projection()
func new_world()->Node:
	var scene=Entry.instantiate()
	scene.qa_turtle_enabled=true
	scene.profile_path="user://regen_%d_%d.json"%[fps,root.size.x]
	root.add_child(scene)
	return scene
func phase(body:Node)->float:
	return float(w.module_runtime.regeneration.snapshot().get(body.entity_id,0.0))
func hp(body:Node)->int:return body.get_parameter("health")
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
	await frames(.15)
	var actor=w.actor
	var fox=w._fox
	var turtle=w._turtle
	var bank=w.utility_artifacts.module_bank
	var stamp=w.utility_artifacts.reality_stamp
	var ids=w.entities.list_ids()
	for body in [fox,turtle]:
		assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false) and body.set_parameter("control_source","NONE"))
	place(actor,Vector2(490,420))
	place(fox,Vector2(560,420))
	place(turtle,Vector2(640,420))
	assert(Runtime.supports(ABILITY) and Properties.icon(ABILITY)!=null)
	assert(fox.record.set_component("ABILITY_SET",{"instances":{TOKEN:{"ability_id":ABILITY,"enabled":true,"protected":false}}}))
	assert(fox.set_max_health(130))
	await frames(2.2)
	# If the max was raised, the property has genuinely healed the owner.
	var baseline:=hp(fox)
	assert(baseline==101,str(baseline))
	fox.heal_body(100)
	await frames(.2)
	assert(hp(fox)==130 and phase(fox)==0.0)
	fox.take_nonlethal_damage(4,false)
	turtle.take_nonlethal_damage(4,false)
	var other:=hp(turtle)
	await frames(1.0)
	assert(hp(fox)==126 and phase(fox)>.8 and phase(fox)<1.2 and hp(turtle)==other)
	var saved_phase:=phase(fox)
	assert(w.world_clock.set_pace_scale(0.0))
	await frames(1.1)
	assert(hp(fox)==126 and is_equal_approx(phase(fox),saved_phase))
	assert(w.world_clock.set_pace_scale(1.0))
	# Both current max health and the unfinished interval must survive JSON.
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(data.regeneration.has(fox.entity_id) and absf(float(data.regeneration[fox.entity_id])-saved_phase)<.08)
	var restored=new_world()
	assert(restored.restore_meadow_profile(data))
	var loaded=restored.entities.get_entity(fox.entity_id)
	assert(hp(loaded)==126 and absf(float(restored.module_runtime.regeneration.snapshot()[loaded.entity_id])-saved_phase)<.08)
	var legacy:Dictionary=data.duplicate(true)
	legacy.erase("regeneration")
	assert(restored.restore_meadow_profile(legacy) and restored.module_runtime.regeneration.snapshot().is_empty())
	var invalid:Dictionary=data.duplicate(true)
	invalid.regeneration[fox.entity_id]=2.0
	assert(not restored.restore_meadow_profile(invalid))
	invalid=data.duplicate(true)
	invalid.regeneration[turtle.entity_id]=.9
	assert(not restored.restore_meadow_profile(invalid))
	restored.queue_free()
	w.cam.make_current()
	await frames(1.15)
	assert(hp(fox)==127 and hp(turtle)==other)
	# Transfer the actual finite token to a second species. No stale phase
	# moves with it. Ordinary living creatures, not the player or props.
	assert(bank.move_instance(actor.entity_id,fox.entity_id,TOKEN,true))
	assert(not bank.accepts(actor.entity_id,ABILITY))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,TOKEN,false))
	await frames(1.2)
	assert(hp(fox)==127 and hp(turtle)==other and phase(fox)==0.0 and phase(turtle)>.9)
	await frames(1.0)
	assert(hp(turtle)==other+1)
	turtle.take_fire_damage(1000)
	assert(not turtle.get_parameter("alive") and hp(turtle)==0)
	await frames(2.2)
	assert(not turtle.get_parameter("alive") and hp(turtle)==0 and phase(turtle)==0.)
	assert(turtle.set_parameter("alive",true))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,TOKEN,true))
	assert(stamp.load_template(TOKEN) and w.hud.activate_tool("stamp"))
	place(turtle,Vector2(575,420))
	assert(stamp.apply(turtle) and turtle.temporary_ability==ABILITY)
	assert(turtle.record.set_parameter("health",40))
	await frames(.9)
	assert(hp(turtle)==40 and phase(turtle)>.7)
	# Stamp phase survives a normal save in a different location.
	assert(Travel.move_to_address(w,turtle,"ET_DUPLICATION_LAKE_TEST"))
	await frames(.2)
	assert(turtle.get_world_location_id()=="ET_DUPLICATION_LAKE_TEST")
	var second:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(second.regeneration.has(turtle.entity_id) and second.marks.has(turtle.entity_id))
	var back=new_world()
	assert(back.restore_meadow_profile(second))
	var returned=back.entities.get_entity(turtle.entity_id)
	assert(returned.temporary_ability==ABILITY and hp(returned)==40 and returned.get_world_location_id()=="ET_DUPLICATION_LAKE_TEST")
	assert(absf(float(back.module_runtime.regeneration.snapshot()[returned.entity_id])-float(second.regeneration[turtle.entity_id]))<.01)
	back.queue_free()
	w.cam.make_current()
	await frames(1.2)
	assert(hp(turtle)==41 and w.entities.list_ids()==ids)
	# Actual saved history captures the fraction; restoring it must undo
	# the healed point without restarting the 2-second phase.
	var turtle_id:String=turtle.entity_id
	assert(Profile.restore(w,second))
	turtle=w.entities.get_entity(turtle_id)
	assert(hp(turtle)==40 and absf(phase(turtle)-float(second.regeneration[turtle.entity_id]))<.01)
	await frames(1.2)
	assert(hp(turtle)==41)
	# Removing the lease via its own expiry clears the contribution.
	w.utility_artifacts.reality_stamp.marks[turtle.entity_id].remaining=.05
	await frames(.2)
	assert(turtle.temporary_ability.is_empty() and phase(turtle)==0.0)
	await frames(2.2)
	assert(hp(turtle)==41)
	# A live captured body cannot heal inside the ball. A lease also expires
	# while stored; it must not leave a charged phase for the next stamp.
	assert(Travel.move_to_address(w,turtle,w.LevelID))
	place(turtle,Vector2(575,420))
	place(w.actor,Vector2(490,420))
	assert(w.hud.activate_tool("stamp") and w.utility_artifacts.reality_stamp.apply(turtle))
	await frames(.35)
	assert(w.hud.activate_tool("tamagotchi"))
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await frames(.1)
	var capsule=w.utility_artifacts.capsule
	assert(capsule.use(w._hack_pick_rect(turtle).get_center()))
	await frames(1.3)
	assert(capsule.occupied() and turtle.stowed)
	var stored_hp:=hp(turtle)
	var stored_phase:=phase(turtle)
	assert(stored_phase>0.0)
	await frames(2.2)
	assert(hp(turtle)==stored_hp and is_equal_approx(phase(turtle),stored_phase))
	var pocket:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(pocket.regeneration.has(turtle_id) and pocket.capsule==turtle_id)
	var pocket_world=new_world()
	assert(pocket_world.restore_meadow_profile(pocket))
	var pocket_body=pocket_world.entities.get_entity(turtle_id)
	assert(pocket_body.stowed and absf(float(pocket_world.module_runtime.regeneration.snapshot()[turtle_id])-stored_phase)<.01)
	pocket_world.queue_free()
	w.cam.make_current()
	w.utility_artifacts.reality_stamp.marks[turtle_id].remaining=.05
	await frames(.2)
	assert(turtle.temporary_ability.is_empty() and not turtle.has_meta(&"meadow_regeneration_phase"))
	var support:Vector2=w.utility_artifacts.summons.find_support(turtle.body_size)
	assert(support.is_finite() and capsule.use(root.get_canvas_transform()*support))
	await frames(1.3)
	assert(not capsule.occupied() and not turtle.stowed and hp(turtle)==stored_hp)
	assert(w.hud.activate_tool("stamp"))
	# Secret self-stamp is a temporary player module, not a permanent
	# inventory right. It follows Luna's separate personal clock.
	place(w.actor,Vector2(690,450))
	w.cam.position_smoothing_enabled=false
	await frames(.15)
	hold_self()
	assert(w.actor.temporary_ability==ABILITY)
	w.actor.take_nonlethal_damage(4,false)
	var wounded:=hp(w.actor)
	await frames(2.2)
	assert(hp(w.actor)==wounded+1 and w.actor.temporary_ability==ABILITY)
	# Exercise the real accelerated full hour (no QA-short controller). The
	# same offscreen body reaches the exact cap on native clock ticks.
	if OS.get_environment("LUNA_REGEN_FORWARD")=="1":
		assert(Profile.restore(w,second))
		turtle=w.entities.get_entity(turtle_id)
		var time=w.utility_artifacts.time_forward
		time.qa_disable_episodes=true
		w.utility_artifacts.time_direction="FORWARD"
		assert(w.hud.activate_tool("time-button"))
		place(w.actor,Vector2(1128,335))
		w.reset_player_travel_trace()
		assert(w.world_clock.set_pace_scale(2.0))
		w.world_history.reset()
		await frames(.15)
		var before:=hp(turtle)
		assert(w.utility_artifacts.press_time_button() and time.clock.active())
		while time.active():await physics_frame
		assert(time.last_result=="COMPLETED" and absf(time.elapsed_world-60.0)<.1,str([time.last_result,time.elapsed_world]))
		assert(hp(turtle)==mini(int(turtle.get_parameter("max_health")),before+30),str([before,hp(turtle)]))
		assert(Engine.physics_ticks_per_second==fps)
		print("REGEN ACTUAL FORWARD HOUR OK: ",before," -> ",hp(turtle),", ",time.clock.steps," native ticks")
		var choice:Dictionary=w.world_history.selection()
		assert(choice.state.regeneration.has(turtle_id))
		var saved_fraction:float=choice.state.regeneration[turtle_id]
		var old_hp:int=choice.state.world.entities.filter(func(row):return row.id==turtle_id)[0].life.health
		w.utility_artifacts.time_direction="REWIND"
		assert(w.utility_artifacts.press_time_button())
		await frames(.25)
		assert(current_scene!=w)
		w=current_scene
		turtle=w.entities.get_entity(turtle_id)
		# The faster world may already have advanced several fixed ticks
		# after the scene swap; compare against its actual restored history.
		var since_restore:float=w.world_history.now-float(choice.stamp)
		var total:=saved_fraction+since_restore
		var healed:=floori((total+0.000001)/2.0)
		var remaining:=total-float(healed)*2.0
		assert(since_restore>=0.0 and since_restore<1.5)
		assert(hp(turtle)==old_hp+healed and absf(phase(turtle)-remaining)<.07,str([hp(turtle),old_hp,phase(turtle),saved_fraction,since_restore]))
		print("REGEN ACTUAL REWIND OK: ",hp(turtle),", restored progress ",phase(turtle))
	w.queue_free()
	await process_frame
	print("MEADOWS REGENERATION OK: two bodies, current cap, no stored charge, world pause, validated profile/region/temporary lease, death and expiry")
	quit(0)
