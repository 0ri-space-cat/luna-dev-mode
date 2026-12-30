extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Surface=preload("res://scripts/meadows/meadow_portal_wall_surface.gd")
const Pair = preload("res://scripts/meadows/meadow_portal_pair.gd")
const Ecology = preload("res://scripts/meadows/meadow_antimemetic.gd")


func _initialize() -> void:
	call_deferred("_test")


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _at(world: Node, point: Vector2) -> void:
	world.actor.position = point
	world.actor.motion.reset_on_surface(point,0.0)
	world.actor._impulse_velocity = Vector2.ZERO
	world._update_camera()
	world.cam.force_update_scroll()


func _click(world: Node, target: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = world.get_viewport().get_canvas_transform() * target
	event.pressed = true
	world._input(event)


func _key(world: Node, key: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	event.shift_pressed = shift
	world._input(event)


func _place(world: Node, portals: Node, a: Vector2, b: Vector2) -> void:
	for point in [a,b]:
		_at(world,point+Vector2(0,-81 if point.x>760. else 81))
		await _ticks(2)
		_click(world,point,MOUSE_BUTTON_LEFT if point == a else MOUSE_BUTTON_RIGHT)
	assert(portals.pair_mask() == 3,str(portals._points))


func _approach(world: Node, portals: Node, entry: Vector2) -> void:
	_at(world,entry-Vector2(42,0))
	portals.reset_traveler_trace()
	await _ticks(2)
	world.set_test_input(Vector2.RIGHT)
	for i in 45:
		await physics_frame
		if portals.phase == Pair.Phase.CROSSING:
			break
	world.set_test_input(Vector2.ZERO)
	assert(portals.phase == Pair.Phase.CROSSING)


func _capture(name: String) -> void:
	var directory := OS.get_environment("LUNA_TOOL_PROOF")
	if directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(name+".png")) == OK)


func _test() -> void:
	root.size = Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	var world = Entry.instantiate()
	root.add_child(world)
	var actor: Node = world.actor
	var portals: Node = world.utility_artifacts.portals
	world.cam.position_smoothing_enabled = false
	await _ticks(2)
	assert(world.hud.activate_tool("portal-gun"))
	world._fox.position = Vector2(806,385)
	world._fox.motion.reset_on_surface(world._fox.position,0.0)
	assert(world._fox.set_parameter("behavior_mode","IDLE"))
	var mouth := Vector2(536,456)
	var near := Vector2(650,456)
	var far := Vector2(875,455)
	# A permanent invisible resident is a real solid body. Keep it stationary
	# except when deliberately testing occupational rejection; otherwise its
	# wander path makes portal fixtures dependent on elapsed time and FPS.
	var emot: Node = world.entities.get_entity(Ecology.EMOT)
	assert(is_instance_valid(emot) and not emot.visible)
	assert(emot.set_parameter("behavior_mode","IDLE"))
	var resident_home := Vector2(973,350)
	emot.position = resident_home
	emot.motion.reset_on_surface(resident_home,0.0)
	assert(Pair.delay_for(114.)<1. and Pair.delay_for(339.)>1.4 and Pair.delay_for(3500.,true)==5.)
	await _place(world,portals,mouth,near)
	await _ticks(3)
	assert(portals._optics[0]._sky.visible and not portals._optics[0]._plate.visible)
	assert(portals._optics[1]._sky.visible and not portals._optics[1]._plate.visible)
	await _capture("00 — Небо в обоих наземных порталах")
	await _approach(world,portals,mouth)
	var identities: Array = world.entities.list_ids()
	var bag: Array = world.backpack.items.duplicate()
	await _ticks(11)
	assert(not actor.visible and portals.near_pair and portals.phase == Pair.Phase.CROSSING)
	var art: Node = portals._presentation
	assert(art._entry_clip.visible and art._exit_clip.visible)
	assert(is_equal_approx(art._entry_clip.size.x,art._sprite_size.x))
	assert(is_equal_approx(art._exit_clip.size.y+art._entry_clip.size.y,art._sprite_size.y))
	assert(is_equal_approx(art._out_sprite.rotation,PI))
	assert(not art._entry_clip.clip_contents and not art._exit_clip.clip_contents)
	assert(art._in_sprite.material.get_shader_parameter(&"portal_center").is_equal_approx(portals._mouth_screen(portals._art_points[0])))
	assert(art._out_sprite.material.get_shader_parameter(&"portal_center").is_equal_approx(portals._mouth_screen(portals._art_points[1])))
	assert(art._in_sprite.material.get_shader_parameter(&"portal_radii").y>19.0)
	await _capture("01 — Ноги уже появляются во втором портале")
	await _ticks(8)
	assert(art._entry_clip.visible and art._exit_clip.visible)
	await _capture("02 — Один синхронный проход")
	_key(world,KEY_X)
	assert(portals.pair_mask() == 0 and portals.phase == Pair.Phase.READY and actor.visible)
	assert(actor.position.distance_to(mouth)<42. and world.entities.list_ids()==identities)
	assert(world.backpack.items==bag)
	assert(is_instance_valid(portals._presentation._echo))
	await _capture("03 — Двойница у выхода")
	await _ticks(208)
	await _place(world,portals,mouth,far)
	await _approach(world,portals,mouth)
	assert(not portals.near_pair and portals.duration>=1.)
	await _ticks(37)
	assert(portals.phase == Pair.Phase.CROSSING and actor.position.distance_to(far)>200. and not actor.visible)
	_key(world,KEY_X)
	assert(portals.pair_mask()==0 and portals.phase==Pair.Phase.DISCONNECTED)
	portals.tick(Pair.WORLD_DISCONNECT+.01)
	assert(portals.phase==Pair.Phase.FALL and not world.hud.visible)
	portals.tick(4.0)
	await _capture("04 — Падение после обрыва дальней пары")
	_key(world,KEY_ESCAPE)
	assert(portals.phase == Pair.Phase.READY and world.hud.visible and actor.visible)
	assert(actor.is_physics_processing() and world.backpack.items==bag and actor.position.distance_to(mouth)<42.)
	# The new placement still must reject a physically occupied exit, even
	# if the obstruction cannot be perceived. Moving it away then permits
	# the exact same click, without restarting the world or changing tools.
	_at(world,mouth+Vector2(0,81))
	await _ticks(2)
	_click(world,mouth)
	assert(portals.pair_mask()==1)
	emot.position = near
	emot.motion.reset_on_surface(near,0.0)
	_at(world,near+Vector2(0,81))
	await _ticks(2)
	assert(not emot.visible and world._body_contacts._eligible(emot))
	_click(world,near,MOUSE_BUTTON_RIGHT)
	assert(portals.pair_mask()==1, "Invisible occupied exit must not accept a portal")
	emot.position = resident_home
	emot.motion.reset_on_surface(resident_home,0.0)
	await _ticks(2)
	_click(world,near,MOUSE_BUTTON_RIGHT)
	assert(portals.pair_mask()==3, "The same click must work once the exit becomes clear")
	# The same body alternates mouths until it steers past the oval.
	var launches: Array[int] = []
	portals.traversed.connect(func(slot: int): launches.append(slot))
	if OS.get_environment("LUNA_MOVIE_MARKERS")=="1":print("VIDEO_BEGIN portal-loop ",Engine.get_process_frames())
	await _approach(world,portals,mouth)
	for i in 50:
		await physics_frame
		if portals.phase == Pair.Phase.FLOOR_FLIGHT:
			break
	assert(portals.phase == Pair.Phase.FLOOR_FLIGHT and actor.visible and actor.motion.vertical_speed>160.)
	await _ticks(10)
	assert(actor.motion.elevation>20. and not actor.motion.grounded and art._vault_art.rotation>1.55)
	await _capture("05 — Вылет вверх ногами")
	for i in 112:
		await physics_frame
		if launches.size() >= 2:
			break
	assert(launches == [0,1],str(launches))
	await _capture("06 — Новый виток без ввода")
	for i in 112:
		await physics_frame
		if launches.size() >= 3:
			break
	assert(launches == [0,1,0],str(launches))
	world.set_test_input(Vector2.RIGHT)
	for i in 65:
		await physics_frame
		if not portals.takes_input():
			break
	world.set_test_input(Vector2.ZERO)
	assert(actor.motion.grounded and world.moon.visible and portals.phase == Pair.Phase.READY)
	assert(actor.position.distance_to(near)>Pair.FLOOR_MOUTH_RADII.x and launches.size()==3)
	await _capture("07 — Луна вышла из петли и приземлилась")
	if OS.get_environment("LUNA_MOVIE_MARKERS")=="1":print("VIDEO_END portal-loop ",Engine.get_process_frames())
	_key(world,KEY_X)
	# A far pair retains the waiting stage and can be cleared once the body has emerged.
	await _place(world,portals,mouth,far)
	await _approach(world,portals,mouth)
	for i in 110:
		await physics_frame
		if portals.phase==Pair.Phase.FLOOR_FLIGHT:
			break
	assert(actor.visible and actor.position.distance_to(far)<20. and portals.pair_mask()==3)
	_key(world,KEY_X)
	assert(portals.pair_mask()==0)
	await _ticks(65)
	assert(not portals.takes_input() and actor.motion.grounded)
	# Validated wall target and walkable arrival at the foot of the falls.
	_at(world,Vector2(674,260))
	await _ticks(3)
	portals.aim_scale=.244
	assert(actor.set_parameter("size",.5))
	actor.apply_size_potion("SHRINK",18.)
	var arrival:=Surface.arrival(Surface.by_id("FALLS_CENTRAL"),708.)
	_click(world,Vector2(708,92))
	assert(portals._wall_ends[0] and portals._points[0].is_equal_approx(arrival),str(portals._points))
	_click(world,Vector2(650,270),MOUSE_BUTTON_RIGHT)
	assert(portals.pair_mask()==3)
	_at(world,Vector2(552,249))
	world._fox.position = Vector2(655,275)
	world._fox.motion.reset_on_surface(world._fox.position,0.0)
	await _ticks(4)
	assert(portals._optics[0]._sky.visible and not portals._optics[0]._plate.visible)
	assert(not portals._optics[1]._sky.visible and portals._optics[1]._plate.visible)
	assert(portals._optics[0]._actors.values().any(func(c: Sprite2D) -> bool: return c.texture == world._fox_cel.texture))
	await _capture("08 — Разные виды из связанной пары")
	world._fox.position = Vector2(800,380)
	world._fox.motion.reset_on_surface(world._fox.position,0.0)
	_at(world,Vector2(650,277))
	portals.reset_traveler_trace()
	await _ticks(3)
	assert(portals._optics[0]._actors.has(&"LUNA"),str([actor.position,actor.visible,portals._points]))
	await _capture("09 — Луна в окне портала")
	_at(world,Vector2(552,249))
	portals.reset_traveler_trace()
	await _ticks(2)
	assert(not portals._optics[0]._actors.has(&"LUNA"))
	await _approach(world,portals,Vector2(650,270))
	await _ticks(27)
	assert(art._split_surfaces == [false,true] and not art._entry_clip.visible)
	assert(art._exit_clip.visible and art._exit_clip.size.x<art._sprite_size.x*.85)
	assert(is_equal_approx(art._exit_clip.size.y,art._sprite_size.y))
	await _ticks(38)
	# The wall mouth now ejects the actual body instead of restoring it
	# to a stationary pose at the old ground point. The exit remains
	# within its local dry corridor, moving outward from the cliff.
	assert(actor.visible and actor.position.y>arrival.y+2. and actor.position.distance_to(Vector2(arrival.x,arrival.y))<85.)
	print("MEADOWS PORTAL TRANSIT OK — synchronized masks, three alternating launches, steering exit, void, cliff pair")
	world.queue_free()
	await process_frame
	quit(0)
