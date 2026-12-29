extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Flow=preload("res://scripts/meadows/meadow_flow_transit.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Fixture="res://tests/fixtures/meadow_flow_catalog.json"
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func check_authoring():
	var original:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(original) and space.import_catalog(original,router))
	var baseline:Dictionary=space.flow_links.duplicate(true)
	for error in ["dry","still","bad_destination","bad_entry","duration","same"]:
		var corrupt:Dictionary=original.duplicate(true)
		var spatial:Dictionary=corrupt.locations.back().spatial
		var link:Dictionary=spatial.flow_links[0]
		match error:
			"dry":link.bounds=[5500,500,40,40]
			"still":spatial.water[0].flow=[0,0]
			"bad_destination":link.destination="NOT_REAL"
			"bad_entry":link.entry="NOT_REAL"
			"duration":link.seconds=-1
			"same":link.destination="QA_SPATIAL_TEMPLATE"
		assert(router.import_catalog(corrupt) and not space.import_catalog(corrupt,router),error)
		assert(space.flow_links==baseline)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	check_authoring()
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://flow_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.2)
	w=current_scene.world
	var donut:Node=w.create_meadow_consumable("QA_FLOW_DONUT","RAINBOW_DONUT",Vector2(5405,380),0.)
	var potion:Node=w.create_meadow_consumable("QA_FLOW_VIAL","COLOR_VIAL",Vector2(5405,420),0.,-1,[{"id":"COLOR","hue":.2,"value":10.}])
	assert(donut!=null and potion!=null)
	# Real water supplies lateral movement, no application of Flow.tick here.
	donut.set_parameter("mass",.25)
	potion.set_parameter("mass",.25)
	donut.set_parameter("portions",2)
	var original_effects:Array=donut.food_effects.duplicate(true)
	donut.apply_impulse(Vector2(32,0),0.)
	potion.apply_impulse(Vector2(32,0),0.)
	for i in 12*hz:
		await physics_frame
		if not Flow.state(donut).is_empty() and not Flow.state(potion).is_empty():break
	assert(not Flow.state(donut).is_empty() and not Flow.state(potion).is_empty(),"actual current enters transit: "+str(donut.position)+" "+str(potion.position))
	assert(donut.stowed and potion.stowed and not donut.visible and not w.backpack.items.has(donut.entity_id))
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.save_meadow_profile())
	for error in ["bad_link","bad_timer","bag_conflict","visible"]:
		var corrupt:Dictionary=snapshot.duplicate(true)
		var row:Dictionary=corrupt.world.entities.filter(func(e):return e.id=="QA_FLOW_DONUT")[0]
		match error:
			"bad_link":row.flow_transit.link="UNKNOWN"
			"bad_timer":row.flow_transit.remaining=9999.
			"bag_conflict":corrupt.bag.items[0]=row.id
			"visible":row.stowed=false
		assert(not w.restore_meadow_profile(corrupt),error)
		assert(donut==w.entities.get_entity("QA_FLOW_DONUT") and donut.stowed)
	var remaining:float=Flow.state(donut).remaining
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.5)
	assert(is_equal_approx(remaining,Flow.state(donut).remaining))
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.restore_meadow_profile(snapshot),"transit profile restores")
	donut=w.entities.get_entity("QA_FLOW_DONUT");potion=w.entities.get_entity("QA_FLOW_VIAL")
	assert(donut.stowed and is_equal_approx(Flow.state(donut).remaining,remaining))
	# First arrival occupies the exact shore; second waits without duplicating.
	await frames(4.)
	assert(donut.stowed!=potion.stowed)
	var arrived:Node=donut if not donut.stowed else potion
	var waiting:Node=potion if arrived==donut else donut
	assert(arrived.location_id=="ET_MEADOWS_ART_TEST" and arrived.position.distance_to(Vector2(430,450))<2.)
	assert(Flow.state(waiting).remaining==0.)
	arrived.position+=Vector2(70,0)
	await frames(.2)
	assert(not waiting.stowed and waiting.location_id=="ET_MEADOWS_ART_TEST")
	assert(donut.get_parameter("portions")==2,"portions "+str(donut.get_parameter("portions")))
	assert(JSON.stringify(donut.food_effects)==JSON.stringify(JSON.parse_string(JSON.stringify(original_effects))),"effects "+str(donut.food_effects))
	assert(donut==w.entities.get_entity("QA_FLOW_DONUT") and potion==w.entities.get_entity("QA_FLOW_VIAL"))
	assert(w.restore_meadow_profile(snapshot))
	assert(w.entities.get_entity("QA_FLOW_DONUT").stowed)
	# Record a real in-transit checkpoint, then run the player's actual
	# one-hour forward action and rewind using the ordinary history button.
	await frames(1.05)
	var history=w.world_history
	var choice:Dictionary=history.selection(.05)
	assert(not choice.is_empty())
	var past_rows:Array=choice.state.world.entities.filter(func(e):return e.id=="QA_FLOW_DONUT")
	assert(past_rows.size()==1 and past_rows[0].has("flow_transit"))
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	# Fix the autonomous route: Luna must not move the item blocking the shore.
	w.utility_artifacts.time_forward._rng.seed=372
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=KEY_E
		event.physical_keycode=KEY_E
		event.pressed=down
		w._input(event)
	assert(w.utility_artifacts.time_forward.active())
	for i in 4000:
		await physics_frame
		if not w.utility_artifacts.time_forward.active():break
	assert(not w.utility_artifacts.time_forward.active())
	var d:Node=w.entities.get_entity("QA_FLOW_DONUT")
	var v:Node=w.entities.get_entity("QA_FLOW_VIAL")
	assert(d.stowed!=v.stowed and (Flow.state(d) if d.stowed else Flow.state(v)).remaining==0.)
	w.utility_artifacts.time_direction="REWIND"
	assert(not history.selection().is_empty())
	assert(w.request_history_jump())
	await frames(.3)
	w=current_scene.world
	var rewound:Node=w.entities.get_entity("QA_FLOW_DONUT")
	assert(is_instance_valid(rewound) and rewound.stowed and not Flow.state(rewound).is_empty())
	print("PASS F6 physical flow transit at ",hz)
	quit()
