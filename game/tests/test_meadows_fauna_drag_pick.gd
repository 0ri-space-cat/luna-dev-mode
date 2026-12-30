extends "res://tests/test_meadows_fauna_inventory.gd"
var proof:=OS.get_environment("LUNA_FAUNA_PICK_PROOF")
func snap(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	DirAccess.make_dir_recursive_absolute(proof)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func hit_rect(art:Sprite2D)->Rect2:
	return art.get_global_transform_with_canvas()*Sockets.visible_bounds(art)
func opaque(art:Sprite2D,p:Vector2)->bool:
	return art.is_pixel_opaque(art.get_global_transform_with_canvas().affine_inverse()*p)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("WINDOWED",cfg)
	s=Session.instantiate();s.profile_path=save_path;s.display_path=cfg
	root.add_child(s);current_scene=s;await frames(12);w=s.world
	var a=w.actor
	var fox=w._fox
	var turtle=w._spawn_demo_fauna(w.TURTLE_ID,"turtle","Черепашка",[Vector2(435,395),Vector2(435,395)],1.0,1.35)
	w._turtle=turtle;w._turtle_cel=w._add_fauna_visual(turtle,"turtle");w.fire.track_body(turtle,w._turtle_cel)
	for body in [fox,turtle]:
		assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
	w.cam.position_smoothing_enabled=false
	place(a,Vector2(435,460));place(fox,Vector2(560,391));place(turtle,Vector2(560,423));await frames(6)
	_aim_action(foot(),KEY_H);await frames(3);assert(w._target=="PLAYER_CURSOR")
	await switch("WINDOW_LIMIT")
	press(KEY_I);await frames(3)
	assert(w.hud.bag_open and w._pocket_fauna_reachable(fox) and w._pocket_fauna_reachable(turtle))
	var back:Sprite2D=w._fox_cel
	var front:Sprite2D=w._turtle_cel
	assert(fox.position.distance_to(turtle.position)>fox.foot_radius()+turtle.foot_radius() and turtle.position.y>fox.position.y)
	var failures:Array[String]=[]
	for label in ["front","transparent-gap"]:
		var chosen_point:=Vector2.INF
		for delta in [0.,-15.,15.,-30.,30.,-45.,45.]:
			place(fox,Vector2(560,391));place(turtle,Vector2(560+delta,423));await frames(3)
			if not w._pocket_fauna_reachable(turtle) or fox.position.distance_to(turtle.position)<=fox.foot_radius()+turtle.foot_radius():continue
			var brect:=hit_rect(back)
			var frect:=hit_rect(front)
			var overlap:=brect.intersection(frect)
			if not overlap.has_area():continue
			for y in range(ceili(overlap.position.y)+3,floori(overlap.end.y)-3,2):
				for x in range(ceili(overlap.position.x)+3,floori(overlap.end.x)-3,2):
					var p:=Vector2(x,y)
					if not w.hud.hit(p).is_empty():continue
					var back_ink:=opaque(back,p) and opaque(back,p+Vector2(2,0)) and opaque(back,p+Vector2(0,2))
					var front_ink:=opaque(front,p) and opaque(front,p+Vector2(2,0)) and opaque(front,p+Vector2(0,2))
					var rear_center:=p.distance_squared_to(brect.get_center())<p.distance_squared_to(frect.get_center())
					if (label=="front" and back_ink and front_ink and rear_center) or (label=="transparent-gap" and back_ink and not opaque(front,p) and not opaque(front,p+Vector2(2,0)) and not opaque(front,p+Vector2(0,2)) ):
						chosen_point=p;break
				if chosen_point.is_finite():break
			if chosen_point.is_finite():break
		assert(chosen_point.is_finite(),label)
		var expected:String=turtle.entity_id if label=="front" else fox.entity_id
		var pt:Vector2=outer(chosen_point)
		var m:=InputEventMouseMotion.new();m.position=pt;root.push_input(m,true)
		await frames(1)
		await snap(label+"-source")
		button(pt,true)
		var chosen:String=w._drag_id
		print("PICK QA ",label," actual ",chosen," expected ",expected," at ",chosen_point)
		if chosen!=expected:failures.append(label)
		motion(pt+Vector2(18,8));await frames(3)
		await snap(label)
		press(KEY_ESCAPE);button(pt+Vector2(18,8),false);await frames(2)
		assert(w._drag_id.is_empty() and not fox.stowed and not turtle.stowed)
	if not failures.is_empty():quit(1);return
	print("PASS real overlapping fauna drag: visible topmost paint, transparent gap and cancel ",hz," ",root.size)
	quit()
