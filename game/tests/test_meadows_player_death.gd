extends "res://tests/test_meadows_yuki_console.gd"
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const FIRE:="FIRE_BREATH"
var hz:=60
var deaths:Array=[]
var recoveries:Array=[]

func sim(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame

func place(body:Node,at:Vector2):
	body.position=at
	body.motion.reset_on_surface(at,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._sync_projection()

func mode(s,value:String):
	var w=s.world
	w.hud.slot_selected=-1
	key(KEY_E)
	await frames(4)
	assert(w.ancient_console.eligible())
	await submit(s,w.ancient_console,"GAMEMODE "+value)
	assert(w.ancient_console.last_ok)
	key(KEY_ESCAPE)
	await frames(4)

func ignite(w,hero_at:=Vector2(690,450),fox_at:=Vector2(610,450)):
	var a=w.actor
	var fox=w._fox
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	fox.set_parameter("control_source","NONE")
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"PLAYER_DEATH_FIRE":{"ability_id":FIRE,"enabled":true,"protected":false}}}))
	place(a,hero_at)
	place(fox,fox_at)
	await sim(.1)
	assert(w.module_runtime.directed.request(fox,FIRE,a))
	await sim(.45)
	assert(a.thermal_state.get("mode")=="burn")

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("FULLSCREEN",cfg)
	var s=Session.instantiate()
	s.profile_path=path
	s.display_path=cfg
	root.add_child(s)
	current_scene=s
	await frames(12)
	var w=s.world
	var a=w.actor
	w.player_life.died.connect(func(id):deaths.append([id,a.get_parameter("health"),a.get_parameter("alive")]))
	w.player_life.recovered.connect(func(id):recoveries.append(id))
	assert(w.game_mode.mode=="ADVENTURE" and a.set_max_health(80))
	# Both terminals accept HARDCORE without granting flight or changing stats.
	await mode(s,"HARDCORE")
	assert(w.game_mode.mode=="HARDCORE" and not a.can_fly())
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	assert(saved.game_mode=="HARDCORE")
	var checkpoint:=FileAccess.get_file_as_bytes(path)
	assert(not checkpoint.is_empty())
	await mode(s,"SURVIVAL")
	assert(w.game_mode.mode=="ADVENTURE")
	var ids=w.entities.list_ids()
	var bag=w.backpack.items.duplicate()
	var control=a.control_snapshot()
	assert(a.record.set_parameter("health",2))
	await ignite(w)
	# Freeze at a genuine flame prior to the lethal tick.
	assert(w.world_clock.set_pace_scale(0.))
	w.world_clock.affects_luna=true
	await sim(1.2)
	assert(a.get_parameter("alive") and a.get_parameter("health")==2 and deaths.is_empty())
	assert(w.world_clock.set_pace_scale(1.))
	for i in hz*2:
		if w.player_life.active():break
		await physics_frame
	assert(w.player_life.active() and deaths==[[a.entity_id,0,false]] and not a.accepts_player_input())
	assert(not w.save_meadow_profile() and not w.return_to_luna())
	await sim(.9)
	assert(not w.player_life.active() and a.get_parameter("alive") and a.get_parameter("health")==80)
	assert(w.actor==a and w.entities.list_ids()==ids and w.backpack.items==bag and recoveries==[a.entity_id])
	assert(a.control_snapshot()==control and a.position.distance_to(w._entrance)<100.)
	assert(FileAccess.get_file_as_bytes(path)==checkpoint)
	# Recovery on the other real screen uses its own dry entrance.
	assert(Travel.move_to_address(w,a,"ET_DUPLICATION_LAKE_TEST"))
	place(a,Vector2(2600,660))
	assert(Travel.move_to_address(w,w._fox,"ET_DUPLICATION_LAKE_TEST"))
	assert(a.record.set_parameter("health",2))
	await ignite(w,Vector2(2600,660),Vector2(2520,660))
	for i in hz*2:
		if w.player_life.active():break
		await physics_frame
	assert(w.player_life.active() and deaths.size()==2)
	await sim(.9)
	assert(not w.player_life.active() and a.get_parameter("alive") and a.location_id=="ET_DUPLICATION_LAKE_TEST")
	assert(a.position.distance_to(Vector2(2310,665))<100. and recoveries.size()==2)
	# Restore the hardcore checkpoint through the ordinary menu command.
	assert(Profile.load_scene(s,path))
	await frames(12)
	s=current_scene
	w=s.world
	a=w.actor
	assert(w.game_mode.mode=="HARDCORE" and not a.can_fly())
	var dead:Array=[]
	w.player_life.died.connect(func(id):dead.append([id,a.get_parameter("health"),a.get_parameter("alive")]))
	assert(a.record.set_parameter("health",2))
	await ignite(w)
	for i in hz*2:
		if w.player_life.active():break
		await physics_frame
	assert(w.player_life.active() and dead==[[a.entity_id,0,false]])
	# Use process frames to inspect the terminal screen while physics is paused.
	await frames(ceili(hz*.8))
	assert(paused and w.player_life.terminal and w._pause_menu.visible and w._pause_menu.death_mode)
	assert(w._pause_menu._buttons.map(func(b):return b.text)==["Загрузить","В главное меню"])
	assert(not a.get_parameter("alive") and a.get_parameter("health")==0 and not w.save_meadow_profile())
	key(KEY_ESCAPE)
	await frames(5)
	assert(paused and w._pause_menu.visible)
	assert(FileAccess.get_file_as_bytes(path)==checkpoint)
	# The real load button starts a fresh session from the untouched checkpoint.
	var load_button:Button=w._pause_menu._buttons[0]
	click(s.game_rect().position+load_button.get_global_rect().get_center())
	await frames(12)
	assert(not paused and current_scene!=s and current_scene.world.actor.get_parameter("alive"))
	assert(current_scene.world.game_mode.mode=="HARDCORE" and FileAccess.get_file_as_bytes(path)==checkpoint)
	current_scene.queue_free()
	await frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".bak"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg))
	print("MEADOWS PLAYER DEATH OK: actual fire contact, zero HP, normal recovery, hardcore menu, untouched save")
	quit(0)
