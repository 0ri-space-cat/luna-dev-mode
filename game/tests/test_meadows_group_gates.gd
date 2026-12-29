extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Fixture="res://tests/fixtures/meadow_basin_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func tap(code:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		e.physical_keycode=code
		w._input(e)
func place(body:Body,point:Vector2,location:String):
	assert(not body.is_attached() and not body.has_passenger())
	assert(Travel._place(w,body,point,0.,location),str([body.entity_id,point]))
func pair(root_body:Body,rider:Body,location:String,carried:bool):
	assert(root_body.location_id==location and rider.location_id==location and w._entity_location(root_body.position)==location)
	assert(root_body._rider==rider and rider._carrier==root_body and rider._carried==carried)
	assert(root_body.position.is_equal_approx(rider.position) and is_equal_approx(rider.motion.elevation,root_body.motion.elevation+root_body._attachment_height(carried)))
	assert(root_body.motion.grounded and not rider.motion.grounded)
	assert(root_body.motion._has_support(root_body.motion._safe_position,root_body.motion._safe_elevation,root_body.surfaces,true))
	assert(rider.motion._has_support(rider.motion._safe_position,rider.motion._safe_elevation,rider.surfaces,true))
	assert(w._entity_location(root_body.motion._safe_position)==location and w._entity_location(rider.motion._safe_position)==location)
	assert(w._entity_location(Vector2(rider.emergency_anchor.x,rider.emergency_anchor.y))==location)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://group_gates.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.actor
	var fox:Body=w._fox
	var blocker:Body=w.entities.get_entity("LEVEL_SWIM_FOX")
	var turtle:Body=w.entities.get_entity("LEVEL_SWIM_TURTLE")
	var bag:Array=w.backpack.items.duplicate()
	var identities:Array=w.entities.list_ids()
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("pickable",true) and fox.set_parameter("size",.7))
	assert(blocker.set_parameter("ai_enabled",false) and blocker.set_parameter("behavior_mode","IDLE"))
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"GROUP_GLOW":{"ability_id":"GLOW","enabled":true,"protected":false}}}))
	var token:Dictionary=fox.record.get_components()
	place(a,Vector2(390,440),w.LevelID)
	assert(w._place_showcase_tool("camera",Vector2(355,485),0.))
	var camera_point:Vector2=w._showcase_ground.camera.point
	place(fox,Vector2(413,440),w.LevelID)
	w.moon.direction=&"east"
	await frames(.15)
	tap(KEY_F)
	assert(fox.is_carried_by(a),str([a.position,fox.position]))
	# A body above the carrier's head occupies only the carried fox's
	# future volume. The complete pair, not just Luna, must fit.
	var entry:Vector2=w.spatial.resolve_entry(w.route,Third,w.access.avatar_access_level).position
	place(blocker,entry,Third)
	blocker.motion.elevation=a.body_height()+5.
	blocker.motion.grounded=false
	blocker.motion.vertical_speed=0.
	blocker._sync_projection()
	assert(w.utility_artifacts.portals._arrival_safe(a,entry,0.,1.,0.,Third), "Luna alone fits beneath the blocker")
	var old:Vector2=a.position
	assert(not Travel.move_to_address(w,a,Third),"The known-address teleport keeps its old single-body rule.")
	tap(KEY_E)
	assert(a.position==old and a.location_id==w.LevelID and fox.is_carried_by(a))
	place(blocker,Vector2(5105,535),Third)
	tap(KEY_E)
	await frames(.12)
	pair(a,fox,Third,true)
	assert(fox.record.get_components()==token and w.backpack.items==bag and w.entities.list_ids()==identities)
	assert(w._showcase_ground.camera.point==camera_point and not w.tool_is_carried("camera") and w.projection.carried)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	a=w.actor
	fox=w._fox
	blocker=w.entities.get_entity("LEVEL_SWIM_FOX")
	turtle=w.entities.get_entity("LEVEL_SWIM_TURTLE")
	pair(a,fox,Third,true)
	assert(fox.record.get_components()==token)
	# Real return and release, not inventory removal.
	tap(KEY_E)
	await frames(.12)
	pair(a,fox,w.LevelID,true)
	tap(KEY_F)
	await frames(.3)
	assert(not a.has_passenger() and not fox.is_attached() and fox.location_id==w.LevelID and fox.motion.grounded)
	place(a,Vector2(390,440),w.LevelID)
	await frames(.1)
	tap(KEY_E)
	await frames(.12)
	assert(a.location_id==Third)
	# Same gate for a real rideable resident with ordinary R boarding.
	assert(turtle.set_parameter("ai_enabled",false) and turtle.set_parameter("behavior_mode","IDLE") and turtle.set_parameter("rideable",true) and turtle.set_parameter("mass",3.))
	place(turtle,Vector2(5060,480),Third)
	place(a,Vector2(5033,480),Third)
	w.moon.direction=&"east"
	await frames(.15)
	tap(KEY_R)
	pair(turtle,a,Third,false)
	place(fox,Vector2(430,450),w.LevelID)
	var before:Vector2=turtle.position
	tap(KEY_E)
	assert(turtle.position==before and a.location_id==Third and a.is_riding())
	place(fox,Vector2(480,490),w.LevelID)
	tap(KEY_E)
	await frames(.12)
	pair(turtle,a,w.LevelID,false)
	# The special duplicate-lake gate must obey exactly the same group
	# contract. Set up the second actual R interaction by the shore.
	tap(KEY_R)
	await frames(.3)
	assert(not a.is_attached() and not turtle.has_passenger())
	place(turtle,Lake.MEADOW_GATE-Vector2(25,0),w.LevelID)
	place(a,turtle.position-Vector2(27,0),w.LevelID)
	w.moon.direction=&"east"
	await frames(.12)
	tap(KEY_R)
	pair(turtle,a,w.LevelID,false)
	tap(KEY_E)
	await frames(.12)
	pair(turtle,a,Lake.ID,false)
	assert(w.duplication_lake.inside() and w.backpack.items==bag and w.entities.list_ids()==identities)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	a=w.actor
	turtle=w.entities.get_entity("LEVEL_SWIM_TURTLE")
	pair(turtle,a,Lake.ID,false)
	# Capture an immutable real mounted checkpoint, travel back and
	# dismount, then use the ordinary time button to return to the
	# historical group, not a second manual snapshot.
	await frames(1.2)
	var mark:Dictionary=w.world_history._records.back()
	var saved:Dictionary=JSON.parse_string(mark.encoded.get_string_from_utf8())
	assert(saved.world.entities.any(func(row):return row.id==a.entity_id and row.attachment.carrier_id==turtle.entity_id))
	tap(KEY_E)
	await frames(.13)
	pair(turtle,a,w.LevelID,false)
	tap(KEY_R)
	await frames(.4)
	assert(not a.is_attached() and not turtle.has_passenger())
	assert(w.world_clock.set_pace_scale(4.))
	while w.world_history.now<float(mark.stamp)+60.12:await physics_frame
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.hud.activate_tool("time-button"))
	assert(w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if current_scene!=host:break
	assert(current_scene!=host)
	w=current_scene.world
	pair(w.entities.get_entity("LEVEL_SWIM_TURTLE"),w.actor,Lake.ID,false)
	assert(w.backpack.items==bag and w.entities.list_ids()==identities and w._showcase_ground.camera.point==camera_point)
	print("PASS F6 GROUP GATES: real carry/R mount, blocked passenger volume, ordinary and Lake gates, stable IDs, actual save/return and REWIND ",hz," ",root.size)
	current_scene.queue_free()
	await process_frame
	quit()
