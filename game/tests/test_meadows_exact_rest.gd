extends SceneTree
# Real F6 items stay physical, while the optimized rest step is compared
# directly with the old integrator on equivalent dry support.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Colors=preload("res://scripts/meadows/meadow_color_states.gd")
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func check_pair(a:Node,b:Node,gap:Vector2):
	assert((a.position-b.position).distance_to(gap)<.02,str([a.position,b.position]))
	assert(is_equal_approx(a.motion.elevation,b.motion.elevation) and is_equal_approx(a.motion.vertical_speed,b.motion.vertical_speed))
	assert(a.motion.grounded==b.motion.grounded and a.velocity.is_equal_approx(b.velocity))
	assert(a._impulse_velocity.is_equal_approx(b._impulse_velocity))
	assert((a.motion._safe_position-b.motion._safe_position).distance_to(gap)<.02)
	assert(is_equal_approx(a.sleep_remaining,b.sleep_remaining) and is_equal_approx(a.paralysis_remaining,b.paralysis_remaining))
	assert(is_equal_approx(float(Colors.state(a).get("item_phase",0.)),float(Colors.state(b).get("item_phase",0.))))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.profile_path="user://exact_rest_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,"ET_RIFT_SANDBOX"))
	assert(Travel._place(w,w.actor,Vector2(5650,550),0.,"ET_RIFT_SANDBOX"))
	var a:Node=w.create_meadow_consumable("REST_FAST","RAINBOW_DONUT",Vector2(5100,495),0.)
	var b:Node=w.create_meadow_consumable("REST_REFERENCE","RAINBOW_DONUT",Vector2(5100,580),0.)
	assert(is_instance_valid(a) and is_instance_valid(b))
	b.motion.fast_stationary=false
	var gap:Vector2=a.position-b.position
	a.sleep_remaining=1.5
	b.sleep_remaining=1.5
	a.paralysis_remaining=.6
	b.paralysis_remaining=.6
	assert(w.world_clock.set_pace_scale(4.))
	await frames(.6)
	assert(a._can_coalesce_resting_consumable())
	check_pair(a,b,gap)
	# Exact rest is revoked immediately by real impulse, including lift.
	for body:Node in [a,b]:
		assert(body.apply_impulse(Vector2(90,0)*body._total_mass(),40.*body._total_mass()))
	assert(not a._can_coalesce_resting_consumable())
	for i in hz:
		await physics_frame
		check_pair(a,b,gap)
	assert(a.motion.grounded and a.position.x>5110 and b.motion.grounded)
	# A new true vertical impulse from exact rest wakes both immediately.
	for body:Node in [a,b]:assert(body.apply_impulse(Vector2.ZERO,100.*body._total_mass()))
	await frames(.08)
	assert(not a.motion.grounded and not b.motion.grounded and a.motion.elevation>0.)
	check_pair(a,b,gap)
	print("PASS F6 EXACT REST: equivalent motion/anchor/clocks, immediate real horizontal/vertical impulse at ",hz)
	host.queue_free()
	await process_frame
	quit()
