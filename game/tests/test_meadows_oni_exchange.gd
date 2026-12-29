extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Pairs=preload("res://scripts/meadows/meadow_named_hero_pairs.gd")
const Hero=preload("res://scripts/meadows/meadow_named_hero_body.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(b:Node,p:Vector2)->bool:
	return Travel._place(w,b,p,0.,w._entity_location(p))
func make(slot:int,p:Vector2,size_value:=1.)->String:
	var id:=Registry.base_id("oni") if slot==0 else Registry.copy_id("oni",slot)
	var actor:Hero=w.spawn_named_hero("oni",p,0.,id) as Hero
	if not is_instance_valid(actor) or not actor.set_parameter("size",size_value):return ""
	actor.walk_remaining=3.
	actor.walk_heading=Vector2.ZERO
	return id
func body(id:String)->Hero:return w.entities.get_entity(id) as Hero
func stage()->Dictionary:return w.named_hero_pairs.snapshot(w)
func row_for(id:String)->Dictionary:
	for row:Dictionary in w.named_hero_pairs.active:
		if id in [row.a,row.b]:return row
	return {}
func art(id:String)->Node:return body(id).get_meta(&"named_hero_visual")
func actual_pose(id:String)->String:
	var sprite:Sprite2D=art(id)._sprite
	var path:String=sprite.texture.resource_path
	return path.get_file().get_basename() if path.contains("/encounter/") else ""
func palm(id:String)->Vector2:
	var s:Sprite2D=art(id)._sprite
	return s.to_global(Vector2(96. if s.flip_h else 344.,229.))
func eye_mode(id:String)->int:
	return roundi(float(art(id)._native_material.get_shader_parameter("encounter_eye_mode")))
func tap(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		e.physical_keycode=code
		root.push_input(e,true)
func wait_blue(a:String,b:String)->bool:
	for i in hz*5:
		await physics_frame
		await process_frame
		if body(a).meeting_eye_mode==1 and body(b).meeting_eye_mode==1:return true
	return false
func actual_contact(a:String,b:String,mode:int)->bool:
	if row_for(a).get("b")!=b or body(a).meeting_pose!="palm" or body(b).meeting_pose!="palm":return false
	if actual_pose(a)!="palm" or actual_pose(b)!="palm" or art(a)._sprite.flip_h==art(b)._sprite.flip_h:return false
	if absf(palm(a).x-palm(b).x)>3. or absf(palm(a).y-palm(b).y)>4.:return false
	if eye_mode(a)!=mode or eye_mode(b)!=mode:return false
	if art(a).registered_foot().distance_to(Vector2(0,-body(a).motion.elevation))>.01 or art(b).registered_foot().distance_to(Vector2(0,-body(b).motion.elevation))>.01:return false
	var mask:Texture2D=art(a)._native_material.get_shader_parameter("encounter_eye_mask")
	if mode>0:
		if not is_instance_valid(mask) or not mask.resource_path.ends_with("/encounter/palm-eye-mask.webp"):return false
		if not is_equal_approx(float(art(a)._native_material.get_shader_parameter("encounter_eye_clock")),body(a).meeting_eye_clock):return false
		if not is_equal_approx(body(a).meeting_eye_clock,body(b).meeting_eye_clock):return false
	return true
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://oni_exchange_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.25)
	w=host.world
	assert(place(w.actor,Vector2(230,440)) and place(w._fox,Vector2(540,575)))
	assert(w._fox.set_parameter("ai_enabled",false))
	var a:=make(0,Vector2(340,460))
	var b:=make(1,Vector2(470,460))
	var c:=make(2,Vector2(780,435),.8)
	var d:=make(3,Vector2(910,435),1.2)
	assert(not a.is_empty() and not b.is_empty() and not c.is_empty() and not d.is_empty())
	var old_a:=body(a).position
	var old_b:=body(b).position
	assert(await wait_blue(a,b),str(stage()))
	assert(actual_contact(a,b,1),str([stage(),palm(a),palm(b),eye_mode(a),eye_mode(b)]))
	assert(body(a).position.x>old_a.x and body(b).position.x<old_b.x)
	assert(row_for(c).is_empty() and row_for(d).is_empty()) # incompatible real palm heights
	var mask:Texture2D=art(a)._native_material.get_shader_parameter("encounter_eye_mask")
	var bounds:Rect2i=mask.get_image().get_used_rect()
	assert(Rect2i(239,136,22,39).encloses(bounds) and bounds.has_area(),str(bounds))
	assert(w.world_clock.set_pace_scale(0.))
	var stop:Dictionary=stage()
	var elapsed:=body(a).meeting_eye_clock
	await frames(.5)
	assert(stage()==stop and is_equal_approx(body(a).meeting_eye_clock,elapsed) and actual_contact(a,b,1))
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	var corrupt:=saved.duplicate(true)
	corrupt.world.named_hero_pairs.active[0].phase="UNHUG"
	assert(not w.restore_meadow_profile(corrupt) and stage()==stop)
	var old:=saved.duplicate(true)
	old.world.named_hero_pairs.active[0].revision=0
	old.world.named_hero_pairs.active[0].remaining=.8
	assert(w.restore_meadow_profile(old) and row_for(a).is_empty() and body(a).meeting_eye_mode==0)
	assert(w.restore_meadow_profile(saved))
	await frames(.08)
	assert(actual_contact(a,b,1) and is_equal_approx(body(a).meeting_eye_clock,elapsed))
	assert(w.world_clock.set_pace_scale(1.))
	w.world_history.reset()
	await frames(.10)
	var historical:Dictionary=w.world_history.selection(.05)
	assert(not historical.is_empty() and historical.state.world.named_hero_pairs.active.size()==1)
	var green:=false
	var spoken:Dictionary={a:{},b:{}}
	for i in hz*6:
		await physics_frame
		await process_frame
		if body(a).meeting_eye_mode==2:
			assert(actual_contact(a,b,2),str([palm(a),palm(b),eye_mode(a),eye_mode(b)]))
			green=true
		for id:String in [a,b]:
			var pose:=actual_pose(id)
			if pose in ["talk_a","talk_b"]:
				assert(eye_mode(id)==0)
				spoken[id][pose]=true
		if w.named_hero_pairs.completed.has(a):break
	assert(green and spoken[a].size()==2 and spoken[b].size()==2 and w.named_hero_pairs.completed.has(b),str([green,spoken,stage()]))
	assert(eye_mode(a)==0 and eye_mode(b)==0)
	# Real physical size changes align the second pair's palms. A shove
	# during the blue exchange must release both, never emit a green success.
	assert(body(c).set_parameter("size",1.) and body(d).set_parameter("size",1.))
	place(body(c),Vector2(780,435))
	place(body(d),Vector2(910,435))
	assert(await wait_blue(c,d),str(stage()))
	assert(actual_contact(c,d,1))
	assert(body(d).apply_impulse(Vector2(210.,0.)))
	await frames(.24)
	assert(row_for(c).is_empty() and not w.named_hero_pairs.completed.has(c) and eye_mode(c)==0 and eye_mode(d)==0,str(stage()))
	# The genuine stored history restores the blue phase itself.
	assert(w.restore_meadow_profile(historical.state))
	await frames(.02)
	assert(body(a).meeting_eye_mode==1 and actual_contact(a,b,1),str(stage()))
	w.world_history.reset()
	await frames(.10)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	var e:=InputEventMouseMotion.new()
	e.position=w.hud.tool_center()
	root.push_input(e,true)
	var count:int=w.entities.count_live()
	tap(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and w.named_hero_pairs.completed.size()==2 and w.entities.count_live()==count)
	assert(w.world_clock.set_pace_scale(1.))
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	assert(w.named_hero_pairs.active.size()==1 and w.named_hero_pairs.completed.is_empty())
	assert(w.entities.count_live()==count and row_for(a).phase=="MEET")
	print("PASS Oni actual aligned palms, registered iris mask, blue data/green success, conversation, interrupted exchange, physical height compatibility, STOP/save/history/FORWARD/REWIND ",hz," ",root.size)
	quit()
