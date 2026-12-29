extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
const Fall=preload("res://scripts/meadows/meadow_knockdown.gd")
var cfg: String="user://inertia_%d.cfg"%OS.get_process_id()
var save_path: String="user://inertia_%d.json"%OS.get_process_id()
var s
var w
var capture:=OS.get_environment("WINDOW_SHAKE_CAPTURE")
func _initialize(): call_deferred("_test")
func frames(n:int):
	for i in n: await physics_frame
func mouse(p:Vector2,button:int=0):
	var e:InputEvent
	if button==0:
		e=InputEventMouseMotion.new()
		e.position=p
	else:
		e=InputEventMouseButton.new()
		e.position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=button==1
	root.push_input(e,true)
func click(p:Vector2):
	mouse(p)
	mouse(p,1)
	mouse(p,2)
func key(k:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=k
		e.keycode=k
		e.pressed=pressed
		root.push_input(e,true)
func snap(name:String):
	if capture.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture.path_join(name+".png"))
func stable(body,at:Vector2):
	body.position=at
	body.motion.reset_on_surface(at,0.0)
	body._impulse_velocity=Vector2.ZERO
	body.velocity=Vector2.ZERO
	for k in ["window_stagger","window_balance","window_lean","window_lean_target","knockdown_age","knockdown_side"]:
		if body.has_meta(k): body.remove_meta(k)
func _test():
	root.size=Vector2i(1024,640) if OS.get_environment("SHAKE_SMALL")=="1" else Vector2i(1280,800)
	Prefs.write_mode("WINDOWED",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	root.add_child(s)
	current_scene=s
	await frames(10)
	w=s.world
	var actor=w.actor
	var fox=w._fox
	var lamp=w.entities.get_entity("MEADOWS_LAMP_DONOR")
	assert(is_instance_valid(lamp),"lamp entity expected")
	fox.set_parameter("behavior_mode","IDLE")
	# Exercise an additional living body, including a heavier species, using
	# the same authored spawn and sprite route as ordinary wildlife.
	var turtle=w._spawn_demo_fauna("MEADOWS_TURTLE","turtle","Черепашка",[Vector2(470,535),Vector2(480,535)],1.0,1.35)
	assert(is_instance_valid(turtle))
	w._turtle=turtle
	w._turtle_cel=w._add_fauna_visual(turtle,"turtle")
	turtle.set_parameter("behavior_mode","IDLE")
	turtle.configure_dynamics(3.0,.0)
	stable(actor,Vector2(650,506))
	stable(fox,Vector2(515,475))
	stable(turtle,Vector2(470,535))
	await frames(12)
	var original:Vector2=s.frame.position
	var start:Vector2=s.title_bar.position+Vector2(220,15)
	mouse(start,1)
	mouse(start-Vector2(100,0))
	mouse(start-Vector2(100,0),2)
	await frames(8)
	assert(s.frame.position==original and not actor.has_meta("window_stagger"))
	_aim_action(s.game_rect().position+w.luna_screen(),KEY_Z)
	await frames(3)
	assert(w._target=="PLAYER_CURSOR")
	assert(w.commit_target("PLAYER_CURSOR",{"WINDOW_LIMIT":false}))
	await frames(8)
	assert(s.desktop_unlocked())
	# Slow 40px drag over 0.75 seconds is not a knock-down.
	var p:Vector2=s.title_bar.position+Vector2(220,15)
	mouse(p,1)
	for i in 45:
		mouse(p-Vector2(40,0)*float(i+1)/45.)
		await frames(1)
	mouse(p-Vector2(40,0),2)
	await frames(20)
	print("SLOW ",actor.get_meta("window_stagger",0.)," ",fox.get_meta("window_stagger",0.)," balance ",fox.get_meta("window_balance",0.))
	assert(not actor.has_meta("window_stagger") and not fox.has_meta("window_stagger") and not turtle.has_meta("window_stagger"))
	stable(actor,Vector2(650,506))
	stable(fox,Vector2(515,475))
	stable(turtle,Vector2(470,535))
	await frames(10)
	var hp:int=fox.get_parameter("health")
	var luna_hp:int=actor.get_parameter("health")
	var lamp_before:Vector2=lamp.position
	await snap("01-before")
	# Abrupt back-and-forth motion of the *actual* title bar, not a call
	# directly to the impulse method. Both bodies should react repeatedly.
	p=s.title_bar.position+Vector2(220,15)
	mouse(p,1)
	await frames(2)
	var max_fox:=0.0
	var max_luna:=0.0
	var max_lean:=0.0
	var fox_poses:Dictionary={}
	var turtle_poses:Dictionary={}
	var luna_poses:Dictionary={}
	var max_turtle:=0.0
	var turtle_lean:=0.0
	var stunned_ticks:=0
	var second_jolt:=false
	for rep in 5:
		for direction:float in [-1.0,1.0]:
			for i in 4:
				var frac:float=float(i+1)/4.
				var a:float=0.0 if rep==0 and direction<0.0 else -direction*72.0
				mouse(p+Vector2(lerpf(a,direction*72.0,frac),0))
				await frames(1)
				max_fox=maxf(max_fox,fox._impulse_velocity.length())
				max_luna=maxf(max_luna,actor._impulse_velocity.length())
				max_lean=maxf(max_lean,absf(w._fox_cel.rotation))
				if Fall.active(fox): fox_poses[Fall.frame(fox)]=true
				if Fall.active(turtle): turtle_poses[Fall.frame(turtle)]=true
				if Fall.active(actor): luna_poses[Fall.frame(actor)]=true
				max_turtle=maxf(max_turtle,turtle._impulse_velocity.length())
				turtle_lean=maxf(turtle_lean,absf(w._turtle_cel.rotation))
				if actor.has_meta("window_stagger"):
					stunned_ticks+=1
					if rep>0 and fox._impulse_velocity.length()>60.0: second_jolt=true
		if rep==1: await snap("02-shaken")
	mouse(p+Vector2(72,0),2)
	await frames(12)
	await snap("03-fall")
	print("SHAKE speed fox/luna ",max_fox,", ",max_luna," lean ",max_lean," stunned ",stunned_ticks," second ",second_jolt)
	assert(max_fox>100 and max_luna>75 and fox_poses.has(2) and luna_poses.has(2) and max_lean<.5 and stunned_ticks>10 and second_jolt)
	print("TURTLE ",max_turtle," lean ",turtle_lean)
	assert(max_turtle>45 and turtle_poses.has(2) and turtle_lean<.5)
	assert(lamp.position.distance_to(lamp_before)<.05 and fox.get_parameter("health")==hp and actor.get_parameter("health")==luna_hp)
	await frames(115)
	assert(not actor.has_meta("window_stagger") and not fox.has_meta("window_stagger") and not turtle.has_meta("window_stagger"))
	assert(absf(w.moon.rotation)<.001 and absf(w._fox_cel.rotation)<.001)
	assert(actor._impulse_velocity.length()<2.0 and fox._impulse_velocity.length()<2.0)
	await snap("04-recovered")
	# Vertical shocks also work. A stowed creature must not be dragged
	# through the world or fall over inside an inventory.
	stable(actor,Vector2(650,506))
	stable(turtle,Vector2(470,535))
	fox.set_stowed(true)
	var stowed_at:Vector2=fox.position
	p=s.title_bar.position+Vector2(220,15)
	mouse(p,1)
	await frames(2)
	for i in 3:
		mouse(p+Vector2(0,-34))
		await frames(3)
		mouse(p+Vector2(0,64))
		await frames(3)
	mouse(p+Vector2(0,64),2)
	await frames(5)
	assert(actor.has_meta("window_stagger") and turtle.has_meta("window_stagger"))
	assert(fox.position==stowed_at and not fox.has_meta("window_stagger"))
	fox.set_stowed(false)
	await frames(115)
	# Minimize, restore, fullscreen: presentation changes cause no false jolt.
	s.minimize_window()
	await frames(14)
	assert(paused and s.minimized)
	s.restore_window()
	await frames(14)
	assert(not paused and not s.minimized)
	assert(s.set_display_mode("FULLSCREEN"))
	await frames(14)
	assert(not actor.has_meta("window_stagger"))
	assert(s.set_display_mode("WINDOWED"))
	await frames(10)
	assert(not actor.has_meta("window_stagger") and not paused)
	# Emergency Home while Luna is outside a minimized window must resume.
	var anchor:Vector2=actor.position
	s._begin_outside(Vector2(90,580),anchor)
	s.minimize_window(true)
	assert(s.outside and s.minimized and paused)
	var expected:Vector2=s.safe_return_anchor()
	assert(expected.is_finite())
	key(KEY_HOME)
	await frames(6)
	assert(not s.outside and not s.minimized and not paused and w.actor==actor)
	assert(actor.position.distance_to(expected)<4.0)
	for f in [save_path,save_path+".bak",cfg]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS window inertia & recovery")
	quit()

func _aim_action(point:Vector2,code:Key)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.physical_keycode=code
		key.pressed=down
		root.push_input(key,true)
