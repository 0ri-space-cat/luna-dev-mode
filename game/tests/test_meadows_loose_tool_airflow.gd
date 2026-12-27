extends "res://tests/test_meadows_rift_ground.gd"
const AirFixture="res://tests/fixtures/meadow_airflow_catalog.json"
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=AirFixture
	host.profile_path="user://loose_air_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	w._fox.set_parameter("behavior_mode","IDLE")
	w._fox.set_parameter("ai_enabled",false)
	place(w.actor,Vector2(5170,460))
	await frames(.15)
	# Same physical law two distinct types, neither is selected/contaminated.
	assert(w._place_showcase_tool("camera",Vector2(5230,518),0.))
	var found:=false
	for point:Vector2 in [Vector2(5215,560),Vector2(5215,545),Vector2(5260,550),Vector2(5285,561),Vector2(5208,570)]:
		if w._place_showcase_tool("laptop",point,0.):
			found=true
			break
	assert(found)
	assert(w._place_showcase_tool("remote",Vector2(5210,470),0.))
	await frames(.8)
	var before:Dictionary=w.loose_tools.physical(w)
	assert(w.airflow.sample_at(Vector3(before.camera.point.x,before.camera.point.y,6),Region).x>0.)
	await frames(.7)
	var after:Dictionary=w.loose_tools.physical(w)
	print("WIND SLIDE ",before.camera.point," -> ",after.camera.point,"; ",before.laptop.point," -> ",after.laptop.point)
	assert(after.camera.point.x>before.camera.point.x+10.)
	assert(after.laptop.point.x>before.laptop.point.x+10.)
	assert(after.remote.point==before.remote.point)
	assert(not after.has("wand") and w.hud.active_tool()=="wand")
	assert(w.rift.states.is_empty())
	var p:Vector2=w._showcase_ground.camera.point
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.6)
	assert(w._showcase_ground.camera.point==p)
	assert(w.world_clock.set_pace_scale(1.))
	await frames(.12)
	# Offscreen, same authored world law continues: no offscreen registration.
	assert(Travel.move_to_address(w,w.actor,"ET_MEADOWS_ART_TEST"))
	await frames(.7)
	assert(w._showcase_ground.camera.point.x>p.x+5.)
	print("PASS F6 LOOSE TOOL AIR: two identities, pure authored wind, dormant inventory, STOP, offscreen continuation ",hz)
	host.queue_free()
	await process_frame
	quit()
