extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const ID:="MEADOW_BREAKABLE_TEST"
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(b:Node,p:Vector2,h:=0.0,speed:=0.0):
	b.position=p
	b.motion.reset_on_surface(p,0.0)
	b.motion.elevation=h
	b.motion.vertical_speed=speed
	b.motion.grounded=h==0.0 and speed==0.0
	b.motion.landing_contact=Vector3.INF
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b.direction=Vector2.ZERO
	b._sync_projection()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	if OS.get_environment("LUNA_TERRAIN_HOST")=="1":
		host=Session.instantiate()
		host.profile_path="user://stomp_%d.json"%OS.get_process_id()
		host.display_path="user://stomp_display_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
	else:
		w=Entry.instantiate()
		w.qa_breakable_enabled=true
		w.profile_path="user://stomp_%d.json"%OS.get_process_id()
		root.add_child(w)
	await frames(5)
	var terrain=w.breakable_terrain
	var hero=w.actor
	var fox=w._fox
	var bank=w.utility_artifacts.module_bank
	var stamp=w.utility_artifacts.reality_stamp
	var point:=Vector2(707,395)
	var before:Dictionary=terrain.entries[ID]
	var events:Array=[]
	terrain.rock_broken.connect(func(id,location,where):events.append([id,location,where]))
	var wall_count:int=w._walls.size()
	var support_count:int=w._surfaces.size()
	fox.set_parameter("behavior_mode","IDLE")
	place(fox,Vector2(640,395))
	place(hero,Vector2(600,330))
	w.set_test_input(Vector2.ZERO)
	assert(before.art.visible and not hero.fits_walls_at(point,0,hero.foot_radius()))
	assert(not hero._clear_step(point,0.0),"Intact rock must actually obstruct motion")
	var initial:Dictionary=Profile.make(w)
	assert(terrain.snapshot().is_empty())
	# Ordinary jumps don't disturb authored rocks.
	place(fox,Vector2(620,395),65.0,-160.0)
	await frames(roundi(hz*.65))
	assert(not before.broken and before.art.visible)
	assert(not terrain.register_rock(ID,w.LevelID,Rect2(500,350,20,20),before.art.texture))
	assert(not terrain.register_rock("OUTSIDE",w.LevelID,Rect2(10,10,20,20),before.art.texture))
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"TEST_STOMP":{"ability_id":"STOMP","enabled":true,"protected":false}}}))
	# Even a stomp cannot affect distant terrain.
	place(fox,Vector2(400,430),65.0,-160.0)
	await frames(roundi(hz*1.3))
	assert(not before.broken)
	# A regular wall between the landing and rock blocks the shock wave.
	var barrier:Dictionary={"bounds":Rect2(650,350,9,90),"height":100.0,"layer":1}
	w._walls.append(barrier)
	place(fox,Vector2(620,395),65.0,-160.0)
	await frames(roundi(hz*1.3))
	assert(not before.broken)
	w._walls.erase(barrier)
	# Transfer the very same token and self-stamp Luna, then land nearby.
	assert(bank.move_instance(hero.entity_id,fox.entity_id,"TEST_STOMP",true))
	preload("res://scripts/meadows/meadow_knockdown.gd").clear(hero)
	place(hero,Vector2(625,395))
	place(fox,Vector2(550,390))
	await frames(4)
	assert(w.hud.activate_tool("stamp") and stamp.load_template("TEST_STOMP"))
	var screen:Vector2=w._hack_pick_rect(hero).get_center()
	w._aim_pointer=screen
	assert(stamp.start_self_hold(screen) and stamp.step_self_hold(stamp.SELF_HOLD+.1))
	assert(hero.uses_module("STOMP"))
	place(hero,Vector2(625,395),65.0,-160.0)
	for i in hz:
		await physics_frame
		if before.broken:break
	assert(before.broken and terrain.snapshot()=={ID:true},"Actual landing must destroy the rock")
	assert(events==[[ID,w.LevelID,point]])
	await frames(roundi(hz*.4))
	assert(not is_instance_valid(before.solid) and not is_instance_valid(before.art))
	assert(w._walls.size()==wall_count-1 and w._surfaces.size()==support_count-1)
	assert(hero.fits_walls_at(point,0,hero.foot_radius()) and hero._clear_step(point,0.0))
	# Real actor movement through the formerly obstructed space.
	place(hero,Vector2(655,395))
	w.set_test_input(Vector2.RIGHT)
	await frames(roundi(hz*1.7))
	assert(hero.position.x>734.0,"Player can walk through the opened route")
	w.set_test_input(Vector2.ZERO)
	place(hero,point)
	await frames(4)
	var saved:Dictionary=Profile.make(w)
	assert(saved.breakables=={ID:true} and w.save_meadow_profile())
	var fresh:=Entry.instantiate()
	fresh.qa_breakable_enabled=true
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(saved))
	assert(fresh.breakable_terrain.snapshot()=={ID:true} and fresh.actor.fits_walls_at(point,0,fresh.actor.foot_radius()))
	assert(fresh.actor.position.distance_to(point)<3.0 and fresh.actor.uses_module("STOMP"))
	fresh.queue_free()
	await process_frame
	var invalid:Dictionary=saved.duplicate(true)
	invalid.breakables={"UNKNOWN_ROCK":true}
	fresh=Entry.instantiate()
	fresh.qa_breakable_enabled=true
	root.add_child(fresh)
	assert(not fresh.restore_meadow_profile(invalid) and fresh.breakable_terrain.snapshot().is_empty())
	# Legacy saves contain no terrain state and should keep the rock intact.
	initial.erase("breakables")
	assert(fresh.restore_meadow_profile(initial) and fresh.breakable_terrain.snapshot().is_empty())
	# The same ordinary transferred property works for autonomous creature
	# bodies; the player-specific stamp isn't a special terrain permission.
	var other=fresh._fox
	other.set_parameter("behavior_mode","IDLE")
	assert(other.record.set_component("ABILITY_SET",{"instances":{"OTHER_STOMP":{"ability_id":"STOMP","enabled":true,"protected":false}}}))
	place(other,Vector2(625,395),65,-160)
	for i in hz:
		await physics_frame
		if fresh.breakable_terrain.snapshot().has(ID):break
	assert(fresh.breakable_terrain.snapshot().has(ID))
	fresh.queue_free()
	await process_frame
	print("MEADOWS STOMP TERRAIN OK physical destruction, occlusion, token transfer and profile ",root.size," @",hz)
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	quit(0)
