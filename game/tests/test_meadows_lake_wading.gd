extends SceneTree
const Scene=preload("res://scenes/meadows/interface_demo.tscn")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Lake=preload("res://scripts/meadows/meadow_duplication_lake.gd")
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
func _test() -> void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w=Scene.instantiate()
	root.add_child(w)
	current_scene=w
	await _frames(8)
	var lake: Lake=w.duplication_lake
	var actor: Node=w.actor
	_point(actor,Geometry.MEADOW_GATE-Vector2(45,0))
	var e:=InputEventKey.new()
	e.keycode=KEY_E
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)
	await _frames(8)
	assert(lake.inside())
	var x:=Geometry.ART.position.x+650
	var edge:=Geometry.sampled_shore_y(x)
	_point(actor,Vector2(x,edge+32.0))
	await _frames(6)
	assert(lake.clone_serial==0 and not Geometry.wet(actor.position))
	w.set_test_input(Vector2.UP)
	for i in 180:
		await physics_frame
		if Geometry.depth_at(actor.position)>=8.0:break
	w.set_test_input(Vector2.ZERO)
	await _frames(15)
	var shallow:=Geometry.depth_at(actor.position)
	assert(shallow>=6.0 and shallow<Geometry.COPY_DEPTH,"the actual player can enter shallow water without triggering copying")
	assert(lake.clone_serial==0)
	await _frames(360)
	assert(lake.clone_serial==0,"standing at the edge for over five seconds cannot generate a copy")
	# Old saves may mark contact at the former shallow trigger. Preserve the
	# world, but discard that obsolete activation timer on migration.
	var legacy: Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	legacy.duplication_lake.erase("shore_revision")
	legacy.duplication_lake.wet=[actor.entity_id]
	legacy.duplication_lake.wet_elapsed={actor.entity_id:1.0}
	var fresh: Node=Scene.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(legacy),"old shoreline contact save remains loadable")
	assert(not fresh.duplication_lake.touching.has(actor.entity_id))
	fresh.free()
	w.cam.make_current()
	var shallow_visual:float=lake.wading.depths.get(actor.entity_id,0.0)
	assert(shallow_visual>1.0 and w.moon._sprite.material.get_shader_parameter("lake_wading"))
	w.set_test_input(Vector2.UP)
	for i in 240:
		await physics_frame
		if Geometry.depth_at(actor.position)>=43.0:break
	w.set_test_input(Vector2.ZERO)
	await _frames(16)
	var deep:=Geometry.depth_at(actor.position)
	assert(deep>=40.0 and lake.clone_serial==1,"one physical step deeper makes a copy")
	assert(float(lake.wading.depths.get(actor.entity_id,0.0))>shallow_visual+12.0,"waterline rises continuously with actual depth")
	w.set_test_input(Vector2.DOWN)
	for i in 240:
		await physics_frame
		if actor.position.y>edge+14.0:break
	w.set_test_input(Vector2.ZERO)
	await _frames(40)
	assert(not Geometry.water_touch(actor.position) and lake.wading.depths.get(actor.entity_id,0.0)<=.2)
	assert(not w.moon._sprite.material.get_shader_parameter("lake_wading"),"leaving restores full unmodified silhouette")
	assert(lake.clone_serial==1,"exit did not duplicate")
	print("MEADOWS LAKE WADING OK: shallow dwell, real walking depth threshold, continuous waterline and dry exit")
	quit()
