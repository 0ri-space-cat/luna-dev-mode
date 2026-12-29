extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Field=preload("res://scripts/runtime2d/projection_field_2d.gd")
var w:Node
var host:Node
var hz:=60
var specs:Array[Dictionary]=[]
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func point(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.0)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b.direction=Vector2.ZERO
	b._sync_projection()
func press(code:Key):
	var k:=InputEventKey.new()
	k.physical_keycode=code
	k.keycode=code
	k.pressed=true
	w.get_viewport().push_input(k,true)
	k.pressed=false
	w.get_viewport().push_input(k,true)
func spec(id:String,rule:String,p:Vector2,location:String,h:=38.0)->Dictionary:
	return {"id":id,"location":location,"rule":rule,"bounds":Rect2(p-Vector2(34,34),Vector2(68,68)),"height":h}
func on(id:String)->bool:return w.observation_surfaces.active.has(id)
func has(body:Node,id:String)->bool:
	var s:Dictionary=w.observation_surfaces.definitions[id].surface
	return body.motion._has_support(s.bounds.get_center(),s.height,body.surfaces,false)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var hosted:=OS.get_environment("LUNA_SUPPORT_HOST")=="1"
	if hosted:
		host=Session.instantiate()
		host.profile_path="user://observer_%d.json"%OS.get_process_id()
		host.display_path="user://observer_display_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
	else:
		w=Entry.instantiate()
		w.profile_path="user://observer_%d.json"%OS.get_process_id()
		root.add_child(w)
	await frames(6)
	var a=w.actor
	var fox=w._fox
	fox.set_parameter("behavior_mode","IDLE")
	point(fox,Vector2(950,520))
	w.cam.position_smoothing_enabled=false
	point(a,Vector2(555,450))
	specs=[
		spec("STONE","ALWAYS",Vector2(420,455),w.LevelID),
		spec("EYE_BRIDGE","EYES_UNOBSERVED",Vector2(555,450),w.LevelID),
		spec("EYE_PRESENT","EYES_OBSERVED",Vector2(650,450),w.LevelID),
		spec("CAMERA_BRIDGE","CAMERA_UNOBSERVED",Vector2(1120,435),w.LevelID),
		spec("CAMERA_PRESENT","CAMERA_OBSERVED",Vector2(690,450),w.LevelID),
		spec("UNDER_BRIDGE","UNDERSIDE",Vector2(935,455),w.LevelID),
		spec("CAVE_UNDER","UNDERSIDE",Vector2(2630,665),Lake.ID)
	]
	w.authored_observation_surfaces.assign(specs)
	for s in specs:assert(w.observation_surfaces.register_spec(s))
	assert(not w.observation_surfaces.register_spec(specs[0]),"Duplicate ID denied")
	assert(not w.observation_surfaces.register_spec(spec("BAD","UNKNOWN",Vector2(600,440),w.LevelID)))
	assert(not w.observation_surfaces.register_spec(spec("BAD_SCOPE","ALWAYS",Vector2(600,440),Lake.ID)))
	w.moon.direction=&"east"
	await frames(4)
	assert(on("STONE") and not on("EYE_BRIDGE") and on("EYE_PRESENT"))
	assert(on("CAMERA_PRESENT") and not on("UNDER_BRIDGE") and not on("CAVE_UNDER"))
	# A different registered animal lands via the same vertical solver.
	point(fox,Vector2(650,450))
	fox.motion.elevation=75.0
	fox.motion.grounded=false
	fox.motion.vertical_speed=-10.0
	await frames(roundi(hz*.5))
	assert(fox.motion.grounded and is_equal_approx(fox.motion.elevation,38.0))
	# Innate vision and the Prism are not alternative ways of satisfying
	# the gaze or the outside-the-frame rule.
	assert(a.set_parameter("see_invisible",true))
	assert(w.hud.activate_tool("prism"))
	await frames(3)
	assert(on("EYE_PRESENT") and not on("EYE_BRIDGE") and on("CAMERA_PRESENT"))
	assert(a.set_parameter("see_invisible",false))
	assert(w.hud.activate_tool("wand"))
	# Same array and same real surface for both actor and fauna, not a
	# visual shader or a special collision only Luna knows about.
	_eye_key(true)
	await frames(3)
	assert(not w.observer.luna_eyes_open and on("EYE_BRIDGE") and not on("EYE_PRESENT"))
	assert(not fox.motion.grounded and fox.motion.elevation<38.0)
	assert(on("CAMERA_PRESENT") and has(a,"EYE_BRIDGE") and has(fox,"EYE_BRIDGE"))
	var bridge:Dictionary=w.observation_surfaces.definitions.EYE_BRIDGE.surface
	assert(not a.motion._has_support(bridge.bounds.get_center(),bridge.height,a.surfaces,true),"Temporary support is never a recovery anchor")
	var anchor:Vector2=a.position
	# Real jump and physical landing.
	press(KEY_SPACE)
	await frames(roundi(hz*1.35))
	assert(a.motion.grounded and is_equal_approx(a.motion.elevation,38.0),str(a.motion.snapshot()))
	assert(a.position.distance_to(anchor)<1.0)
	# A physically placed unique tool uses the very same temporary
	# observation support and retains its separate dry floor anchor.
	var tool_point:=Vector2(578,450)
	assert(w._place_showcase_tool("remote",tool_point,38.))
	await frames(roundi(hz*.65))
	assert(w._showcase_ground.remote.drop.grounded and w._showcase_ground.remote.drop.elevation==38. and w._showcase_ground.remote.drop._safe_elevation==0.)
	var saved:Dictionary=Profile.make(w)
	assert(saved.observation_surfaces.has("EYE_BRIDGE") and saved.observer_direction=="east")
	assert(w.save_meadow_profile())
	var restored:=Entry.instantiate()
	restored.authored_observation_surfaces.assign(specs)
	root.add_child(restored)
	assert(restored.restore_meadow_profile(saved))
	assert(restored.actor.motion.grounded and restored.actor.motion.elevation==38.0 and not restored.observer.luna_eyes_open)
	assert(restored._showcase_ground.remote.drop.grounded and restored._showcase_ground.remote.drop.elevation==38.)
	assert(restored.moon.direction==&"east")
	# A saved geometry ID is only the old frame. Reopening the eyes
	# during restore must not retain the support or create a safe anchor.
	var changed_profile:=saved.duplicate(true)
	changed_profile.eyes=true
	var changed:=Entry.instantiate()
	changed.authored_observation_surfaces.assign(specs)
	root.add_child(changed)
	assert(changed.restore_meadow_profile(changed_profile))
	assert(not changed.actor.motion.grounded and not changed.observation_surfaces.active.has("EYE_BRIDGE"))
	assert(not changed._showcase_ground.remote.drop.grounded and changed._showcase_ground.remote.drop.elevation==38. and changed._showcase_ground.remote.point==tool_point)
	assert(Profile._preflight(changed,Profile.make(changed),changed.profile_path))
	changed.queue_free()
	restored.queue_free()
	await process_frame
	w.cam.make_current()
	# Opening the eyes removes support rather than moving the body.
	_eye_key(false)
	await frames(3)
	assert(not on("EYE_BRIDGE") and not a.motion.grounded and a.motion.elevation<38.0 and a.position.distance_to(anchor)<1.0)
	assert(not w._showcase_ground.remote.drop.grounded and w._showcase_ground.remote.drop.elevation<38.0)
	await frames(roundi(hz*.7))
	assert(a.motion.grounded and is_zero_approx(a.motion.elevation))
	assert(w._showcase_ground.remote.drop.grounded and w._showcase_ground.remote.drop.elevation==0. and w._showcase_ground.remote.point==tool_point)
	# A real wall breaks personal gaze; the camera remains an independent
	# observer. Its decision is not the visibility of a sprite.
	var wall:Dictionary={"bounds":Rect2(596,420,10,60),"height":100.0,"layer":1}
	w._walls.append(wall)
	await frames(2)
	assert(not on("EYE_PRESENT") and on("CAMERA_PRESENT"))
	w._walls.erase(wall)
	await frames(2)
	assert(on("EYE_PRESENT"))
	# Camera sees actual projected rectangle; shift the locked frame to put
	# one support completely outside it and another inside it.
	assert(w.hud.activate_tool("camera"))
	press(KEY_E)
	assert(w.utility_artifacts.camera_locked)
	w.cam.position=Vector2(505,345)
	w.cam.reset_smoothing()
	w.cam.force_update_scroll()
	await frames(3)
	assert(on("CAMERA_BRIDGE") and on("CAMERA_PRESENT"))
	_eye_key(true)
	await frames(2)
	assert(on("CAMERA_BRIDGE") and on("CAMERA_PRESENT"))
	_eye_key(false)
	# Luna actually lands on an out-of-frame support, then the same
	# real frame moves over it. No invisible collider stays behind.
	point(a,Vector2(1120,435))
	await frames(2)
	press(KEY_SPACE)
	await frames(roundi(hz*1.35))
	assert(a.motion.grounded and is_equal_approx(a.motion.elevation,38.0),"The outside-camera rule supports the physical body")
	var camera_bridge_position:Vector2=a.position
	w.cam.position=Vector2(890,345)
	w.cam.reset_smoothing()
	w.cam.force_update_scroll()
	await frames(3)
	assert(not on("CAMERA_BRIDGE") and not a.motion.grounded and a.motion.elevation<38.0)
	assert(a.position.distance_to(camera_bridge_position)<1.0)
	await frames(roundi(hz*.65))
	assert(a.motion.grounded and is_zero_approx(a.motion.elevation))
	press(KEY_E)
	await frames(3)
	# Underlayer: both the hero and the entire support must be outside
	# every wand field. These are the real wand objects, not a state flag.
	assert(w.wand_pair.drop_held(Vector2(280,450),w.LevelID))
	w._restore_ground_wand(Vector2(280,450),0.0)
	point(a,Vector2(845,455))
	await frames(3)
	assert(on("UNDER_BRIDGE") and not on("CAVE_UNDER"))
	w.wand_pair.duplicate=Field.new()
	assert(w.wand_pair.duplicate.drop_at(Vector2(940,470),w.LevelID))
	await frames(3)
	assert(not on("UNDER_BRIDGE"))
	w.wand_pair.duplicate=null
	await frames(3)
	assert(on("UNDER_BRIDGE"))
	# Change location by the existing actual E input; no support leaks
	# from the separate cave. Actual cave field is independent of eyes.
	point(a,Lake.MEADOW_GATE)
	await frames(2)
	# Camera is still equipped. Its own E action has priority over an
	# incidental nearby threshold unless the cursor points at the gate.
	var gate_aim:=InputEventMouseMotion.new()
	gate_aim.position=w.get_viewport().get_canvas_transform()*(Lake.MEADOW_GATE-Vector2(0,24))
	w.get_viewport().push_input(gate_aim,true)
	assert(w._interaction_context(gate_aim.position)=="LAKE")
	press(KEY_E)
	await frames(8)
	assert(w.duplication_lake.inside() and on("CAVE_UNDER") and not on("UNDER_BRIDGE"))
	point(a,Vector2(2630,665))
	await frames(2)
	press(KEY_SPACE)
	await frames(roundi(hz*1.35))
	assert(a.motion.grounded and is_equal_approx(a.motion.elevation,38.0))
	# When a duplicate projects this exact physical footprint, the
	# platform disappears even if the original wand remains far away.
	w.wand_pair.duplicate=Field.new()
	assert(w.wand_pair.duplicate.drop_at(Vector2(2628,701),Lake.ID))
	await frames(3)
	assert(not on("CAVE_UNDER") and not a.motion.grounded and a.motion.elevation<38.0)
	w.wand_pair.duplicate=null
	await frames(roundi(hz*.65))
	# Invalid support IDs cannot manufacture a saved permanent platform.
	var rejected:=Entry.instantiate()
	rejected.authored_observation_surfaces.assign(specs)
	root.add_child(rejected)
	var bad:=saved.duplicate(true)
	bad.observation_surfaces.append("MISSING_SUPPORT")
	assert(not rejected.restore_meadow_profile(bad))
	rejected.queue_free()
	await process_frame
	print("OBSERVATION SURFACES OK: actual jump, fall, fauna supports, wall, camera, two fields and location, save, ",hz," FPS ",root.size)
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
