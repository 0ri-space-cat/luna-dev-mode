extends SceneTree
# Test through the same actual game viewport, not a visual-only spell fixture.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const ElementRay=preload("res://scripts/meadows/meadow_element_module.gd")
const Portion=preload("res://scripts/skeleton/flask_portion_2d.gd")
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
func aim(p:Vector2,held:=false):
	var event:=InputEventMouseMotion.new()
	event.position=p
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	w.get_viewport().push_input(event,true)
func button(p:Vector2,down:bool,which:=MOUSE_BUTTON_LEFT):
	var event:=InputEventMouseButton.new()
	event.button_index=which
	event.position=p
	event.pressed=down
	w.get_viewport().push_input(event,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func open_session():
	host=Session.instantiate()
	host.profile_path="user://magic_edges_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(w._fox.set_parameter("behavior_mode","IDLE"))
	place(w.actor,Vector2(590,493))
	place(w._fox,Vector2(710,493))
	await frames(3)
func close_session():
	host.queue_free()
	await process_frame
	await process_frame
func wall(height:float):
	var barrier:Dictionary={"bounds":Rect2(650,435,1,115),"height":height,"layer":1}
	w._walls.append(barrier)
	w._build_wall(barrier)
	if not w.actor.walls.has(barrier):w.actor.walls.append(barrier)
	if not w._fox.walls.has(barrier):w._fox.walls.append(barrier)

func wind_trial(airborne:bool,held:bool,block:float)->float:
	await open_session()
	if block>0:wall(block)
	assert(w.magic.select(3))
	var fox:Node=w._fox
	var origin:Vector2=fox.position
	if airborne:
		tap(KEY_SPACE)
		await frames(ceili(.19*hz))
		assert(not w.actor.motion.grounded and w.actor.motion.elevation>35.0,str(w.actor.motion.elevation))
	# Aim at actual ground fox and keep the real sprite height registered.
	var p:Vector2=w._hack_pick_rect(fox).get_center()
	aim(p)
	key(KEY_SHIFT,true)
	button(p,true)
	if held:
		await frames(ceili(.39*hz))
		assert(w.fire.channel_active())
		if block>=12.0:assert(w.fire.channel_fx.contact.x<=650.1,"the visible wind front is clipped too")
	else:
		button(p,false)
		key(KEY_SHIFT,false)
		await frames(ceili(.39*hz))
		assert(w.fire.terminal==&"gust")
	if held:
		button(p,false)
		key(KEY_SHIFT,false)
	await frames(ceili(.28*hz))
	var distance:float=fox.position.x-origin.x
	var label:=[airborne,held,block,distance]
	print("wind case ",label)
	await close_session()
	return distance

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	assert(await wind_trial(false,true,12.0)<.1,"held floor gust crossed a 12-unit wall")
	assert(await wind_trial(false,true,8.0)>2.0,"held floor gust failed with a low 8-unit wall")
	assert(await wind_trial(true,false,0.0)>2.0,"airborne short wind must reach the ground")
	assert(await wind_trial(true,true,0.0)>2.0,"airborne held wind must reach the ground")
	assert(absf(await wind_trial(true,true,170.0))<.1,"airborne gust crossed a high wall")
	await open_session()
	# A descending ray can hit the far upper edge of a real cylindrical
	# body even when the height at its planar center is above the body.
	var body:Node=w._fox
	var center:Vector2=body.position
	var radius:float=body.foot_radius()+2.5
	var top:float=body.motion.elevation+body.body_height()
	var edge_in:=Vector3(center.x-radius*2.,center.y,top+radius*2.5)
	var edge_out:=Vector3(center.x+radius*2.,center.y,top-radius*1.5)
	var fraction:float=ElementRay.body_contact_fraction(body,edge_in,edge_out)
	assert(is_finite(fraction) and fraction>.5 and fraction<.75)
	assert(not is_finite(Portion.body_contact_distance(body,edge_in,edge_out)),"baseline center sample missed this real edge")
	assert(is_equal_approx(edge_in.lerp(edge_out,fraction).z,top))
	var vertical_a:=Vector3(center.x,center.y,top+30.)
	var vertical_b:=Vector3(center.x,center.y,body.motion.elevation-10.)
	assert(is_equal_approx(vertical_a.lerp(vertical_b,ElementRay.body_contact_fraction(body,vertical_a,vertical_b)).z,top))
	# Holding at only enough mana for a short cast still produces one shot,
	# rather than silently consuming everything to enter an empty channel.
	assert(w.magic.select(0))
	w.mana=10.05
	var p:Vector2=w._hack_pick_rect(w._fox).get_center()
	aim(p)
	key(KEY_SHIFT,true)
	key(KEY_Q,true)
	await frames(ceili(.42*hz))
	assert(w.fire.releases==1 and not w.fire.channel_active(),str([w.fire.releases,w.mana]))
	key(KEY_Q,false)
	key(KEY_SHIFT,false)
	await frames(hz*2)
	w.mana=100.
	var saved:Dictionary=Profile.make(w)
	assert(not saved.is_empty())
	var old_cooldown:float=w.magic.cooldowns[0]
	p=w._hack_pick_rect(w._fox).get_center()
	aim(p)
	key(KEY_SHIFT,true)
	button(p,true)
	await frames(ceili(.36*hz))
	assert(w.fire.channel_active())
	var endpoint:Vector2=w.fire.channel_fx.contact
	var last:Vector2=w._magic_hold_pointer
	# UI cannot redirect a held ray to an arbitrary world coordinate.
	aim(w.hud.tool_center(),true)
	await frames(3)
	assert(w._magic_hold_pointer==last and w.fire.channel_active(),str([last,w._magic_hold_pointer]))
	assert(w._history_checkpoint().is_empty() and not w.save_meadow_profile(),"channel must block transient snapshot")
	assert(not w.restore_meadow_profile({}) and w.fire.channel_active(),"rejected load must not cancel")
	# Loading a valid old save cancels the unsaved hold without charging
	# the restored wand a cooldown or relaunching on the new actor.
	assert(w.restore_meadow_profile(saved))
	assert(not w.fire.channel_active() and w._magic_source==0 and not w._magic_shift and not w.fire.channel_fx.drawable)
	assert(is_equal_approx(w.magic.cooldowns[0],old_cooldown) and is_equal_approx(w.mana,100.))
	button(p,false)
	key(KEY_SHIFT,false)
	await frames(3)
	# Comic swat windup/recovery is also a transaction, never a partial save.
	place(w.actor,Vector2(590,493))
	place(w._fox,Vector2(632,493))
	await frames(3)
	p=w._hack_pick_rect(w._fox).get_center()
	button(p,true,MOUSE_BUTTON_RIGHT)
	button(p,false,MOUSE_BUTTON_RIGHT)
	assert(w.comic_nudge.busy() and not w._profile_quiet() and w._history_checkpoint().is_empty() and not w.save_meadow_profile())
	assert(w.restore_meadow_profile(saved) and not w.comic_nudge.busy())
	print("PASS magic channel edges: floor and airborne wind, thin wall occlusion, limited mana, HUD aiming, save/restore ",hz)
	quit()
