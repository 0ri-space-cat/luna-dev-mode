extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Third:="QA_SPATIAL_TEMPLATE"
var w:Node
var host:Node
var hz:=30
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(body:Node,p:Vector2,h:=0.0):
	body.position=p
	body.location_id=w._entity_location(p)
	body.motion.reset_on_surface(p,h)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._sync_projection()
	if body==w.actor:w.reset_player_travel_trace()
func key(code:Key):
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		root.push_input(e,true)
func _test():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800) if hz==60 else Vector2i(1024,640)
	var kind:=OS.get_environment("LUNA_EPISODE")
	if kind.is_empty():kind="FOX_NAP"
	if kind in ["LIGHT_SECRET","TREE_REFUGE"]:
		host=Session.instantiate()
		host.location_catalog_path="res://tests/fixtures/meadow_forward_episodes_catalog.json"
		host.profile_path="user://episode_%d.json"%OS.get_process_id()
		host.display_path=host.profile_path+".cfg"
		root.add_child(host)
		current_scene=host
		await frames(9)
		w=host.world
	else:
		w=Entry.instantiate()
		w.profile_path="user://episode_%d.json"%OS.get_process_id()
		root.add_child(w)
		current_scene=w
	await frames(5)
	var a=w.actor
	var u=w.utility_artifacts
	var f=u.time_forward
	var actor_id:String=a.entity_id
	var path:String=w.profile_path
	var foods:String=""
	var foxes:Array[String]=[]
	if kind=="FOX_NAP":
		place(a,Vector2(650,470))
		assert(w.utility_artifacts.summons.spawn_plain("fox",1,{})==1)
		for id:String in w.entities.list_ids():
			var b=w.entities.get_entity(id)
			if b.record.category!="fox":continue
			assert(b.set_parameter("behavior_mode","IDLE") and b.set_parameter("ai_enabled",true))
			print("real fox fixture ",id," at ",b.position," height ",b.motion.elevation)
			foxes.append(id)
		assert(foxes.size()==2)
	elif kind=="GIANT_DONUT":
		place(a,Vector2(520,455))
		foods="TEST_EXISTING_DONUT"
		assert(is_instance_valid(w.create_meadow_consumable(foods,"DONUT",Vector2(400,470),0.)))
		assert(w.access.set_wand_mode("DEVELOPER"))
	elif kind=="SOLO_NAP":
		place(a,Vector2(650,470))
		w._fox.set_parameter("ai_enabled",false)
		# Forced potion rest must not become voluntary/wakeable.
		assert(a.try_fall_asleep(.25) and not a.wake_voluntary_rest() and not a.try_fall_asleep(1.,true))
		await frames(ceili(.4*hz))
	elif kind=="TREE_REFUGE":
		assert(Travel.move_to_address(w,w._fox,Third))
		place(w._fox,Vector2(5405,555),28.)
		w._fox.set_relation_cards({"LUNA":"HOSTILE"})
		assert(w._fox.set_parameter("behavior_mode","CHASE") and w._fox.set_parameter("ai_enabled",true))
		assert(Travel.move_to_address(w,a,Third))
		place(a,Vector2(5480,555),28.)
		assert(w.spatial.forward_refuges_for(Third).size()==1)
	elif kind=="LIGHT_SECRET":
		place(a,Vector2(450,440))
		assert(w.spatial.gate_by_id(w.LevelID,"QA_TEMPLATE_ENTER").forward=="LIGHT_SECRET")
		assert(w.spatial.gate_by_id(Third,"QA_UPPER_RETURN").forward=="BLOCKED")
	else:assert(false,kind)
	await frames(4)
	assert(a.motion.grounded and a.accepts_player_input())
	var ids:Array=w.entities.list_ids()
	var bag:Array=w.backpack.items.duplicate()
	assert(w.hud.activate_tool("time-button"))
	u.time_direction="FORWARD"
	w.world_clock.set_pace_scale(2.)
	w.world_clock.affects_luna=true
	f._rng.seed=31
	await frames(ceili(hz*.65))
	assert(w.save_meadow_profile())
	var disk:=FileAccess.get_file_as_bytes(path)
	key(KEY_E)
	assert(f.active() and not f.qa_disable_episodes)
	while f.active():await physics_frame
	print("episode ",f.episodes.outcome," completed ",f.last_result," location ",a.location_id," actor ",a.position," recent ",f.episodes.recent," failed ",f.episodes.failed)
	assert(f.last_result=="COMPLETED" and f.episodes.outcome==kind and f.episodes.recent.front()==kind)
	assert(w.actor==a and a.entity_id==actor_id and w.entities.list_ids()==ids and w.backpack.items==bag)
	assert(FileAccess.get_file_as_bytes(path)==disk)
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w,false),"",true,true))
	assert(Profile.valid_envelope(data) and data.forward_episodes.recent==[kind])
	var invalid:Dictionary=data.duplicate(true)
	invalid.forward_episodes.recent=["INVALID"]
	assert(not Profile.valid_envelope(invalid))
	if kind in ["FOX_NAP","SOLO_NAP"]:
		assert(a.get_parameter("asleep") and a.voluntary_rest and a.sleep_remaining>0.)
		if kind=="FOX_NAP":
			for id in foxes:
				var fox=w.entities.get_entity(id)
				assert(fox.get_parameter("asleep") and fox.position.distance_to(a.position)<150.,str(fox.position))
		assert(w.save_meadow_profile(),"Sleeping voluntary body must save through common preflight")
		assert(w.restore_meadow_profile(data))
		assert(w.actor.get_parameter("asleep") and w.actor.voluntary_rest)
		assert(w.utility_artifacts.time_forward.episodes.recent==[kind])
		w.apply_player_input(Vector2.RIGHT)
		assert(not w.actor.get_parameter("asleep") and not w.actor.voluntary_rest)
	elif kind=="GIANT_DONUT":
		var donut=w.entities.get_entity(foods)
		assert(float(donut.get_parameter("size"))>=1.4 and not donut.stowed and donut.get_parameter("portions")==1)
		assert(w.restore_meadow_profile(data))
		assert(float(w.entities.get_entity(foods).get_parameter("size"))>=1.4)
	elif kind=="TREE_REFUGE":
		assert(a.location_id==Third and a.motion.elevation==52. and a.motion.grounded)
		assert(w._fox.get_world_location_id()==Third)
		assert(w.restore_meadow_profile(data))
		assert(w.actor.location_id==Third and w.actor.motion.elevation==52. and w.actor.motion.grounded)
	elif kind=="LIGHT_SECRET":
		assert(a.location_id==Third and a.motion.elevation==52.)
		# Ordinary movement may still choose the actual protected gate, but
		# the episode controller is not allowed to use that passage itself.
		place(a,Vector2(5545,555),52.)
		key(KEY_E)
		assert(f.active() and not Travel.cross_autonomous_gate(w,a,"QA_UPPER_RETURN"))
		await frames(4*hz)
		assert(a.location_id==Third)
		key(KEY_ESCAPE)
		w._resume_meadows()
		place(a,Vector2(5545,555),52.)
		await frames(3)
		key(KEY_E)
		await frames(8)
		assert(a.location_id==w.LevelID)
	# Previous format has no episode policy history; migration is harmless.
	var legacy:Dictionary=data.duplicate(true)
	legacy.erase("forward_episodes")
	assert(Profile.valid_envelope(legacy))
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	current_scene.queue_free()
	await process_frame
	print("MEADOWS FORWARD EPISODES OK ",kind," ",hz)
	quit(0)
