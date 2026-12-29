extends SceneTree
# Baseline and revision use the actual Session input path.
const Motion=preload("res://scripts/skeleton/elevation_motion_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap(code:Key):
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=true
	w.get_viewport().push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	w.get_viewport().push_input(event,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func check_contact_solver():
	var floor:Array[Dictionary]=[{"bounds":Rect2(0,0,100,100),"height":0.}]
	var p:=Vector2(50,50)
	var m:=Motion.new()
	m.reset_on_surface(p,0.)
	m.add_impulse(650.)
	m.quick_jump=true
	# A deliberately non-tick-aligned touchdown preserves the exact
	# old gravity for the remaining part of that same physical step.
	m.step(p,p,.7,-1950.,floor,.4,[],0.,0.,-620.)
	assert(not m.quick_jump and not m.grounded and m.landing_contact.is_finite())
	assert(absf(m.elevation-8.322222)<.001 and absf(m.vertical_speed-239.333333)<.001)
	var snapshot:=m.snapshot()
	assert(not snapshot.has("quick_jump"))
	var malformed:=snapshot.duplicate(true)
	malformed["quick_jump"]="true"
	assert(not m.load_snapshot(malformed,p,floor,-96.))
	assert(m.load_snapshot(snapshot,p,floor,-96.) and not m.quick_jump)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	check_contact_solver()
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://jump_profile_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(12)
	w=host.world
	var actor:Node=w.actor
	var fox:Node=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE"))
	place(actor,Vector2(590,493))
	place(fox,Vector2(730,493))
	await frames(5)
	var peak:=0.
	var apex_tick:=0
	var landed_tick:=0
	tap(KEY_SPACE)
	for i in range(1,3*hz):
		await physics_frame
		var height:float=actor.motion.elevation
		if height>peak:peak=height;apex_tick=i
		if actor.motion.grounded and peak>0.:
			landed_tick=i
			break
	assert(peak>105. and peak<112. and float(landed_tick-1)/hz>=.63 and float(landed_tick-1)/hz<=.72)
	assert(not actor.motion.quick_jump and actor.gravity_scale==1.)
	print("LUNA ACTUAL JUMP hz=%d peak=%.3f apex=%.3f landing=%.3f velocity=%.3f gravity=%.3f"%[hz,peak,float(apex_tick-1)/hz,float(landed_tick-1)/hz,actor.motion.vertical_speed,actor.gravity_scale])
	# A non-Luna body has the old impulse and no quick phase.
	fox.jump()
	assert(not fox.motion.quick_jump and fox.motion.vertical_speed>0. and fox.motion.vertical_speed<320.)
	await frames(hz+2)
	# Real scene profile taken midair restores the exact active arc.
	tap(KEY_SPACE)
	await frames(roundi(.18*hz))
	assert(actor.motion.quick_jump and not actor.motion.grounded)
	var saved:Dictionary=Profile.make(w)
	var old_height:float=actor.motion.elevation
	var old_speed:float=actor.motion.vertical_speed
	assert(not saved.is_empty())
	await frames(hz)
	assert(w.restore_meadow_profile(saved))
	actor=w.actor
	assert(actor.motion.quick_jump and is_equal_approx(actor.motion.elevation,old_height) and is_equal_approx(actor.motion.vertical_speed,old_speed))
	var corrupt:=saved.duplicate(true)
	var row:Dictionary=corrupt.world.entities.filter(func(value):return value.id==actor.entity_id)[0]
	row.motion.quick_jump="true"
	assert(not w.restore_meadow_profile(corrupt) and w.actor==actor)
	corrupt=saved.duplicate(true)
	row=corrupt.world.entities.filter(func(value):return value.id==w._fox.entity_id)[0]
	row.motion.grounded=false
	row.motion.elevation=3.
	row.motion.vertical_speed=1.
	row.motion.quick_jump=true
	assert(not w.restore_meadow_profile(corrupt) and w.actor==actor)
	# Legacy records of an airborne body (without the opt-in phase)
	# continue ordinary legacy gravity instead of guessing at history.
	var legacy:=saved.duplicate(true)
	row=legacy.world.entities.filter(func(value):return value.id==actor.entity_id)[0]
	row.motion.erase("quick_jump")
	assert(w.restore_meadow_profile(legacy))
	actor=w.actor
	assert(not actor.motion.quick_jump and not actor.motion.grounded)
	assert(w.restore_meadow_profile(saved))
	actor=w.actor
	await frames(hz)
	assert(actor.motion.grounded and not actor.motion.quick_jump)
	# Actual hacked gravity stays a multiplier; a higher value shortens
	# the arc and zero gravity preserves upward velocity.
	assert(actor.set_parameter("gravity_scale",2.0))
	tap(KEY_SPACE)
	peak=0.
	for i in hz:
		await physics_frame
		peak=maxf(peak,actor.motion.elevation)
		if actor.motion.grounded and peak>0.:break
	assert(peak>50. and peak<56. and actor.motion.grounded)
	assert(actor.set_parameter("gravity_scale",0.0))
	tap(KEY_SPACE)
	await frames(roundi(.12*hz))
	assert(actor.motion.quick_jump and actor.motion.vertical_speed>640.)
	place(actor,Vector2(590,493))
	assert(not actor.motion.quick_jump and actor.set_parameter("gravity_scale",1.0))
	# The fast ascent does not tunnel through a real solid underside.
	var ceiling:Dictionary={"bounds":Rect2(550,450,80,85),"bottom":actor.body_height()+40.,"height":actor.body_height()+52.,"layer":2}
	w._solid_slabs.append(ceiling)
	w._walls.append(ceiling)
	var solid:Node=w._build_wall(ceiling,null,false)
	tap(KEY_SPACE)
	peak=0.
	for i in hz:
		await physics_frame
		peak=maxf(peak,actor.motion.elevation)
		if actor.motion.grounded and peak>0.:break
	assert(peak>38. and peak<=40.01 and actor.motion.grounded and not actor.motion.quick_jump,str(peak))
	w._solid_slabs.erase(ceiling)
	w._walls.erase(ceiling)
	solid.queue_free()
	await frames(2)
	# Real in-game bounciness: the first voluntary jump ends on contact;
	# the rebound is an ordinary physical bounce, not a second quick one.
	assert(actor.set_parameter("bounciness",.4))
	tap(KEY_SPACE)
	var rebound_tick:=false
	for i in hz:
		await physics_frame
		if not actor.motion.quick_jump and actor.motion.vertical_speed>0.:
			rebound_tick=true
			break
	assert(rebound_tick and actor.motion.vertical_speed>230. and actor.motion.vertical_speed<=260.01)
	var speed_before:float=actor.motion.vertical_speed
	await physics_frame
	assert(absf(actor.motion.vertical_speed-speed_before+620./hz)<.1)
	place(actor,Vector2(590,493))
	assert(actor.set_parameter("bounciness",0.))
	# Ordinary compass acts on the same real voluntary trajectory. E
	# cycles actual equipped tool, then it can be changed even in air.
	assert(w.hud.activate_tool("compass"))
	tap(KEY_E)
	await frames(3)
	assert(actor.world_gravity_multiplier==.5)
	tap(KEY_SPACE)
	await frames(roundi(.1*hz))
	assert(actor.motion.quick_jump and actor.motion.vertical_speed>500.)
	tap(KEY_E)
	await frames(3)
	assert(actor.world_gravity_multiplier==.25)
	place(actor,Vector2(590,493))
	w.utility_artifacts.gravity_index=5
	await frames(3)
	assert(actor.world_gravity_multiplier==5. and actor.has_meta(&"knockdown_age"))
	tap(KEY_SPACE)
	await frames(3)
	assert(actor.motion.grounded and not actor.motion.quick_jump)
	print("PASS Luna ordinary quick jump: actual Space, unchanged fauna, full saved midair state, gravity 2x and zero, slab and rebound ",hz," ",root.size)
	quit()
