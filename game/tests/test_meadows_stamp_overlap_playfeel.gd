extends SceneTree
# Real outer Session events. A painted part of Luna cannot be selected
# as a creature merely because a different cel's transparent box overlaps.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func outer(at:Vector2)->Vector2:
	return host.frame.position+at*host.frame.size/Vector2(host.game_viewport.size)
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=outer(p)
	root.push_input(e,true)
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=down
	Input.parse_input_event(e)
func proof(label:String):
	var dest:=OS.get_environment("LUNA_STAMP_OVERLAP_PROOF")
	if dest.is_empty() or DisplayServer.get_name()=="headless":return
	DirAccess.make_dir_recursive_absolute(dest)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dest.path_join(label+".png"))==OK)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func ink(art:Sprite2D,p:Vector2)->bool:
	return art.is_pixel_opaque(art.get_global_transform_with_canvas().affine_inverse()*p)
func patch(art:Sprite2D,p:Vector2,painted:bool)->bool:
	for d in [Vector2.ZERO,Vector2(3,0),Vector2(-3,0),Vector2(0,3),Vector2(0,-3)]:
		if ink(art,p+d)!=painted:return false
	return true
func sample(a:Node,other:Node,self_only:bool)->Vector2:
	var s:Sprite2D=w._visual_for_target(a.entity_id)
	var t:Sprite2D=w._visual_for_target(other.entity_id)
	var overlap:Rect2=w._hack_pick_rect(a).intersection(w._hack_pick_rect(other))
	for y in range(ceili(overlap.position.y)+5,floori(overlap.end.y)-5,3):
		for x in range(ceili(overlap.position.x)+5,floori(overlap.end.x)-5,3):
			var p:=Vector2(x,y)
			if not w.hud.hit(p).is_empty():continue
			if patch(s,p,true) and patch(t,p,not self_only):return p
	return Vector2.INF
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1280" else Vector2i(1024,640)
	host=Session.instantiate()
	host.profile_path="user://stamp_overlap_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(12);w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	place(fox,Vector2(320,450))
	var turtle:Node=w._spawn_demo_fauna(w.TURTLE_ID,"turtle","Черепашка",[Vector2(630,535),Vector2(630,535)],1.0,1.8)
	w._turtle=turtle;w._turtle_cel=w._add_fauna_visual(turtle,"turtle");w.fire.track_body(turtle,w._turtle_cel)
	assert(turtle.set_parameter("behavior_mode","IDLE") and turtle.set_parameter("ai_enabled",false) and turtle.set_parameter("size",1.8))
	place(a,Vector2(590,493))
	w.cam.position_smoothing_enabled=false
	await frames(5)
	var stamp=w.utility_artifacts.reality_stamp
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(a.entity_id,stamp.lamp.entity_id,"MEADOWS_LAMP_GLOW",true))
	assert(stamp.load_template("MEADOWS_LAMP_GLOW") and w.hud.activate_tool("stamp"))
	# Also put the large body BEHIND Luna. A broad part of her visible
	# silhouette must win even when both textures are painted there.
	var luna_front:=Vector2.INF
	for d in [Vector2(45,-50),Vector2(55,-40),Vector2(-45,-50),Vector2(60,-10),Vector2(-60,-10),Vector2(0,-65),Vector2(10,-65)]:
		place(turtle,a.position+d)
		await frames(4)
		if not w._hack_body_reachable(turtle) or turtle.position.distance_to(a.position)<a.foot_radius()+turtle.foot_radius():continue
		luna_front=sample(a,turtle,false)
		if luna_front.is_finite():break
	assert(luna_front.is_finite() and a.position.y>turtle.position.y)
	aim(luna_front);await frames(3)
	assert(stamp.target_at(luna_front,false)==null and w._target_preview_id.is_empty())
	key(KEY_E,true);await frames(ceili(.25*hz))
	assert(stamp._self_hold>=0. and w._target_preview_id==a.entity_id and turtle.temporary_ability.is_empty())
	await proof("00-luna-front")
	key(KEY_E,false);await frames(3)
	assert(stamp._self_hold<0. and a.temporary_ability.is_empty())
	var exposed:=Vector2.INF
	var front:=Vector2.INF
	for d in [Vector2(45,50),Vector2(55,40),Vector2(-45,50),Vector2(30,55),Vector2(65,30),Vector2(0,65),Vector2(10,65),Vector2(-10,65),Vector2(35,65),Vector2(-35,65),Vector2(70,20),Vector2(-70,20),Vector2(60,10),Vector2(-60,10),Vector2(25,70),Vector2(-25,70),Vector2(0,80)]:
		place(turtle,a.position+d)
		await frames(4)
		if not w._hack_body_reachable(turtle) or turtle.position.distance_to(a.position)<a.foot_radius()+turtle.foot_radius():continue
		exposed=sample(a,turtle,true)
		front=sample(a,turtle,false)
		print("FIXTURE ",d," ",turtle.position," ",exposed," ",front)
		if exposed.is_finite() and front.is_finite():break
	assert(exposed.is_finite() and front.is_finite(),str([a.position,turtle.position,exposed,front]))
	assert(turtle.position.y>a.position.y)
	aim(exposed);await frames(3)
	var before:Node=stamp.target_at(exposed,false)
	print("EXPOSED outer=",outer(exposed)," frame=",host.frame.size," viewport=",host.game_viewport.size," aim=",w._aim_pointer," pointer ",exposed," target ",before.entity_id if is_instance_valid(before) else "SELF"," preview ",w._target_preview_id," context ",w._interaction_context(exposed))
	await proof("01-exposed")
	key(KEY_E,true);await frames(ceili(.25*hz))
	assert(turtle.temporary_ability.is_empty() and stamp._self_hold>=0. and a.temporary_ability.is_empty())
	assert(w._target_preview_id==a.entity_id and w._target_preview.visible,"actual held self outline")
	await proof("02-self-hold")
	key(KEY_E,false);await frames(3)
	assert(stamp._self_hold<0. and a.temporary_ability.is_empty())
	# Genuine front creature remains an immediate target, not a hidden
	# self ability. The compatible token may mark different creatures.
	aim(front);await frames(3)
	assert(stamp.target_at(front,false)==turtle and w._target_preview_id==turtle.entity_id)
	await proof("03-front-creature")
	key(KEY_E,true);key(KEY_E,false);await frames(3)
	assert(turtle.temporary_ability=="GLOW" and a.temporary_ability.is_empty())
	await proof("04-creature-mark")
	# The marked creature's exposed front still covers Luna; holding E on
	# it cannot accidentally grant the player's self ability.
	aim(front);key(KEY_E,true);await frames(ceili(.3*hz))
	assert(stamp._self_hold<0. and a.temporary_ability.is_empty())
	key(KEY_E,false);await frames(3)
	# The open painted part allows a deliberate long hold (not a single tap).
	aim(exposed);key(KEY_E,true)
	await frames(ceili(3.5*hz))
	key(KEY_E,false);await frames(3)
	assert(a.temporary_ability=="GLOW" and turtle.temporary_ability=="GLOW" and stamp.marks.size()==2)
	await proof("05-self-mark")
	assert(a.record.get_component("ABILITY_SET").is_empty())
	var snap:Dictionary=Profile.make(w)
	assert(not snap.is_empty() and w.save_meadow_profile() and w.restore_meadow_profile(snap))
	assert(w.actor.temporary_ability=="GLOW" and w._turtle.temporary_ability=="GLOW")
	print("PASS real Session overlapping stamp, explicit exposed self hold, front fauna, interruption and profile ",hz," ",root.size)
	quit()
