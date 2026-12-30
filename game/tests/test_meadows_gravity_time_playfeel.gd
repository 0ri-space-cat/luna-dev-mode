extends SceneTree
# Real outer Session events. STOP must freeze physical reactions even
# while the player changes an artifact's settings.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Fall=preload("res://scripts/meadows/meadow_knockdown.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func outer(at:Vector2)->Vector2:
	return host.frame.position+at*host.frame.size/Vector2(host.game_viewport.size)
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=down
	Input.parse_input_event(e)
func tap(code:Key):
	key(code,true);key(code,false)
func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT;e.position=outer(p);e.pressed=down
	root.push_input(e,true)
func aim(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new()
	e.position=outer(p);e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e,true)
func click(p:Vector2):
	aim(p);mouse(p,true);mouse(p,false)
func drag(a:Vector2,b:Vector2):
	aim(a);mouse(a,true);aim(b,true);mouse(b,false)
func equip(id:String):
	tap(KEY_TAB)
	await frames(2)
	assert(w.hud.wheel_open,"Cannot open wheel for "+id)
	var hud:Node=w.hud
	var slot:int=hud.favorites.find(id)
	assert(slot>=0)
	var hub:Vector2=hud.wheel_center()
	click(hud.screen(hub)+(hud.wheel_slot(hub,slot)-hub)*hud.compass_scale())
	await frames(2)
	assert(not hud.wheel_open and hud.active_tool()==id)
func proof(label:String):
	var dest:=OS.get_environment("LUNA_GRAVITY_TIME_PROOF")
	if dest.is_empty() or DisplayServer.get_name()=="headless":return
	DirAccess.make_dir_recursive_absolute(dest)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dest.path_join(label+".png"))==OK)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1280" else Vector2i(1024,640)
	host=Session.instantiate()
	host.profile_path="user://gravity_time_playfeel_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(12);w=host.world
	var u:Node=w.utility_artifacts
	var a:Node=w.actor
	var fox:Node=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE"))
	place(a,Vector2(590,493))
	place(fox,Vector2(730,493))
	# Existing tools in user-defined quick slots, no gameplay state changed.
	w.hud.favorites[6]="hourglass"
	w.hud.favorites[7]="time-button"
	await frames(3)
	assert(w.world_clock.affects_luna)
	await equip("camera")
	aim(w.hud.tool_center());tap(KEY_E)
	await frames(3)
	assert(u.camera_locked and u.camera_change>0.)
	await proof("01-camera-flash")
	var anchor:Vector2=w.cam.position
	await equip("hourglass")
	drag(w.hud.hourglass_arc_point(.1),w.hud.hourglass_secret_point(-1))
	await frames(4)
	assert(w.world_clock.scale()==0. and u.camera_locked)
	var start:Vector2=a.position
	var fox_start:Vector2=fox.position
	await equip("compass")
	var center:Vector2=w.hud.tool_center()+w.hud.COMPASS_CENTER*w.hud.compass_scale()
	var heavy:Vector2=center+Vector2(0,66)*w.hud.compass_scale()
	drag(center,heavy)
	await frames(hz/2)
	print("STOP+COMPASS: scale=",w.world_clock.scale()," gravity=",u.gravity_index," actor fall=",Fall.active(a)," fox fall=",Fall.active(fox)," controls=",a.accepts_player_input())
	await proof("02-stop-heavy")
	assert(a.position==start and fox.position==fox_start and w.cam.position==anchor)
	assert(u.gravity_index==5 and a.world_gravity_multiplier==5. and fox.world_gravity_multiplier==5.)
	# A physical fall cannot start in zero simulated time. Baseline also
	# traps the player: clearing the compass cannot advance its stagger.
	assert(not Fall.active(a) and not Fall.active(fox) and a.accepts_player_input(),"Frozen bodies started a real knockdown")
	var stopped:Dictionary=Profile.make(w)
	assert(not stopped.is_empty() and stopped.gravity==5 and stopped.camera_locked)
	assert(w.save_meadow_profile() and w.restore_meadow_profile(stopped))
	a=w.actor;fox=w._fox
	await frames(3)
	assert(w.world_clock.scale()==0. and not Fall.active(a) and not Fall.active(fox) and a.accepts_player_input())
	await equip("time-button")
	# Configure the already-existing forward mode; ordinary E must refuse
	# a stopped clock, never create a fake passage of time.
	u.time_direction="FORWARD"
	aim(w.hud.tool_center());tap(KEY_E)
	assert(not u.time_forward.active() and w.world_clock.scale()==0.)
	await equip("hourglass")
	drag(w.hud.hourglass_secret_point(-1),w.hud.hourglass_arc_point(1.0))
	await frames(ceili(.4*hz))
	assert(w.world_clock.scale()==1. and Fall.active(a) and Fall.active(fox) and not a.accepts_player_input())
	await proof("03-resume-heavy")
	# E's emergency reset must work even when compass is not selected.
	tap(KEY_E)
	await frames(hz)
	assert(u.gravity_index==0 and a.world_gravity_multiplier==1. and a.accepts_player_input() and not Fall.active(fox))
	# The developer exemption is still meaningful: with Luna freed from
	# STOP, the same force physically pins only her. No force exemptions
	# were added to the compass itself.
	w.world_clock.affects_luna=false
	drag(w.hud.hourglass_arc_point(.1),w.hud.hourglass_secret_point(-1))
	await frames(2)
	assert(w.world_clock.scale()==0. and w.world_clock.luna_scale()==1.)
	await equip("compass")
	center=w.hud.tool_center()+w.hud.COMPASS_CENTER*w.hud.compass_scale()
	drag(center,center+Vector2(0,66)*w.hud.compass_scale())
	await frames(ceili(.4*hz))
	assert(Fall.active(a) and not Fall.active(fox))
	tap(KEY_E)
	await frames(hz)
	assert(a.accepts_player_input() and not Fall.active(fox))
	await equip("hourglass")
	drag(w.hud.hourglass_secret_point(-1),w.hud.hourglass_arc_point(1.0))
	await frames(3)
	assert(w.world_clock.scale()==1.)
	w.world_clock.affects_luna=true
	await equip("compass")
	center=w.hud.tool_center()+w.hud.COMPASS_CENTER*w.hud.compass_scale()
	# Zero gravity remains zero through actual tool change and a gentle push.
	drag(center,center-Vector2(0,66)*w.hud.compass_scale())
	await frames(2)
	assert(a.world_gravity_multiplier==0.)
	tap(KEY_SPACE)
	await frames(ceili(.15*hz))
	assert(not a.motion.grounded and not a.motion.quick_jump and absf(a.motion.vertical_speed-a.WEIGHTLESS_PUSH_SPEED)<.1)
	var height:float=a.motion.elevation
	await proof("04-weightless-jump")
	# Ordinary compass E works midair, restores gravity; locked camera
	# neither follows nor changes the true flight.
	aim(w.hud.tool_center());tap(KEY_E)
	await frames(ceili(.12*hz))
	assert(a.world_gravity_multiplier==1. and not a.motion.grounded and a.motion.vertical_speed<0. and absf(a.motion.elevation-height)<8. and w.cam.position==anchor)
	var snap:Dictionary=Profile.make(w)
	assert(not snap.is_empty() and snap.gravity==0 and snap.camera_locked)
	await frames(2*hz)
	assert(a.motion.grounded)
	assert(w.restore_meadow_profile(snap))
	a=w.actor;fox=w._fox
	assert(u.camera_locked and u.gravity_index==0 and not a.motion.grounded)
	await frames(3*hz)
	assert(a.motion.grounded and a.accepts_player_input())
	if OS.get_environment("LUNA_GRAVITY_TIME_FULL_FORWARD")=="1":
		await equip("time-button")
		var loc:String=a.location_id
		var identity:String=a.entity_id
		var clock:float=w.world_clock.precise_minute_of_day()
		var history:float=w.world_history.now
		# Lock is retained as long as the frame is in its original region.
		# A genuine authored transition uses the normal camera-reset law.
		u.time_forward.qa_disable_episodes=true
		u.time_forward._rng.seed=31
		aim(w.hud.tool_center());tap(KEY_E)
		await frames(2)
		print("FORWARD start ",[u.time_direction,u.time_forward.last_result,w._profile_quiet(),w._can_use_scene_controls(),u.camera_locked,w.player_is_present()])
		assert(u.time_forward.active() and u.camera_locked and not w.player_is_present())
		var left_region:=false
		while u.time_forward.active():
			await physics_frame
			left_region=left_region or a.location_id!=loc
			if not left_region:assert(u.camera_locked and w.cam.position==anchor)
		assert(u.time_forward.last_result=="COMPLETED" and w.player_is_present())
		assert(absf(w.world_history.now-history-60.)<.1 and absf(fposmod(w.world_clock.precise_minute_of_day()-clock,1440.)-60.)<.1)
		assert(a.entity_id==identity and u.gravity_index==0 and w.world_clock.scale()==1.)
		print("LOCKED CAMERA FORWARD: ",u.time_forward.clock.steps," ticks; changed location=",left_region)
		await proof("06-after-forward")
		# The real hour rewind must restore the physical body and camera,
		# including the original frame, not infer a lock from the tool.
		u.time_direction="REWIND"
		aim(w.hud.tool_center());tap(KEY_E)
		await frames(ceili(.4*hz))
		assert(not is_instance_valid(host))
		host=current_scene;w=host.world;u=w.utility_artifacts;a=w.actor
		assert(a.entity_id==identity and a.location_id==loc and u.camera_locked and w.cam.position.is_equal_approx(anchor))
		assert(u.gravity_index==0 and w.world_clock.scale()==1.)
		await proof("07-restored-camera-frame")
	await equip("camera")
	aim(w.hud.tool_center());tap(KEY_E)
	await frames(4)
	assert(not u.camera_locked)
	await proof("05-camera-follow")
	print("PASS F6 actual gravity/time/camera interaction ",hz," ",root.size)
	quit()
