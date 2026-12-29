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
func make(slot:int,p:Vector2)->String:
	var id:=Registry.base_id("yuki") if slot==0 else Registry.copy_id("yuki",slot)
	var actor:Hero=w.spawn_named_hero("yuki",p,0.,id) as Hero
	if not is_instance_valid(actor):return ""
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
	var path:String=art(id)._sprite.texture.resource_path
	return path.get_file().get_basename() if path.contains("/encounter/") else ""
func observe(a:String,b:String,seen:Dictionary)->bool:
	var phase:String=row_for(a).get("phase","")
	if phase not in ["MEET","YUKI_RUN"]:return true
	var first:=body(a)
	var second:=body(b)
	if phase=="MEET":
		if not first.meeting_hold or not second.meeting_hold:return false
		if first.meeting_pose=="whisper" and (first.meeting_face.dot(second.meeting_face)<.99 or first.position.y<=second.position.y):return false
	for id:String in [a,b]:
		var h:=body(id)
		var pose:=actual_pose(id)
		if phase=="MEET" and pose!=h.meeting_pose:return false
		if not pose.is_empty():seen[id][pose]=true
		if art(id).registered_foot().distance_to(Vector2(0,-h.motion.elevation))>.01:return false
	return true
func tap(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		e.physical_keycode=code
		root.push_input(e,true)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://yuki_escape_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.25)
	w=host.world
	assert(place(w.actor,Vector2(230,440)) and place(w._fox,Vector2(540,575)))
	assert(w._fox.set_parameter("ai_enabled",false))
	var a:=make(0,Vector2(345,460))
	var b:=make(1,Vector2(470,460))
	assert(not a.is_empty() and not b.is_empty())
	var count:int=w.entities.count_live()
	var seen:Dictionary={a:{},b:{}}
	for i in hz*4:
		await physics_frame
		await process_frame
		assert(observe(a,b,seen),str([stage(),actual_pose(a),actual_pose(b)]))
		if row_for(a).get("phase")=="MEET" and seen[a].has("whisper"):break
	assert(seen[a].has("whisper") and row_for(a).phase=="MEET",str([stage(),seen]))
	assert(body(a).meeting_face.dot(body(b).meeting_face)>.99)
	assert(w.world_clock.set_pace_scale(0.))
	var stop:Dictionary=stage()
	await frames(.4)
	assert(stage()==stop)
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	var forged:=saved.duplicate(true)
	forged.world.named_hero_pairs.active[0].phase="YUKI_RUN"
	assert(not w.restore_meadow_profile(forged))
	var old:=saved.duplicate(true)
	old.world.named_hero_pairs.active[0].revision=0
	old.world.named_hero_pairs.active[0].remaining=.8
	assert(w.restore_meadow_profile(old) and row_for(a).is_empty())
	assert(w.restore_meadow_profile(saved) and row_for(a).revision==1)
	assert(w.world_clock.set_pace_scale(1.))
	w.world_history.reset()
	await frames(.1)
	var historical:Dictionary=w.world_history.selection(.05)
	assert(not historical.is_empty() and historical.state.world.named_hero_pairs.active.size()==1)
	for i in hz*4:
		await physics_frame
		await process_frame
		assert(observe(a,b,seen),str([stage(),actual_pose(a),actual_pose(b)]))
		if row_for(a).get("phase")=="YUKI_RUN":break
	assert(row_for(a).get("phase")=="YUKI_RUN",str([stage(),seen]))
	var route:=row_for(a).duplicate(true)
	var start_a:=body(a).position
	var start_b:=body(b).position
	var target_a:=Vector2(route.goal_a[0],route.goal_a[1])
	var target_b:=Vector2(route.goal_b[0],route.goal_b[1])
	assert(absf(target_a.x-start_a.x)>=Pairs.YUKI_MIN_RUN-4. and (target_a-start_a).dot(target_b-start_b)>0.)
	assert(body(a).meeting_run and body(b).meeting_run and body(a).movement_multiplier()>1.4)
	await frames(.18)
	assert(body(a).position.distance_to(start_a)>15. and body(b).position.distance_to(start_b)>15.)
	assert(w.world_clock.set_pace_scale(0.))
	var during:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	var at:=body(a).position
	await frames(.3)
	assert(body(a).position.distance_to(at)<.1)
	assert(Pairs.valid_state(during.world.named_hero_pairs,during.world.entities),str(during.world.named_hero_pairs))
	var bad_axis:=during.duplicate(true)
	bad_axis.world.named_hero_pairs.active[0].axis=[0.,1.]
	assert(not w.restore_meadow_profile(bad_axis))
	assert(w.restore_meadow_profile(during),str(during.world.named_hero_pairs))
	assert(row_for(a).get("phase")=="YUKI_RUN" and Vector2(row_for(a).goal_a[0],row_for(a).goal_a[1]).distance_to(target_a)<.001,str([row_for(a),route]))
	assert(w.world_clock.set_pace_scale(1.))
	var last_a:=body(a).position
	var last_b:=body(b).position
	var last_tick:=Engine.get_physics_frames()
	for i in hz*7:
		await physics_frame
		await process_frame
		assert(observe(a,b,seen))
		var p1:=body(a).position
		var p2:=body(b).position
		var elapsed_ticks:=maxi(1,Engine.get_physics_frames()-last_tick)
		var max_step:=2.+(175.*1.45/float(hz))*float(elapsed_ticks)
		assert(p1.distance_to(last_a)<=max_step and p2.distance_to(last_b)<=max_step and body(a).motion.grounded and body(b).motion.grounded,str([p1,last_a,p2,last_b,elapsed_ticks,max_step,body(a).motion.grounded,body(b).motion.grounded,stage()]))
		last_tick=Engine.get_physics_frames()
		last_a=p1
		last_b=p2
		if row_for(a).is_empty():break
	assert(w.named_hero_pairs.completed.size()==2 and seen[a].has("giggle") and seen[b].has("giggle"),str([stage(),seen]))
	assert(body(a).position.distance_to(target_a)<7. and body(b).position.distance_to(target_b)<7.,str([body(a).position,body(b).position,target_a,target_b]))
	for id:String in [a,b]:
		for pose:String in ["run_a","run_b","run_c","run_d"]:assert(seen[id].has(pose),str(seen))
	var canvas:=w.get_viewport().get_canvas_transform()
	var va:Vector2=canvas*body(a).position
	var vb:Vector2=canvas*body(b).position
	var margin:=55.*absf(canvas.x.x)
	var viewport:Rect2=w.get_viewport_rect()
	assert(maxf(va.x,vb.x)<viewport.position.x-margin or minf(va.x,vb.x)>viewport.end.x+margin,str([va,vb,viewport]))
	print("YUKI viewport exit: ",va," ",vb," viewport ",viewport)
	assert(w.entities.count_live()==count and not body(a).meeting_run and not body(b).meeting_run)
	# Physical removal from this route cancels the performance without
	# teleporting either child, replacing an identity, or repeating it.
	assert(w.restore_meadow_profile(during))
	assert(place(body(a),Vector2(245,600)))
	assert(w.world_clock.set_pace_scale(1.))
	await frames(.2)
	assert(row_for(a).is_empty() and w.named_hero_pairs.completed.size()==2 and w.entities.count_live()==count)
	assert(w.restore_meadow_profile(historical.state))
	w.world_history.reset()
	await frames(.15)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	var e:=InputEventMouseMotion.new()
	e.position=w.hud.tool_center()
	root.push_input(e,true)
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
	print("PASS Yuki actual whisper/run: both illustrated whisper/laugh/sprint, real continuous routes, unchanged entities, STOP, migration, mid-route restore, FORWARD and REWIND ",hz," ",root.size," goals ",target_a," ",target_b)
	quit()
