extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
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
	b._sync_projection()
func press(code:Key):
	var k:=InputEventKey.new()
	k.physical_keycode=code
	k.keycode=code
	k.pressed=true
	w.get_viewport().push_input(k,true)
	k.pressed=false
	w.get_viewport().push_input(k,true)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var hosted:=OS.get_environment("LUNA_CAMERA_HOST")=="1"
	if hosted:
		host=Session.instantiate()
		host.profile_path="user://camera_%d.json"%OS.get_process_id()
		host.display_path="user://camera_display_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
	else:
		w=Entry.instantiate()
		w.authored_static_camera_anchors[w.LevelID]=Vector2(640,350)
		w.profile_path="user://camera_%d.json"%OS.get_process_id()
		root.add_child(w)
	await frames(6)
	w.cam.position_smoothing_enabled=false
	var a=w.actor
	var id:String=a.entity_id
	var size:float=a.body_size
	place(a,Vector2(485,450))
	await frames(4)
	assert(w.hud.activate_tool("camera"))
	if not hosted:assert(w.utility_artifacts.camera_locked,"Authored shot begins still")
	else:_camera_action()
	assert(w.utility_artifacts.camera_locked)
	var anchor:Vector2=w.cam.position
	var initial:Vector2=a.position
	w.set_test_input(Vector2.RIGHT)
	await frames(roundi(hz*.65))
	w.set_test_input(Vector2.ZERO)
	assert(a.position.x>initial.x+20 and w.cam.position.is_equal_approx(anchor),"Camera and physical body are independent")
	var rect:Rect2=Rect2(w.cam.get_screen_center_position()-Vector2(2,2),Vector2(4,4))
	var outside:Rect2=Rect2(w.cam.get_screen_center_position()+Vector2(3000,0),Vector2(4,4))
	assert(w.external_camera_observes(rect) and not w.external_camera_observes(outside))
	w.set_luna_eyes(false)
	await frames(2)
	assert(w.external_camera_observes(rect) and not w.external_camera_observes(outside),"Gaze cannot replace external camera")
	w.set_luna_eyes(true)
	if hosted:
		assert(host.set_display_mode("WINDOWED"))
		await frames(3)
		assert(w.utility_artifacts.camera_locked and a.body_size==size)
		var center:Vector2=w.cam.get_screen_center_position()
		var marker:=Rect2(center-Vector2(2,2),Vector2(4,4))
		assert(w.external_camera_observes(marker))
		w.window_limit=false # Deep cursor hack exercised in test_meadows_meta_window.
		host.refresh_cursor_limit()
		assert(host.desktop_unlocked())
		host.minimize_window()
		assert(host.minimized)
		assert(not w.external_camera_observes(marker))
		host.restore_window()
		await frames(3)
		assert(w.external_camera_observes(marker) and w.utility_artifacts.camera_locked)
		assert(host.set_display_mode("FULLSCREEN"))
		await frames(3)
	_camera_action()
	assert(not w.utility_artifacts.camera_locked)
	await frames(4)
	assert(not w.cam.position.is_equal_approx(anchor))
	assert(a.entity_id==id and a.body_size==size)
	# Enter the real second location through the normal interact input.
	place(a,Lake.MEADOW_GATE)
	await frames(4)
	assert(w.hud.activate_tool("wand"))
	press(KEY_E)
	await frames(8)
	assert(w.duplication_lake.inside())
	assert(w.hud.activate_tool("camera"))
	_camera_action()
	assert(w.utility_artifacts.camera_locked)
	await frames(2)
	var lake_anchor:Vector2=w.cam.position
	var lake_zoom:Vector2=w.cam.zoom
	var origin:Vector2=a.position
	w.set_test_input(Vector2.RIGHT)
	await frames(roundi(hz*2.7))
	w.set_test_input(Vector2.ZERO)
	assert(a.position.x>origin.x+30 and w.cam.position.is_equal_approx(lake_anchor),"Locked camera must not resume follow in the lake")
	assert(w.cam.zoom.is_equal_approx(lake_zoom) and a.body_size==size)
	# Save the world with the locked cave frame, not the avatar's position.
	assert(w.save_meadow_profile())
	var data:Dictionary=Profile.make(w)
	var trial=Entry.instantiate()
	root.add_child(trial)
	assert(trial.restore_meadow_profile(data))
	await frames(3)
	assert(trial.duplication_lake.inside() and trial.utility_artifacts.camera_locked)
	assert(trial.cam.position.is_equal_approx(lake_anchor))
	assert(trial.actor.position.distance_to(a.position)<1.0 and trial.actor.entity_id==id)
	trial.queue_free()
	await process_frame
	w.cam.make_current()
	press(KEY_E)
	await frames(3)
	assert(not w.utility_artifacts.camera_locked and not w.cam.position.is_equal_approx(lake_anchor))
	# An authored cave shot uses the same reset and toggle, no new camera.
	w.authored_static_camera_anchors[Lake.ID]=Lake.ART.get_center()
	w.reset_camera_for_location()
	assert(w.utility_artifacts.camera_locked)
	var static_anchor:Vector2=w.cam.position
	var actor_pos:Vector2=a.position
	press(KEY_E)
	await frames(3)
	assert(not w.utility_artifacts.camera_locked and not w.cam.position.is_equal_approx(static_anchor))
	assert(a.position.distance_to(actor_pos)<1.0 and a.body_size==size)
	place(a,Lake.CAVE_GATE)
	await frames(3)
	assert(w.hud.activate_tool("wand"))
	press(KEY_E)
	await frames(8)
	assert(not w.duplication_lake.inside())
	assert(w.utility_artifacts.camera_locked==not hosted)
	assert(w.cam.limit_left==w.CAMERA_ART.position.x)
	print("MEADOWS CAMERA LAW OK: authored still/follow toggle, independent actual viewport and eyes, lake lock, save/restore and return, ",hz," FPS ",root.size)
	if hosted:host.queue_free()
	else:w.queue_free()
	await process_frame
	quit(0)

func _camera_action()->void:
	var event:=InputEventMouseMotion.new()
	event.position=w.hud.tool_center()
	w.get_viewport().push_input(event,true)
	press(KEY_E)
	w._aim_pointer=Vector2.INF
