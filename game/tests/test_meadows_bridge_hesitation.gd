extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Third:="QA_SPATIAL_TEMPLATE"
const B:=Vector2(5290,510)
const C:=Vector2(5490,510)
const H:=60.0
var host:Node
var w:Node
var hz:=30
var mouse_mode:=false
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(p:Vector2):
	var a=w.actor
	a.position=p
	a.location_id=w._entity_location(p)
	a.motion.reset_on_surface(p,H)
	a.velocity=Vector2.ZERO
	a._impulse_velocity=Vector2.ZERO
	a.direction=Vector2.ZERO
	a._sync_projection()
	w.reset_player_travel_trace()
func key(code:Key):
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		root.push_input(e,true)
func start_walk():
	if mouse_mode:
		w.set_test_input(Vector2.ZERO)
		var screen:Vector2=w.get_viewport().get_canvas_transform()*(C-Vector2(0,H))
		assert(w.click_walk.begin(screen,w.actor))
	else:w.set_test_input(Vector2.RIGHT)
func stop_walk():
	w.set_test_input(Vector2.ZERO)
	w.click_walk.cancel()
func _test():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	mouse_mode=OS.get_environment("LUNA_HESITATION_INPUT")=="click"
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800) if hz==60 else Vector2i(1024,640)
	host=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_hidden_bridges_catalog.json"
	host.profile_path="user://hesitation_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var a=w.actor
	assert(Travel.move_to_address(w,a,Third,"entry"))
	place(B)
	w.world_clock.set_mode("NORMAL")
	w.world_clock.affects_luna=true
	await frames(3)
	var b=w.bridge_hesitation
	assert(not a.hidden_bridge_confident and w.observation_surfaces.active.has("QA_STRAIGHT_BRIDGE"))
	start_walk()
	for i in hz*4:
		await physics_frame
		if b.waiting():break
	assert(b.phase=="WAIT" and not a.hidden_bridge_confident)
	var edge:Vector2=a.position
	await frames(ceili(hz*.65))
	assert(b.waiting() and not a.hidden_bridge_confident and a.position.distance_to(edge)<3.)
	assert(not w.save_meadow_profile(),"Only deliberate active input is transient")
	stop_walk()
	await frames(4)
	assert(not b.busy() and not a.hidden_bridge_confident)
	# A brief attempt at another pixel doesn't 'bank' the waiting time.
	start_walk()
	for i in hz*2:
		await physics_frame
		if b.waiting():break
	assert(b.phase=="WAIT" and b.elapsed<.2)
	var saw_look:=false
	var saw_step:=false
	var start:=Time.get_ticks_msec()
	for i in hz*7:
		await physics_frame
		if b.phase=="LOOK":
			saw_look=true
			assert(b.elapsed>=b.LOOK_AT and a.position.distance_to(edge)<4. and w.moon.direction==&"south")
		elif b.phase=="STEP":
			saw_step=true
			assert(b.elapsed>=b.STEP_AT)
		if a.hidden_bridge_confident:break
	print("hesitation ",hz," click ",mouse_mode," look ",saw_look," step ",saw_step," pos ",a.position," phase ",b.phase," elapsed ",Time.get_ticks_msec()-start)
	assert(saw_look and saw_step and a.hidden_bridge_confident and b.hidden_only(a,a.position))
	stop_walk()
	await frames(4)
	assert(not b.busy() and a.get_parameter("alive") and a.motion.grounded)
	var path:String=w.profile_path
	assert(w.save_meadow_profile(),"Physical hidden bridge and new experience are saved together")
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w,false),"",true,true))
	assert(Profile.valid_envelope(snapshot))
	assert(w.restore_meadow_profile(snapshot))
	a=w.actor
	assert(a.hidden_bridge_confident and w.bridge_hesitation.hidden_only(a,a.position))
	# Experience transfers to a different ordinary hidden bridge without
	# unlocking/activating any geometry or replaying the pause.
	place(Vector2(5050,420))
	await frames(3)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*2:
		await physics_frame
		assert(not w.bridge_hesitation.busy(),"Repeated encounter: no hesitation")
		if w.bridge_hesitation.hidden_only(a,a.position):break
	w.set_test_input(Vector2.ZERO)
	assert(w.bridge_hesitation.hidden_only(a,a.position))
	# Legacy save defaults to no confidence; actual autonomous traversal can
	# teach Luna without the player's artificial hold.
	var old:Dictionary=snapshot.duplicate(true)
	for row in old.world.entities:row.erase("hidden_bridge_confident")
	assert(w.restore_meadow_profile(old))
	a=w.actor
	assert(not a.hidden_bridge_confident)
	place(B)
	await frames(3)
	w.world_clock.set_pace_scale(2.)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	var f=w.utility_artifacts.time_forward
	f._rng.seed=31
	key(KEY_E)
	assert(f.active())
	while f.active():await physics_frame
	assert(f.last_result=="COMPLETED" and f.episodes.outcome=="FAR_BANK",str(f.episodes.outcome))
	assert(a.hidden_bridge_confident and a.position.distance_to(C)<32.0)
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("MEADOWS BRIDGE HESITATION OK ",hz," click ",mouse_mode," actual step, common profile, another bridge and autonomous")
	quit(0)
