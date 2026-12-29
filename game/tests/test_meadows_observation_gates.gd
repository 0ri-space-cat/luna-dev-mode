extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Field=preload("res://scripts/runtime2d/projection_field_2d.gd")
var w:Node
var host:Node
var hz:=60
var specs:Array[Dictionary]=[]
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func seconds(t:float):await frames(roundi(hz*t))
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.0)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._sync_projection()
func press(code:Key):
	var k:=InputEventKey.new()
	k.physical_keycode=code
	k.keycode=code
	k.pressed=true
	w.get_viewport().push_input(k,true)
	k.pressed=false
	w.get_viewport().push_input(k,true)
func move(direction:Vector2,t:float):
	w.set_test_input(direction)
	await seconds(t)
	w.set_test_input(Vector2.ZERO)
	await frames(2)
func spec(id:String,rule:String,r:Rect2,height:float,scope:String)->Dictionary:
	return {"id":id,"location":scope,"bounds":r,"height":height,"open_when":rule}
func solid(id:String)->bool:return w.observation_gates.is_solid(id)
func phase(id:String)->float:return w.observation_gates.openness(id)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var hosted:=OS.get_environment("LUNA_GATE_HOST")=="1"
	if hosted:
		host=Session.instantiate()
		host.profile_path="user://gate_%d.json"%OS.get_process_id()
		host.display_path="user://gate_display_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
	else:
		w=Entry.instantiate()
		w.profile_path="user://gate_%d.json"%OS.get_process_id()
		root.add_child(w)
	await frames(6)
	var a=w.actor
	var fox=w._fox
	fox.set_parameter("behavior_mode","IDLE")
	place(fox,Vector2(920,510))
	place(a,Vector2(560,450))
	w.cam.position_smoothing_enabled=false
	specs=[
		spec("EYE_DOOR","EYES_CLOSED",Rect2(640,380,12,146),110.0,w.LevelID),
		spec("LOW_DOOR","EYES_CLOSED",Rect2(835,395,10,90),36.0,w.LevelID),
		spec("CAVE_SEAM","UNDERSIDE",Rect2(2680,612,12,104),110.0,Lake.ID)
	]
	w.authored_observation_gates.assign(specs)
	for s in specs:
		var ok:bool=w.observation_gates.register_spec(s)
		if not ok: print("overlap: ",w._walls.filter(func(wall):return s.bounds.intersects(wall.bounds))," locations: ",w._entity_location(s.bounds.position)," ",w._entity_location(s.bounds.end))
		assert(ok,str(s))
	assert(not w.observation_gates.register_spec(specs[0]))
	assert(not w.observation_gates.register_spec(spec("OVERLAP","EYES_CLOSED",Rect2(645,420,10,20),110,w.LevelID)))
	assert(not w.observation_gates.register_spec(spec("WRONG_RULE","EYES_UNOBSERVED",Rect2(700,400,10,30),90,w.LevelID)))
	assert(not w.observation_gates.register_spec(spec("ANCHOR","EYES_CLOSED",Rect2(w._entrance-Vector2(3,3),Vector2(6,6)),90,w.LevelID)))
	var eye:Dictionary=w.observation_gates.entries.EYE_DOOR
	var low:Dictionary=w.observation_gates.entries.LOW_DOOR
	var cave:Dictionary=w.observation_gates.entries.CAVE_SEAM
	assert(eye.wall.layer==cave.wall.layer and eye.wall.layer!=low.wall.layer and solid("EYE_DOOR") and solid("CAVE_SEAM"))
	assert(w._walls.has(eye.wall) and eye.collider.collision_layer==eye.wall.layer)
	assert(w._surfaces.has(eye.top))
	# The real native body meets the actual wall, not a UI flag.
	await move(Vector2.RIGHT,1.2)
	assert(a.position.x<640-a.foot_radius()+1.0, str(a.position))
	w.moon.direction=&"west"
	await seconds(.3)
	assert(solid("EYE_DOOR"),"Turning away is not closing eyes")
	assert(w.hud.activate_tool("prism"))
	assert(a.set_parameter("see_invisible",true))
	await seconds(.3)
	assert(solid("EYE_DOOR"),"Other perception channels do not substitute")
	assert(a.set_parameter("see_invisible",false))
	assert(w.hud.activate_tool("wand"))
	_eye_key(true)
	await seconds(.10)
	assert(solid("EYE_DOOR") and phase("EYE_DOOR")>0.15 and phase("EYE_DOOR")<.8)
	# An in-progress door is saved in its exact phase and freezes on
	# world time STOP, rather than progressing on the interface clock.
	var partial:Dictionary=Profile.make(w)
	var partial_phase:float=phase("EYE_DOOR")
	assert(w.world_clock.set_pace_scale(0.0))
	await seconds(.4)
	assert(is_equal_approx(phase("EYE_DOOR"),partial_phase) and solid("EYE_DOOR"))
	assert(w.world_clock.set_pace_scale(1.0))
	var half_open:=Entry.instantiate()
	half_open.authored_observation_gates.assign(specs)
	root.add_child(half_open)
	assert(half_open.restore_meadow_profile(partial))
	assert(half_open.observation_gates.is_solid("EYE_DOOR") and is_equal_approx(half_open.observation_gates.openness("EYE_DOOR"),partial_phase))
	half_open.queue_free()
	await process_frame
	w.cam.make_current()
	await seconds(.30)
	assert(not solid("EYE_DOOR") and phase("EYE_DOOR")==1.0 and not w._walls.has(eye.wall) and eye.collider.collision_layer==0 and not w._surfaces.has(eye.top))
	# A body entering during closure reverses the phase before a collider
	# can occupy it. Initially outside; then step in with ordinary movement.
	place(a,Vector2(622,450))
	_eye_key(false)
	await seconds(.065)
	assert(not solid("EYE_DOOR") and phase("EYE_DOOR")<1.0)
	await move(Vector2.RIGHT,.12)
	await seconds(.3)
	assert(not solid("EYE_DOOR") and phase("EYE_DOOR")==1.0 and a.position.x>627)
	_eye_key(true)
	# Cross using the same ordinary movement. Then open eyes while
	# standing in the doorway: no wall spawns inside the participant.
	await move(Vector2.RIGHT,.12)
	for i in range(roundi(hz*1.5)):
		if a.position.x>=646:break
		w.set_test_input(Vector2.RIGHT)
		await physics_frame
	w.set_test_input(Vector2.ZERO)
	await frames(2)
	assert(a.position.x>=632 and a.position.x<=665,str(a.position))
	_eye_key(false)
	await seconds(.45)
	assert(not solid("EYE_DOOR") and phase("EYE_DOOR")==1.0)
	var standing:Vector2=a.position
	var snapshot:Dictionary=Profile.make(w)
	assert(snapshot.observation_gates.EYE_DOOR.solid==false)
	assert(w.save_meadow_profile())
	var loaded:=Entry.instantiate()
	loaded.authored_observation_gates.assign(specs)
	root.add_child(loaded)
	assert(loaded.restore_meadow_profile(snapshot))
	assert(loaded.actor.position.distance_to(standing)<1.0 and not loaded.observation_gates.is_solid("EYE_DOOR"))
	await seconds(.35)
	assert(not loaded.observation_gates.is_solid("EYE_DOOR"))
	loaded.queue_free()
	await process_frame
	w.cam.make_current()
	# Wildlife and loose real bodies hold a closing door too. Luna can
	# leave without displacing them or making a private player-only gate.
	place(fox,Vector2(646,490))
	await move(Vector2.RIGHT,.85)
	assert(a.position.x>680 and not solid("EYE_DOOR") and fox.position.distance_to(Vector2(646,490))<1.0)
	place(fox,Vector2(730,510))
	await seconds(.6)
	assert(solid("EYE_DOOR") and eye.collider.collision_layer==eye.wall.layer and w._surfaces.has(eye.top))
	# A captured pet formerly in the throat does not keep a physical door
	# open forever. Park only its stored checkpoint when serializing.
	_eye_key(true)
	await seconds(.4)
	place(fox,Vector2(646,490))
	fox.set_stowed(true)
	w.utility_artifacts.capsule.body=fox
	_eye_key(false)
	await seconds(.5)
	assert(solid("EYE_DOOR") and fox.stowed)
	var pet_id:String=fox.entity_id
	var pocket:Dictionary=Profile.make(w)
	var archived=pocket.world.entities.filter(func(row):return row.id==pet_id)[0]
	var parked:=Vector2(archived.position[0],archived.position[1])
	assert(not eye.wall.bounds.grow(fox.foot_radius()).has_point(parked))
	assert(pocket.capsule==pet_id and w.save_meadow_profile())
	var pet_loaded:=Entry.instantiate()
	pet_loaded.authored_observation_gates.assign(specs)
	root.add_child(pet_loaded)
	assert(pet_loaded.restore_meadow_profile(pocket))
	assert(pet_loaded.utility_artifacts.capsule.body.entity_id==pet_id and pet_loaded.utility_artifacts.capsule.body.stowed)
	pet_loaded.queue_free()
	await process_frame
	w.cam.make_current()
	# The low door shares the physical system but not the height layer.
	# Jumping over it is ordinary physics even with a taller closed gate.
	place(a,Vector2(794,450))
	assert(solid("LOW_DOOR"))
	press(KEY_SPACE)
	await move(Vector2.RIGHT,.95)
	assert(a.position.x>860,str(a.position))
	await seconds(.45)
	# The shared wall top is physically solid, too. Removing it leaves
	# the body at its exact planar point and the real solver falls.
	a.position=Vector2(840,450)
	a.motion.elevation=75.0
	a.motion.grounded=false
	a.motion.vertical_speed=-10.0
	a._sync_projection()
	await seconds(.5)
	assert(a.motion.grounded and is_equal_approx(a.motion.elevation,36.0))
	_eye_key(true)
	await seconds(.4)
	assert(not solid("LOW_DOOR") and not a.motion.grounded and a.motion.elevation<36.0)
	await seconds(.6)
	assert(a.motion.grounded and is_zero_approx(a.motion.elevation))
	_eye_key(false)
	await move(Vector2.RIGHT,.4)
	await seconds(.4)
	assert(solid("LOW_DOOR"))
	# A unique floor tool must reserve its actual footprint AND the real
	# recovery anchor. Otherwise the low gate can close below a hopping
	# tool, invalidating a perfectly legitimate save while it is airborne.
	place(a,Vector2(895,440))
	_eye_key(true)
	await seconds(.4)
	assert(not solid("LOW_DOOR"))
	var tool_point:=Vector2(840,450)
	assert(w._place_showcase_tool("remote",tool_point,0.))
	await seconds(.7)
	assert(w.hud.activate_tool("compass"))
	press(KEY_E)
	press(KEY_E)
	assert(w.utility_artifacts.gravity_index==2)
	assert(w.loose_tools.push(w,"remote",Vector2.ZERO,200.))
	await seconds(.55)
	var loose:Dictionary=w._showcase_ground.remote
	assert(not loose.drop.grounded and loose.drop.elevation>36. and loose.drop._safe_elevation==0.)
	_eye_key(false)
	await seconds(.4)
	assert(not solid("LOW_DOOR") and loose.drop.elevation>36.,"A closing door must not occupy the airborne tool's fallback.")
	var tool_save:Dictionary=Profile.make(w)
	assert(w.save_meadow_profile())
	var bad_tool:=tool_save.duplicate(true)
	bad_tool.observation_gates.LOW_DOOR={"solid":true,"openness":0.0}
	assert(not Profile._preflight(w,bad_tool,w.profile_path))
	assert(w.loose_tools.push(w,"remote",Vector2(180,0),0.))
	await seconds(.8)
	assert(solid("LOW_DOOR") and loose.point.x>855.)
	press(KEY_E)
	press(KEY_E)
	assert(w.utility_artifacts.gravity_index==0)
	await seconds(1.2)
	assert(loose.drop.grounded and w.save_meadow_profile())
	assert(w._pick_showcase_tool("remote"))
	# Installing the ordinary Luna Door in an open throat must keep its
	# actual static threshold clear, without making it a mobile artifact.
	_eye_key(true)
	await seconds(.4)
	assert(w._place_showcase_tool("luna-door",tool_point,0.))
	await seconds(.8)
	_eye_key(false)
	await seconds(.4)
	assert(not solid("LOW_DOOR") and not w.loose_tools.physical(w).has("luna-door"))
	var door_save:Dictionary=Profile.make(w)
	assert(w.save_meadow_profile())
	var bad_door:=door_save.duplicate(true)
	bad_door.observation_gates.LOW_DOOR={"solid":true,"openness":0.0}
	assert(not Profile._preflight(w,bad_door,w.profile_path))
	assert(w._pick_showcase_tool("luna-door"))
	await seconds(.4)
	assert(solid("LOW_DOOR"))
	# Real cave transition. A wand still carried prevents the seam.
	place(a,Lake.MEADOW_GATE)
	await frames(3)
	press(KEY_E)
	await seconds(.4)
	assert(w.duplication_lake.inside() and solid("CAVE_SEAM"))
	_eye_key(true)
	await seconds(.4)
	assert(solid("CAVE_SEAM"),"Closed eyes alone do not open an underside passage")
	_eye_key(false)
	# For the underlayer both the observer and entire doorway must be
	# outside every real wand field, including a physically copied wand.
	assert(w.wand_pair.drop_held(Vector2(280,450),w.LevelID))
	w._restore_ground_wand(Vector2(280,450),0.0)
	place(a,Vector2(2590,665))
	await seconds(.40)
	assert(not solid("CAVE_SEAM"))
	w.wand_pair.duplicate=Field.new()
	assert(w.wand_pair.duplicate.drop_at(Vector2(2660,700),Lake.ID))
	await seconds(.40)
	assert(solid("CAVE_SEAM"))
	w.wand_pair.duplicate=null
	await seconds(.4)
	assert(not solid("CAVE_SEAM"))
	await move(Vector2.RIGHT,1.15)
	assert(a.position.x>2700,str(a.position))
	# Unknown IDs and impossible solid/open combinations are rejected
	# before the restoration body transaction.
	var invalid:=Entry.instantiate()
	invalid.authored_observation_gates.assign(specs)
	root.add_child(invalid)
	var wrong:=snapshot.duplicate(true)
	wrong.observation_gates["UNKNOWN"]={"solid":false,"openness":1.0}
	assert(not invalid.restore_meadow_profile(wrong))
	wrong=snapshot.duplicate(true)
	wrong.observation_gates.EYE_DOOR={"solid":true,"openness":1.0}
	assert(not invalid.restore_meadow_profile(wrong))
	invalid.queue_free()
	await process_frame
	print("OBSERVATION GATES OK: native collision, phase, occupancy, capsule, height bands, two fields, saved state, ",hz," FPS ",root.size)
	if hosted:host.queue_free()
	else:w.queue_free()
	await process_frame
	quit(0)

func _eye_key(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_V
	event.physical_keycode=KEY_V
	event.pressed=down
	w._input(event)
