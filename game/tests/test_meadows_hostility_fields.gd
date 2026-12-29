extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Fixture="res://tests/fixtures/meadow_hostility_catalog.json"
const Site="QA_HOSTILITY_SETTLEMENT"
const Source="LEVEL_ANGRY_EMOT"
const Fox="LEVEL_ANGRY_FOX"
const Turtle="LEVEL_ANGRY_TURTLE"
const Other="LEVEL_UNINVOLVED_FOX"
var host:Node
var w:Node
var hz:=60
var helper_failed:=false
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.pressed=down
	e.keycode=code
	e.physical_keycode=code
	w.get_viewport().push_input(e,true)
func tap(code:Key):
	key(code,true)
	key(code,false)
func body(id:String):return w.entities.get_entity(id)
func place(target:Node,point:Vector2,location:=Site):
	assert(Travel._place(w,target,point,0.,location),str([target.entity_id,point]))
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data))
	assert(space.import_catalog(data,router),space.last_error)
	var stable:Dictionary=space.population.duplicate(true)
	assert(stable[Source].hostility_field.members==[Fox,Turtle])
	for kind in ["radius","duplicate","missing","self","emot","wrong_form","outside","patrol","unknown_key"]:
		var bad:Dictionary=data.duplicate(true)
		var rows:Array=bad.locations[-2].entities
		var field:Dictionary=rows[0].hostility_field
		match kind:
			"radius":field.radius=361
			"duplicate":field.members=[Fox,Fox]
			"missing":field.members=["LEVEL_MISSING"]
			"self":field.members=[Source]
			"emot":field.members=["LEVEL_ORDINARY_EMOT"]
			"wrong_form":rows[1].hostility_field=field.duplicate(true)
			"outside":field.radius=90
			"patrol":rows[0].patrol=[[5460,450]]
			"unknown_key":field.fake=true
		assert(router.import_catalog(bad),kind)
		assert(not space.import_catalog(bad,router) and space.population==stable,kind)
func source_check(wanted:bool):
	for id:String in [Fox,Turtle]:
		var neighbor:Node=body(id)
		assert(w.hostility_fields.source_for(neighbor)==(Source if wanted else ""),str([id,w.hostility_fields.source_for(neighbor)]))
		assert(neighbor.get_parameter("luna_relation")=="NEUTRAL", "Influence must not overwrite saved relation")
	if wanted:assert(w.hostility_fields.source_for(body(Other)).is_empty())
func pursuit(wanted:bool):
	await frames(.35)
	for id:String in [Fox,Turtle]:
		var neighbor:Node=body(id)
		if neighbor.is_pursuing(w.actor.entity_id)!=wanted:helper_failed=true
		assert(neighbor.is_pursuing(w.actor.entity_id)==wanted,str([id,neighbor.brain.last_resolved_mode,neighbor.brain.last_target_id,neighbor.autonomous_destination]))
	assert(not body(Other).is_pursuing(w.actor.entity_id))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://hostility_qa_%d_%d.json"%[hz,OS.get_process_id()]
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.45)
	w=host.world
	place(w.actor,Vector2(5450,525))
	var emitter:Node=body(Source)
	var identities:Array=w.entities.list_ids()
	assert(emitter.get_parameter("luna_relation")=="HOSTILE")
	assert(not emitter.visible and not w.actor.get_parameter("see_invisible"))
	assert(not w._relation_targets(body(Fox)).has("emot"))
	source_check(true)
	await pursuit(true)
	# Invisible cause acts regardless of the observation channel.
	key(KEY_V,true)
	await frames(.45)
	assert(not w.observer.luna_eyes_open and not emitter.visible)
	source_check(true)
	await pursuit(true)
	key(KEY_V,false)
	# A physical movement of the source interrupts influence without
	# altering the identities or stored dispositions of residents.
	place(body(Turtle),Vector2(5570,420))
	place(emitter,Vector2(5790,420))
	assert(emitter.position.distance_to(body(Turtle).position)<260.0)
	assert(w.hostility_fields.source_for(body(Turtle)).is_empty(),"Physical wall blocks the hidden cause")
	place(emitter,Vector2(4930,620))
	source_check(false)
	place(emitter,Vector2(5450,420))
	place(body(Fox),Vector2(5320,420))
	source_check(true)
	# Explicit individual loyalty/relations and disabling AI stay useful.
	assert(body(Fox).set_parameter("luna_relation","FRIEND"))
	assert(w.hostility_fields.directive_for(body(Fox)).is_empty())
	assert(body(Fox).set_parameter("luna_relation","NEUTRAL"))
	assert(emitter.try_fall_asleep(1.0))
	source_check(false)
	await pursuit(false)
	await frames(.8)
	assert(not emitter.get_parameter("asleep"))
	source_check(true)
	await pursuit(true)
	await frames(2.2)
	var mark:Dictionary=w.world_history.selection(.2)
	assert(not mark.is_empty())
	var mark_source:Dictionary={}
	for row:Dictionary in mark.state.world.entities:
		if row.id==Source:mark_source=row
	assert(not mark_source.is_empty())
	var before:Dictionary=Profile.make(w)
	# The wand cannot select a hidden source before ordinary awakened sight.
	place(w.actor,Vector2(5450,490))
	var aim:=InputEventMouseMotion.new()
	aim.position=w._hack_pick_rect(emitter).get_center()
	w.get_viewport().push_input(aim,true)
	tap(KEY_Z)
	assert(w._target!=Source)
	if w.editor.visible:w.close_target()
	assert(w.utility_artifacts.antimemetic.awaken_sight_from_toffi())
	await frames(.3)
	assert(emitter.visible and w.actor.get_parameter("see_invisible"))
	source_check(true)
	aim.position=w._hack_pick_rect(emitter).get_center()
	w.get_viewport().push_input(aim,true)
	tap(KEY_Z)
	assert(w.editor.visible and w._target==Source,str([w._target,w.editor.visible]))
	assert(w._ordinary_item_spec(emitter).relationships.get("LUNA")=="HOSTILE")
	assert(w.commit_target(Source,{"relationship_cards":{"LUNA":"NEUTRAL"}}))
	await frames(.4)
	assert(emitter.visible and emitter.get_parameter("luna_relation")=="NEUTRAL")
	source_check(false)
	await pursuit(false)
	assert(w.entities.list_ids()==identities)
	var after:Dictionary=Profile.make(w)
	# Actual saved scene re-load preserves the corrected Emot instead of
	# refreshing its authored hostile initial condition.
	assert(Profile.restore(w,before))
	await frames(.3)
	assert(body(Source).get_parameter("luna_relation")=="HOSTILE")
	source_check(true)
	assert(Profile.restore(w,after))
	await frames(.3)
	assert(body(Source).get_parameter("luna_relation")=="NEUTRAL")
	source_check(false)
	# Genuine one-hour rewind of the source returns the cause, not an
	# independent quest flag. No membership is written to the profile.
	assert(w.world_clock.set_pace_scale(4.))
	while w.world_history.now<float(mark.stamp)+60.12:await physics_frame
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.hud.activate_tool("time-button") and w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	await frames(.3)
	assert(body(Source).get_parameter("luna_relation")=="HOSTILE")
	source_check(true)
	assert(Profile.restore(w,after))
	await frames(.3)
	assert(w.save_meadow_profile())
	var path:String=host.profile_path
	assert(Profile.load_scene(host,path))
	host=current_scene
	w=host.world
	await frames(.4)
	assert(body(Source).get_parameter("luna_relation")=="NEUTRAL")
	source_check(false)
	assert(w.entities.list_ids()==identities)
	# Radius-only authoring applies to a creature entering the field;
	# moving the same unseen source also influences it, without any
	# predeclared list or global attitude change.
	var roaming:Node=body("LEVEL_RADIUS_FOX")
	var radius_source:Node=body("LEVEL_RADIUS_EMOT")
	place(w.actor,Vector2(6650,530),"QA_HOSTILITY_RADIUS")
	place(roaming,Vector2(6960,560),"QA_HOSTILITY_RADIUS")
	assert(w.hostility_fields.source_for(roaming).is_empty())
	place(roaming,Vector2(6790,470),"QA_HOSTILITY_RADIUS")
	assert(w.hostility_fields.source_for(roaming)=="LEVEL_RADIUS_EMOT")
	await frames(.35)
	assert(roaming.is_pursuing(w.actor.entity_id))
	place(radius_source,Vector2(7100,380),"QA_HOSTILITY_RADIUS")
	await frames(.35)
	assert(w.hostility_fields.source_for(roaming).is_empty() and not roaming.is_pursuing(w.actor.entity_id))
	assert(roaming.get_parameter("luna_relation")=="NEUTRAL")
	# The radius source moved into a real different region affects an
	# original pre-existing body, not a bespoke "monster settlement" clone.
	var ordinary:Node=w._fox
	assert(ordinary.set_parameter("behavior_mode","WANDER") and ordinary.set_parameter("luna_relation","NEUTRAL") and ordinary.set_parameter("ai_enabled",true))
	assert(Travel._place(w,w.actor,Vector2(700,490),0.,w.LevelID))
	assert(Travel._place(w,radius_source,Vector2(720,405),0.,w.LevelID))
	assert(Travel._place(w,ordinary,Vector2(820,460),0.,w.LevelID))
	assert(w.hostility_fields.source_for(ordinary)=="LEVEL_RADIUS_EMOT")
	await frames(.35)
	assert(ordinary.is_pursuing(w.actor.entity_id))
	place(radius_source,Vector2(7100,380),"QA_HOSTILITY_RADIUS")
	await frames(.35)
	assert(w.hostility_fields.source_for(ordinary).is_empty() and not ordinary.is_pursuing(w.actor.entity_id),str([ordinary.brain.last_resolved_mode,ordinary.brain.last_target_id,ordinary.autonomous_destination]))
	assert(not helper_failed)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".cfg"))
	print("PASS: invisible resident field, native hostile pursuit, wall/range, individual override, sleep, real Z correction, reload and REWIND @",hz," ",root.size)
	quit()
