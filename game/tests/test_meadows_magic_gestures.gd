extends SceneTree
# Real session, real keyboard and mouse routing, no direct invocation of a spell.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	w.get_viewport().push_input(event,true)
func tap(code:Key):
	key(code,true)
	key(code,false)
func aim(p:Vector2):
	var event:=InputEventMouseMotion.new()
	event.position=p
	w.get_viewport().push_input(event,true)
func button(p:Vector2,down:bool):
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=p
	event.pressed=down
	w.get_viewport().push_input(event,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://magic_gesture_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(12)
	w=host.world
	var actor:Node=w.actor
	var fox:Node=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE"))
	place(actor,Vector2(590,493))
	place(fox,Vector2(674,493))
	w.cam.position_smoothing_enabled=false
	await frames(5)
	var target:Vector2=w._hack_pick_rect(fox).get_center()
	aim(target)
	tap(KEY_Q)
	assert(w.fire.clock<0.,"Q alone cannot cast")
	button(target,true)
	button(target,false)
	assert(w.editor.visible and w._target==fox.entity_id,"ordinary click hacks")
	w.close_target()
	tap(KEY_Z)
	assert(w._run_toggled)
	tap(KEY_Z)
	assert(not w._run_toggled)
	assert(w.magic.select(0))
	var count:int=w.fire.releases
	key(KEY_SHIFT,true)
	await frames(2)
	assert(w._magic_mode() and w.moon._magic_pulse.visible and not w._run_toggled)
	button(target,true)
	button(target,false)
	key(KEY_SHIFT,false)
	await frames(ceili(.8*hz))
	assert(w.fire.releases==count+1 and not w.fire.channel_active(),"short tap releases exactly one projectile")
	await frames(hz)
	# Held flame is a separate finite channel, dealing actual contact.
	w.mana=100.
	place(fox,Vector2(680,493))
	await frames(4)
	target=w._hack_pick_rect(fox).get_center()
	aim(target)
	count=w.fire.releases
	key(KEY_SHIFT,true)
	button(target,true)
	await frames(ceili(.50*hz))
	assert(w.fire.channel_active() and w.fire.releases==count+1 and not is_instance_valid(w.fire.shot))
	assert(w.fire.channel_fx.drawable and w.mana<96. and w.mana>0.)
	assert(fox.thermal_state.get("mode") in ["burn","heat"],fox.thermal_state)
	var before:float=w.mana
	await frames(hz/2)
	assert(w.mana<before-4.,"channel consumes continuous mana")
	button(target,false)
	assert(not w.fire.channel_active() and not w.fire.channel_fx.drawable)
	key(KEY_SHIFT,false)
	assert(w.magic.cooldowns[0]>0.)
	await frames(hz*2)
	for slot in [1,2,3]:
		assert(w.magic.select(slot))
		w.mana=100.
		place(fox,Vector2(680,493))
		await frames(3)
		target=w._hack_pick_rect(fox).get_center()
		aim(target)
		key(KEY_SHIFT,true)
		key(KEY_Q,true)
		await frames(ceili(.45*hz))
		assert(w.fire.channel_active() and w.fire.channel_fx.element==slot)
		key(KEY_SHIFT,false)
		assert(not w.fire.channel_active())
		key(KEY_Q,false)
		await frames(hz*2)
	# Switch tool while channeling, so no held input survives the context.
	assert(w.magic.select(0))
	w.mana=100.
	aim(target)
	key(KEY_SHIFT,true)
	key(KEY_Q,true)
	await frames(hz/2)
	assert(w.fire.channel_active())
	assert(w.hud.activate_tool("remote"))
	await frames(3)
	assert(not w.fire.channel_active() and w._magic_source==0)
	key(KEY_Q,false)
	key(KEY_SHIFT,false)
	assert(w.hud.activate_tool("wand"))
	await frames(hz*2)
	# Midair aim uses actual elevation (no automatic floor reach extension).
	place(actor,Vector2(590,493))
	await frames(4)
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	await frames(3)
	assert(not actor.motion.grounded)
	target=w.get_viewport().get_canvas_transform()*Vector2(635,493)
	aim(target)
	key(KEY_SHIFT,true)
	button(target,true)
	button(target,false)
	key(KEY_SHIFT,false)
	assert(w.fire.clock>=0. and not w.fire._extended_floor)
	await frames(hz)
	print("PASS magic gesture: ordinary click, run toggle, shift pulse, short/long, elemental channels, release, context interruption, air aim ",hz)
	quit()
