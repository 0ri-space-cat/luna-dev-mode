extends SceneTree
## Multiple simultaneously autonomous bodies share a bounded planner.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Route=preload("res://scripts/meadows/meadow_autonomous_route.gd")
const Third="QA_SPATIAL_TEMPLATE"
var w:Node
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*60):await physics_frame
	await process_frame
func _test():
	Engine.physics_ticks_per_second=60
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_flight_catalog.json"
	host.profile_path="user://flight_population_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var bodies:Array[Body]=[w.entities.get_entity("LEVEL_FLIGHT_FOX"),w.entities.get_entity("LEVEL_FLIGHT_TURTLE")]
	for body in bodies:body.set_parameter("ai_enabled",false)
	assert(Travel.move_to_address(w,w.actor,Third,"roof"))
	var points:Array[Vector2]=[Vector2(5020,350),Vector2(5090,395),Vector2(5120,610),Vector2(5330,610),Vector2(5500,510),Vector2(5680,410)]
	for i in points.size():
		var kind:="fox" if i%2==0 else "turtle"
		var body:Body=w._spawn_demo_fauna("QA_FLY_STRESS_%d"%i,kind,kind,[points[i],points[i]],.9,1.3,0.)
		assert(is_instance_valid(body),str(points[i]))
		body.set_parameter("ai_enabled",false)
		assert(body.set_parameter("speed",.9 if kind=="fox" else .6))
		if kind=="turtle":assert(body.set_parameter("size",.8))
		var art=w._add_fauna_visual(body,kind)
		w.fire.track_body(body,art)
		bodies.append(body)
	var original:Dictionary={}
	var max_height:Dictionary={}
	var moved:Dictionary={}
	for i in bodies.size():
		var body:=bodies[i]
		assert(body.record.set_component("ABILITY_SET",{"instances":{"QA_STRESS_WING_%d"%i:{"ability_id":"FLY","enabled":true,"protected":false}}}))
		assert(body.set_parameter("behavior_mode","FOLLOW") and body.set_parameter("target_group","LUNA") and body.set_parameter("sense_range",12.) and body.set_parameter("follow_distance",1.+float(i%3)*.3))
		original[body.entity_id]=Route.at(body)
		max_height[body.entity_id]=body.motion.elevation
		assert(body.set_parameter("ai_enabled",true))
	var samples:Array[float]=[]
	var time_start:=Time.get_ticks_usec()
	var prior:=time_start
	for tick in 60*20:
		await physics_frame
		var now:=Time.get_ticks_usec()
		samples.append(float(now-prior)/1000.)
		prior=now
		for body in bodies:
			assert(body.location_id==Third and body.fits_motion_walls_at(body.position,body.motion.elevation),str([body.entity_id,Route.at(body)]))
			max_height[body.entity_id]=maxf(max_height[body.entity_id],body.motion.elevation)
			var start:Vector3=original[body.entity_id]
			if body.position.distance_to(Vector2(start.x,start.y))>25.:moved[body.entity_id]=true
		if moved.size()==bodies.size() and max_height.values().all(func(h):return h>5.):break
	samples.sort()
	print("FLIGHT POPULATION ",moved.size()," / ",bodies.size()," peaks ",max_height," ticks ",samples.size()," p95 ms ",samples[floori(samples.size()*.95)]," max ms ",samples.back()," total sec ",(Time.get_ticks_usec()-time_start)/1000000.)
	assert(moved.size()==bodies.size() and max_height.values().all(func(h):return h>5.))
	assert(w.world_clock.set_pace_scale(0.))
	var paused:Dictionary={}
	for body in bodies:paused[body.entity_id]=Route.at(body)
	await frames(.4)
	for body in bodies:assert(Route.at(body)==paused[body.entity_id])
	print("PASS F6 FLIGHT POPULATION: eight live flyers share one planner and preserve collision and STOP")
	host.queue_free()
	await process_frame
	quit()
