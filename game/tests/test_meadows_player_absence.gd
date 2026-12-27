extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
var w:Node
var host:Node
var hz:=60
var events:Array[bool]=[]
var specs:Array[Dictionary]=[]
func _initialize()->void:call_deferred("_test")
func frames(n:int)->void:
	for i in n:await physics_frame
	await process_frame
func seconds(t:float)->void:await frames(roundi(t*hz))
func key(code:Key)->void:
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		w.get_viewport().push_input(e,true)
func place(p:Vector2)->void:
	w.actor.position=p
	w.actor.motion.reset_on_surface(p,0.)
	w.actor.velocity=Vector2.ZERO
	w.actor._impulse_velocity=Vector2.ZERO
	w.actor.direction=Vector2.ZERO
	w.actor._sync_projection()
	w.reset_player_travel_trace()
func gate(id:String,rule:String,bounds:Rect2,region:String)->Dictionary:
	return {"id":id,"location":region,"bounds":bounds,"height":110.0,"open_when":rule}
func solid(id:String)->bool:return w.observation_gates.is_solid(id)
func _test()->void:
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	if OS.get_environment("LUNA_PRESENCE_HOST")=="1":
		host=Session.instantiate()
		host.profile_path="user://absence_%d.json"%OS.get_process_id()
		host.display_path="user://absence_display_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
	else:
		w=Entry.instantiate()
		w.profile_path="user://absence_%d.json"%OS.get_process_id()
		root.add_child(w)
		current_scene=w
	await frames(6)
	var a=w.actor
	var u=w.utility_artifacts
	u.time_forward.qa_short_interval=true
	var a_id:String=a.entity_id
	var control:Dictionary=a.control_snapshot()
	var before_ids:Array=w.entities.list_ids()
	var before_bag:Array=w.backpack.items.duplicate()
	var eye_id:="EYE_DOOR"
	var shy_id:="SHY_DOOR"
	specs=[gate(shy_id,"PLAYER_ABSENT",Rect2(640,380,12,146),w.LevelID),gate(eye_id,"EYES_CLOSED",Rect2(835,395,10,90),w.LevelID),gate("LAKE_SHY","PLAYER_ABSENT",Rect2(2680,612,12,104),Lake.ID)]
	w.authored_observation_gates.assign(specs)
	for spec in specs:assert(w.observation_gates.register_spec(spec),str(spec))
	w.player_presence_changed.connect(func(present:bool):events.append(present))
	place(Vector2(560,450))
	assert(w.player_is_present() and solid(shy_id) and solid(eye_id))
	# All other perception channels stay independent of presence.
	w.set_luna_eyes(false)
	await seconds(.35)
	assert(w.player_is_present() and solid(shy_id) and not solid(eye_id))
	w.set_luna_eyes(true)
	u.camera_locked=true
	await seconds(.35)
	assert(w.player_is_present() and solid(shy_id) and solid(eye_id))
	u.camera_locked=false
	assert(w.hud.activate_tool("time-button"))
	u.time_direction="FORWARD"
	w.world_clock.set_mode("NORMAL")
	u.time_forward._rng.seed=77
	# Actual Q, not a forged presence bit. Door opens through collision logic.
	var history_count:int=w.world_history.count()
	key(KEY_Q)
	assert(not w.player_is_present() and events==[false])
	assert(not w.save_meadow_profile())
	assert(not Travel.cross_autonomous_gate(w,a,w.duplication_lake.GATE_TO_LAKE),"Cannot teleport from arbitrary point")
	await seconds(.4)
	assert(w.world_history.count()==history_count)
	assert(not solid(shy_id) and solid(eye_id) and not solid("LAKE_SHY"))
	var row:Dictionary=w.observation_gates.entries[shy_id]
	assert(row.collider.collision_layer==0 and not w._walls.has(row.wall))
	assert(a.control_snapshot()==control and w.observer.luna_eyes_open)
	# Closing safely waits if Luna or a physical body is in the threshold.
	place(row.wall.bounds.get_center())
	key(KEY_ESCAPE)
	assert(w.player_is_present() and events==[false,true] and paused)
	w._resume_meadows()
	await seconds(1.3)
	assert(not solid(shy_id),"Do not close on Luna")
	assert(solid("LAKE_SHY"),"Remote opted-in door also returns to normal")
	# The new mechanic's ordinary state is captured by the actual profile.
	var previous:Dictionary=w.world_history.selection(.1)
	assert(not previous.is_empty())
	var history_state:Dictionary=w.world_history.checkpoint(previous)
	assert(history_state.observation_gates[shy_id].solid==false)
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w,false),"",true,true))
	assert(Profile.valid_envelope(data) and data.observation_gates[shy_id].solid==false)
	var restored=Entry.instantiate()
	restored.authored_observation_gates.assign(specs)
	root.add_child(restored)
	assert(restored.restore_meadow_profile(data) and restored.player_is_present())
	assert(not restored.observation_gates.is_solid(shy_id))
	assert(restored.restore_meadow_profile(history_state) and restored.player_is_present())
	assert(not restored.observation_gates.is_solid(shy_id))
	restored.queue_free()
	place(Vector2(560,450))
	await seconds(.4)
	assert(solid(shy_id) and row.collider.collision_layer!=0 and w._walls.has(row.wall))
	# Real autonomous walks at the existing physical gates, both directions.
	# Start on reachable dry support, never on the destination region.
	var ranges:Array[Vector2]=[Vector2(1128,335),Vector2(2310,665)]
	var expected:Array[String]=[Lake.ID,w.LevelID]
	for i in 2:
		place(ranges[i])
		if i==1:assert(a.get_world_location_id()==Lake.ID)
		u.time_forward._rng.seed=31
		var start:Vector2=a.position
		var old_location:String=a.get_world_location_id()
		assert(old_location!=expected[i])
		key(KEY_Q)
		assert(u.time_forward.active() and not w.player_is_present())
		var dist:=0.0
		var last:Vector2=start
		var crossed:=false
		for j in range(ceili(6.3*hz)):
			await physics_frame
			if a.get_world_location_id()==old_location:
				dist+=last.distance_to(a.position)
				last=a.position
			elif not crossed:
				crossed=true
				assert(u.time_forward.active(),"Presence must remain absent across the gate")
				assert(a.get_world_location_id()==expected[i])
				assert(last.distance_to(w.spatial.gate_by_id(old_location,w.duplication_lake.GATE_TO_LAKE if i==0 else w.duplication_lake.GATE_TO_MEADOW).point)<28.)
			if not u.time_forward.active():break
		print("autonomous crossing ",old_location," -> ",a.get_world_location_id()," walked ",dist," events ",events)
		assert(crossed and dist>9.0 and w.player_is_present() and not u.time_forward.active())
		assert(a==w.actor and a.entity_id==a_id and a.control_snapshot()==control)
		assert(w.entities.list_ids()==before_ids and w.backpack.items==before_bag)
	assert(events==[false,true,false,true,false,true])
	assert(w.save_meadow_profile())
	# A real resident occupying the destination prevents the same crossing.
	# No teleport to another guessed position, no new actor, and no frozen input.
	var blocker=w._fox
	blocker.set_parameter("behavior_mode","IDLE")
	blocker.set_parameter("ai_enabled",false)
	# Fixture: place the existing live fox on a known free support before
	# testing the actual address move, independent of its random prior AI.
	blocker.position=Vector2(310,360)
	blocker.motion.reset_on_surface(blocker.position,0.0)
	blocker.velocity=Vector2.ZERO
	blocker._impulse_velocity=Vector2.ZERO
	blocker._sync_projection()
	await frames(2)
	assert(Travel.available(w,blocker,true),"Blocker must be a live grounded physical resident")
	assert(Travel.move_to_address(w,blocker,Lake.ID),"Existing fox must occupy the exact destination")
	place(ranges[0])
	u.time_forward._rng.seed=31
	key(KEY_Q)
	assert(u.time_forward.active())
	await seconds(6.3)
	assert(a.get_world_location_id()==w.LevelID and w.player_is_present())
	assert(events==[false,true,false,true,false,true,false,true])
	assert(w.actor==a and blocker.get_world_location_id()==Lake.ID)
	# STOP does not simulate absence or emit a false puzzle event.
	w.world_clock.set_pace_scale(0.)
	key(KEY_Q)
	assert(w.player_is_present() and events.size()==8)
	w.world_clock.set_pace_scale(1.)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.profile_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.profile_path+".bak"))
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	print("MEADOWS PLAYER ABSENCE OK ",hz," ",root.size)
	quit(0)
