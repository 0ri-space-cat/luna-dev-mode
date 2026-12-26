extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Status=preload("res://scripts/meadows/meadow_temporary_status.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.0)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b.direction=Vector2.ZERO
	b._sync_projection()
func cast_fire(target:Node):
	assert(w.magic.select(0))
	var point:Vector2=w.get_viewport().get_canvas_transform()*(target.position+Vector2(0,-45))
	assert(w.request_cast_at(point))
	for i in hz*2:
		await physics_frame
		if not w.fire.terminal.is_empty() and w.fire.clock>=0.0 and w.fire.last_receiver==target.entity_id:break
	assert(w.fire.last_receiver==target.entity_id,"Projectile must hit the real selected body")
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	if OS.get_environment("LUNA_PARALYSIS_HOST")=="1":
		host=Session.instantiate()
		host.profile_path="user://paralysis_%d.json"%OS.get_process_id()
		host.display_path="user://paralysis_display_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
	else:
		w=Entry.instantiate()
		w.qa_turtle_enabled=true
		w.profile_path="user://paralysis_%d.json"%OS.get_process_id()
		root.add_child(w)
	await frames(5)
	var fox=w._fox
	var turtle=w._turtle
	var hero=w.actor
	var bank=w.utility_artifacts.module_bank
	var stamp=w.utility_artifacts.reality_stamp
	fox.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("behavior_mode","IDLE")
	w.cam.position_smoothing_enabled=false
	place(hero,Vector2(510,450))
	place(fox,Vector2(708,453))
	place(turtle,Vector2(780,480))
	await frames(5)
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"TEST_DEFENSE":{"ability_id":"PARALYSIS","enabled":true,"protected":false}}}))
	assert(Runtime.supports("PARALYSIS"))
	assert(bank.move_instance(hero.entity_id,fox.entity_id,"TEST_DEFENSE",true))
	assert(bank.amount(hero.entity_id,"PARALYSIS")==1)
	assert(bank.move_instance(hero.entity_id,fox.entity_id,"TEST_DEFENSE",false))
	assert(bank.amount(hero.entity_id,"PARALYSIS")==0)
	# Nothing happens to idle nearby residents.
	await frames(hz)
	assert(is_zero_approx(hero.paralysis_remaining) and is_zero_approx(turtle.paralysis_remaining))
	assert(not w.module_runtime.respond_to_attack(fox,fox))
	var before:int=fox.get_parameter("health")
	await cast_fire(fox)
	assert(fox.get_parameter("health")<before and hero.paralysis_remaining>1.0)
	assert(Status.active_states(hero).has("PARALYSIS") and not Status.active_states(fox).has("PARALYSIS"))
	assert(not hero.accepts_player_input() and turtle.paralysis_remaining==0.0)
	var proof:=OS.get_environment("MEADOWS_PARALYSIS_PROOF")
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join("01-paralysis.png"))==OK)
	var pos:Vector2=hero.position
	var time:float=hero.paralysis_remaining
	assert(not w.module_runtime.respond_to_attack(hero,fox),"No stun extension while already paralyzed")
	w.world_clock.affects_luna=true
	assert(w.world_clock.set_pace_scale(0.0))
	await frames(roundi(hz*.25))
	assert(absf(hero.paralysis_remaining-time)<.05,"Stopped world time cannot consume paralysis")
	assert(w.world_clock.set_pace_scale(1.0))
	w.world_clock.affects_luna=false
	w.set_test_input(Vector2.LEFT)
	await frames(roundi(hz*.3))
	assert(hero.position.distance_to(pos)<2.0 and hero.paralysis_remaining<time)
	var visual:Node=hero.get_meta("temporary_status_visual",null)
	assert(is_instance_valid(visual) and visual.visible and visual.states.has("PARALYSIS"))
	w.set_test_input(Vector2.ZERO)
	# Actual saved state of the actor, and exact transferred token.
	var saved:Dictionary=Profile.make(w)
	assert(Profile.valid_envelope(saved))
	var invalid:Dictionary=saved.world.entities.filter(func(row):return row.id==hero.entity_id)[0].duplicate(true)
	invalid.paralysis=100.0
	assert(w._build_saved_entity(invalid,6)==null,"Out-of-range paralysis cannot create a saved body")
	var fresh:=Entry.instantiate()
	fresh.qa_turtle_enabled=true
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(saved))
	assert(fresh.actor.paralysis_remaining>0.0 and fresh._fox.uses_module("PARALYSIS"))
	fresh.queue_free()
	await process_frame
	# Run the correct physical delay, no permanent input lock.
	await frames(hz*2)
	assert(hero.accepts_player_input() and hero.paralysis_remaining==0.0 and not Status.active_states(hero).has("PARALYSIS"))
	pos=hero.position
	w.set_test_input(Vector2.LEFT)
	await frames(roundi(hz*.25))
	assert(hero.position.distance_to(pos)>4.0)
	w.set_test_input(Vector2.ZERO)
	# Move the same property to Luna temporarily. Directed external attack
	# event is shared with future AI, even though no attacking species are
	# authored on this technical map. The ordinary fire path above is live.
	assert(bank.move_instance(hero.entity_id,fox.entity_id,"TEST_DEFENSE",true))
	assert(not w.module_runtime.respond_to_attack(hero,fox))
	assert(w.hud.activate_tool("stamp") and stamp.load_template("TEST_DEFENSE"))
	place(hero,Vector2(610,444))
	place(fox,Vector2(690,465))
	await frames(4)
	var point:Vector2=w._hack_pick_rect(hero).get_center()
	w._aim_pointer=point
	assert(stamp.start_self_hold(point) and stamp.step_self_hold(stamp.SELF_HOLD+.1))
	assert(hero.uses_module("PARALYSIS") and not stamp.unload_template())
	assert(w.module_runtime.respond_to_attack(fox,hero) and fox.paralysis_remaining>0.0)
	assert(not w.module_runtime.respond_to_attack(hero,fox),"Retaliation must never recurse")
	await frames(hz*2)
	assert(fox.paralysis_remaining==0.0)
	stamp.tick(91.0)
	assert(not hero.uses_module("PARALYSIS") and stamp.unload_template() and bank.amount(hero.entity_id,"PARALYSIS")==1)
	assert(not w.module_runtime.respond_to_attack(fox,hero))
	print("MEADOWS PARALYSIS OK: live hostile spell, no proximity or recursion, movement/recovery, profile and exact temporary transfer ",root.size," @",hz)
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	quit(0)
