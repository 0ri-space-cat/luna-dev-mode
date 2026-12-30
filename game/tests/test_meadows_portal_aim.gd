extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Pair = preload("res://scripts/meadows/meadow_portal_pair.gd")
const Optics = preload("res://scripts/meadows/meadow_portal_optics.gd")


func _initialize() -> void:
	call_deferred("_test")


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _at(body: Node, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point,0.0)
	body.velocity = Vector2.ZERO
	body._impulse_velocity = Vector2.ZERO


func _pointer(world: Node, point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = world.get_viewport().get_canvas_transform()*point
	world._input(event)


func _button(world: Node, point: Vector2, button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = world.get_viewport().get_canvas_transform()*point
	event.pressed = true
	world._input(event)


func _capture(name: String) -> void:
	var dir := OS.get_environment("LUNA_TOOL_PROOF")
	if not dir.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(dir.path_join(name+".png"))==OK)


func _test() -> void:
	var world := Entry.instantiate()
	root.add_child(world)
	var actor: Node = world.actor
	var fox: Node = world._fox
	var portals: Node = world.utility_artifacts.portals
	var small := Vector2(531,456)
	var large := Vector2(698,443)
	var start := small-Vector2(42,0)
	_at(actor,Vector2(610,510))
	_at(fox,Vector2(806,385))
	assert(fox.set_parameter("behavior_mode","IDLE"))
	world.cam.position_smoothing_enabled = false
	await _ticks(3)
	assert(world.hud.activate_tool("portal-gun"))
	_pointer(world,small)
	await process_frame
	await process_frame
	assert(portals._preview.visible and portals._aim.valid and portals._aim.size==1.)
	assert(not portals._aim.wall)
	var spell: int = world.magic.selected
	for i in 12:
		_button(world,small,MOUSE_BUTTON_WHEEL_DOWN)
	assert(is_equal_approx(portals.aim_scale,Pair.MIN_SCALE) and world.magic.selected==spell)
	assert(is_equal_approx(portals._aim.size,Pair.MIN_SCALE))
	portals.aim_scale=Pair.SUGGESTED_SMALL_SCALE
	_button(world,small,MOUSE_BUTTON_LEFT)
	assert(portals.pair_mask()==1 and is_equal_approx(portals._sizes[0],Pair.SUGGESTED_SMALL_SCALE))
	for i in 10:
		_button(world,large,MOUSE_BUTTON_WHEEL_UP)
	assert(is_equal_approx(portals.aim_scale,Pair.MAX_SCALE))
	await _capture("01 — Маленький вход и предпросмотр большого выхода")
	_button(world,large,MOUSE_BUTTON_RIGHT)
	assert(portals.pair_mask()==3 and is_equal_approx(portals._sizes[1],Pair.MAX_SCALE))
	assert(is_equal_approx(portals._optics[1]._glass.size.x/portals._optics[0]._glass.size.x,Pair.MAX_SCALE/Pair.SUGGESTED_SMALL_SCALE))
	assert(not portals._aperture_fits(actor,0,1.0))
	assert(not portals._aperture_fits(fox,0,1.0))
	# The body is a little wider than the strict physics radius, but the
	# grace band still admits it and scales it at the far end.
	assert(fox.set_parameter("size",.85))
	assert(fox.foot_radius()>Pair.MOUTH*Pair.SUGGESTED_SMALL_SCALE)
	assert(portals._aperture_fits(fox,0,1.0))
	assert(fox.set_parameter("size",1.0))
	_at(fox,start)
	portals.reset_traveler_trace()
	await _ticks(2)
	var crossed := [0]
	portals.traversed.connect(func(_slot): crossed[0]+=1)
	assert(fox.apply_impulse(Vector2(160,0)*fox._total_mass(),0.))
	await _ticks(25)
	assert(crossed[0]==0 and fox.position.distance_to(large)>65.)
	_at(fox,start)
	assert(fox.set_parameter("size",.5))
	portals.reset_traveler_trace()
	await _ticks(2)
	assert(portals._arrival_size(fox,0)>0.0)
	assert(fox.apply_impulse(Vector2(160,0)*fox._total_mass(),0.))
	for i in 45:
		await physics_frame
		if crossed[0]>0: break
	assert(crossed[0]==1 and fox.position.distance_to(large)<15.)
	assert(is_equal_approx(float(fox.get_parameter("size")),.5*Pair.MAX_SCALE/Pair.SUGGESTED_SMALL_SCALE))
	_pointer(world,Vector2(4,4))
	await _ticks(2)
	await _capture("02 — Лисичка выросла на выходе")
	_at(fox,large+Vector2(55.,0.))
	portals.reset_traveler_trace()
	await _ticks(2)
	assert(fox.apply_impulse(Vector2(-185,0)*fox._total_mass(),0.))
	for i in 45:
		await physics_frame
		if crossed[0]>1: break
	assert(crossed[0]==2 and fox.position.distance_to(small)<15.)
	assert(is_equal_approx(float(fox.get_parameter("size")),.5))
	portals.clear_pair()
	_at(fox,Vector2(806,385))
	_at(actor,Vector2(430,300))
	await _ticks(3)
	var wall := Vector2(420,110)
	portals.aim_scale=.60
	var pan := InputEventPanGesture.new()
	pan.position = world.get_viewport().get_canvas_transform()*wall
	pan.delta = Vector2(0,5.)
	world._input(pan)
	assert(portals._aim.wall and portals._aim.valid and portals._aim.size<Pair.WALL_MAX_SCALE,str([portals._aim,pan.position,world.hud.hit(pan.position)]))
	await _capture("03 — Вертикальный предпросмотр на скале")
	var wall_size: float = portals._aim.size
	_button(world,wall,MOUSE_BUTTON_LEFT)
	assert(portals._wall_ends[0] and is_equal_approx(portals._sizes[0],wall_size))
	assert(portals._optics[0]._glass.size.is_equal_approx(Optics.aperture_size(true,wall_size)*1.2))
	world.hud.bag_open = true
	await _ticks(3)
	assert(not portals._preview.visible)
	world.hud.bag_open = false
	portals.clear_pair()
	# Luna exits visibly smaller, and the change is already present in
	# the paired masks, not a snap once both ends have finished.
	_at(actor,Vector2(610,522))
	await _ticks(4)
	var a := Vector2(531,456)
	var b := Vector2(650,456)
	portals.aim_scale = .82
	_button(world,a,MOUSE_BUTTON_LEFT)
	portals.aim_scale = 1.22
	_button(world,b,MOUSE_BUTTON_RIGHT)
	assert(portals.pair_mask()==3)
	var before := float(actor.get_parameter("size"))
	_at(actor,b+Vector2(48,0))
	portals.reset_traveler_trace()
	await _ticks(2)
	world.set_test_input(Vector2.LEFT)
	for i in 30:
		await physics_frame
		if portals.phase == Pair.Phase.CROSSING: break
	world.set_test_input(Vector2.ZERO)
	assert(portals.phase == Pair.Phase.CROSSING)
	await _ticks(15)
	var art: Node = portals._presentation
	assert(art._entry_clip.visible and art._exit_clip.visible)
	assert(is_equal_approx(art._out_sprite.scale.x/art._in_sprite.scale.x,.82/1.22))
	await _capture("04 — Луна уменьшается прямо на выходе")
	for i in 50:
		await physics_frame
		if portals.phase == Pair.Phase.FLOOR_FLIGHT: break
	assert(portals.phase==Pair.Phase.FLOOR_FLIGHT)
	assert(is_equal_approx(float(actor.get_parameter("size")),before*.82/1.22))
	await _capture("05 — Луна сохранила новый размер")
	print("MEADOWS PORTAL AIM OK — wheel, pan, aim, fit grace, reversible size and Luna’s scaled exit")
	world.queue_free()
	await process_frame
	quit(0)
