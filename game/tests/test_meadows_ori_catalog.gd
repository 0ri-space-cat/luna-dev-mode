extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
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
	var id:=Registry.base_id("ori") if slot==0 else Registry.copy_id("ori",slot)
	var actor:Hero=w.spawn_named_hero("ori",p,0.,id) as Hero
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
	if phase not in ["MEET","ORI_AFTER"]:return true
	var first:=body(a)
	var second:=body(b)
	if not first.meeting_hold or not second.meeting_hold or first.meeting_face.dot(second.meeting_face)>-.99:return false
	var pa:=actual_pose(a)
	var pb:=actual_pose(b)
	if pa!=first.meeting_pose or pb!=second.meeting_pose:return false
	if not pa.is_empty():seen[a][pa]=true
	if not pb.is_empty():seen[b][pb]=true
	return art(a).registered_foot().distance_to(Vector2(0,-first.motion.elevation))<.01 and art(b).registered_foot().distance_to(Vector2(0,-second.motion.elevation))<.01 and art(a)._sprite.flip_h!=art(b)._sprite.flip_h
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
	host.profile_path="user://ori_catalog_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.25)
	w=host.world
	assert(place(w.actor,Vector2(230,440)) and place(w._fox,Vector2(540,575)))
	assert(w._fox.set_parameter("ai_enabled",false))
	var a:=make(0,Vector2(345,460))
	var b:=make(1,Vector2(480,460))
	assert(not a.is_empty() and not b.is_empty())
	var count:int=w.entities.count_live()
	var serial:int=w.utility_artifacts.summons.serial
	var last:String=w.utility_artifacts.summons.live_id
	var bank:Dictionary=w.ability_owner().record.get_component("ABILITY_BANK").duplicate(true)
	var seen:Dictionary={a:{},b:{}}
	for i in hz*4:
		await physics_frame
		await process_frame
		assert(observe(a,b,seen),str([stage(),actual_pose(a),actual_pose(b)]))
		if row_for(a).get("phase")=="MEET" and seen[a].has("point"):break
	assert(seen[a].has("show") and seen[a].has("point") and row_for(a).phase=="MEET",str([stage(),seen]))
	assert(w.entities.count_live()==count and w.utility_artifacts.summons.serial==serial)
	assert(w.world_clock.set_pace_scale(0.))
	var stop:Dictionary=stage()
	await frames(.4)
	assert(stage()==stop and w.entities.count_live()==count)
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	var forged:=saved.duplicate(true)
	forged.world.named_hero_pairs.active[0].phase="HOP"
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
	for i in hz*5:
		await physics_frame
		await process_frame
		assert(observe(a,b,seen),str([stage(),actual_pose(a),actual_pose(b)]))
		if row_for(a).get("phase")=="ORI_AFTER":break
	assert(row_for(a).get("phase")=="ORI_AFTER",str([stage(),w.entities.list_ids()]))
	var spawned_id:="CATALOG_FOX_%d"%(serial+1)
	var spawned:Node=w.entities.get_entity(spawned_id)
	assert(is_instance_valid(spawned) and spawned.record.category=="fox" and spawned.location_id==body(a).location_id and spawned.motion.grounded)
	assert(w.utility_artifacts.summons.serial==serial+1 and w.utility_artifacts.summons.live_id==last and w.entities.count_live()==count+1)
	assert(w.ability_owner().record.get_component("ABILITY_BANK")==bank)
	assert(w.world_clock.set_pace_scale(0.))
	var after:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(w.restore_meadow_profile(after) and row_for(a).phase=="ORI_AFTER" and is_instance_valid(w.entities.get_entity(spawned_id)))
	assert(w.world_clock.set_pace_scale(1.))
	for i in hz*4:
		await physics_frame
		await process_frame
		assert(observe(a,b,seen))
		if row_for(a).is_empty():break
	assert(w.named_hero_pairs.completed.size()==2 and seen[a].has("giggle") and seen[b].has("giggle"),str([stage(),seen]))
	assert(w.entities.count_live()==count+1 and w.utility_artifacts.summons.serial==serial+1)
	# A physically interrupted post-print scene must not print twice.
	assert(w.restore_meadow_profile(after))
	assert(place(body(a),Vector2(245,600)))
	assert(w.world_clock.set_pace_scale(1.))
	await frames(.2)
	assert(row_for(a).is_empty() and w.named_hero_pairs.completed.size()==2)
	assert(w.utility_artifacts.summons.serial==serial+1)
	# The earlier actual historical state has no printed creature. Forward
	# creates exactly one, rewind returns to the same uncommitted encounter.
	assert(w.restore_meadow_profile(historical.state))
	assert(not is_instance_valid(w.entities.get_entity(spawned_id)) and w.utility_artifacts.summons.serial==serial)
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
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and w.named_hero_pairs.completed.size()==2 and w.entities.count_live()==count+1)
	assert(w.utility_artifacts.summons.serial==serial+1)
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
	assert(w.entities.count_live()==count and row_for(a).phase=="MEET" and w.utility_artifacts.summons.serial==serial)
	print("PASS Ori actual catalogue clone encounter: illustrated show/point/giggle, one authoritative fox, independent player bank, interrupted stage and save migration; STOP, FORWARD and REWIND ",hz," ",root.size)
	quit()
