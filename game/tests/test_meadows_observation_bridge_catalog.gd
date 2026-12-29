extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Fixture="res://tests/fixtures/meadow_observation_bridge_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const Shy="QA_SHY_BRIDGE"
const Meta="QA_META_PRESENT"
const Hidden="QA_META_HIDDEN"
var w:Node
var host:Node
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
func place(body:Body,point:Vector2,location:=Third):
	assert(not body.is_attached() and not body.has_passenger())
	assert(Travel._place(w,body,point,0.,location),str([body.entity_id,point]))
func active(id:String)->bool:return w.observation_surfaces.active.has(id)
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router))
	var stable:Dictionary=space.regions.duplicate(true)
	assert(space.observation_bridge_specs().size()==4)
	for kind in ["wrong_rule","underside","missing_rule","wrong_shape","outside","legacy","duplicate","fragile_duplicate","carrier_overlap","natural_overlap","unknown_key","too_many"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.locations.back()
		var bridge:Dictionary=row.spatial.observation_bridges[0]
		match kind:
			"wrong_rule":bridge.rule="JUMP_FRAGILE"
			"underside":bridge.rule="UNDERSIDE"
			"missing_rule":bridge.erase("rule")
			"wrong_shape":bridge.outline=[bridge.outline[0],bridge.outline[2],bridge.outline[1],bridge.outline[3]]
			"outside":bridge.outline[0]=[4790,535]
			"legacy":bad.locations[0].spatial.observation_bridges=[bridge]
			"duplicate":row.spatial.observation_bridges[1].id=bridge.id
			"fragile_duplicate":row.spatial.fragile_bridges=[{"id":bridge.id,"height":38,"outline":bridge.outline}]
			"carrier_overlap":row.spatial.carriers=[{"id":"BAD_CARRIER","bounds":[5025,550,80,54],"height":38,"minimum":6,"capacity":3,"speed":15}]
			"natural_overlap":row.spatial.phenomena=[{"id":"BAD_CALENDAR","start":100,"end":200,"supports":[{"id":"BAD_TOP","outline":bridge.outline,"height":38}]}]
			"unknown_key":bridge.switch=true
			"too_many":
				for j in 33:
					var item:Dictionary=bridge.duplicate(true)
					item.id="BRIDGE_%d"%j
					row.spatial.observation_bridges.append(item)
		assert(router.import_catalog(bad))
		assert(not space.import_catalog(bad,router) and space.regions==stable,kind)
func pair(mount:Body,rider:Body):
	assert(rider.is_riding() and rider._carrier==mount and mount._rider==rider and not rider.motion.grounded)
	assert(mount.location_id==Third and rider.location_id==Third and mount.position.is_equal_approx(rider.position))
	assert(is_equal_approx(rider.motion.elevation,mount.motion.elevation+mount._attachment_height(false)) and is_equal_approx(rider.motion.vertical_speed,mount.motion.vertical_speed))
func reload_world():
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
func prepare(body:Body):
	assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
func tool_on(id:String,at:Vector2):
	assert(w._showcase_ground.has(id))
	var row:Dictionary=w._showcase_ground[id]
	assert(row.point==at and row.drop.grounded and is_equal_approx(row.drop.elevation,38.) and is_zero_approx(row.drop._safe_elevation),str([id,row.drop.snapshot()]))
func tool_falling(id:String,at:Vector2):
	var row:Dictionary=w._showcase_ground[id]
	assert(row.point==at and not row.drop.grounded and row.drop.elevation<=38. and row.drop.elevation>0.)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://observation_bridge_catalog.json"
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(w.observation_surfaces.definitions.has(Shy) and w.observation_surfaces.definitions.has(Meta),"Real F6 authored catalog must create the existing observation laws without exported scene-local patches")
	var a:Body=w.actor
	var fox:Body=w._fox
	prepare(fox)
	assert(fox.set_parameter("rideable",true) and fox.set_parameter("mass",3.) and fox.set_parameter("gravity_scale",.72))
	place(a,Vector2(5058,575))
	place(fox,Vector2(5085,575))
	w.moon.direction=&"east"
	await frames(.15)
	assert(not active(Shy))
	_eye_key(true)
	await frames(.1)
	assert(active(Shy) and not w.observer.luna_eyes_open and not active("QA_EYE_PRESENT"))
	tap(KEY_R)
	pair(fox,a)
	tap(KEY_SPACE)
	await frames(1.7)
	assert(fox.motion.grounded and is_equal_approx(fox.motion.elevation,38.),str(fox.motion.snapshot()))
	pair(fox,a)
	var tool_at:=Vector2(5128,575)
	assert(w._place_showcase_tool("remote",tool_at,38.))
	await frames(.65)
	tool_on("remote",tool_at)
	var saved:=Profile.make(w)
	assert(saved.observation_surfaces.has(Shy) and not saved.eyes)
	assert(w.save_meadow_profile())
	reload_world()
	a=w.actor
	fox=w._fox
	pair(fox,a)
	tool_on("remote",tool_at)
	assert(fox.motion.grounded and fox.motion.elevation==38. and not w.observer.luna_eyes_open and active(Shy))
	var old:=fox.position
	_eye_key(false)
	await frames(.08)
	assert(not active(Shy) and not fox.motion.grounded and fox.motion.elevation<38. and fox.motion.elevation>0. and fox.position==old)
	pair(fox,a)
	tool_falling("remote",tool_at)
	assert(w.save_meadow_profile())
	var fallen:=fox.motion.elevation
	reload_world()
	a=w.actor
	fox=w._fox
	pair(fox,a)
	assert(not active(Shy) and not fox.motion.grounded and is_equal_approx(fox.motion.elevation,fallen))
	tool_falling("remote",tool_at)
	await frames(.8)
	assert(fox.motion.grounded and fox.motion.elevation==0. and w._showcase_ground.remote.drop.grounded and w._showcase_ground.remote.drop.elevation==0.)
	pair(fox,a)
	tap(KEY_R)
	assert(not a.is_attached())
	# A second physical body, printed by the regular Catalog, carries a
	# real fox on a camera-dependent support. Personal eyes don't control it.
	place(a,Vector2(5600,405))
	var summons=w.utility_artifacts.summons
	assert(w.hud.activate_tool("catalog"))
	assert(summons.begin({"id":"turtle","label":"Черепашка","studied":true,"available":true,"portrait":w.TURTLE_CELS[0]},"original",Vector2(5640,445)))
	var rain=summons.pending.get_child(0)
	rain.set_process(false)
	rain.advance(rain.LENGTH+.01)
	await frames(.18)
	var turtle:Body=w.entities.get_entity(summons.live_id)
	assert(is_instance_valid(turtle) and turtle.record.category=="turtle")
	prepare(turtle)
	assert(turtle.set_parameter("rideable",true) and turtle.set_parameter("mass",3.) and turtle.set_parameter("gravity_scale",.72))
	assert(fox.set_parameter("size",.65) and fox.set_parameter("mass",.8))
	place(turtle,Vector2(5720,410))
	place(fox,Vector2(5693,410))
	await frames(.1)
	assert(active(Meta) and not active(Hidden),str([w.cam.position,w.cam.zoom,active(Meta),active(Hidden)]))
	assert(turtle.try_board(fox))
	turtle.jump()
	await frames(1.7)
	pair(turtle,fox)
	assert(turtle.motion.grounded and turtle.motion.elevation==38.)
	_eye_key(true)
	await frames(.12)
	assert(active(Meta) and not active(Hidden) and turtle.motion.grounded)
	_eye_key(false)
	place(a,Vector2(5690,370))
	var meta_tool:=Vector2(5770,410)
	assert(w._place_showcase_tool("hourglass",meta_tool,38.))
	await frames(.65)
	tool_on("hourglass",meta_tool)
	var id:=turtle.entity_id
	var ids:Array=w.entities.list_ids()
	assert(w.save_meadow_profile())
	reload_world()
	a=w.actor
	fox=w._fox
	turtle=w.entities.get_entity(id)
	pair(turtle,fox)
	tool_on("hourglass",meta_tool)
	assert(active(Meta) and turtle.motion.grounded)
	# Real E gate changes the external frame. The off-screen pair and
	# loose instrument fall together without being moved to Luna's address.
	place(a,Vector2(5160,480))
	await frames(.1)
	assert(active(Meta))
	tap(KEY_E)
	await frames(.1)
	assert(a.location_id==w.LevelID and not active(Meta) and active(Hidden))
	assert(not turtle.motion.grounded and turtle.motion.elevation<38. and turtle.motion.elevation>0.)
	pair(turtle,fox)
	tool_falling("hourglass",meta_tool)
	assert(w.save_meadow_profile())
	reload_world()
	a=w.actor
	fox=w._fox
	turtle=w.entities.get_entity(id)
	pair(turtle,fox)
	assert(a.location_id==w.LevelID and not active(Meta) and active(Hidden) and not turtle.motion.grounded)
	tool_falling("hourglass",meta_tool)
	# History is deliberately process-local; take a genuine sample after
	# the disk reload, while this restored off-screen group is still falling.
	await frames(.08)
	assert(not w.world_history._records.is_empty())
	var mark:Dictionary=w.world_history._records.front()
	var historical:Dictionary=JSON.parse_string(mark.encoded.get_string_from_utf8())
	assert(not historical.observation_surfaces.has(Meta) and historical.observation_surfaces.has(Hidden))
	var old_row:Dictionary={}
	for row:Dictionary in historical.world.entities:
		if row.id==id:old_row=row
	assert(not old_row.is_empty() and not old_row.motion.grounded and float(old_row.motion.elevation)>0.)
	await frames(.8)
	assert(turtle.motion.grounded and turtle.motion.elevation==0. and w._showcase_ground.hourglass.drop.grounded and w._showcase_ground.hourglass.drop.elevation==0.)
	pair(turtle,fox)
	assert(w.entities.list_ids()==ids)
	# Returning to the normal frame reforms the platform above them;
	# it does not pull the actual bodies or loose item back into the air.
	assert(Travel.move_to_address(w,a,Third))
	await frames(.12)
	assert(active(Meta) and not active(Hidden) and turtle.motion.elevation==0. and w._showcase_ground.hourglass.drop.elevation==0.)
	pair(turtle,fox)
	# Earlier observation state, physical group and tool belong to the
	# same actual time history. The accepted camera frame is restored.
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
	turtle=w.entities.get_entity(id)
	fox=w._fox
	assert(a.location_id==w.LevelID and not active(Meta) and active(Hidden) and not turtle.motion.grounded and is_equal_approx(turtle.motion.elevation,float(old_row.motion.elevation)))
	pair(turtle,fox)
	tool_falling("hourglass",meta_tool)
	assert(w.entities.list_ids()==ids)
	print("PASS F6 OBSERVATION BRIDGE CATALOG: validated data, real eyes/camera, two riding pairs, tools, offscreen, save/load and REWIND, ",hz," ",root.size)
	quit()

func _eye_key(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_V
	event.physical_keycode=KEY_V
	event.pressed=down
	w._input(event)
