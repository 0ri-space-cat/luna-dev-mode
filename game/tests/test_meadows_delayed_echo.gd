extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Reg=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Echo=preload("res://scripts/meadows/meadow_delayed_echo.gd")
var w:Node
var hz:=60
var origin_id:String
var ids:Array[String]=[]
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func body(id:String)->Node:return w.entities.get_entity(id)
func spawn(id:String,p:Vector2)->Node:
	var b:Node=w.spawn_named_hero("chibi",p,0.,id)
	assert(is_instance_valid(b),str([id,p]))
	assert(Travel._place(w,b,p,0.,w._entity_location(p)))
	b.walk_remaining=4.
	b.walk_heading=Vector2.ZERO
	return b
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.profile_path="user://echo_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	origin_id=Reg.base_id("chibi")
	for i in [1,2,3]:ids.append(Reg.copy_id("chibi",i))
	var source:=spawn(origin_id,Vector2(470,420))
	for i in 3:spawn(ids[i],Vector2(470,470.+i*42.))
	await frames(.1)
	# Different stable offsets; invalid source-as-follower, missing body and
	# out-of-range delays cannot alter this actual NPC group.
	assert(not w.delayed_echo.start(w,origin_id,{origin_id:.5}))
	assert(not w.delayed_echo.start(w,origin_id,{ids[0]:.1}))
	assert(not w.delayed_echo.start(w,origin_id,{"missing":.5}))
	assert(w.delayed_echo.start(w,origin_id,{ids[0]:.5,ids[1]:1.,ids[2]:1.5}))
	assert(not w.delayed_echo.start(w,ids[0],{origin_id:.5}))
	var positions:Dictionary={origin_id:source.position}
	for id:String in ids:positions[id]=body(id).position
	source.walk_heading=Vector2.RIGHT
	source.walk_remaining=4.
	var first:Dictionary={}
	for i in hz*2:
		await physics_frame
		for id:String in [origin_id]+ids:
			if not first.has(id) and body(id).position.distance_to(positions[id])>1.5:first[id]=float(i)/hz
		if first.size()==4:break
	assert(first.size()==4,str(first))
	for i in 3:
		assert(absf((first[ids[i]]-first[origin_id])-[.5,1.,1.5][i])<.13,str(first))
		assert(body(ids[i]).echo_active and body(ids[i]).position.y==Vector2(positions[ids[i]]).y)
	assert(w.actor.entity_id==w.ENTITY_ID and w.active_character_key()=="LUNA")
	# STOP does not consume any delay, change body positions or run commands.
	assert(w.world_clock.set_pace_scale(0.))
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	var freeze:Dictionary=w.delayed_echo.snapshot()
	var before:Vector2=body(ids[0]).position
	await frames(.25)
	assert(w.delayed_echo.snapshot()==freeze and body(ids[0]).position==before)
	# Bad snapshot rejected before any live group changes.
	var invalid:=snapshot.duplicate(true)
	invalid.world.delayed_echo[origin_id].followers[ids[0]].delay=9.
	assert(not w.restore_meadow_profile(invalid) and w.delayed_echo.snapshot()==freeze)
	assert(w.restore_meadow_profile(snapshot))
	await frames(.1)
	assert(w.delayed_echo.snapshot()==freeze and body(ids[0]).position==before)
	assert(w.world_clock.set_pace_scale(1.))
	# New source movement is a delayed command, not a copied destination.
	source=body(origin_id)
	source.walk_heading=Vector2.LEFT
	source.walk_remaining=4.
	body(ids[0]).root_remaining=.65
	var rooted:Vector2=body(ids[0]).position
	await frames(.55)
	assert(body(ids[0]).position.distance_to(rooted)<2. and body(ids[1]).position!=rooted)
	await frames(1.25)
	for id:String in ids:assert(body(id).echo_heading.x<-.8,str([id,body(id).echo_heading]))
	# Real source jump is captured by the native signal, then reproduced once.
	source.walk_heading=Vector2.ZERO
	source.walk_remaining=3.
	await frames(1.8)
	assert(source.motion.grounded)
	source.jump()
	var leaps:Dictionary={}
	for i in hz*3:
		await physics_frame
		for id:String in ids:
			if not leaps.has(id) and not body(id).motion.grounded:leaps[id]=float(i)/hz
		if leaps.size()==3:break
	assert(leaps.size()==3,str(leaps))
	for i in 3:assert(absf(leaps[ids[i]]-[.5,1.,1.5][i])<.15,str(leaps))
	# A newborn follower joins an ongoing group and waits its own full delay;
	# it cannot replay old jumps or inherit a physical position.
	await frames(1.0)
	var newborn_id:=Reg.copy_id("chibi",4)
	var newborn:=spawn(newborn_id,Vector2(470,600.))
	var born:Vector2=newborn.position
	assert(w.delayed_echo.attach(w,origin_id,newborn_id))
	var own_delay:float=w.delayed_echo.groups[origin_id].followers[newborn_id].delay
	assert(own_delay>=.5 and own_delay<=1.5)
	source.walk_heading=Vector2.RIGHT
	source.walk_remaining=4.
	var movement_time:=-1.
	for i in hz*2:
		await physics_frame
		assert(newborn.motion.grounded)
		if newborn.position.distance_to(born)>1.5:
			movement_time=float(i)/hz
			break
	assert(absf(movement_time-own_delay)<.15,str([movement_time,own_delay]))
	ids.append(newborn_id)
	# Exercise the real world history transaction; the same permanent body IDs
	# and all four individually stored delays survive the replaced scene.
	w.world_history.reset()
	await frames(.10)
	var recorded_delays:Dictionary={}
	for id:String in ids:recorded_delays[id]=w.delayed_echo.groups[origin_id].followers[id].delay
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	var motion:=InputEventMouseMotion.new()
	motion.position=host.frame.position+w.hud.tool_center()*host.frame.size/Vector2(host.game_viewport.size)
	root.push_input(motion,true)
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=KEY_E
		e.physical_keycode=KEY_E
		root.push_input(e,true)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED")
	assert(w.world_clock.set_pace_scale(1.))
	w.utility_artifacts.time_direction="REWIND"
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=KEY_E
		e.physical_keycode=KEY_E
		root.push_input(e,true)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	source=body(origin_id)
	assert(w.delayed_echo.groups.has(origin_id))
	for id:String in ids:
		assert(body(id).echo_active and is_equal_approx(w.delayed_echo.groups[origin_id].followers[id].delay,recorded_delays[id]))
	# Removal/stow releases the follower drives, no phantom commander
	# or destructive deletion and no assumption about saved personalities.
	source.set_stowed(true)
	await frames(.15)
	assert(w.delayed_echo.groups.is_empty())
	for id:String in ids:assert(is_instance_valid(body(id)) and not body(id).echo_active)
	print("PASS delayed echo, true NPC movement/jump offsets 0.5/1/1.5, STOP, saved pending commands, physical root, newborn, actual forward/rewind, invalid state and source removal ",hz," ",root.size," first=",first," jumps=",leaps)
	quit()
