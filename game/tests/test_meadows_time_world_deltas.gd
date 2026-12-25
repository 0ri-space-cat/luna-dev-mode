extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Thermal=preload("res://scripts/skeleton/thermal_reactions_2d.gd")

func _initialize(): call_deferred("_test")
func _frames(n: int):
	for i in n: await physics_frame
	await process_frame

func _sample(world: Node, pace: String) -> Array[float]:
	world.world_clock.set_mode(pace)
	world.world_clock.affects_luna=false
	var point: Vector2=world.actor.position+Vector2(-58,0)
	if world.projection.carried:
		assert(world.projection.drop_at(point,world.LevelID))
	world._settle_wand_at(point,0,world.hud.tool_center())
	var item: Dictionary=world._showcase_ground["compass"]
	world._settle_showcase_tool(item,item.point,item.height,Vector2.ZERO,0.0)
	world.duplication_lake.lake_cooldown=10.0
	world._fox.thermal_state={}
	Thermal.apply(world._fox,"CHILL",5)
	assert(world._fox.thermal_state.mode=="chill")
	var water: float=world._water_seconds
	for i in 3: await physics_frame
	var elapsed: float=world._water_seconds-water
	return [float(world._wand_drop_motion.vertical_speed),float(item.drop.vertical_speed),10.0-world.duplication_lake.lake_cooldown,5.0-world._fox.thermal_state.remaining,elapsed,float(world._wand_drop_motion.elevation),float(item.drop.elevation)]

func _test():
	var hz := OS.get_environment("LUNA_TIME_FPS")
	Engine.physics_ticks_per_second=int(hz) if hz in ["30","60"] else 60
	root.size=Vector2i(1280,800)
	var world=Entry.instantiate()
	world.qa_wood_enabled=true
	root.add_child(world)
	await _frames(5)
	world.cam.position_smoothing_enabled=false
	world.actor.position=Vector2(591,444)
	world.actor.motion.reset_on_surface(world.actor.position,0)
	world.actor._sync_projection()
	assert(world._place_showcase_tool("compass",Vector2(654,444),0))
	var slow:=await _sample(world,"SLOW")
	var fast:=await _sample(world,"FAST")
	print("WORLD DELTAS slow=",slow," fast=",fast)
	# Both falling tool bodies receive the larger gravity interval; the lake's
	# physical copying clock and target's thermal countdown match ambient time.
	assert(fast[5]<slow[5]-1.0 and fast[6]<slow[6]-1.0)
	for sample in [slow,fast]:
		assert(absf(sample[2]-sample[4])<.001 and absf(sample[3]-sample[4])<.001)
	assert(fast[4]>slow[4]*3.5)
	assert(is_equal_approx(world.actor.world_motion_scale,1.0))
	# Recover the actual wand, cast a real projectile with the exempt actor.
	world._fox.thermal_state={}
	world.duplication_lake.lake_cooldown=0.0
	await _frames(Engine.physics_ticks_per_second)
	assert(world.projection.pick_up_from(world.actor.position,world.WandPolicy.REACH_PX,world.LevelID))
	world._ground_wand.hide()
	assert(world.hud.activate_tool("wand"))
	world.magic.select(0)
	world._update_camera()
	world.cam.force_update_scroll()
	var target: Vector2=root.get_canvas_transform()*Vector2(710,405)
	assert(world.request_cast_at(target))
	# Cast itself progresses at Luna's normal time, although the world is fast.
	for i in 2: await physics_frame
	assert(absf(world.fire.clock-1.0/Engine.physics_ticks_per_second)<.04)
	var observed:=false
	for i in Engine.physics_ticks_per_second:
		await physics_frame
		if is_instance_valid(world.fire.shot):
			assert(is_equal_approx(world.fire.shot.world_motion_scale,2.0))
			observed=true
			break
	assert(observed,"a real released projectile must inherit the world rate")
	print("MEADOWS WORLD DELTAS OK physics=",Engine.physics_ticks_per_second)
	world.queue_free()
	await process_frame
	quit(0)
