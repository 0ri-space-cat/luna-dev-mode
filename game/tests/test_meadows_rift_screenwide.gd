extends "res://tests/test_meadows_rift_ground.gd"
## Actual affected bodies near the far edge of the viewport, beyond the
## ordinary reach of both the player and floor emitter. No forced mutation.
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_screenwide_%d_%d.json"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	w.rift._rng.seed=92732
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,420))
	await frames(.3)
	w.cam.force_update_scroll()
	var fox:Node=w._fox
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	var far:=Vector2.INF
	for candidate:Vector2 in [Vector2(5540,493),Vector2(5480,550),Vector2(5400,520),Vector2(5450,600),Vector2(4950,560)]:
		if candidate.distance_to(w.actor.position)>w.MEADOW_HACK_REACH+35. and w.get_viewport_rect().grow(-40.).has_point(screen(candidate)) and w.utility_artifacts.portals._arrival_safe(fox,candidate,0.,1.,0.,Region,false):far=candidate;break
	assert(far.is_finite(),"No far support in viewport")
	place(fox,far)
	var far_donut:Node=w.create_meadow_consumable("RIFT_FAR_DONUT","DONUT",far+Vector2(-30,25),0.)
	assert(is_instance_valid(far_donut))
	await frames(.2)
	assert(not w._hack_body_reachable(fox) and w._hack_pick_rect(fox).has_area())
	print("SCREEN RANGE distance=",fox.position.distance_to(w.actor.position)," ordinary=",w.MEADOW_HACK_REACH," SCREEN=",screen(fox.position))
	await dip("wand")
	var fields:Array[String]=["size","mass","speed","gravity_scale","bounciness"]
	var before:Array=fields.map(func(field):return fox.get_parameter(field))
	var hand:Dictionary=w.rift.held_source("wand")
	assert(not hand.is_empty() and w.rift.ground_line(hand,fox.position,fox.motion.elevation))
	var changed:=false
	for i in 5:
		arm("wand",18001+i*19)
		await frames(.15)
		if before!=fields.map(func(field):return fox.get_parameter(field)):
			changed=true
			assert(w.rift._bursts.has(Rift.body_key(fox.entity_id)),"Affected fox uses shared glitch")
			break
		await frames(.55)
	assert(changed,"Held wand cannot mutate visible far fox")
	print("WIDE WAND ACTION FRAME ",Engine.get_process_frames())
	await frames(.6)
	await drop("wand")
	var source:Dictionary=w.rift.ground_source("wand")
	assert(not source.is_empty() and source.point.distance_to(fox.position)>w.MEADOW_HACK_REACH and w.rift.ground_line(source,fox.position,fox.motion.elevation))
	assert(not w.rift.ground_line(source,Vector2(5885,686),0.),"Offscreen target must not be selectable")
	before=fields.map(func(field):return fox.get_parameter(field))
	changed=false
	for i in 6:
		arm("wand",68001+i*29)
		await frames(.15)
		if before!=fields.map(func(field):return fox.get_parameter(field)):
			changed=true
			assert(w.rift._bursts.has(Rift.body_key(fox.entity_id)))
			break
		await frames(.55)
	assert(changed,"Floor wand cannot mutate visible far fox")
	print("WIDE FLOOR WAND FRAME ",Engine.get_process_frames())
	await frames(.7)
	await setup_tool("gravity-gun")
	var origin:Vector2=w.rift.ground_source("gravity-gun").point
	assert(origin.distance_to(far_donut.position)>180.)
	var prior:Vector2=far_donut.position
	arm("gravity-gun",23109)
	await frames(.25)
	assert(far_donut._impulse_velocity.length()>0. or far_donut.position.distance_to(prior)>1.)
	assert(w.rift._bursts.has(Rift.body_key(far_donut.entity_id)),"Affected loose item uses shared glitch")
	print("WIDE GRAVITY FRAME ",Engine.get_process_frames())
	# Screen candidate selection is broad, but never changes normal reach.
	var gsource:Dictionary=w.rift.ground_source("gravity-gun")
	var row:Dictionary={"seed":9472}
	var distances:Array[float]=[]
	for i in 25:distances.append(w.rift._ground_point(row,gsource).distance_to(gsource.point))
	assert(distances.max()>220.)
	await frames(2.)
	assert(w.pause_world.mode.is_empty() and not w.editor.visible)
	print("PASS F6 RIFT SCREENWIDE: held and floor wand, far gravity impulse, same glitch, offscreen exclusion ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
