extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Dino=preload("res://scripts/meadows/meadow_dinosaur_body.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const ID:="QA_FATAL_DINO"
const TOKEN:="QA_DINO_ASHES"
var w:Node
var fps:=60
var events:Array=[]
func _initialize()->void:call_deferred("_test")
func frames(seconds:float)->void:
	for i in ceili(seconds*fps):await physics_frame
	await process_frame
func move(body:Node,point:Vector2)->void:
	body.position=point
	body.location_id=w._entity_location(point)
	body.motion.reset_on_surface(point,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._sync_projection()
func new_world()->Node:
	var scene=Entry.instantiate()
	scene.authored_dinosaurs.assign([{"id":ID,"point":Vector2(900,415),"location":scene.LevelID}])
	scene.profile_path="user://dino_lethal_%d_%d.json"%[fps,root.size.x]
	root.add_child(scene)
	return scene
func hold_self()->void:
	var point:Vector2=w._hack_pick_rect(w.actor).get_center()
	var e:=InputEventMouseButton.new()
	e.position=point
	e.button_index=MOUSE_BUTTON_RIGHT
	e.pressed=true
	w._input(e)
	w._step_self_hack(3.21)
	e.pressed=false
	w._input(e)
func near_dino(d:Node)->void:
	var gap:float=d.foot_radius()+w.actor.foot_radius()
	move(w.actor,d.position-Vector2(gap+.5,0))
func _test()->void:
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	w=new_world()
	current_scene=w
	await frames(.2)
	var ecology=w.utility_artifacts.antimemetic
	var hero=w.actor
	var d=w.entities.get_entity(ID)
	var ids=w.entities.list_ids()
	var bag=w.backpack.items.duplicate()
	ecology.dinosaur_caught.connect(func(id,who,outcome):events.append([id,who,outcome]))
	assert(ecology.awaken_sight_from_toffi())
	d.set_parameter("behavior_mode","IDLE")
	move(d,Vector2(900,415))
	w.set_luna_eyes(false)
	near_dino(d)
	await frames(.15)
	assert(events.is_empty() and hero.get_parameter("alive"))
	# Busy time-forward is not armor. With the already resolved contact
	# the same life controller must cancel the session immediately.
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	assert(w.utility_artifacts.time_forward.begin())
	assert(w.utility_artifacts.time_forward.active())
	w.set_luna_eyes(true)
	for i in fps:
		if w.player_life.active():break
		await physics_frame
	assert(events==[[ID,hero.entity_id,"DEATH"]] and w.player_life.active() and not w.utility_artifacts.time_forward.active())
	assert(not hero.get_parameter("alive") and hero.get_parameter("health")==0)
	# The normal respawn point is now occupied by the *danger zone*, not
	# merely physical overlap. Find dry support outside every reveal radius.
	move(d,w._entrance+Vector2(80,0))
	await frames(.9)
	assert(not w.player_life.active() and hero.get_parameter("alive") and ecology.safe_recovery_point(hero.position,w.LevelID))
	assert(hero.position.distance_to(w._entrance)>100. and hero.get_world_location_id()==w.LevelID)
	assert(w.entities.list_ids()==ids and w.backpack.items==bag and w.actor==hero)
	# Same physical creature and same normal controls; one genuine ash stamp
	# prevents the fatal encounter even under HARDCORE.
	w.set_luna_eyes(false)
	move(d,Vector2(900,415))
	move(hero,Vector2(610,444))
	await frames(.2)
	assert(hero.record.set_component("ABILITY_BANK",{"instances":{TOKEN:{"ability_id":"FROM_ASHES","enabled":true,"protected":false}}}))
	assert(w.utility_artifacts.reality_stamp.load_template(TOKEN))
	assert(w.hud.activate_tool("stamp"))
	w.cam.position_smoothing_enabled=false
	w.set_luna_eyes(true)
	await frames(.1)
	hold_self()
	assert(hero.temporary_ability=="FROM_ASHES")
	w.set_luna_eyes(false)
	await frames(2.1)
	assert(w.game_mode.set_mode("HARDCORE") and not hero.can_fly())
	near_dino(d)
	w.set_luna_eyes(true)
	for i in fps:
		if events.size()==2:break
		await physics_frame
	assert(events[1]==[ID,hero.entity_id,"REBORN"] and hero.get_parameter("alive") and not w.player_life.active())
	assert(w.module_runtime.ashes.spent(hero) and hero.get_parameter("health")==ceili(float(hero.get_parameter("max_health"))*.15))
	w.set_luna_eyes(false)
	var cooldown:float=d.catch_cooldown
	assert(cooldown>1.8)
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.5)
	assert(is_equal_approx(d.catch_cooldown,cooldown))
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.save_meadow_profile())
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(saved.dinosaur_cooldowns.has(ID) and saved.from_ashes.has(hero.entity_id))
	var saved_bytes:=FileAccess.get_file_as_bytes(w.profile_path)
	var old=w
	var restored=new_world()
	assert(restored.restore_meadow_profile(saved))
	w=restored
	current_scene=w
	old.queue_free()
	await frames(.12)
	hero=w.actor
	d=w.entities.get_entity(ID)
	ecology=w.utility_artifacts.antimemetic
	assert(d.catch_cooldown>1.5 and not d.attention.pursuing and not d.visible)
	assert(w.game_mode.mode=="HARDCORE" and w.module_runtime.ashes.spent(hero) and hero.temporary_ability=="FROM_ASHES")
	assert(not ecology.restore_cooldowns({ID:Dino.CONTACT_RECOVERY+1.}))
	assert(not ecology.restore_cooldowns({"NONEXISTENT":1.}))
	assert(d.catch_cooldown>1.5)
	ecology.dinosaur_caught.connect(func(id,who,outcome):events.append([id,who,outcome]))
	await frames(2.1)
	assert(d.catch_cooldown==0.)
	move(d,Vector2(900,415))
	near_dino(d)
	w.set_luna_eyes(true)
	for i in fps:
		if w.player_life.active():break
		await physics_frame
	assert(events.size()==3 and events[2]==[ID,hero.entity_id,"DEATH"])
	assert(hero.get_parameter("health")==0 and not hero.get_parameter("alive"))
	assert(not w.save_meadow_profile())
	await frames(.72)
	assert(paused and w.player_life.terminal and w._pause_menu.death_mode)
	assert(FileAccess.get_file_as_bytes(w.profile_path)==saved_bytes)
	paused=false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.profile_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.profile_path+".bak"))
	w.queue_free()
	await process_frame
	print("MEADOWS ANTIMEMETIC LETHAL OK: contact, busy tool, safe recovery, real self stamp, saved recovery and hardcore")
	quit(0)
