extends SceneTree
const Scene=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Lake=preload("res://scripts/meadows/meadow_duplication_lake.gd")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
var w: Node
var events: Array[String]=[]
var first_encounters:=0
func _initialize() -> void:call_deferred("_test")
func _frames(n: int) -> void:
	for i in n:await physics_frame
	await process_frame
func _point(b: Node,p: Vector2) -> void:
	b.position=p
	b.location_id=w._entity_location(p)
	b.motion.reset_on_surface(p,0.0)
	b.velocity=Vector2.ZERO
	b._sync_projection()
func _test() -> void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w=Scene.instantiate()
	root.add_child(w)
	current_scene=w
	await _frames(8)
	var lake: Lake=w.duplication_lake
	lake.first_luna_copy_encounter.connect(func(_source,_copy):first_encounters+=1)
	lake.clone_behavior_event.connect(func(id,phase):events.append(id+":"+phase))
	_point(w.actor,Geometry.MEADOW_GATE-Vector2(45,0))
	var e:=InputEventKey.new()
	e.keycode=KEY_E
	e.pressed=true
	root.push_input(e,true)
	await _frames(5)
	assert(lake.inside())
	var contact:=Vector2(Geometry.ART.position.x+650,506)
	_point(w.actor,contact)
	await _frames(4)
	assert(first_encounters==1 and events.has(Lake.LUNA_COPY+":SURPRISE"))
	assert(w.entities.get_entity(Lake.LUNA_COPY).get_parameter("ai_enabled"))
	# Let the original stay in the water; no direct copy calls. First and
	# ordinary replicas leave along the real dry exit, not via a timed vanish.
	for i in 750:
		await physics_frame
		if i%30==0 and not Geometry.wet(w.actor.position):_point(w.actor,contact)
		if is_instance_valid(w.entities.get_entity(Lake.clone_id(3))):break
	assert(first_encounters==1 and events.has(Lake.LUNA_COPY+":FLEE") and events.has(Lake.LUNA_COPY+":DEPARTED"),"one-time surprise then real departure")
	assert(w.entities.get_entity(Lake.LUNA_COPY)==null and lake.clone_serial>=3,"departed identity is not reused")
	var third: Node=w.entities.get_entity(Lake.clone_id(3))
	assert(is_instance_valid(third) and events.has(third.entity_id+":WATCH"),"occasionally a curious autonomous clone remains")
	_point(w.actor,third.position+Vector2(60,0))
	await _frames(135)
	assert(is_instance_valid(third) and events.has(third.entity_id+":IMITATE"),"curious clone attempts imitation after watching")
	# Intercept with the same ordinary hackable fields (not a quest flag).
	assert(third.set_parameter("ai_enabled",false))
	assert(third.set_parameter("control_source","PLAYER"))
	await _frames(5)
	assert(not lake.clone_acts.has(third.entity_id),"player control cancels flight immediately")
	await _frames(480)
	assert(is_instance_valid(third) and w.entities.get_entity(third.entity_id)==third,"controlled clone is not erased by choreography")
	var data: Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	var fresh: Node=Scene.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(data),"first event, serials and surviving clones restore")
	assert(fresh.duplication_lake.first_clone_seen and fresh.duplication_lake.clone_serial==lake.clone_serial)
	assert(fresh.entities.get_entity(third.entity_id)!=null and fresh.entities.get_entity(Lake.LUNA_COPY)==null)
	fresh.free()
	print("MEADOWS LAKE CLONE BEHAVIOR OK: one-time surprise, real departure, curious observation/imitation, player interception and persistence")
	quit()
