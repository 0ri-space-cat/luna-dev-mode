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
func place(b:Node,p:Vector2):
	assert(Travel._place(w,b,p,0.,w._entity_location(p)),str([b.entity_id,p]))
func make(key:String,slot:int,p:Vector2)->String:
	var id:=Registry.base_id(key) if slot==0 else Registry.copy_id(key,slot)
	var b:Hero=w.spawn_named_hero(key,p,0.,id) as Hero
	assert(is_instance_valid(b),str([key,slot,p]))
	b.walk_remaining=3.
	b.walk_heading=Vector2.ZERO
	return id
func body(id:String)->Hero:return w.entities.get_entity(id) as Hero
func stage()->Dictionary:return w.named_hero_pairs.snapshot(w)
func same_stage(a:Dictionary,b:Dictionary)->bool:
	if a.completed.keys()!=b.completed.keys() or a.retry.keys()!=b.retry.keys() or a.active.size()!=b.active.size():return false
	for id:String in a.completed:
		if int(a.completed[id])!=int(b.completed[id]):return false
	for id:String in a.retry:
		if not is_equal_approx(float(a.retry[id]),float(b.retry[id])):return false
	for i in a.active.size():
		var x:Dictionary=a.active[i]
		var y:Dictionary=b.active[i]
		if x.a!=y.a or x.b!=y.b or x.phase!=y.phase or int(x.side)!=int(y.side) or int(x.revision)!=int(y.revision) or x.get("high","")!=y.get("high","") or not is_equal_approx(float(x.remaining),float(y.remaining)):return false
	return true

func row_for(id:String)->Dictionary:
	for row:Dictionary in w.named_hero_pairs.active:
		if id in [row.a,row.b]:return row
	return {}
func assert_unique():
	var seen:Dictionary={}
	for row:Dictionary in w.named_hero_pairs.active:
		assert(not seen.has(row.a) and not seen.has(row.b))
		seen[row.a]=true
		seen[row.b]=true
		assert(body(row.a).record.category==body(row.b).record.category and body(row.a).location_id==body(row.b).location_id)
func tap(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		e.physical_keycode=code
		root.push_input(e,true)
func _test():
	# A short middle edge must not consume two possible disjoint meetings;
	# here greedily choosing B:C would strand A and D.
	var names:Array[String]=["A","B","C","D"]
	var graph:Dictionary={"A:B":{"a":"A","b":"B","distance":25.},"B:C":{"a":"B","b":"C","distance":1.},"C:D":{"a":"C","b":"D","distance":25.}}
	var best:Dictionary=Pairs._matching(names,graph,15,{})
	assert(best.count==2 and best.signature=="A:B|C:D|")
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://named_pairs_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.25)
	w=host.world
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(230,440))
	place(w._fox,Vector2(540,575))
	assert(w._fox.set_parameter("ai_enabled",false))
	var la:=make("leya",0,Vector2(300,460))
	var lb:=make("leya",1,Vector2(480,460))
	var lc:=make("leya",2,Vector2(820,460))
	var ld:=make("leya",3,Vector2(1000,460))
	var odd:=make("leya",4,Vector2(650,543))
	var ta:=make("toffi",0,Vector2(340,375))
	var tb:=make("toffi",1,Vector2(470,375))
	if OS.get_environment("LUNA_MOVIE_MARKERS")=="1":print("VIDEO_BEGIN pairs ",Engine.get_process_frames())
	var before_dist:=body(la).position.distance_to(body(lb).position)
	assert(before_dist>154.)
	var before_a:=body(la).position
	var before_b:=body(lb).position
	var walked:=false
	for i in ceili(hz*.16):
		await physics_frame
		walked=walked or body(la).get_meta(&"named_hero_visual").active_cel>=0
	assert_unique()
	assert(w.named_hero_pairs.active.size()==3,str(stage()))
	assert(row_for(la).get("b")==lb and row_for(lc).get("b")==ld and row_for(ta).get("b")==tb,str(stage()))
	assert(row_for(odd).is_empty() and not body(odd).meeting_hold)
	assert(body(la).position.distance_to(body(lb).position)<before_dist,str([before_dist,body(la).position,body(lb).position,row_for(la)]))
	assert(body(la).position.x>before_a.x and body(lb).position.x<before_b.x)
	assert(walked,str([body(la).position,row_for(la)]))
	for i in hz*4:
		if row_for(la).get("phase")=="MEET" and row_for(ta).get("phase")=="MEET" and row_for(lc).get("phase")=="MEET":break
		await physics_frame
	assert(row_for(la).get("phase")=="MEET" and row_for(ta).get("phase")=="MEET" and row_for(lc).get("phase")=="MEET",str(stage()))
	await process_frame
	assert(body(la).meeting_reaction=="POINT_AND_JUMP" and body(ta).meeting_reaction=="HUG")
	assert(body(la).meeting_face.dot(body(lb).meeting_face)<-.99)
	assert(body(la).get_meta(&"named_hero_visual").active_cel==-1)
	await frames(.38)
	assert(body(la).get_meta(&"named_hero_visual")._sprite.texture.resource_path.ends_with("/encounter/point.webp"))
	assert(body(lb).get_meta(&"named_hero_visual")._sprite.flip_h!=body(la).get_meta(&"named_hero_visual")._sprite.flip_h)
	assert(body(ta).meeting_pose=="hug_high" and body(tb).meeting_pose=="hug_low")
	assert(body(ta).get_meta(&"named_hero_visual")._sprite.texture.resource_path.ends_with("/encounter/hug_high.webp"))
	assert(body(tb).get_meta(&"named_hero_visual")._sprite.texture.resource_path.ends_with("/encounter/hug_low.webp"))
	assert(body(ta).get_meta(&"named_hero_visual")._sprite.flip_h!=body(tb).get_meta(&"named_hero_visual")._sprite.flip_h)
	assert(absf(body(ta).position.distance_to(body(tb).position)-54.*Pairs.Bank.stature("toffi"))<5.)
	if OS.get_environment("LUNA_MOVIE_MARKERS")=="1":print("VIDEO_END pairs ",Engine.get_process_frames())
	assert(w.world_clock.set_pace_scale(0.))
	var stopped:=stage()
	var p:=body(la).position
	await frames(.5)
	assert(stage()==stopped and body(la).position.is_equal_approx(p))
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(same_stage(saved.world.named_hero_pairs,stopped),str([saved.world.named_hero_pairs,stopped]))
	var invalid:Dictionary=saved.duplicate(true)
	invalid.world.named_hero_pairs.active[1].a=invalid.world.named_hero_pairs.active[0].a
	assert(not w.restore_meadow_profile(invalid) and stage()==stopped)
	invalid=saved.duplicate(true)
	invalid.world.named_hero_pairs.active[0].remaining=-1.
	assert(not w.restore_meadow_profile(invalid) and stage()==stopped)
	invalid=saved.duplicate(true)
	invalid.world.named_hero_pairs.active[0].b="MEADOWS_NAMED_TOFFI"
	assert(not w.restore_meadow_profile(invalid) and stage()==stopped)
	assert(w.restore_meadow_profile(saved))
	assert(same_stage(stage(),stopped) and body(la).meeting_hold and body(ta).meeting_reaction=="HUG")
	assert(w.world_clock.set_pace_scale(1.))
	# Keep a genuine checkpoint while all three meetings are still active.
	w.world_history.reset()
	await frames(.10)
	var historical:Dictionary=w.world_history.selection(.05)
	assert(not historical.is_empty() and historical.state.world.named_hero_pairs.active.size()==3,str(historical.keys()))
	var jumped:Dictionary={}
	var hop_art:Dictionary={}
	var hop_positions:Dictionary={}
	var hop_travel:Dictionary={}
	var jump_counts:Dictionary={}
	var toffi_retreat:=false
	for id:String in [la,lb,lc,ld]:
		jump_counts[id]=0
		body(id).jumped.connect(func():jump_counts[id]+=1)
	var midair:Dictionary={}
	for i in hz*7:
		if w.named_hero_pairs.active.is_empty():break
		await physics_frame
		if row_for(ta).get("phase")=="UNHUG" and body(ta).position.distance_to(body(tb).position)>65.:toffi_retreat=true
		for id:String in [la,lb,lc,ld]:
			var b:=body(id)
			if row_for(id).get("phase")=="HOP" and not b.motion.grounded:
				jumped[id]=true
				if not hop_positions.has(id):hop_positions[id]=b.position
				hop_travel[id]=maxf(float(hop_travel.get(id,0.)),b.position.distance_to(hop_positions[id]))
				var art:Node=b.get_meta(&"named_hero_visual")
				if art._sprite.texture.resource_path.ends_with("/encounter/hop.webp"):
					hop_art[id]=true
					assert(art.registered_foot().distance_to(Vector2(0,-b.motion.elevation))<.01)
				if midair.is_empty() and b.motion.elevation>5.:
					midair=Profile.make(w)
	assert(jumped.size()==4 and hop_art.size()==4,str([jumped,hop_art,stage()]))
	assert(toffi_retreat,"Toffi must physically separate after opening arms")
	assert(jump_counts.values().all(func(n):return n>=2),str(jump_counts))
	assert(hop_travel.values().all(func(d):return d>15.),str(hop_travel))
	assert(not midair.is_empty() and midair.world.named_hero_pairs.active.any(func(row):return row.phase=="HOP"))
	assert(w.named_hero_pairs.completed.size()==6 and w.named_hero_pairs.active.is_empty(),str(stage()))
	assert(not body(odd).meeting_hold and not w.named_hero_pairs.completed.has(odd))
	# An odd actor can meet a newly created one, not steal an existing or
	# completed pair. Transfer their partner to another real region midway.
	place(body(odd),Vector2(590,493))
	body(odd).walk_remaining=3.
	body(odd).walk_heading=Vector2.ZERO
	var newcomer:=make("leya",5,Vector2(770,493))
	await frames(.10)
	assert(row_for(odd).get("b")==newcomer and w.named_hero_pairs.active.size()==1)
	assert(Travel._place(w,body(newcomer),Vector2(5180,420),0.,w._entity_location(Vector2(5180,420))))
	await frames(.10)
	assert(w.named_hero_pairs.active.is_empty() and not body(odd).meeting_goal.is_finite() and not w.named_hero_pairs.completed.has(odd))
	assert(w.named_hero_pairs.retry.has(odd) and w.named_hero_pairs.retry.has(newcomer))
	# Old profiles without the new state load as fresh, without inventing a
	# completed performance; fully saved interrupted meetings stay pending.
	var after:Dictionary=Profile.make(w)
	assert(w.restore_meadow_profile(after))
	assert(w.named_hero_pairs.completed.size()==6 and row_for(odd).is_empty())
	var rehearsal:Dictionary=after.duplicate(true)
	rehearsal.world.named_hero_pairs.completed[la]=0
	assert(w.restore_meadow_profile(rehearsal) and not w.named_hero_pairs.completed.has(la) and w.named_hero_pairs.completed.size()==5)
	var future:Dictionary=after.duplicate(true)
	future.world.named_hero_pairs.completed[la]=99
	assert(not w.restore_meadow_profile(future))
	var staged_toffi:Dictionary=after.duplicate(true)
	staged_toffi.world.named_hero_pairs.completed[ta]=0
	staged_toffi.world.named_hero_pairs.completed[tb]=0
	assert(w.restore_meadow_profile(staged_toffi) and not w.named_hero_pairs.completed.has(ta) and not w.named_hero_pairs.completed.has(tb))
	var legacy:Dictionary=after.duplicate(true)
	legacy.world.erase("named_hero_pairs")
	assert(w.restore_meadow_profile(legacy) and w.named_hero_pairs.completed.is_empty())
	# Restore the captured historical profile; it is the real history record,
	# not a second hand-built state list.
	# Check an actual mid-hop save, then resume the indexed historical record.
	assert(w.restore_meadow_profile(midair))
	assert(w.named_hero_pairs.active.any(func(row):return row.phase=="HOP") and (not body(la).motion.grounded or not body(lb).motion.grounded or not body(lc).motion.grounded or not body(ld).motion.grounded))
	assert(w.restore_meadow_profile(historical.state))
	assert(w.named_hero_pairs.active.size()==3 and body(la).meeting_hold)
	# Exercise the exact same time-button route as the game. It simulates a
	# real hour, not a second fake encounter timer, then restores history.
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
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and w.named_hero_pairs.completed.size()==6 and w.entities.count_live()==count,str(stage()))
	assert(w.world_clock.set_pace_scale(1.))
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	assert(w.named_hero_pairs.active.size()==3 and w.entities.count_live()==count and w.named_hero_pairs.completed.is_empty(),str(stage()))
	# Runtime retirement/reuse is separate from the protected wand delete
	# button. A recycled ID cannot retain the previous actor's reserved pair.
	var old:=body(la)
	var old_pos:=old.position
	var other_pair:Dictionary=row_for(lc).duplicate(true)
	w.fire.untrack_body(old)
	w.entities.unregister_entity(la)
	old.free()
	var removed_state:=stage()
	assert(removed_state.active.size()==2 and removed_state.retry.has(lb))
	assert(is_instance_valid(w.spawn_named_hero("leya",old_pos,0.,la)))
	assert(row_for(la).is_empty() and row_for(lb).is_empty() and row_for(lc)==other_pair)
	assert(w.named_hero_pairs.retry.has(lb) and not w.named_hero_pairs.completed.has(la))
	print("PASS named hero pairs: mutual exclusive nearest pairs, physical approach, real pointing, repeated moving hops, complementary physically aligned hug and release, odd + new, STOP, corrupt / live profile and history, cross-region interruption, FORWARD and REWIND ",hz," ",root.size)
	quit()
