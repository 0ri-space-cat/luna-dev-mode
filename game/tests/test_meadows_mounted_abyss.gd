extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Third="QA_SPATIAL_TEMPLATE"
const Meadow="ET_MEADOWS_ART_TEST"
var hz:=60
var host:Node
var w:Node
var deaths:Array=[]
var recovered:Array=[]
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func tap(code:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		e.physical_keycode=code
		w._input(e)
func prepare(mount:Body):
	assert(mount.set_parameter("ai_enabled",false) and mount.set_parameter("behavior_mode","IDLE") and mount.set_parameter("rideable",true) and mount.set_parameter("mass",3.))
func observe():
	w.player_life.died.connect(func(id):
		var a:Body=w.actor
		deaths.append([id,a.get_parameter("health"),a.get_parameter("alive"),a.is_attached(),a.position,a.motion.elevation]))
	w.player_life.recovered.connect(func(id):recovered.append(id))
func board(mount:Body,y:float):
	var a:Body=w.actor
	assert(not a.is_attached() and not mount.has_passenger())
	assert(Travel._place(w,a,Vector2(5008,y),0.,Third))
	assert(Travel._place(w,mount,Vector2(5035,y),0.,Third))
	w.moon.direction=&"east"
	await frames(.15)
	tap(KEY_R)
	assert(a.is_riding() and a._carrier==mount,str([a.position,mount.position]))
func pair(mount:Body):
	var a:Body=w.actor
	assert(a.is_riding() and mount._rider==a and a.location_id==mount.location_id)
	assert(a.position.is_equal_approx(mount.position) and is_equal_approx(a.motion.elevation,mount.motion.elevation+mount._attachment_height(false)))
func enter_void(mount:Body,freeze_once:=false):
	var initial:=mount.recoveries
	var saw_fall:=false
	w.set_test_input(Vector2.RIGHT)
	for i in hz*5:
		await physics_frame
		if w.player_life.abyss_falling():
			saw_fall=true
			assert(not w.save_meadow_profile(),"Cannot save a genuine unresolved abyss fall")
			w.set_test_input(Vector2.ZERO)
			if freeze_once:
				freeze_once=false
				var previous_affects:bool=w.world_clock.affects_luna
				w.world_clock.affects_luna=true
				assert(w.world_clock.set_pace_scale(0.))
				await frames(.1)
				var pose:=Vector3(mount.position.x,mount.position.y,mount.motion.elevation)
				await frames(.4)
				assert(pose==Vector3(mount.position.x,mount.position.y,mount.motion.elevation) and w.player_life.abyss_falling() and not w.player_life.active())
				pair(mount)
				assert(not w.save_meadow_profile())
				assert(w.world_clock.set_pace_scale(1.))
				w.world_clock.affects_luna=previous_affects
		if w.player_life.active() or mount.recoveries>initial:break
	w.set_test_input(Vector2.ZERO)
	assert(saw_fall and mount.recoveries==initial+1,"The mounted group reached the actual terminal threshold")
	print("mounted void: ",[w.actor.position,w.actor.motion.elevation,mount.position,mount.motion.elevation,mount.recoveries,deaths])
func after_death(mount:Body,ids:Array,bag:Array):
	var a:Body=w.actor
	assert(w.player_life.active() and not w.save_meadow_profile() and not a.is_attached())
	assert(deaths.back().slice(0,4)==[a.entity_id,0,false,false])
	assert(w.spatial.is_abyss_at(Third,deaths.back()[4]) and float(deaths.back()[5])< -40.,"Death is resolved at the actual seat, not on the carrier's reserve")
	assert(mount.location_id==Third and mount.get_parameter("alive") and mount.motion.grounded and not mount.has_passenger())
	await frames(1.)
	assert(not w.player_life.active() and a.location_id==Meadow and a.get_parameter("alive") and not a.is_attached() and a.is_physics_processing())
	assert(a.position.distance_to(Vector2(240,440))<100. and recovered.back()==a.entity_id)
	assert(w.entities.get_entity(mount.entity_id)==mount and w.entities.list_ids()==ids and w.backpack.items==bag)
func reload_world():
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	observe()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_abyss_catalog.json"
	host.profile_path="user://mounted_abyss.json"
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.actor
	var mount:Body=w._fox
	prepare(mount)
	observe()
	# A true hidden bridge is the same permanent support for a real root.
	await board(mount,350.)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*9:
		await physics_frame
		if mount.position.x>5240.:break
	w.set_test_input(Vector2.ZERO)
	await frames(.12)
	pair(mount)
	assert(mount.position.x>5240. and mount.motion.grounded and deaths.is_empty() and not w.player_life.abyss_falling())
	tap(KEY_R)
	assert(not a.is_attached())
	# A genuine lower floor is safe to ride down to; the seat can be
	# higher than the floor throughout the descent.
	assert(Travel._place(w,a,Vector2(5235,577),28.,Third))
	assert(Travel._place(w,mount,Vector2(5235,550),28.,Third))
	w.moon.direction=&"north"
	await frames(.15)
	tap(KEY_R)
	pair(mount)
	w.set_test_input(Vector2.LEFT)
	for i in hz*4:
		await physics_frame
		if mount.position.x<5180.:break
	w.set_test_input(Vector2.ZERO)
	await frames(.8)
	pair(mount)
	assert(mount.motion.grounded and is_zero_approx(mount.motion.elevation) and deaths.is_empty() and not w.player_life.abyss_falling())
	tap(KEY_R)
	assert(not a.is_attached())
	# A real jump into the gap with a quick natural escape is not death.
	# Once the physical root catches the ground, the old fall marker must
	# not block future saves just because the passenger's feet are airborne.
	await board(mount,405.)
	assert(mount.set_parameter("gravity_scale",.4))
	tap(KEY_SPACE)
	assert(mount.motion.vertical_speed>0. and not mount.motion.grounded)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*2:
		await physics_frame
		if w.player_life.abyss_falling():break
	assert(w.player_life.abyss_falling() and not w.save_meadow_profile())
	w.set_test_input(Vector2.LEFT)
	for i in hz*2:
		await physics_frame
		if mount.position.x<5045.:break
	w.set_test_input(Vector2.ZERO)
	await frames(1.5)
	pair(mount)
	assert(mount.motion.grounded and deaths.is_empty() and mount.recoveries==0 and not w.player_life.abyss_falling(),str([mount.position,mount.motion.elevation,mount.recoveries,w.player_life.abyss_falling()]))
	assert(mount.set_parameter("gravity_scale",1.))
	assert(w.save_meadow_profile(),"A grounded carrier is safe, regardless of seat elevation")
	reload_world()
	a=w.actor
	mount=w._fox
	pair(mount)
	# Re-board at the cliff, then use ordinary movement all the way down.
	tap(KEY_R)
	assert(not a.is_attached())
	await board(mount,405.)
	await frames(1.2)
	var mark:Dictionary=w.world_history._records.back()
	var history:Dictionary=JSON.parse_string(mark.encoded.get_string_from_utf8())
	assert(history.world.entities.any(func(row):return row.id==a.entity_id and row.attachment.carrier_id==mount.entity_id and not row.attachment.carried))
	assert(w.save_meadow_profile())
	var ids:Array=w.entities.list_ids()
	var bag:Array=w.backpack.items.duplicate()
	await enter_void(mount,true)
	assert(deaths.size()==1)
	await after_death(mount,ids,bag)
	# Same living group, identities and state restored via real Time Button.
	assert(w.world_clock.set_pace_scale(4.))
	while w.world_history.now<float(mark.stamp)+60.12:await physics_frame
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.hud.activate_tool("time-button") and w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_Q)
	for i in 12:
		await process_frame
		if current_scene!=host:break
	assert(current_scene!=host)
	host=current_scene
	w=host.world
	a=w.actor
	mount=w._fox
	observe()
	pair(mount)
	assert(a.get_parameter("alive") and mount.location_id==Third and w.entities.list_ids()==ids and w.backpack.items==bag)
	await enter_void(mount)
	assert(deaths.size()==2)
	await after_death(mount,ids,bag)
	# A second physical shape, produced by the actual Catalog.
	assert(Travel._place(w,a,Vector2(5100,500),0.,Third))
	var summons=w.utility_artifacts.summons
	assert(w.hud.activate_tool("catalog"))
	assert(summons.begin({"id":"turtle","label":"Черепашка","studied":true,"available":true,"portrait":w.TURTLE_CELS[0]},"original",Vector2(5145,500)))
	var rain=summons.pending.get_child(0)
	rain.set_process(false)
	rain.advance(rain.LENGTH+.01)
	await frames(.18)
	var turtle:Body=w.entities.get_entity(summons.live_id)
	assert(is_instance_valid(turtle) and turtle.record.category=="turtle")
	prepare(turtle)
	# Move the first mount away; the real other creature remains in world.
	assert(Travel._place(w,mount,Vector2(5100,600),0.,Third))
	await board(turtle,405.)
	assert(a.record.set_component("ABILITY_SET",{"instances":{"MOUNTED_ASHES":{"ability_id":"FROM_ASHES","enabled":true,"protected":false}}}))
	var reborn:Array=[]
	w.module_runtime.ashes.reborn.connect(func(id):reborn.append(id))
	ids=w.entities.list_ids()
	await enter_void(turtle)
	await frames(.15)
	pair(turtle)
	assert(turtle.motion.grounded and not w.player_life.abyss_falling() and deaths.size()==2 and a.get_parameter("alive"))
	assert(reborn==[a.entity_id] and w.module_runtime.ashes.spent(a) and a.get_parameter("health")==ceili(float(a.get_parameter("max_health"))*.15))
	assert(w.save_meadow_profile())
	var turtle_id:String=turtle.entity_id
	reload_world()
	a=w.actor
	turtle=w.entities.get_entity(turtle_id)
	assert(is_instance_valid(turtle))
	pair(turtle)
	assert(w.module_runtime.ashes.spent(a) and a.get_parameter("health")==ceili(float(a.get_parameter("max_health"))*.15))
	assert(w.world_clock.set_pace_scale(4.))
	await enter_void(turtle)
	assert(w.world_clock.set_pace_scale(1.))
	assert(deaths.size()==3)
	await after_death(turtle,ids,bag)
	# Ordinary non-player fauna retains its normal local recovery. Do not
	# falsely kill the remote Luna merely because another body falls.
	mount=w._fox
	assert(Travel._place(w,mount,Vector2(5035,405),0.,Third))
	var before:=mount.recoveries
	assert(mount.apply_impulse(Vector2(150,0)*mount._total_mass(),100.*mount._total_mass()))
	for i in hz*4:
		await physics_frame
		if mount.recoveries>before:break
	assert(mount.recoveries==before+1 and mount.get_parameter("alive") and deaths.size()==3 and a.location_id==Meadow,str([mount.position,mount.motion.elevation,mount.recoveries,before,deaths.size(),a.location_id]))
	assert(w.save_meadow_profile())
	print("MEADOWS MOUNTED ABYSS PASS ",hz," ",root.size," hidden bridge, lower floor, jumped escape, STOP, real mounted death, REWIND, Phoenix, 4x, nonplayer recovery")
	quit(0)
