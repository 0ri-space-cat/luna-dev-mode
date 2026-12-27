extends SceneTree
# No direct rewind invocation: real dip, physical drop, historical branch
# change triggered by the actual ground button pulse with unrelated selection.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Rift=preload("res://scripts/meadows/meadow_rift.gd")
const Region="QA_SPATIAL_TEMPLATE"
var w:Node
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*60):await physics_frame
	await process_frame
func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	w._input(e)
func drag(from:Vector2,to:Vector2):
	mouse(from,true)
	assert(not w._drag_id.is_empty())
	var e:=InputEventMouseMotion.new()
	e.position=to
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	w._input(e)
	await frames(.95)
	mouse(to,false)
	await frames(.12)
func screen(p:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*p
func _test():
	Engine.physics_ticks_per_second=60
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_rift_catalog.json"
	host.profile_path="user://loose_tool_air_rewind.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	assert(Travel._place(w,w.actor,Vector2(5180,420),0.,Region))
	w.cam.position_smoothing_enabled=false
	await frames(.25)
	w.cam.force_update_scroll()
	assert(w._place_showcase_tool("camera",Vector2(5180,505),0.))
	await frames(.8)
	# Align a real impulse so a periodic immutable world checkpoint
	# actually samples the object in flight, not a forged history row.
	var history=w.world_history
	while float(history._next)-float(history.now)>.12:
		await physics_frame
	assert(w.loose_tools.push(w,"camera",Vector2(140,0),155.))
	var mark:float=history._next
	while float(history.now)<mark+.035:
		await physics_frame
	var row_at:Dictionary=history._records.back()
	var sample:Dictionary=JSON.parse_string(row_at.encoded.get_string_from_utf8())
	var stamp:float=row_at.stamp
	assert(sample.ground.camera.has("motion") and sample.ground.camera.motion.elevation>1.)
	assert(sample.loose_tool_velocity.has("camera"))
	var camera_origin:=Vector2(sample.ground.camera.point[0],sample.ground.camera.point[1])
	# Permit the present to advance; only then dip and release time button.
	assert(w.world_clock.set_pace_scale(2.))
	while float(history.now)<stamp+53.:
		await physics_frame
	assert(w.world_clock.set_pace_scale(1.))
	assert(w._showcase_ground.camera.drop.grounded)
	assert(w.hud.activate_tool("time-button"))
	await drag(w.hud.tool_center(),screen(Vector2(5250,420)))
	assert(w.rift.contaminated("time-button",true))
	var key:=Rift.tool_key("time-button")
	w.rift.states[key].delay=5.
	await drag(w.hud.tool_center(),screen(Vector2(5100,420)))
	await frames(1.)
	assert(not w.tool_is_carried("time-button") and not w.rift.ground_source("time-button").is_empty())
	assert(w.hud.activate_tool("scanner"))
	w.rift.states[key].delay=5.
	while float(w.world_history.now)<stamp+60.12:
		await physics_frame
	var before:Dictionary=w.world_history.selection()
	assert(before.stamp==stamp and before.state.ground.camera.has("motion"))
	assert(not before.is_empty() and not before.state.rift_states.has(key))
	var branch:int=w.world_history.branch
	var row:Dictionary=w.rift.states[key]
	for n in range(1,100):
		var seed:int=n
		for i in 2:seed=(seed*48271)%2147483647
		if float(seed)/2147483647.<.5:
			row.seed=n
			break
	print("AIR HISTORY ",before.stamp," ",w.world_history.now," ",before.state.ground.camera," ",w.rift.ground_source("time-button")," quiet=",w._profile_quiet()," seed=",row.seed)
	row.delay=.01
	for i in 180:
		await physics_frame
		if current_scene!=host:break
	await process_frame
	if current_scene==host:
		print("AIR HISTORY FAILURE ",w.rift.actions," ",w.utility_artifacts.time_direction," ",w.world_history.now," ",w.rift.states.get(key,{})," pending=",w.history_jump_pending," quiet=",w._profile_quiet()," ready=",w._can_use_scene_controls())
	assert(current_scene!=host,"Ground button must perform a genuine historical jump.")
	w=current_scene.world
	assert(w.world_history.branch==branch+1 and not w.rift.contaminated("time-button",true) and w.tool_is_carried("time-button"))
	assert(not w.tool_is_carried("camera") and w._showcase_ground.camera.point.distance_to(camera_origin)<6.)
	assert(w.loose_tools.velocities.has("camera") and not w._showcase_ground.camera.drop.grounded)
	assert(w._showcase_ground.camera.drop.elevation>0.)
	await frames(.8)
	assert(w._showcase_ground.camera.drop.grounded and w._showcase_ground.camera.point.distance_to(camera_origin)>4.)
	print("PASS F6 LOOSE TOOL AIR REWIND: actual scene branch restores airborne immutable XY/Z and resumes landing")
	quit()
