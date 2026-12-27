extends "res://tests/test_meadows_authored_props.gd"
## Short continuous native take of ordinary environment bodies and light
## from authored data, not a separately drawn scene or simulated screenshot.
func _test():
	hz=30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=PropsFixture
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,ID))
	assert(Travel._place(w,w.actor,Vector2(5160,530),0.,ID))
	w.cam.position_smoothing_enabled=false
	await frames(.4)
	assert(w.world_clock.set_time_of_day(23*60.))
	w.daylight.present()
	await frames(.6)
	check_lamps()
	assert(lit(LampA) and not lit(LampB) and lit(LampC))
	print("CLIP_BEGIN props_night ",Engine.get_process_frames())
	await frames(.65)
	await near(LampA)
	assert(w.hud.activate_tool("scanner"))
	var target:Vector2=screen(LampA)
	mouse(target,true);mouse(target,false)
	assert(w.utility_artifacts._scanner_open)
	await frames(.25)
	var panel=w.utility_artifacts.scanner_panel
	await gui_drag(panel._entries[0].button.get_global_rect().get_center(),panel._bank_rows.get_child(0).get_global_rect().get_center())
	await frames(.35)
	key(KEY_ESCAPE)
	await frames(.65)
	assert(not lit(LampA) and not lit(LampB) and lit(LampC))
	# Existing authored OFF token becomes enabled. This doesn't change
	# the other lamp or mint a new instance.
	var mods:Dictionary=body(LampB).record.get_component("ABILITY_SET")
	var key_id:String=mods.instances.keys()[0]
	mods.instances[key_id].enabled=true
	assert(body(LampB).record.set_component("ABILITY_SET",mods))
	await frames(.9)
	assert(lit(LampB) and not lit(LampA))
	print("CLIP_END props_night ",Engine.get_process_frames())
	print("PASS authored light visual: actual independent source, scanner extraction, second emitter")
	current_scene.queue_free()
	await process_frame
	quit()
