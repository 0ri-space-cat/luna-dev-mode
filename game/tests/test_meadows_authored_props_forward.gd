extends "res://tests/test_meadows_authored_props.gd"

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=PropsFixture
	host.profile_path="user://authored_props_forward_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,ID))
	var original_a:=token(LampA)
	var original_b:=token(LampB)
	var original_c:=token(LampC)
	var prop_spots:Dictionary={}
	for id:String in [Stone,Log,Bench,Bush,"LEVEL_PROP_STONE_C","LEVEL_PROP_BENCH_C",LampA,LampB,LampC]:
		prop_spots[id]={"point":body(id).position,"form":Props.form(body(id)),"location":body(id).location_id}
	var n:int=w.entities.count_live()
	assert(w.world_clock.set_pace_scale(4.))
	await frames(.4)
	assert(w.hud.activate_tool("time-button"))
	var clock=w.utility_artifacts.time_forward
	w.utility_artifacts.time_direction="FORWARD"
	var start_minute:float=w.world_clock.minute_of_day()
	key(KEY_E)
	assert(clock.active() and not w.player_is_present())
	for i in 4000:
		await physics_frame
		if not clock.active():break
	assert(not clock.active() and clock.last_result=="COMPLETED",clock.last_result)
	assert(w.player_is_present() and w.entities.count_live()==n and w.world_clock.minute_of_day()-start_minute>=59.)
	check_lamps()
	assert(lit(LampA) and not lit(LampB) and lit(LampC) and token(LampA)==original_a and token(LampB)==original_b and token(LampC)==original_c)
	for id:String in prop_spots:
		var b:=body(id)
		var prior:Dictionary=prop_spots[id]
		assert(Props.form(b)==prior.form and b.location_id==prior.location )
	# The common history contains the pre-departure state, independently
	# of the authored props. Actual rewind and save restore are exercised
	# by test_meadows_authored_props; an ordinary forward end may be airborne.
	assert(not w.world_history.selection().is_empty())
	print("PASS F6 authored props FORWARD: full genuine hour, stable world residents and independent light tokens")
	current_scene.queue_free()
	await process_frame
	quit()
