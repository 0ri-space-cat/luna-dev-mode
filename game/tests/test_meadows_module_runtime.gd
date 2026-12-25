extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const Fall=preload("res://scripts/meadows/meadow_knockdown.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var w:Node
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(b:Node,p:Vector2,h:=0.0,speed:=0.0):
	b.position=p
	b.motion.reset_on_surface(p,0.0)
	b.motion.elevation=h
	b.motion.vertical_speed=speed
	b.motion.grounded=h==0.0 and speed==0.0
	b.motion.landing_contact=Vector3.INF
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b.direction=Vector2.ZERO
	b._sync_projection()
func capture(name:String):
	var dir:=OS.get_environment("MEADOWS_MODULE_PROOF")
	if dir.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dir.path_join(name+".png"))==OK)
	# Let a native capture show the real motion, not just its assertion frame.
	await frames(24)
func token_row(id:String)->Dictionary:return {"ability_id":id,"enabled":true,"protected":false}
func _test():
	var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	w=Entry.instantiate()
	w.qa_turtle_enabled=true
	w.profile_path="user://module_runtime_%d.json"%OS.get_process_id()
	root.add_child(w)
	await frames(5)
	var fox=w._fox
	var turtle=w._turtle
	var actor=w.actor
	var bank=w.utility_artifacts.module_bank
	var stamp=w.utility_artifacts.reality_stamp
	var holder:String=actor.entity_id
	fox.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("behavior_mode","IDLE")
	w.set_test_input(Vector2.ZERO)
	# Test-only donor; the natural species will receive the same tokens in
	# their authored level. No unapproved native abilities added to Meadows.
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"TEST_DESCENT":token_row("SLOW_FALL"),"TEST_STOMP":token_row("STOMP"),"TEST_BOUNCE":token_row("BOUNCY_BACK"),"TEST_PLACEHOLDER":token_row("AFTERIMAGE")}}))
	for token in ["TEST_DESCENT","TEST_STOMP","TEST_BOUNCE"]:
		assert(bank.move_instance(holder,fox.entity_id,token,true))
	assert(not bank.move_instance(holder,fox.entity_id,"TEST_PLACEHOLDER",true))
	assert(not bank.accepts(turtle.entity_id,"AFTERIMAGE"))
	assert(fox.record.set_component("ABILITY_SET",{}))
	# Catalog's exact selected instance transaction produces actual descent.
	var selected:Array[String]=["TEST_DESCENT"]
	var chosen:Dictionary=bank.catalog_selection(holder,selected)
	assert(chosen.size()==1 and bank.catalog_install(holder,turtle.entity_id,chosen))
	assert(turtle.uses_module("SLOW_FALL") and bank.amount(holder,"SLOW_FALL")==0)
	place(actor,Vector2(510,450))
	place(fox,Vector2(620,470),100.0,-80.0)
	place(turtle,Vector2(760,470),100.0,-80.0)
	await frames(roundi(hz*.3))
	assert(turtle.motion.elevation>fox.motion.elevation+12.0 and turtle.motion.vertical_speed>fox.motion.vertical_speed)
	await capture("01-descent")
	# Permanent stomp causes a real landing-triggered fall, not a button
	# that just plays a pose. Creature IDs and bank count are unchanged.
	assert(bank.move_instance(holder,fox.entity_id,"TEST_STOMP",false))
	place(fox,Vector2(620,470),62.0,-155.0)
	place(turtle,Vector2(690,470))
	place(actor,Vector2(470,420))
	var fell:=false
	for i in roundi(hz*.5):
		await physics_frame
		if Fall.active(turtle):
			fell=true
			break
	assert(fell and not Fall.active(actor) and w.module_runtime._rings.size()>0)
	var normal_peak:=0.0
	for i in roundi(hz*.22):
		await physics_frame
		normal_peak=maxf(normal_peak,absf(w.cam.offset.y*w.cam.zoom.y))
	print("STOMP actual camera peak ",normal_peak,"px")
	assert(normal_peak>=10.0,"Stomp must visibly shake the real game camera.")
	await capture("02-stomp")
	Fall.clear(turtle)
	# A neutral upward physical rebound from a transferred back property.
	assert(bank.move_instance(holder,turtle.entity_id,"TEST_BOUNCE",false))
	place(turtle,Vector2(720,470))
	var top:float=w.module_runtime.bounce_top(turtle)
	place(fox,turtle.position,top+45.0,-120.0)
	var bounced:=false
	for i in roundi(hz*.5):
		await physics_frame
		if fox.motion.vertical_speed>100 and not fox.motion.grounded:
			bounced=true
			break
	assert(bounced and fox.motion.elevation>=w.module_runtime.bounce_top(turtle)-2.0 and not Fall.active(turtle))
	await frames(roundi(hz*.12))
	await capture("03-bounce")
	# Extract original stomp token, load the real physical Stamp, apply to
	# Luna through its held gesture, and retain exactly one token on expiry.
	assert(bank.move_instance(holder,fox.entity_id,"TEST_STOMP",true))
	place(actor,Vector2(610,444))
	place(fox,Vector2(710,465))
	place(turtle,Vector2(780,480))
	await frames(4)
	assert(w.hud.activate_tool("stamp") and stamp.load_template("TEST_STOMP"))
	var point:Vector2=w._hack_pick_rect(actor).get_center()
	w._aim_pointer=point
	assert(stamp.start_self_hold(point) and stamp.step_self_hold(stamp.SELF_HOLD+.1))
	assert(actor.uses_module("STOMP") and actor.record.get_component("ABILITY_SET").is_empty() and not stamp.unload_template())
	place(actor,Vector2(610,444),65.0,-150.0)
	var hero_stomp:=false
	for i in roundi(hz*.5):
		await physics_frame
		if Fall.active(fox):
			hero_stomp=true
			break
	assert(hero_stomp)
	var hero_peak:=0.0
	for i in roundi(hz*.25):
		await physics_frame
		hero_peak=maxf(hero_peak,absf(w.cam.offset.y*w.cam.zoom.y))
	assert(hero_peak>=10.0)
	print("SELF STOMP actual camera peak ",hero_peak,"px")
	await capture("04-self-stomp")
	var saved:Dictionary=Profile.make(w)
	assert(Profile.valid_envelope(saved))
	var fresh:=Entry.instantiate()
	fresh.qa_turtle_enabled=true
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(saved))
	assert(fresh.actor.uses_module("STOMP") and fresh._turtle.uses_module("SLOW_FALL") and fresh._turtle.uses_module("BOUNCY_BACK"))
	fresh.queue_free()
	await process_frame
	stamp.tick(91.0)
	assert(not actor.uses_module("STOMP") and stamp.unload_template() and bank.amount(holder,"STOMP")==1)
	print("MEADOWS MODULE RUNTIME OK: real descent, stomp, contact bounce, temporary self stamp + persistence, exact instances ",root.size," @",hz)
	w.queue_free()
	await process_frame
	quit(0)
