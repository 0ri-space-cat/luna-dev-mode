extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Clock=preload("res://scripts/runtime2d/world_clock_2d.gd")
const Thermal=preload("res://scripts/skeleton/thermal_reactions_2d.gd")
var hz:=60
func _initialize(): call_deferred("_test")
func _frames(n: int):
	for i in n: await physics_frame
	await process_frame
func _test():
	hz=30 if OS.get_environment("LUNA_TIME_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_TIME_VIEWPORT")=="1024" else Vector2i(1280,800)
	var c:=Clock.new()
	assert(c.set_pace_scale(.5) and c.mode=="SLOW" and c.scale()==.5)
	assert(c.set_pace_scale(0.0) and c.scale()==0.0)
	var state:=c.snapshot()
	assert(c.set_mode("SLOW") and c.scale()==.5)
	assert(c.restore(state) and c.scale()==0.0)
	assert(not c.set_pace_scale(INF) and not c.set_pace_scale(-.01) and not c.set_pace_scale(9))
	assert(not c.restore({"mode":"FAST","pace_scale":null}) and c.scale()==0.0)
	assert(c.set_pace_scale(3.125) and c.snapshot().pace_scale==3.125)
	assert(c.restore({"mode":"FAST","day_minute":800}) and c.scale()==2.0)
	var w=Entry.instantiate()
	w.profile_path="user://wide_pace_%d.json"%OS.get_process_id()
	root.add_child(w)
	await _frames(5)
	assert(w.world_clock.affects_luna)
	w.world_clock.affects_luna=false
	var a=w.actor
	var fox=w._fox
	w.set_test_input(Vector2.ZERO)
	a.position=Vector2(490,450)
	a.motion.reset_on_surface(a.position,0)
	a._sync_projection()
	w.world_clock.set_pace_scale(0)
	await _frames(3)
	var before:Vector2=a.position
	var fox_before:Vector2=fox.position
	var minute:float=w.world_clock.precise_minute_of_day()
	var water:float=w._water_seconds
	var surface:float=w.duplication_lake._surface_time
	w.duplication_lake.lake_cooldown=10.0
	Thermal.apply(fox,"CHILL",5)
	w.set_test_input(Vector2.RIGHT)
	await _frames(hz/2)
	assert(a.position.x > before.x+20)
	assert(fox.position==fox_before and w.world_clock.precise_minute_of_day()==minute)
	assert(w._water_seconds==water and w.duplication_lake._surface_time==surface)
	assert(w.duplication_lake.lake_cooldown==10.0 and fox.thermal_state.remaining==5.0)
	w.world_clock.affects_luna=true
	await _frames(3)
	before=a.position
	a.jump()
	await _frames(hz/4)
	assert(a.position==before and a.motion.grounded)
	w.world_clock.set_pace_scale(Clock.MAX_PACE_SCALE)
	a.position=Vector2(950,323)
	a.motion.reset_on_surface(a.position,0)
	a._sync_projection()
	fox.set_stowed(true)
	minute=w.world_clock.precise_minute_of_day()
	water=w._water_seconds
	w.set_test_input(Vector2.RIGHT)
	await _frames(hz)
	assert(w.Ground.contains(a.position) and a.motion.grounded and a.recoveries==0)
	assert(a.position.x>1140)
	assert(absf(w._water_seconds-water-8.0)<.5)
	assert(absf(w.world_clock.precise_minute_of_day()-minute-8.0)<.5)
	var rim:Vector2=a.position
	w.set_test_input(Vector2.LEFT)
	await _frames(hz/4)
	assert(a.position.x<rim.x-30 and a.motion.grounded)
	w.set_test_input(Vector2.ZERO)
	a.jump()
	await _frames(hz)
	assert(a.motion.grounded and a.recoveries==0)
	print("MEADOWS WIDE PACE OK ",root.size," fps=",hz," rim=",rim)
	w.queue_free()
	await process_frame
	quit(0)
