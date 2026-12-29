extends SceneTree
const Scene = preload("res://scenes/meadows/interface_demo.tscn")
const Art = preload("res://scripts/meadows/leia_capsule_art.gd")
const MotionFX = preload("res://scripts/meadows/meadow_capsule_motion.gd")


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	root.size = Vector2i(1024,640) if OS.has_environment("CAPSULE_COMPACT") else Vector2i(1280,800)
	_check_motion_joins()
	var view = Scene.instantiate()
	view.qa_turtle_enabled = true
	root.add_child(view)
	await physics_frame
	if is_instance_valid(view._turtle_palette_panel):
		view._turtle_palette_panel.queue_free()
		view._turtle_palette_panel = null
	var fox = view._fox
	var turtle = view._turtle
	var capsule = view.utility_artifacts.capsule
	# Select the actual tool from the wheel's bank, not a QA-only command.
	await _click(view.hud.tool_center())
	assert(view.hud.wheel_open)
	await _click(view.hud.screen(view.hud.wheel_center()))
	assert(view.hud.catalog_open)
	var tile: Rect2 = view.hud.catalog_tile(view.hud.available_tools.find("tamagotchi"))
	var visible: Vector2 = view.hud.get_viewport_rect().size
	var screen: Vector2 = visible*.5 + (tile.get_center()-view.hud.DESIGN*.5)*view.hud.vitals_scale(visible)
	await _click(screen)
	assert(not view.hud.catalog_open and capsule.held())
	var colors: RefCounted = view.utility_artifacts.tool_colors
	var empty: Texture2D = colors.ball_texture(false)
	var full: Texture2D = colors.ball_texture(true)
	assert(empty != null and full != null)
	var off := empty.get_image()
	var on := full.get_image()
	assert(off.get_size() == on.get_size())
	assert(off.get_pixel(0,0).a == 0.0 and on.get_pixel(0,0).a == 0.0)
	var out := OS.get_environment("CAPSULE_PROOF")
	if not out.is_empty():
		assert(off.save_png(out.path_join("Покебол пустой.png")) == OK)
		assert(on.save_png(out.path_join("Покебол полный.png")) == OK)
	await _key(KEY_ENTER)
	assert(not view.utility_artifacts.has_window() and view.pause_world.mode.is_empty())
	assert(not view.utility_artifacts.tama_creation.visible)
	await _proof("Покебол — пустой.png")
	_walk_near(view,fox)
	assert(fox.set_parameter("ai_enabled",false))
	assert(fox.set_parameter("speed",1.28))
	assert(fox.record.set_parameter("health",50))
	await physics_frame
	await process_frame
	var anchor: Vector2 = view._hack_pick_rect(fox).get_center()
	await _mouse(anchor)
	assert(capsule.aim(anchor) == fox and view._preview_body(anchor) == fox)
	view.set_luna_eyes(false)
	assert(capsule.aim(anchor) == null)
	await _mouse(anchor)
	await _key(KEY_E)
	assert(not capsule.busy())
	view.set_luna_eyes(true)
	await _mouse(anchor)
	await _key(KEY_E)
	assert(capsule.busy() and not capsule.occupied())
	await _key(KEY_ESCAPE)
	assert(paused and not capsule.busy() and not capsule.occupied() and fox.visible)
	view._resume_meadows()
	# Changing tools during a throw cancels rather than depositing a late catch.
	await _mouse(anchor)
	await _key(KEY_E)
	assert(capsule.busy())
	assert(view.hud.activate_tool("wand"))
	await create_timer(.30).timeout
	assert(not capsule.busy() and not capsule.occupied() and fox.visible)
	assert(view.hud.activate_tool("tamagotchi"))
	await _mouse(anchor)
	await _mouse(anchor)
	await _key(KEY_E)
	await create_timer(.57).timeout
	assert(capsule.busy() and not capsule.occupied() and not fox.stowed)
	assert(capsule._arc.echo.visible and not view._fox_cel.visible)
	assert(capsule._arc.shadow_echo.visible and is_zero_approx(view._fox_contact.self_modulate.a))
	assert(capsule._arc.echo.global_position.distance_to(view._fox_cel.global_position) > 1.0)
	await _key(KEY_ESCAPE)
	assert(not capsule.busy() and not fox.stowed and view._fox_cel.visible)
	assert(view._fox_contact.self_modulate.a > .0 and not view._fox_contact.has_meta(&"capsule_shadow_owner"))
	view._resume_meadows()
	assert(view.backpack.items.has("DONUT"))
	view.hud.slot_selected = view.backpack.items.find("DONUT")
	var portions: int = view.pocket_portions("DONUT")
	var miss: Vector2 = anchor + Vector2(0,-95)
	assert(view.hud.hit(miss).is_empty() and capsule.aim(miss) == null)
	await _click(miss)
	assert(not capsule.busy() and view.pocket_portions("DONUT") == portions)
	view.hud.slot_selected=-1
	await _mouse(anchor)
	assert(capsule.aim(anchor) == fox)
	await _proof("Покебол — лиса в прицеле.png")
	await _mouse(anchor)
	await _key(KEY_E)
	assert(capsule.busy() and not capsule.occupied())
	# A target that moves after the click is tracked; moving the mouse to
	# empty space and pressing Q cannot redirect or start a second throw.
	fox.position += Vector2(18,0)
	fox.motion.reset_on_surface(fox.position,fox.motion.elevation)
	await _mouse(view.hud.tool_center())
	await _key(KEY_E)
	await _proof("Покебол — в полёте.png")
	await create_timer(.55).timeout
	assert(capsule.busy() and capsule._arc.echo.visible and not fox.stowed)
	await _proof("Покебол — захват.png")
	await create_timer(.70).timeout
	assert(capsule.occupied() and capsule.body == fox and fox.stowed and not fox.visible)
	assert(view.entities.get_entity(fox.entity_id) == fox)
	assert(view.hud.showcase_tool_art("tamagotchi") == full)
	await _proof("Покебол — после ловли.png")
	await _key(KEY_ENTER)
	assert(not view.utility_artifacts.has_window() and view.pause_world.mode.is_empty())
	assert(fox.get_parameter("health") == 50)
	assert(fox.companion_owner.is_empty() and fox.companion_mood == 1.0)
	# Enter, UI, too-distant coordinates and cancelling midway keep the captive.
	var hud_point: Vector2 = view.hud.tool_center()
	assert(not capsule.use(Vector2(-7,-7)) and not capsule.use(hud_point) and capsule.occupied())
	assert(view.hud.activate_tool("wand") and capsule.occupied())
	assert(view.hud.activate_tool("tamagotchi") and capsule.occupied())
	# A filled ball is still an ordinary physical tool and must keep its cargo.
	var floor: Vector2 = root.get_canvas_transform()*(view.actor.position+Vector2(0,66))
	_button(hud_point,true)
	await _mouse(floor)
	await create_timer(.62).timeout
	_button(floor,false)
	await create_timer(.70).timeout
	assert(not view.tool_is_carried("tamagotchi") and capsule.occupied() and not capsule.busy())
	var dropped: Sprite2D = view._showcase_ground["tamagotchi"]["icon"]
	_button(dropped.get_global_transform_with_canvas().origin,true)
	await _mouse(hud_point)
	_button(hud_point,false)
	await process_frame
	assert(view.tool_is_carried("tamagotchi") and capsule.held() and capsule.body == fox)
	var point: Vector2 = view.utility_artifacts.summons.find_support(fox.body_size)
	assert(point.is_finite())
	assert(not capsule._safe(fox,view.actor.position,view.actor.motion.elevation))
	var release: Vector2 = root.get_canvas_transform()*point
	await _mouse(release)
	await _key(KEY_E)
	assert(capsule.busy() and capsule.occupied())
	await _key(KEY_M)
	await create_timer(.30).timeout
	assert(view.hud.map_large and not capsule.busy() and capsule.occupied())
	await _key(KEY_M)
	assert(turtle.set_parameter("ai_enabled",false))
	var before: Vector2 = turtle.position
	var level: float = turtle.motion.elevation
	var height: float = view.actor.motion.elevation
	var landing: Vector2 = capsule._landing(fox,point,height)
	assert(landing.is_finite())
	await _mouse(release)
	await _key(KEY_E)
	assert(capsule.busy() and capsule.occupied())
	await create_timer(.38).timeout
	assert(capsule.busy() and fox.stowed)
	turtle.position = landing
	turtle.motion.reset_on_surface(landing,height)
	await create_timer(.14).timeout
	assert(not capsule.busy() and capsule.occupied() and fox.stowed)
	turtle.position = before
	turtle.motion.reset_on_surface(before,level)
	await _mouse(release)
	await _key(KEY_E)
	assert(capsule.busy() and capsule.occupied())
	await create_timer(.65).timeout
	assert(capsule.busy() and capsule.occupied() and capsule._arc.echo.visible)
	await _proof("Покебол — освобождение.png")
	await create_timer(.70).timeout
	assert(not capsule.occupied() and not fox.stowed and fox.visible)
	assert(view.entities.get_entity(fox.entity_id) == fox)
	assert(is_equal_approx(fox.get_parameter("speed"),1.28) and not fox.get_parameter("ai_enabled"))
	assert(fox.motion.grounded and fox.position.distance_to(point) < 60.0)
	assert(fox.get_parameter("health") == 50 and view.hud.showcase_tool_art("tamagotchi") == empty)
	assert(view.pocket_portions("DONUT") == portions)
	assert(fox.companion_owner.is_empty() and fox.companion_mood == 1.0)
	await _proof("Покебол — после выпуска.png")
	fox.jump()
	assert(not fox.motion.grounded)
	fox.motion.reset_on_surface(fox.position,view.actor.motion.elevation)
	_walk_near(view,turtle)
	await physics_frame
	await process_frame
	await _mouse(view._hack_pick_rect(turtle).get_center())
	await _key(KEY_E)
	await create_timer(1.45).timeout
	assert(capsule.occupied() and capsule.body == turtle and turtle.companion_owner.is_empty())
	var second: Vector2 = view.utility_artifacts.summons.find_support(turtle.body_size)
	assert(second.is_finite())
	await _mouse(root.get_canvas_transform()*second)
	await _key(KEY_E)
	await create_timer(1.45).timeout
	assert(not capsule.occupied() and turtle.visible and turtle.motion.grounded)
	assert(view.entities.get_entity(turtle.entity_id) == turtle)
	print("LEIA CAPSULE MEADOWS OK: wheel, E interaction, moving target, position and velocity at joins, visible suction and release, safe landings, cancellation during transfer, filled tool drop/pickup, fox and turtle, no care window")
	quit()


func _check_motion_joins() -> void:
	var fx := MotionFX.new()
	root.add_child(fx)
	fx.setup(Art.texture(false))
	var from := Vector2(90, 190)
	var endpoint := Vector2(225, 222)
	var pet := Vector2(258, 251)
	for side: float in [-1.0,1.0]:
		fx.fly(from, endpoint, .999, side)
		assert(fx.position.distance_to(endpoint) < .005)
		fx.fly(from, endpoint, 1.0, side)
		var heading := Vector2.from_angle(fx.ball.rotation)
		fx.exchange(endpoint, Transform2D.IDENTITY,pet,pet,20.0,false,0.0)
		assert(fx.position.is_equal_approx(endpoint) and fx.ball.position.is_zero_approx())
		assert(heading.is_equal_approx(Vector2.from_angle(fx.ball.rotation)))
		assert(fx.ball.material == fx.shell_material and fx.get_child_count() == 1)
		fx.exchange(endpoint, Transform2D.IDENTITY,pet,pet,20.0,false,.27)
		assert(fx.ball.material == fx.shell_material and fx.get_child_count() == 1)
		assert(float(fx.shell_material.get_shader_parameter("openness")) > .98)
		fx.exchange(endpoint, Transform2D.IDENTITY,pet,pet,20.0,false,.999)
		assert(fx.ball.position.length() < .005 and fx._openness < .001)
		fx.exchange(endpoint, Transform2D.IDENTITY,pet,pet,20.0,false,1.0)
		fx.recall(endpoint, from,0.0,side)
		assert(fx.position.is_equal_approx(endpoint) and fx.ball.position.is_zero_approx())
		fx.recall(endpoint, from,.001,side)
		assert(fx.position.distance_to(endpoint) < .005)
		fx.recall(endpoint, from,1.0,side)
		assert(fx.position.is_equal_approx(from))
		fx.ball.self_modulate.a = 1.0
	fx.queue_free()


func _walk_near(view: Node, pet: Node) -> void:
	var point: Vector2 = pet.position-Vector2(65,0)
	view.actor.position = point
	view.actor.motion.reset_on_surface(point,pet.motion.elevation)
	view.actor.location_id = pet.location_id
	view._update_camera()
	view.cam.reset_smoothing()
	view.cam.force_update_scroll()


var left_down:=false

func _mouse(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if left_down else 0
	root.push_input(event,true)
	await process_frame


func _button(point: Vector2, down: bool) -> void:
	left_down=down
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = point
	root.push_input(event,true)


func _click(point: Vector2) -> void:
	_button(point,true)
	_button(point,false)
	await process_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	await process_frame


func _proof(file: String) -> void:
	var out := OS.get_environment("CAPSULE_PROOF")
	if out.is_empty(): return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out.path_join(file)) == OK)
