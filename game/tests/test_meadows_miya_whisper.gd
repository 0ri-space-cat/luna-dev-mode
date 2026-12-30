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
	var id:=Registry.base_id("miya") if slot==0 else Registry.copy_id("miya",slot)
	var actor:Hero=w.spawn_named_hero("miya",p,0.,id) as Hero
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
func tap(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		e.physical_keycode=code
		root.push_input(e,true)
func actual_pose(id:String)->String:
	var sprite:Sprite2D=art(id)._sprite
	var path:String=sprite.texture.resource_path
	return path.get_file().get_basename() if path.contains("/encounter/") else ""
func observe(a:String,b:String,seen:Dictionary)->bool:
	var first:=body(a)
	var second:=body(b)
	if row_for(a).get("phase")!="MEET":return true
	if not first.meeting_hold or not second.meeting_hold:return false
	if first.meeting_face.dot(second.meeting_face)>-.99:return false
	var pa:=actual_pose(a)
	var pb:=actual_pose(b)
	if pa!=first.meeting_pose or pb!=second.meeting_pose:return false
	if pa in ["talk_a","talk_b","whisper"] and pb in ["talk_a","talk_b","whisper"]:return false
	if not pa.is_empty():seen[a][pa]=true
	if not pb.is_empty():seen[b][pb]=true
	if pa=="nod" and pb=="nod":seen["both_nod"]=true
	return art(a).registered_foot().distance_to(Vector2(0,-first.motion.elevation))<.01 and art(b).registered_foot().distance_to(Vector2(0,-second.motion.elevation))<.01 \
		and absf(first.position.distance_to(second.position)-80.*Pairs.Bank.stature("miya"))<8. and art(a)._sprite.flip_h!=art(b)._sprite.flip_h
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://miya_whisper_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.25)
	w=host.world
	assert(place(w.actor,Vector2(230,440)) and place(w._fox,Vector2(540,575)))
	assert(w._fox.set_parameter("ai_enabled",false))
	var a:=make(0,Vector2(340,460))
	var b:=make(1,Vector2(470,460))
	var c:=make(2,Vector2(780,435))
	var d:=make(3,Vector2(910,435))
	assert(not a.is_empty() and not b.is_empty() and not c.is_empty() and not d.is_empty())
	var seen:Dictionary={a:{},b:{},c:{},d:{},"both_nod":false}
	var initial_a:=body(a).position
	var initial_b:=body(b).position
	# Pick up all the actual art, including the first silent nod of both.
	for i in hz*4:
		await physics_frame
		await process_frame
		assert(observe(a,b,seen),str([stage(),actual_pose(a),actual_pose(b)]))
		assert(observe(c,d,seen),str([stage(),actual_pose(c),actual_pose(d)]))
		if row_for(a).get("phase")=="MEET" and row_for(c).get("phase")=="MEET" and body(a).meeting_pose=="talk_b":break
	assert(row_for(a).get("b")==b and row_for(c).get("b")==d and seen.both_nod,str([stage(),seen]))
	assert(body(a).position.x>initial_a.x and body(b).position.x<initial_b.x)
	assert(body(a).meeting_pose=="talk_b" and body(b).meeting_pose.is_empty())
	assert(w.world_clock.set_pace_scale(0.))
	var stop:Dictionary=stage()
	var pa:=actual_pose(a)
	var pb:=actual_pose(b)
	await frames(.5)
	assert(stage()==stop and actual_pose(a)==pa and actual_pose(b)==pb)
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	var forged:=saved.duplicate(true)
	forged.world.named_hero_pairs.active[0].phase="HOP"
	assert(not w.restore_meadow_profile(forged))
	assert(stage()==stop)
	# The previous, generic revision-zero meeting doesn't consume a new
	# illustrated conversation and doesn't interfere with the second pair.
	var old:=saved.duplicate(true)
	for row:Dictionary in old.world.named_hero_pairs.active:
		if row.a==a:
			row.revision=0
			row.remaining=.8
	assert(w.restore_meadow_profile(old) and row_for(a).is_empty() and row_for(c).get("phase")=="MEET")
	assert(w.restore_meadow_profile(saved))
	assert(row_for(a).revision==1 and body(a).meeting_pose==pa and body(b).meeting_pose==pb)
	await frames(.08)
	assert(actual_pose(a)==pa and actual_pose(b)==pb)
	assert(w.world_clock.set_pace_scale(1.))
	w.world_history.reset()
	await frames(.1)
	var historical:Dictionary=w.world_history.selection(.05)
	assert(not historical.is_empty() and historical.state.world.named_hero_pairs.active.size()==2)
	for i in hz*6:
		await physics_frame
		await process_frame
		assert(observe(a,b,seen),str([stage(),actual_pose(a),actual_pose(b)]))
		assert(observe(c,d,seen),str([stage(),actual_pose(c),actual_pose(d)]))
		if w.named_hero_pairs.active.is_empty():break
	assert(w.named_hero_pairs.completed.size()==4 and w.named_hero_pairs.active.is_empty(),str(stage()))
	for id:String in [a,b,c,d]:
		assert(seen[id].has("nod") and seen[id].has("talk_a") and seen[id].has("talk_b") and seen[id].has("whisper"),str([id,seen[id]]))
		assert(body(id).meeting_pose.is_empty() and not body(id).meeting_hold and body(id).get_parameter("ai_enabled"))
	# Full world time uses the exact same saved stage and real clock.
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
	var count:int=w.entities.count_live()
	tap(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and w.named_hero_pairs.completed.size()==4 and w.entities.count_live()==count)
	assert(w.world_clock.set_pace_scale(1.))
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	assert(w.named_hero_pairs.active.size()==2 and w.named_hero_pairs.completed.is_empty())
	assert(w.entities.count_live()==count and row_for(a).phase=="MEET")
	print("PASS Miya clone discussion: actual nod, alternating talking cels, both whisper in turn, stable foot registration and independent pairs; STOP, migration, mid-conversation save, FORWARD and REWIND ",hz," ",root.size)
	quit()
