extends SceneTree
# Targeted parity check of idle fast paths through two actual F6 residents.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Knockdown=preload("res://scripts/meadows/meadow_knockdown.gd")
const FIELDS=["energy_remaining","root_remaining","magnet_remaining","angel_remaining","consumable_flight_remaining","jet_remaining","glide_remaining","stone_remaining","alchemy_regen_remaining"]
var hz:=60
var w:Node
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func check_timers(a:Body,b:Body):
	assert(a.get_parameter("health")==b.get_parameter("health") and a.thrust_requested==b.thrust_requested)
	for field:String in FIELDS:assert(a.get(field)==b.get(field),str([field,a.get(field),b.get(field)]))
func tap(code:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		e.physical_keycode=code
		w._input(e)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_population_catalog.json"
	host.profile_path="user://idle_work_%d.json"%OS.get_process_id()
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w._fox
	var b:Body=w.entities.get_entity("LEVEL_QA_FOX")
	assert(is_instance_valid(a) and is_instance_valid(b))
	for body:Body in [a,b]:
		assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
		assert(body.get_parameter("alive") and body.motion.grounded)
		body.clear_body_potions()
		body.record.set_parameter("health",50)
		body.thrust_requested=false
	# Both implementations must be identical across exact zeros, effects
	# starting later, mid-flight expiry, regeneration, and airborne roots.
	for i in 190:
		if i in [20,85]:
			for body:Body in [a,b]:
				for field:String in FIELDS:body.set(field,.3+float(FIELDS.find(field))*.17)
				body.thrust_requested=true
		if i==36:
			a.motion.grounded=false
			b.motion.grounded=false
		if i==55:
			a.motion.grounded=true
			b.motion.grounded=true
		a.tick_body_potions(1./hz)
		b.tick_body_potions(1./hz,true)
		check_timers(a,b)
	for body:Body in [a,b]:
		body.clear_body_potions()
		body.motion.grounded=true
		body.motion.vertical_speed=0.
		body.thrust_requested=false
	# Only the pre-step samples formerly used for actual contact/landing
	# need materializing. Boundary and stationary cases retain their law.
	assert(w.module_runtime._eligible(a))
	w.module_runtime.begin_step()
	assert(not w.module_runtime._before.has(a.entity_id))
	a.motion.grounded=false
	a.motion.vertical_speed=-36.
	w.module_runtime.begin_step()
	assert(not w.module_runtime._before.has(a.entity_id))
	a.motion.vertical_speed=-36.1
	w.module_runtime.begin_step()
	assert(w.module_runtime._before.has(a.entity_id) and is_equal_approx(float(w.module_runtime._before[a.entity_id].speed),-36.1))
	a.motion.grounded=true
	a.motion.vertical_speed=0.
	w.module_runtime.begin_step()
	# Previously idle bodies must still enter an actual window-impact
	# pose immediately once its respective metadata appears.
	w._step_window_balance(.1)
	a.set_meta("window_balance",100.)
	a.set_meta("window_lean_target",.4)
	assert(Knockdown.start(a,1.))
	w._step_window_balance(.1)
	assert(Knockdown.active(a) and is_equal_approx(float(a.get_meta("window_balance")),88.5))
	assert(is_equal_approx(float(a.get_meta(Knockdown.TIMER)),Knockdown.LENGTH-.1))
	for i in 30:w._step_window_balance(.1)
	assert(not a.has_meta("window_balance") and not a.has_meta("window_lean_target") and not a.has_meta("window_lean") and not Knockdown.active(a))
	# Compare the optimized physical gravity update to the original
	# per-body query for every registered identity and all three groups.
	var u=w.utility_artifacts
	assert(w.hud.activate_tool("compass"))
	tap(KEY_Q)
	tap(KEY_Q)
	assert(u.gravity_index==2)
	for mask in 8:
		u.gravity_groups={"AFFECTS_LUNA":bool(mask&1),"AFFECTS_CREATURES":bool(mask&2),"AFFECTS_OBJECTS":bool(mask&4)}
		u.physics_tick(1./hz)
		for candidate:Node in w.entities.live_entities_in_order():
			var body:=candidate as Body
			assert(is_equal_approx(body.world_gravity_multiplier,u.gravity_for(u.gravity_group(body),body.position,body.motion.elevation)))
	# A no-op field never skips the later newly applied effect.
	assert(w._place_showcase_tool("compass",w.actor.position+Vector2(70,0),0.))
	u.physics_tick(1./hz)
	for candidate:Node in w.entities.live_entities_in_order():
		var body:=candidate as Body
		assert(body.world_gravity_multiplier==1.)
	print("PASS F6 IDLE WORK: exact old/fast clocks, landing sample, late window effect, eight ordinary gravity masks + loose compass ",hz," ",root.size)
	quit()
