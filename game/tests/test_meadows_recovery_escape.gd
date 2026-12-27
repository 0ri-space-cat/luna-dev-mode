extends "res://tests/test_meadows_script_recovery.gd"
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Void=preload("res://scripts/meadows/meadow_black_void.gd")

func press(w:Node,code:Key,down:bool,echo:=false):
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	e.echo=echo
	root.push_input(e,true)

func place(w:Node,at:Vector2):
	w.actor.position=at
	w.actor.motion.reset_on_surface(at,0.)
	w.actor.velocity=Vector2.ZERO
	w.actor._impulse_velocity=Vector2.ZERO
	w.actor._sync_projection()
	w.reset_player_travel_trace()
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()

func provoke(w:Node):
	var book=w.notebook
	# Actual installed timer rules, no synthetic incident call.
	for entry in book.installed.values():
		for row in book._rows(entry):
			row.enabled=true
			row.elapsed=29.999
	for i in fps:
		await physics_frame
		if w.script_recovery.active:break
	assert(w.script_recovery.active and w.pause_world.mode=="recovery")

func escape(w:Node,code:Key):
	var r=w.script_recovery
	var origin:Vector2=w.actor.position
	for i in 2:
		press(w,code,true)
		press(w,code,true,true)
		press(w,code,false)
	await frames(.15)
	assert(r.active and not w.pause_world.freed and w.actor.position==origin)
	press(w,code,true)
	assert(w.pause_world.freed)
	for i in fps*4:
		await physics_frame
		if w.black_void.active:break
	print("exit ",w.actor.position," z ",w.actor.motion.elevation," freed ",w.pause_world.freed," void ",w.black_void.active)
	assert(w.black_void.active and w.actor.location_id==Void.ID and not r.busy())
	assert(r.history.back().escaped==true and w.pause_world.mode.is_empty())
	press(w,code,false)
	assert(not w.save_meadow_profile())
	assert(w.route.title_for(Void.ID).mode=="NONE") # never a public route
	assert(w.location_title_for(Void.ID).caption=="???")
	assert(not w.black_void.can_return())
	press(w,KEY_E,true)
	press(w,KEY_E,false)
	assert(w.black_void.active) # no global E/Home shortcut
	press(w,KEY_HOME,true)
	press(w,KEY_HOME,false)
	assert(w.black_void.active)
	# Pausing a zero-gravity visit must freeze the same body, not continue
	# drifting while the ordinary pause menu is open.
	var still:Vector2=w.actor.position
	press(w,KEY_ESCAPE,true)
	press(w,KEY_ESCAPE,false)
	assert(paused and w._pause_menu.visible)
	await frames(.3)
	assert(w.actor.position==still)
	w._resume_meadows()
	assert(not paused and w.black_void.active)
	# Even a giant traveler cannot fall through the graybox's far edge.
	# Return remains reachable from the far side, not just the spawn.
	if code==KEY_A:
		press(w,KEY_A,true)
		await frames(4.5)
		press(w,KEY_A,false)
		assert(w.black_void.active and Void.SPACE.has_point(w.actor.position) and not w.black_void.can_return())
		assert(w.actor.position.x<Void.LAND.x-250.)
	# Drift through the real pocket to the physical recovery support.
	press(w,KEY_D,true)
	for i in fps*12:
		await physics_frame
		if w.black_void.can_return():break
	assert(w.black_void.can_return(),str(w.actor.position))
	press(w,KEY_D,false)
	press(w,KEY_SPACE,true)
	await frames(.1)
	press(w,KEY_SPACE,false)
	assert(w.black_void.can_return())
	press(w,KEY_E,true)
	press(w,KEY_E,false)
	assert(not w.black_void.active and w.actor.position.distance_to(origin)<1.)
	assert(w.layer.process_mode!=Node.PROCESS_MODE_DISABLED and not w.script_recovery.busy())

func _test():
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var path:="user://overload_escape_%d_%d_%d.json"%[fps,root.size.x,OS.get_process_id()]
	var host=Session.instantiate()
	host.profile_path=path
	host.display_path=path+".cfg"
	Prefs.write_mode("FULLSCREEN",host.display_path)
	root.add_child(host)
	current_scene=host
	await frames(.3)
	var w=host.world
	var a=w.actor
	place(w,Vector2(590,444))
	assert(w.utility_artifacts.summons.spawn_plain("fox",8,{})==8)
	for id in w.entities.list_ids():
		var body=w.entities.get_entity(id)
		if body.record.category=="fox":
			body.set_parameter("ai_enabled",false)
			body.set_parameter("behavior_mode","IDLE")
	assert(w.hud.activate_tool("laptop"))
	for i in 3:await add_program(w,i)
	var ids:Array=w.entities.list_ids()
	var bag:Array=w.backpack.items.duplicate()
	var original_gravity:float=a.gravity_scale
	var collisions:Array=a.get_collision_exceptions()
	# Resist but fail to reach the edge; the ten-second recovery returns
	# to the actual pre-breakout checkpoint, no secret visit.
	place(w,Vector2(420,430))
	var origin:Vector2=a.position
	await provoke(w)
	for i in 2:
		press(w,KEY_A,true)
		press(w,KEY_A,false)
	press(w,KEY_A,true)
	await frames(.25)
	assert(w.pause_world.freed and a.position!=origin)
	press(w,KEY_A,false)
	await frames(10.1)
	assert(not w.black_void.active and not w.script_recovery.busy() and a.position.distance_to(origin)<1.)
	assert(not w.script_recovery.history.back().has("escaped"))
	# Meadow real outline: unbound exterior, not the viewport boundary.
	place(w,Vector2(200,500))
	var largest:float=a.record.registry.get_spec("player","size").max
	assert(a.set_parameter("size",largest))
	await frames(.1)
	await provoke(w)
	await escape(w,KEY_A)
	assert(a.body_size==largest and a.location_id==w.LevelID and a.get_collision_exceptions()==collisions)
	assert(a.set_parameter("size",1.0))
	await frames(.1)
	assert(w.entities.list_ids()==ids and w.backpack.items==bag and a.gravity_scale==original_gravity)
	# The already connected lake has an independently authored outer wall.
	place(w,Lake.MEADOW_GATE-Vector2(45,0))
	press(w,KEY_E,true)
	press(w,KEY_E,false)
	await frames(.25)
	assert(a.location_id==Lake.ID)
	# Going into the actual lake water is not exiting the loaded region.
	place(w,Vector2(2400,515))
	var water_origin:Vector2=a.position
	await provoke(w)
	for i in 2:
		press(w,KEY_W,true)
		press(w,KEY_W,false)
	press(w,KEY_W,true)
	await frames(.6)
	assert(w.pause_world.freed and not w.black_void.active and w.spatial.contains(a.position))
	press(w,KEY_W,false)
	await frames(10.1)
	assert(not w.script_recovery.busy() and not w.black_void.active and a.position.distance_to(water_origin)<1.)
	assert(not w.script_recovery.history.back().has("escaped"))
	place(w,Vector2(2400,690))
	await provoke(w)
	await escape(w,KEY_S)
	assert(a.location_id==Lake.ID and a.get_collision_exceptions()==collisions)
	assert(w.entities.list_ids()==ids and w.backpack.items==bag and a.gravity_scale==original_gravity)
	assert(w.script_recovery.serial==4 and w.script_recovery.history[1].escaped and w.script_recovery.history[3].escaped)
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	assert(saved.script_recovery.history[3].escaped==true and Profile.valid_envelope(saved))
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(saved) and restored.actor.location_id==Lake.ID)
	assert(restored.script_recovery.snapshot()==saved.script_recovery)
	restored.queue_free()
	host.queue_free()
	await process_frame
	print("MEADOWS RECOVERY ESCAPE OK: actual pause resistance, two physical contours, drift and safe return, saved history")
	quit(0)
