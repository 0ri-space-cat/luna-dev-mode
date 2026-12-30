extends SceneTree
# Real compass rail, same-frame keyboard edge, genuine zero acceleration.
# External field is not personal GRAVITY_SCALE or an invented FLY ability.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const GravityFall=preload("res://scripts/meadows/meadow_knockdown.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=k;e.keycode=k;e.pressed=down
		w.get_viewport().push_input(e,true)
func click(p:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		w.get_viewport().push_input(e,true)
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new();e.position=p
	w.get_viewport().push_input(e,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func capture(label:String):
	var d:=OS.get_environment("LUNA_WEIGHTLESS_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(label+".png"))
func rail(offset:float):
	var point:Vector2=w.hud.tool_center()+(w.hud.COMPASS_CENTER+Vector2(0,offset))*w.hud.compass_scale()
	aim(point);click(point)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://compass_zero_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9);w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	var u:Node=w.utility_artifacts
	var start:=Vector2(590,444)
	place(a,start);place(fox,start+Vector2(120,0));fox.set_parameter("behavior_mode","IDLE")
	w.cam.position_smoothing_enabled=false
	await frames(4)
	assert(w.hud.activate_tool("compass"))
	# First reproduce the normal fast and high jump at normal gravity.
	key(KEY_SPACE)
	assert(a.motion.quick_jump and a.motion.vertical_speed>640.)
	await frames(roundi(.28*hz));await capture("01-normal-jump")
	await frames(hz);assert(a.motion.grounded)
	# Dial and jump occur in the same frame: field effective before takeoff.
	rail(-63.)
	assert(u.gravity_index==4 and not u.compass_dragging)
	key(KEY_SPACE)
	assert(is_zero_approx(a.world_gravity_multiplier) and not a.motion.quick_jump and absf(a.motion.vertical_speed-a.WEIGHTLESS_PUSH_SPEED)<.01)
	await frames(roundi(.5*hz));await capture("02-gentle-push")
	var first_z:float=a.motion.elevation
	var first_v:float=a.motion.vertical_speed
	assert(first_z>15. and first_z<29. and absf(first_v-42.)<.1)
	await frames(roundi(.5*hz));await capture("03-weightless-drift")
	assert(a.motion.elevation-first_z>18. and a.motion.elevation-first_z<26. and absf(a.motion.vertical_speed-first_v)<.01 and not a.motion.grounded)
	# Other groups are real and preserve their own current inertia.
	assert(is_zero_approx(fox.world_gravity_multiplier))
	fox.motion.elevation=40.;fox.motion.grounded=false;fox.motion.vertical_speed=0.
	await frames(roundi(.3*hz));assert(absf(fox.motion.elevation-40.)<.01 and absf(fox.motion.vertical_speed)<.01)
	u.gravity_groups.AFFECTS_CREATURES=false
	await frames(roundi(.35*hz))
	assert(fox.world_gravity_multiplier==1. and fox.motion.elevation<30. and a.world_gravity_multiplier==0.)
	u.gravity_groups.AFFECTS_CREATURES=true
	# Persist the actual weightless body, not an ephemeral visual state.
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(data.gravity==4 and w.restore_meadow_profile(data))
	a=w.actor
	u=w.utility_artifacts
	var z_before:float=a.motion.elevation
	var v_before:float=a.motion.vertical_speed
	await frames(roundi(.2*hz))
	assert(is_zero_approx(a.world_gravity_multiplier) and absf(a.motion.vertical_speed-v_before)<.01 and a.motion.elevation>z_before)
	# E reset is reachable in the air; falling resumes without teleport.
	aim(w.hud.tool_center());key(KEY_E)
	assert(u.gravity_index==0)
	await frames(hz);assert(a.motion.grounded and a.world_gravity_multiplier==1.)
	await capture("04-recovered")
	# Personal hacked gravity zero keeps its established strong impulse.
	assert(a.set_parameter("gravity_scale",0.))
	key(KEY_SPACE)
	assert(a.motion.quick_jump and a.motion.vertical_speed>640.)
	place(a,start);assert(a.set_parameter("gravity_scale",1.))
	# Lower extreme really presses the player down, then E can recover.
	rail(63.)
	assert(u.gravity_index==5)
	await frames(roundi(.3*hz))
	assert(GravityFall.active(a) and a.world_gravity_multiplier==5.)
	await capture("05-pressed-down")
	key(KEY_E);assert(u.gravity_index==0)
	await frames(hz*2)
	assert(not GravityFall.active(a) and a.motion.grounded)
	print("PASS compass zero field: gentle push, constant velocity, group bypass, save/recover, personal hack stays distinct, lower extreme ",hz," ",root.size)
	quit()
