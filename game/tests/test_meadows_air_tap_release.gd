extends SceneTree
# Real modifier + mouse/keyboard events in the live Meadows session. A
# quick airborne tap must leave the wand before the actual landing.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	w.get_viewport().push_input(e,true)
func mouse(p:Vector2,down:bool,cancel:=false):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	e.canceled=cancel
	w.get_viewport().push_input(e,true)
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	w.get_viewport().push_input(e,true)
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b._sync_projection()
func open_session():
	host=Session.instantiate()
	host.profile_path="user://air_tap_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(w.hud.activate_tool("wand") and w.magic.select(0))
	assert(w._fox.set_parameter("behavior_mode","IDLE"))
	place(w.actor,Vector2(590,440))
	place(w._fox,Vector2(850,440))
	await frames(3)
func retire():
	host.queue_free()
	await process_frame
	await process_frame
func jump_at(seconds:float):
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	await frames(roundi(seconds*hz))
	assert(not w.actor.motion.grounded)
func tap_case(seconds:float,source:int,modifier_release:=false):
	await open_session()
	await jump_at(seconds)
	var p:Vector2=w.luna_screen()+Vector2(200,-40)
	aim(p)
	key(KEY_SHIFT,true)
	if source==1:mouse(p,true)
	else:key(KEY_Q,true)
	assert(w._magic_source==source and w.fire.clock>=0.0)
	var release_elev:float=w.actor.motion.elevation
	var before:float=w.mana
	if modifier_release:key(KEY_SHIFT,false)
	elif source==1:mouse(p,false)
	else:key(KEY_Q,false)
	assert(w.fire.releases==1 and is_instance_valid(w.fire.shot) and not w.actor.motion.grounded,"short tap must emit actual projectile immediately while airborne")
	assert(w.mana<before and w.magic.cooldowns[0]>0.0)
	if modifier_release:
		if source==1:mouse(p,false)
		else:key(KEY_Q,false)
	else:key(KEY_SHIFT,false)
	await frames(roundi(.68*hz))
	assert(w.fire.releases==1,"one physical gesture cannot emit twice")
	print("AIR TAP source ",source," elapsed ",seconds," release elevation ",release_elev," modifier release ",modifier_release)
	await retire()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	await tap_case(.17,1)
	await tap_case(.33,2)
	await tap_case(.50,1,true)
	await tap_case(.50,1)
	# Ground rhythm remains unchanged, and a deliberate hold still becomes
	# one real, paid channel rather than an early free short projectile.
	await open_session()
	var p:Vector2=w.luna_screen()+Vector2(200,-40)
	aim(p)
	key(KEY_SHIFT,true)
	mouse(p,true)
	mouse(p,false)
	key(KEY_SHIFT,false)
	assert(w.fire.releases==0)
	await frames(roundi(.1*hz))
	assert(w.fire.releases==0)
	await frames(roundi(.20*hz))
	assert(w.fire.releases==1)
	await retire()
	await open_session()
	await jump_at(.15)
	p=w.luna_screen()+Vector2(200,-40)
	aim(p)
	key(KEY_SHIFT,true)
	mouse(p,true)
	await frames(ceili(.19*hz))
	assert(w.fire.channel_active() and w.fire.releases==1 and not is_instance_valid(w.fire.shot))
	mouse(p,false)
	key(KEY_SHIFT,false)
	assert(not w.fire.channel_active() and w.fire.releases==1)
	await retire()
	await open_session()
	await jump_at(.33)
	p=w.luna_screen()+Vector2(200,-40)
	aim(p)
	key(KEY_SHIFT,true)
	mouse(p,true)
	mouse(p,false,true)
	key(KEY_SHIFT,false)
	await frames(roundi(.40*hz))
	assert(w.fire.releases==0 and w.fire.clock<0.,"canceled physical release must not cast")
	await retire()
	print("PASS intentional airborne taps, ground timing, hold and canceled input ",hz," ",root.size)
	quit()
