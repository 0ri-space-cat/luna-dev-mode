extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Third:="QA_SPATIAL_TEMPLATE"
const Bridge:="QA_JUMP_FRAGILE"
const H:=38.0
var host:Node
var w:Node
var hz:=30
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(body:Node,p:Vector2,h:=0.):
	body.position=p
	body.location_id=w._entity_location(p)
	body.motion.reset_on_surface(p,0.)
	body.motion.elevation=h
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._sync_projection()
	if body==w.actor:w.reset_player_travel_trace()
func key(code:Key):
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		root.push_input(e,true)
func active()->bool:return w.observation_surfaces.active.has(Bridge)
func _test():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800) if hz==60 else Vector2i(1024,640)
	host=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_fragile_bridge_catalog.json"
	host.profile_path="user://fragile_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var a=w.actor
	var fox=w._fox
	assert(active() and w.spatial.fragile_bridge_specs().size()==1)
	assert(Travel.move_to_address(w,fox,Third))
	place(fox,Vector2(5145,575),H)
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	assert(Travel.move_to_address(w,a,Third))
	place(a,Vector2(5035,575))
	w.world_clock.set_mode("NORMAL")
	w.world_clock.affects_luna=true
	await frames(3)
	# Jumping from the floor onto the support is permitted; it is takeoff
	# while actually on this bridge which dissolves the shared surface.
	key(KEY_SPACE)
	await frames(ceili(hz*1.25))
	assert(a.motion.grounded and is_equal_approx(a.motion.elevation,H) and active())
	var before:Vector2=a.position
	w.set_test_input(Vector2.RIGHT)
	await frames(ceili(hz*.4))
	w.set_test_input(Vector2.ZERO)
	assert(a.position.x>before.x+7. and a.motion.grounded and a.motion.elevation==H and active())
	var fox_pos:Vector2=fox.position
	key(KEY_SPACE)
	await frames(2)
	assert(not active() and not a.motion.grounded and not fox.motion.grounded)
	assert(fox.position.distance_to(fox_pos)<1.0,"Removal never teleports another standing body")
	assert(w.observation_surfaces.fragile_remaining[Bridge]>3.8)
	await frames(ceili(hz*1.25))
	assert(a.motion.grounded and fox.motion.grounded and a.motion.elevation==0. and fox.motion.elevation==0.)
	var t:float=w.observation_surfaces.fragile_remaining[Bridge]
	assert(t>0. and t<3.0 and not active())
	# Save and historical checkpoints use the same validated countdown.
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w,false),"",true,true))
	assert(Profile.valid_envelope(data) and data.fragile_supports.has(Bridge))
	assert(w.save_meadow_profile())
	var chosen:Dictionary=w.world_history.selection(.1)
	assert(not chosen.is_empty() and chosen.state.fragile_supports.has(Bridge))
	assert(not w.observation_surfaces.restore_fragile({"UNKNOWN":1.}) and not active())
	assert(not w.observation_surfaces.restore_fragile({Bridge:100.}) and not active())
	assert(w.restore_meadow_profile(data))
	assert(not active() and is_equal_approx(float(w.observation_surfaces.fragile_remaining[Bridge]),t))
	a=w.actor
	fox=w._fox
	assert(w.world_clock.set_pace_scale(0.0))
	await frames(hz)
	assert(not active() and is_equal_approx(float(w.observation_surfaces.fragile_remaining[Bridge]),t))
	w.world_clock.set_pace_scale(1.0)
	await frames(ceili((t+.15)*hz))
	assert(active() and w.observation_surfaces.fragile_remaining.is_empty())
	# The same shared rule reacts to another real creature's own jump.
	place(fox,Vector2(5145,575),H)
	place(a,Vector2(5035,575),H)
	await frames(3)
	fox.jump()
	await frames(2)
	assert(not active() and not a.motion.grounded and not fox.motion.grounded)
	var path:String=w.profile_path
	if "--qa-fragile-time" in OS.get_cmdline_user_args():
		await frames(ceili(hz*1.1))
		assert(a.motion.grounded and not active())
		assert(w.hud.activate_tool("time-button"))
		w.utility_artifacts.time_direction="FORWARD"
		w.utility_artifacts.time_forward.qa_disable_episodes=true
		w.world_clock.set_pace_scale(2.0)
		await frames(ceili(hz*.65))
		var chosen_before:Dictionary=w.world_history.selection(.05)
		assert(not chosen_before.is_empty() and chosen_before.state.fragile_supports.has(Bridge))
		key(KEY_Q)
		assert(w.utility_artifacts.time_forward.active())
		while w.utility_artifacts.time_forward.active():await physics_frame
		assert(active() and w.utility_artifacts.time_forward.last_result=="COMPLETED")
		w.utility_artifacts.time_direction="REWIND"
		key(KEY_Q)
		await frames(ceili(hz*.2))
		assert(not is_instance_valid(host))
		host=current_scene
		w=host.world
		assert(not active() and w.observation_surfaces.fragile_remaining.has(Bridge))
		assert(w.actor.get_parameter("alive"))
		print("MEADOWS FRAGILE FORWARD REWIND OK ",hz)
		host.queue_free()
		await process_frame
		for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
		quit(0)
		return
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("MEADOWS FRAGILE BRIDGE OK ",hz," real jump, walking, shared fall, save/history, STOP")
	quit(0)
