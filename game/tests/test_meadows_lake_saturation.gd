extends SceneTree
const Scene=preload("res://scenes/meadows/interface_demo.tscn")
const Lake=preload("res://scripts/meadows/meadow_duplication_lake.gd")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
var w: Node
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
func _copies() -> int:
	var count:=0
	for id in w.entities.list_ids():
		if Lake.is_clone_id(id) or id.begins_with(Lake.COPY_PREFIX):count+=1
	return count
func _test() -> void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w=Scene.instantiate()
	root.add_child(w)
	current_scene=w
	await _frames(8)
	var lake: Lake=w.duplication_lake
	_point(w.actor,Geometry.MEADOW_GATE-Vector2(45,0))
	var e:=InputEventKey.new()
	e.keycode=KEY_E
	e.pressed=true
	root.push_input(e,true)
	await _frames(5)
	assert(lake.inside())
	var sources: Array[Node]=[w.actor,w._fox,w.entities.get_entity(w.utility_artifacts.antimemetic.EMOT)]
	if is_instance_valid(w._turtle):sources.append(w._turtle)
	else:
		var turtle: Node=w.spawn_entity({"id":"QA_LAKE_TURTLE","category":"turtle","label":"Черепаха","material":"FABRIC"},Geometry.ENTRY+Vector2(70,0),0.0)
		assert(is_instance_valid(turtle))
		turtle.reparent(w.layer,true)
		var shadow: Sprite2D=w._soft_contact(turtle,Vector2(50,14))
		turtle.set_meta(&"meadow_ground_contact",shadow)
		turtle._marker.hide()
		turtle.self_modulate.a=0.0
		w._add_fauna_visual(turtle,"turtle")
		sources.append(turtle)
	assert(sources.all(func(body):return is_instance_valid(body)))
	for j in sources.size():
		var b:=sources[j]
		var x:=Geometry.ART.position.x+210.0+j*240.0
		b.set_parameter("ai_enabled",false)
		b.set_parameter("behavior_mode","IDLE")
		_point(b,Vector2(x,Geometry.shore_y(x)))
	var prior:=0
	var last_birth:=-10000
	var max_seen:=0
	var plateau:=0
	# Four simultaneous wet sources maintained for ~30 simulated seconds.
	# Only the real scene tick can create a copy; no direct clone function is called.
	for frame in 1800:
		await physics_frame
		# Stress an intentionally retained crowd: a player can disable every
		# new Luna's autonomy before she reaches the exit; no automatic deletion.
		for id in w.entities.list_ids():
			if Lake.is_clone_id(id):
				var copy: Node=w.entities.get_entity(id)
				copy.set_parameter("ai_enabled",false)
		var count:=_copies()
		if count>prior:
			assert(count==prior+1,"several wet entities must not copy on the same tick")
			assert(frame-last_birth>=118,"global cooldown is independent of the number of sources")
			last_birth=frame
			prior=count
			plateau=0
		else:plateau+=1
		max_seen=maxi(max_seen,count)
		assert(lake.lake_density()<=Lake.LAKE_DENSITY_BUDGET+.01,"copies must respect the capacity weighted by actual body size")
		if frame%30==0:
			for j in sources.size():
				var b:=sources[j]
				var x:=Geometry.ART.position.x+210.0+j*240.0
				if not Geometry.wet(b.position):_point(b,Vector2(x,Geometry.shore_y(x)))
	assert(max_seen>=3 and max_seen<=Lake.MAX_COPY+Lake.MAX_LUNA_COPIES,"experiments get several real copies, not an infinite flood")
	assert(plateau>=120,"saturation stops further births while contacts remain")
	print("MEADOWS LAKE SATURATION OK: %s independent copies, %s weighted density, no global-cooldown violation"%[max_seen,lake.lake_density()])
	quit()
