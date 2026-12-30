extends "res://tests/test_meadows_carry_ride_playfeel.gd"
# Complement fox native test with a real generic turtle saddle, approach
# from both sides while looking away, and natural movement near water.
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
func _test()->void:
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://turtle_ride_playfeel_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3);w=host.world
	w.cam.position_smoothing_enabled=false
	var a:Body=w.actor
	var fox:Body=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	place(fox,Vector2(350,440))
	var turtle:Body=w._spawn_demo_fauna(w.TURTLE_ID,"turtle","Черепашка",[Vector2(650,440),Vector2(650,440)],1.0,1.35)
	w._turtle=turtle;w._turtle_cel=w._add_fauna_visual(turtle,"turtle");w.fire.track_body(turtle,w._turtle_cel)
	assert(turtle.set_parameter("behavior_mode","IDLE") and turtle.set_parameter("ai_enabled",false) and turtle.set_parameter("rideable",true) and turtle.set_parameter("mass",3.) and turtle.set_parameter("speed",1.))
	assert(w.hud.activate_tool("compass"))
	for area in ["meadow","shore"]:
		var center:=Vector2(650,440) if area=="meadow" else Lake.shore(Vector2(2670,0))+Vector2(0,30)
		if area=="shore":
			# Initial legal fixture placements on distinct points; the real
			# public gate is independently exercised by gate_context_playfeel.
			assert(Travel._place(w,turtle,center,0.,Lake.ID) and Travel._place(w,a,center-Vector2(66,0),0.,Lake.ID))
			await frames(.15)
		for side in [-1,1]:
			place(turtle,center)
			place(a,turtle.position+Vector2(side*66,0))
			await frames(.1)
			# Deliberately look away, then approach via R.
			await walk(KEY_A if side<0 else KEY_D,.035)
			place(a,turtle.position+Vector2(side*66,0))
			await frames(.1)
			var heading:String=w.moon.direction
			assert(heading==("west" if side<0 else "east"),heading)
			await shot(area+"-01-start-%d"%side)
			tap(KEY_R)
			assert(w.click_walk.active and w.click_walk.boarding_target==turtle)
			var last:Vector2=a.position
			var approach:=0.
			for i in hz*2:
				if a.is_riding():break
				await physics_frame
				if not a.is_riding():
					var step:=last.distance_to(a.position)
					assert(step<13.)
					approach+=step
					last=a.position
			assert(a.is_riding() and a._carrier==turtle and approach>3.)
			await frames(.06)
			await shot(area+"-02-board-%d"%side)
			await frames(.42)
			assert(w.moon.visual_state=="ride" and w._attachment_progress>=.99 and a.position.is_equal_approx(turtle.position))
			assert(not w._equipped_art.visible)
			w._render_registered_tool(w.hud.active_tool())
			assert(w._equipped_art.visible and w.moon.has_hand_grip() and w._equipped_art.position.distance_to(w.moon.right_hand_grip())<.05)
			w._present_equipped_art()
			assert(not w._equipped_art.visible)
			await shot(area+"-03-settled-%d"%side)
			var start:=turtle.position
			await walk(KEY_D if side<0 else KEY_A,.4)
			assert(turtle.position.distance_to(start)>10. and a.position.is_equal_approx(turtle.position))
			await shot(area+"-04-moved-%d"%side)
			tap(KEY_R);await frames(.8)
			assert(not a.is_attached() and not turtle.has_passenger() and a.motion.grounded)
			await shot(area+"-05-dismount-%d"%side)
			print("TURTLE R approach ",area," ",side," from ",heading," walked ",approach)
	print("PASS real turtle R opposite facing and both approaches on meadow and shore, held compass, movement and dismount ",hz," ",root.size)
	quit()
