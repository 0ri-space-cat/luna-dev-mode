extends "res://tests/test_meadows_airflow.gd"
## Compare the actual old general integrator and the proven stationary path
## on real authored F6 geometry. A fresh late force must retain substeps.
const BreathFixture="res://tests/fixtures/meadow_breath_field_catalog.json"
const LIFT_SOURCE="LEVEL_BREATH_D"
const DOWN_SOURCE="LEVEL_BREATH_B"
const FAST_ID="QA_AIR_FAST_REST"
const OLD_ID="QA_AIR_OLD_REST"
const FAST_HOME:=Vector2(5588,520)
const OLD_HOME:=Vector2(5633,520)
var fast:Node
var old:Node

func compare_positions(context:String):
	var gap:Vector2=OLD_HOME-FAST_HOME
	assert(fast.position.is_equal_approx(old.position-gap),str([context,fast.position,old.position]))
	assert(is_equal_approx(fast.motion.elevation,old.motion.elevation) and is_equal_approx(fast.motion.vertical_speed,old.motion.vertical_speed),str([context,fast.motion.elevation,old.motion.elevation,fast.motion.vertical_speed,old.motion.vertical_speed]))
	assert(fast.motion.grounded==old.motion.grounded and fast._impulse_velocity.is_equal_approx(old._impulse_velocity),context)
	assert(fast.recoveries==old.recoveries and is_equal_approx(fast.sleep_remaining,old.sleep_remaining),context)
	assert(fast.environmental_wind.is_equal_approx(old.environmental_wind),str([context,fast.environmental_wind,old.environmental_wind]))

func reset_pair():
	at(fast,FAST_HOME)
	at(old,OLD_HOME)
	fast.environmental_wind=Vector3.ZERO
	old.environmental_wind=Vector3.ZERO

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("FULLSCREEN",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	s.location_catalog_path=BreathFixture
	root.add_child(s)
	current_scene=s
	await frames(12)
	w=s.world
	p=w.utility_artifacts.portals
	var a=w.actor
	var sleeper=w.entities.get_entity(LIFT_SOURCE)
	var down=w.entities.get_entity(DOWN_SOURCE)
	assert(sleeper.get_parameter("asleep") and down.get_parameter("asleep") and not sleeper.visible)
	assert(w.world_clock.set_time_of_day(721.))
	var query:=Vector3(5250,540,12)
	assert(w.airflow.sample_at(query,SOURCE).x>0.)
	# Same-frame topology substitution with unchanged wall count must
	# invalidate the region cache through the normal wall revision hook.
	w._walls.append({"bounds":Rect2(5192,515,5,50),"height":100.,"layer":1})
	assert(w.airflow.sample_at(query,SOURCE)==Vector3.ZERO)
	w._walls[-1]={"bounds":Rect2(5700,515,5,50),"height":100.,"layer":1}
	w.invalidate_native_mask_rules()
	assert(w.airflow.sample_at(query,SOURCE).x>0.)
	w._walls.pop_back()
	w.invalidate_native_mask_rules()
	assert(w.airflow.has_air_context(SOURCE) and not w.airflow.has_air_context(w.LevelID))
	# Both bodies initially receive callback access in a distant region
	# with no wind. They can still consume an actual new region sample.
	fast=w.create_meadow_consumable(FAST_ID,"DONUT",Vector2(650,520),0.)
	old=w.create_meadow_consumable(OLD_ID,"DONUT",Vector2(695,520),0.)
	assert(is_instance_valid(fast) and is_instance_valid(old))
	assert(fast.set_parameter("mass",.6) and old.set_parameter("mass",.6))
	w.airflow.tick()
	assert(fast.environmental_wind_provider.is_valid() and old.environmental_wind_provider.is_valid() and fast.environmental_wind==Vector3.ZERO and old.environmental_wind==Vector3.ZERO)
	assert(fast.motion.fast_stationary and old.motion.fast_stationary)
	old.motion.fast_stationary=false # unchanged reference integrator
	# The ordinary move API changes address; intentionally do not call
	# Airflow.tick after this transition. A stale zero cannot mask a gust.
	assert(w.world_clock.set_time_of_day(722.))
	assert(Travel._place(w,fast,FAST_HOME,0.,SOURCE) and Travel._place(w,old,OLD_HOME,0.,SOURCE))
	assert(fast._can_coalesce_resting_consumable() and fast.environmental_wind==Vector3.ZERO)
	fast.world_motion_scale=4.
	old.world_motion_scale=4.
	assert(w.world_clock.set_time_of_day(721.))
	fast._physics_process(1./float(hz))
	old._physics_process(1./float(hz))
	compare_positions("late gust between world tick and high-pace local step")
	assert(fast.motion.elevation>0. and fast.environmental_wind.z>0.,str(fast.motion.elevation))
	# A lull and valid real stationary support retain the exact shared
	# state and tick local durations, including a non-unit world pace.
	reset_pair()
	assert(w.world_clock.set_time_of_day(722.))
	w.airflow.tick()
	for i in 12:
		assert(fast._can_coalesce_resting_consumable())
		fast._physics_process(1./float(hz))
		old._physics_process(1./float(hz))
		compare_positions("stationary zero force "+str(i))
	assert(fast.motion.grounded and fast.motion.elevation==0. and old.motion.elevation==0.)
	# Real source wakes between tick cache and physics. The old cached
	# positive sample must not persist for its formerly affected target.
	assert(w.world_clock.set_time_of_day(721.))
	w.airflow.tick()
	assert(fast.environmental_wind.z>0. and old.environmental_wind.z>0.)
	assert(sleeper.wake_voluntary_rest())
	fast._physics_process(1./float(hz))
	old._physics_process(1./float(hz))
	compare_positions("late shutoff")
	assert(fast.motion.grounded and fast.environmental_wind==Vector3.ZERO)
	# Physical upward portal outlet creates genuine context in Meadows,
	# which has NO ordinary authored air fields. Close it and clear cache.
	assert(Travel.move_to_address(w,a,SOURCE,"entry"))
	at(a,INLET+Vector2(-55,18))
	await frames(3)
	assert(w.hud.activate_tool("portal-gun"))
	fire_portal(INLET,0)
	assert(p.pair_mask()==1)
	assert(Travel.move_to_address(w,a,w.LevelID,"entry"))
	var outlet:=Vector2(650,470)
	at(a,outlet+Vector2(-65,30))
	var floater=w.create_meadow_consumable("QA_AIR_REMOTE_JET","DONUT",outlet+Vector2(50,35),0.)
	assert(is_instance_valid(floater) and floater.set_parameter("mass",.6))
	await frames(3)
	assert(floater.environmental_wind_provider.is_valid() and not w.airflow.has_air_context(w.LevelID) and floater.environmental_wind==Vector3.ZERO)
	fire_portal(outlet,1)
	assert(p.pair_mask()==3)
	assert(w.world_clock.set_time_of_day(721.))
	await frames(3)
	assert(w.airflow.jets.has(0) and w.airflow.has_air_context(w.LevelID) and not w.airflow.by_location.has(w.LevelID),str(w.airflow.jets))
	assert(Travel._place(w,floater,outlet+Vector2(4,0),0.,w.LevelID))
	# Body already has its provider from before the outlet existed.
	p.forget_traveler(floater)
	await seconds(.20)
	assert(floater.motion.elevation>4. and floater.environmental_wind.z>0.)
	press(KEY_X)
	await frames(3)
	assert(p.pair_mask()==0 and w.airflow.jets.is_empty() and not w.airflow.has_air_context(w.LevelID))
	assert(floater.environmental_wind==Vector3.ZERO and floater.environmental_wind_provider.is_valid())
	# Save/replace actual scene, reconstitute scope index, same two real
	# resources. No special provider or optimization state is persisted.
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(s,s.profile_path))
	await frames(8)
	s=current_scene
	w=s.world
	assert(not w.airflow.has_air_context(w.LevelID))
	assert(w.entities.get_entity(FAST_ID)!=null and w.entities.get_entity(OLD_ID)!=null)
	assert(w.entities.get_entity("QA_AIR_REMOTE_JET").environmental_wind==Vector3.ZERO)
	print("PASS F6 AIR IDLE CONTRACT: same reference physics, late gust at 4x, lull, late wake, real jet-only region and removal, reload ",hz," ",root.size)
	quit()
