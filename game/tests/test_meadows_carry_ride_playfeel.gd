extends SceneTree
# Compact F6 Session fixture. All attachment, walk, jump, eye and release
# commands go through the public input path; initial legal placements only.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
var hz:=60
var host:Node
var w:Node
var proof:=OS.get_environment("LUNA_CARRY_RIDE_PROOF")

func _initialize()->void:call_deferred("_test")
func frames(seconds:float)->void:
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func held(code:Key,down:bool)->void:
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func tap(code:Key)->void:
	held(code,true)
	held(code,false)
func walk(code:Key,seconds:float)->void:
	held(code,true)
	await frames(seconds)
	held(code,false)
	await frames(.08)
func place(body:Body,point:Vector2)->void:
	assert(not body.is_attached() and not body.has_passenger())
	body.position=point
	body.motion.reset_on_surface(point,0.)
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func shot(label:String)->void:
	if proof.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(proof.path_join(label+".png"))==OK)
func carry_contact(fox:Body)->bool:
	var art:Sprite2D=w._fox_cel
	var row:Dictionary=w.carry_interaction.tracks.get(w.actor.entity_id,{})
	if row.is_empty() or row.progress<.99:return false
	return fox.is_carried_by(w.actor) and art.z_index==4 and not art.ground_contact.visible and art.position.is_finite() and (art.position+art.carry_contact()).distance_to(row.palm)<.075

func _test()->void:
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://carry_ride_playfeel_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	w.cam.position_smoothing_enabled=false
	var a:Body=w.actor
	var fox:Body=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false) and fox.set_parameter("pickable",true) and fox.set_parameter("mass",1.))
	assert(fox.set_parameter("size",.6))
	place(a,Vector2(580,440))
	place(fox,Vector2(630,440))
	await frames(.5)
	await walk(KEY_D,.12)
	assert(not a.has_passenger())
	place(fox,a.position+Vector2(23,0))
	await frames(.1)
	assert(w.hud.activate_tool("remote"))
	await shot("01-before-carry")
	tap(KEY_F)
	assert(fox.is_carried_by(a))
	await frames(.38)
	assert(carry_contact(fox) and not w._equipped_art.visible)
	await shot("02-held")
	var before:=a.position
	await walk(KEY_A,.35)
	assert(a.position.x<before.x-10. and carry_contact(fox))
	await shot("03-carry-walk")
	held(KEY_V,true)
	await frames(.48)
	assert(not w.observer.luna_eyes_open and w.moon.eyes_closed and carry_contact(fox))
	var carry_eyes:bool=w.moon.palette.pose_material.get_shader_parameter("special_eye_active")
	print("QA carry closed-pose patch ",carry_eyes)
	await shot("04-carry-eyes")
	held(KEY_V,false)
	await frames(.45)
	assert(not w.moon.palette.pose_material.get_shader_parameter("special_eye_active"))
	tap(KEY_F)
	assert(not fox.is_attached())
	await frames(.8)
	assert(fox.motion.grounded and not a.has_passenger() and w._fox_cel.ground_contact.visible)
	await shot("05-released")
	# The actual R auto-approach from outside boarding range, then both
	# directions, a jump, save/reload and actual R dismount.
	place(fox,Vector2(710,405))
	assert(fox.set_parameter("mass",3.))
	assert(fox.set_parameter("rideable",true))
	assert(fox.set_parameter("size",1.4))
	assert(fox.set_parameter("speed",1.))
	place(a,Vector2(530,440))
	place(fox,Vector2(596,440))
	await frames(.6)
	assert(w.hud.activate_tool("camera"))
	# A saddle above the unchanged physical boarding reach must not start
	# an automatic walk which can never finish with a legitimate attachment.
	var unreachable_from:=a.position
	tap(KEY_R)
	await frames(.4)
	assert(not a.is_riding() and not w.click_walk.active and a.position.is_equal_approx(unreachable_from))
	place(fox,Vector2(710,405))
	assert(fox.set_parameter("size",1.0))
	place(fox,Vector2(596,440))
	await frames(.15)
	tap(KEY_R)
	assert(w.click_walk.active and w.click_walk.boarding_target==fox)
	for i in hz*2:
		if a.is_riding():break
		await physics_frame
	assert(a.is_riding() and a._carrier==fox)
	await frames(.4)
	assert(w.moon.visual_state=="fox_ride" and w._fox_cel._rider_foreground.visible)
	var size_before:=a.body_size
	assert(not w._equipped_art.visible)
	w._render_registered_tool(w.hud.active_tool())
	assert(w._equipped_art.visible and w._equipped_art.z_index==4 and w.moon.has_hand_grip() and w._equipped_art.position.distance_to(w.moon.right_hand_grip())<.05)
	w._present_equipped_art()
	assert(not w._equipped_art.visible)
	await shot("06-ride-camera")
	assert(w.hud.activate_tool("remote"))
	await frames(.1)
	assert(not w._equipped_art.visible)
	w._render_registered_tool(w.hud.active_tool())
	assert(w._equipped_art.visible and w._equipped_art.z_index==4 and w.moon.has_hand_grip() and w._equipped_art.position.distance_to(w.moon.right_hand_grip())<.05)
	w._present_equipped_art()
	assert(not w._equipped_art.visible)
	await shot("07-ride-remote")
	assert(w.hud.activate_tool("camera"))
	before=fox.position
	await walk(KEY_D,.45)
	assert(fox.position.x>before.x+10. and a.position.is_equal_approx(fox.position))
	await shot("08-ride-east")
	before=fox.position
	await walk(KEY_A,.45)
	assert(fox.position.x<before.x-10. and a.position.is_equal_approx(fox.position))
	assert(not w._equipped_art.visible)
	w._render_registered_tool(w.hud.active_tool())
	assert(w._equipped_art.visible and w._equipped_art.position.distance_to(w.moon.right_hand_grip())<.05)
	w._present_equipped_art()
	assert(not w._equipped_art.visible)
	await shot("09-ride-west")
	held(KEY_V,true)
	await frames(.48)
	assert(not w.observer.luna_eyes_open and w.moon.eyes_closed)
	var ride_eyes:bool=w.moon.palette.pose_material.get_shader_parameter("special_eye_active")
	print("QA ride closed-pose patch ",ride_eyes)
	await shot("10-ride-eyes")
	held(KEY_V,false)
	await frames(.45)
	assert(not w.moon.palette.pose_material.get_shader_parameter("special_eye_active"))
	tap(KEY_SPACE)
	await frames(.12)
	assert(a.is_riding() and fox.motion.elevation>1. and not fox.motion.grounded)
	await shot("11-ride-jump")
	await frames(1.)
	assert(fox.motion.grounded and a.body_size==size_before)
	assert(w.save_meadow_profile() and Profile.load_scene(host,host.profile_path))
	await frames(.3)
	host=current_scene
	w=host.world
	a=w.actor
	fox=w._fox
	assert(a.is_riding() and a._carrier==fox and a.body_size==size_before)
	await shot("12-ride-restored")
	tap(KEY_R)
	await frames(.8)
	assert(not a.is_attached() and not fox.has_passenger() and a.motion.grounded and a.body_size==size_before)
	await shot("13-dismounted")
	if not carry_eyes or not ride_eyes:
		push_error(str(["missing closed-eye registration",carry_eyes,ride_eyes]))
		quit(1)
		return
	print("PASS actual F/R, carry motion/release, ride auto approach, turn, jump, eyes, save and dismount ",hz," ",root.size)
	quit()
