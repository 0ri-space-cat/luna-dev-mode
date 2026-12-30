extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Comments = preload("res://ui/meadows_slice/meadow_hack_comments.gd")
const Hue = preload("res://scripts/meadows/remote_fox_palette.gd")

func _initialize() -> void:
	call_deferred("_test")

func _key(world: Node,key: Key,down:=true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	world._input(event)

var left_down:=false

func _pointer(world: Node,where: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = where
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if left_down else 0
	world._input(event)

func _click(world: Node,where: Vector2, down: bool) -> void:
	left_down=down
	var event := InputEventMouseButton.new()
	event.position = where
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	world._input(event)

func _select_blue(ui: Control) -> void:
	if is_instance_valid(ui.hue_wheel):
		var wheel: Control = ui.hue_wheel
		var pick := InputEventMouseButton.new()
		pick.button_index = MOUSE_BUTTON_LEFT
		pick.pressed = true
		pick.position = wheel.size * .5
		wheel._gui_input(pick)
		assert(ui._draft_hue < 0, "The preview in the middle does not pick a color.")
		pick.position += Vector2.from_angle(-PI * .5 + TAU * .6) * minf(wheel.size.x,wheel.size.y) * .426
		wheel._gui_input(pick)
		assert(is_equal_approx(ui._draft_hue,.6))
		pick.pressed = false
		wheel._gui_input(pick)
	else:
		ui.hue_slider.value = .6

func _capture(name: String) -> void:
	var out := OS.get_environment("REMOTE_CAPTURE")
	if not out.is_empty():
		await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(out.path_join(name)) == OK)

func _test() -> void:
	if not OS.get_environment("REMOTE_CAPTURE").is_empty():
		root.content_scale_size = Vector2i(1280,720)
		root.size = Vector2i(1280,720)
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var remote = world.remote
	var fox = world._fox
	var visual = world._fox_cel
	assert(world.hud.available_tools.has("remote") and world.hud.favorites.has("remote"))
	world.actor.position = fox.position - Vector2(49,0)
	world.actor.motion.reset_on_surface(world.actor.position,0.0)
	world.cam.position_smoothing_enabled = false
	world.moon.direction = &"east"
	await physics_frame
	assert(world.hud.activate_tool("wand"))
	_pointer(world,world._hack_pick_rect(fox).get_center())
	_key(world,KEY_H)
	assert(world._target == fox.entity_id and world.editor.visible)
	assert(not world.editor.entries.has("Облик"))
	var physics: Array = world.editor.entries["Физика"]
	assert(physics[0]["id"] == "size" and physics[0]["label"] == "SIZE")
	assert(not world.commit_target(fox.entity_id, {"color": Color("#b790dd")}))
	var body_before: float = fox.body_size
	assert(world.commit_target(fox.entity_id, {"size": .8}))
	assert(is_equal_approx(fox.get_parameter("size"), .8) and fox.body_size < body_before)
	var mind: Array = world._ordinary_item_spec(fox)["tabs"]["Разум"]
	assert(not mind.any(func(spec: Dictionary) -> bool: return spec.id == "control_source"))
	assert(fox.set_parameter("ai_enabled",false))
	mind = world._ordinary_item_spec(fox)["tabs"]["Разум"]
	assert(mind.any(func(spec: Dictionary) -> bool: return spec.id == "control_source"))
	assert(fox.set_parameter("ai_enabled",true))
	assert(Comments.line_for("luna", fox.entity_id, "gravity_scale") == "Это я что, могу включить невесомость? А ловить меня кто будет??")
	assert(Comments.line_for("luna", fox.entity_id, "speed") == Comments.line_for("luna", "MEADOWS_TURTLE", "speed"))
	for hidden: String in ["pounce_power", "run_up_distance", "fairy_dust", "zoom", "time"]:
		assert(Comments.line_for("luna", fox.entity_id, hidden).is_empty())
	assert(Comments.line_for("yuki", fox.entity_id, "gravity_scale").is_empty())
	await process_frame
	assert(world.hud.activate_tool("remote"))
	var pointer: Vector2 = visual.get_global_transform_with_canvas() * visual.get_rect().get_center()
	_pointer(world,pointer)
	_key(world,KEY_E)
	assert(remote.mode == "appearance" and remote.ui.visible)
	var reset: Button = remote.ui.submit.get_parent().get_node("RestoreOriginalColor")
	assert(reset.text.is_empty() and reset.visible)
	assert(remote.ui.submit.get_theme_font(&"font") == remote.ui.PIXEL)
	assert(remote.ui.submit.get_theme_stylebox(&"normal").bg_color == remote.ui.CTA)
	assert(remote.ui.submit.get_theme_stylebox(&"focus").border_color == remote.ui.FOCUS)
	assert(remote.fx._editor_inks == remote.EDITOR_ROSES)
	assert(remote.fx.selecting and not world.editor.visible and world.pause_world.mode == "editor")
	assert(world._fx.visible and is_zero_approx(world._fx_time))
	assert(not world._fx.material.get_shader_parameter("hacking"), "recoloring preserves its distinct visual treatment")
	assert(not world._hack_tv and world._wand_glitch.art==null)
	remote.fx.set_process(false)
	remote.fx.advance(4.0)
	assert(not remote.fx.committed and not remote.fx.is_queued_for_deletion())
	var before: float = fox.get_parameter("size")
	await process_frame
	_select_blue(remote.ui)
	assert(remote.ui._sample.get_shader_parameter(&"coat_enabled"))
	assert(Hue.sample(.6)["from"] == &"glacier")
	assert(visual.coat_palette == &"original" and is_equal_approx(before,fox.get_parameter("size")))
	await _capture("01 — Карманная панель.png")
	_key(world,KEY_ESCAPE)
	assert(not remote.ui.visible and world.pause_world.mode.is_empty() and not world._fx.visible)
	assert(visual.coat_palette == &"original" and is_equal_approx(before,fox.get_parameter("size")))
	await process_frame
	await process_frame
	_pointer(world,visual.get_global_transform_with_canvas() * visual.get_rect().get_center())
	_key(world,KEY_E)
	assert(remote.mode == "appearance")
	await process_frame
	_select_blue(remote.ui)
	remote.ui.submit.pressed.emit()
	assert(remote.mode.is_empty() and not remote.ui.visible and world.pause_world.mode.is_empty() and not world._fx.visible)
	assert(visual.coat_palette == &"original", "Coat waits for falling strips to finish")
	remote.fx.advance(remote.fx.paint_time() + .01)
	assert(visual.coat_palette == &"glacier",str(visual.coat_palette))
	assert(is_equal_approx(fox.get_parameter("size"),before))
	assert(world.entities.get_entity(fox.entity_id) == fox)
	remote.fx.advance(2.0)
	await process_frame
	await process_frame
	for accept in [false,true]:
		_pointer(world,visual.get_global_transform_with_canvas() * visual.get_rect().get_center())
		_key(world,KEY_E)
		assert(remote.mode == "appearance")
		await process_frame
		reset = remote.ui.submit.get_parent().get_node("RestoreOriginalColor")
		reset.pressed.emit()
		assert(not remote.ui._sample.get_shader_parameter(&"coat_enabled"))
		assert(not remote.ui.submit.disabled and visual.coat_palette==&"glacier")
		if accept:
			remote.ui.submit.pressed.emit()
			remote.fx.advance(remote.fx.paint_time()+.01)
			assert(visual.coat_palette==&"original" and not remote.painted_hues.has(fox.entity_id))
			remote.fx.advance(2.)
		else:
			_key(world,KEY_ESCAPE)
			assert(visual.coat_palette==&"glacier")
		await process_frame
		await process_frame
	_pointer(world,visual.get_global_transform_with_canvas() * visual.get_rect().get_center())
	_key(world,KEY_Q)
	assert(is_instance_valid(remote.fx) and not remote.fx.committed and not remote.ui.visible)
	remote.fx.advance(remote.fx.paint_time() + .01)
	assert(is_equal_approx(fox.get_parameter("size"),before))
	assert(visual.coat_palette != &"glacier" or not is_equal_approx(remote.fox_hue,.6))
	remote.fx.advance(2.0)
	await process_frame
	await process_frame

	var at := Vector2.INF
	var screen := Vector2.INF
	var elevation: float = world.actor.motion.elevation
	for radius in [51.0,66.0,81.0,95.0]:
		for i in 32:
			var p: Vector2 = world.actor.position + Vector2.from_angle(i*TAU/32) * radius
			var projected: Vector2 = world.get_viewport().get_canvas_transform() * (p-Vector2(0,elevation))
			if remote._placement_ok(projected,p,elevation) and remote._free_aim(projected):
				at = p
				screen = projected
				break
		if at.is_finite(): break
	assert(at.is_finite(),"Find a reachable unoccupied dry location for the donut")
	_pointer(world,visual.get_global_transform_with_canvas() * visual.get_rect().get_center())
	_key(world,KEY_ENTER)
	assert(remote.mode=="spawner","Enter opens the printer independently of the cursor")
	_key(world,KEY_ESCAPE)
	assert(remote.mode.is_empty())
	_pointer(world,screen)
	_key(world,KEY_Q)
	_key(world,KEY_Q,false)
	assert(remote.mode.is_empty() and is_instance_valid(remote.fx),"Q in empty space recolors Luna")
	assert(not remote.painted_hues.has(world.actor.entity_id))
	remote.fx.advance(remote.fx.paint_time()+.01)
	assert(remote.painted_hues.has(world.actor.entity_id))
	assert(world.moon._sprite.material.get_shader_parameter("remote_pigment_enabled"))
	remote.fx.advance(2.0)
	await process_frame
	await process_frame
	_key(world,KEY_ENTER)
	assert(remote.mode == "spawner" and remote.ui.submit.disabled and remote.unlocked_props().is_empty())
	remote.begin_placement("DONUT")
	assert(remote.mode == "spawner" and not remote.ghost.visible)
	_key(world,KEY_ESCAPE)
	var sample = world.entities.get_entity("DONUT")
	world.hud.bag_open = true
	var bag_slot: int = world.hud.items.find("DONUT")
	var pocket: Vector2 = world.hud.screen(world.hud.slot_rect(bag_slot).get_center())
	_click(world,pocket,true)
	_pointer(world,screen)
	_click(world,screen,false)
	assert(not sample.stowed)
	await process_frame
	await process_frame
	assert(remote.unlocked_props().size() == 1,"Seeing the actual object in the world unlocks the recipe.")
	for tick: int in 115:
		await physics_frame
		if sample.motion.grounded: break
	assert(sample.motion.grounded)
	var sample_art: Sprite2D = world._visual_for_target(sample.entity_id)
	_click(world,sample_art.get_global_transform_with_canvas().origin,true)
	_pointer(world,pocket)
	_click(world,pocket,false)
	assert(sample.stowed and world.hud.items[bag_slot] == "DONUT")
	world.hud.bag_open = false
	_pointer(world,screen)
	_key(world,KEY_ENTER)
	assert(remote.mode == "spawner" and remote.ui.item_list.visible and remote.ui.status.text == "Съедобный пончик. Одна порция.")
	assert(not world._fx.visible and world.pause_world.mode.is_empty())
	assert(remote.ui.submit.text == "Создать" and remote.ui.submit.get_theme_font(&"font") == remote.ui.PIXEL)
	for state in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		var bg: StyleBoxFlat = remote.ui.submit.get_theme_stylebox(state)
		assert(1.05 / (bg.bg_color.srgb_to_linear().get_luminance() + 0.05) >= 4.5,
			"The white pixel label must be readable during hover and press.")
	assert(remote.ui.category_buttons[""].button_pressed)
	assert(remote.ui.item_list.get_child(0) is GridContainer)
	remote.ui.category_buttons["Зелья"].pressed.emit()
	assert(remote.ui._chosen.is_empty() and remote.ui.submit.disabled)
	remote.ui.category_buttons["Еда"].pressed.emit()
	assert(remote.ui._chosen == "DONUT" and remote.ui._item_buttons.size() == 1)
	remote.ui.category_buttons[""].pressed.emit()
	assert(remote.ui._item_buttons["DONUT"].button_pressed and remote.ui._item_preview.visible)
	await _capture("02 — Создать предмет.png")
	remote.ui.submit.pressed.emit()
	assert(remote.mode == "place" and remote.ghost.visible)
	_click(world,world.luna_screen(),true)
	assert(remote.mode == "place" and remote.created == 0)
	_pointer(world,screen)
	var preview_rect: Rect2 = remote.ghost.get_global_transform_with_canvas() * remote.ghost.get_rect()
	await _capture("03 — Предпросмотр пончика.png")
	_click(world,screen,true)
	assert(remote.mode.is_empty() and not remote.ghost.visible)
	var printed_rect: Rect2 = remote.pending_spawn.get_global_transform_with_canvas() * remote.pending_spawn.get_rect()
	assert(preview_rect.is_equal_approx(printed_rect), "Printing must land on the preview at exactly the same scale.")
	var before_rain = remote.pending_spawn.get_child(0)
	assert(world.entities.get_entity("REMOTE_DONUT_1") == null)
	before_rain.advance(1.0)
	var donut = world.entities.get_entity("REMOTE_DONUT_1")
	assert(is_instance_valid(donut) and donut.get_parameter("edible") and donut.get_parameter("pickable"))
	assert(world._inventory_bodies["REMOTE_DONUT_1"] == donut and world.hud.item_art_key("REMOTE_DONUT_1") == "donut")
	assert(donut.position.distance_to(at) < 1 and donut != world.entities.get_entity("DONUT"))
	world.hud.bag_open = true
	var donut_art: Sprite2D = world._visual_for_target(donut.entity_id)
	var final_rect: Rect2 = donut_art.get_global_transform_with_canvas() * donut_art.get_rect()
	assert(printed_rect.is_equal_approx(final_rect), "The physical prop matches the preview and print.")
	await _capture("04 — Пончик на земле.png")
	var hit_point := donut_art.get_global_transform_with_canvas() * donut_art.get_rect().get_center()
	_click(world,hit_point,true)
	var empty_slot: int = world.hud.items.find("")
	assert(empty_slot >= 0)
	var slot_screen: Vector2 = world.hud.screen(world.hud.slot_rect(empty_slot).get_center())
	_pointer(world,slot_screen)
	_click(world,slot_screen,false)
	assert(donut.stowed and world.hud.items[empty_slot] == donut.entity_id)
	world.hud.bag_open = false
	# A printed item uses ordinary wand physics, with no second set of controls.
	assert(world.hud.activate_tool("wand"))
	donut.set_stowed(false)
	donut.position = at
	donut.motion.reset_on_surface(at,elevation)
	world.actor.position = at-Vector2(36,0)
	world.actor.motion.reset_on_surface(world.actor.position,elevation)
	world.moon.direction = &"east"
	world._fox.set_stowed(true)
	assert(world._body_reachable(donut))
	assert(world._open_ordinary_item(world._hack_pick_rect(donut).get_center()) and world._target == donut.entity_id)
	var loose_fields: Dictionary = {}
	for fields: Array in world.editor.entries.values():
		for field: Dictionary in fields:
			loose_fields[field.id] = true
	for key in ["size","mass","gravity_scale","bounciness","portions"]:
		assert(loose_fields.has(key),key)
	assert(not loose_fields.has("color") and not loose_fields.has("control_source"))
	if not OS.get_environment("REMOTE_CAPTURE").is_empty():
		for i in 32:
			await process_frame
		world.editor.show_tab("Физика")
		await process_frame
		for row: Control in world.editor._comment_rows:
			if row.get_meta("comment_field") == "bounciness":
				Input.warp_mouse(row.get_global_rect().get_center())
				for i in 35:
					await process_frame
				await _capture("Палочка — физика пончика.png")
				break
	var before_scale := donut_art.scale.x
	assert(world.commit_target(donut.entity_id,{"size":1.4,"mass":3.0,"gravity_scale":.6,"bounciness":.85}),world.editor.validation_error)
	world._sync_loose_item_art()
	assert(is_equal_approx(donut.body_size,1.4) and donut_art.scale.x > before_scale)
	assert(is_equal_approx(donut.gravity_scale,.6))
	assert(is_equal_approx(donut._mass,3.0) and is_equal_approx(donut._bounciness,.85))
	assert(world._body_at_screen(donut_art.get_global_transform_with_canvas() * donut_art.get_rect().get_center()) == donut)
	var below_apex := false
	var bounced := false
	assert(donut.apply_impulse(Vector2.ZERO,360.0))
	assert(is_equal_approx(donut.motion.vertical_speed,120.0),"Mass must divide the impulse.")
	for frame in 110:
		await physics_frame
		if donut.motion.vertical_speed < -2.0:
			below_apex = true
		elif below_apex and donut.motion.vertical_speed > 2.0:
			bounced = true
			break
	assert(bounced,"Edited bounciness must cause a real second rise after landing.")
	donut.set_stowed(true)
	world._fox.set_stowed(false)
	assert(world._toggle_tool_window())
	if not OS.get_environment("REMOTE_CAPTURE").is_empty():
		world.tool_window.hide()
		world.hud.activate_tool("remote")
		# Visual-only inventory fixture; none of these entries can be spawned here.
		var art := "res://assets/meadows_slice/ui/remote/props/"
		var mock: Array[Dictionary] = remote.CATALOG.filter(func(entry: Dictionary) -> bool: return entry["category"] != "Зелья")
		mock.append_array([
			{"id":"BENCH","category":"Декор","label":"Скамейка","art":load(art+"bench.webp"),"description":"Деревянная скамейка."},
			{"id":"STONE","category":"Декор","label":"Камень","art":load(art+"stone.webp"),"description":"Небольшой луговой камень."},
			{"id":"WOOD","category":"Декор","label":"Брёвнышко","art":load(art+"log.webp"),"description":"Обломок старой ветки."},
			{"id":"MAPLE","category":"Растения","label":"Клён","art":load(art+"maple.webp"),"description":"Луговой клён."},
			{"id":"BUSH","category":"Растения","label":"Луговой куст","art":load(art+"meadow-bush.webp"),"description":"Луговой куст с лиловыми цветами."},
			{"id":"HEAL","category":"Зелья","label":"Зелье здоровья","art":load(art+"healing-potion.webp"),"description":"Восстанавливает 25 здоровья и запускает регенерацию."},
		])
		remote.ui.open_spawner(mock)
		assert(remote.ui._item_buttons.size() == mock.size())
		for entry: Dictionary in mock:
			if entry["id"] == "DONUT":
				assert(entry["art"] == donut_art.texture)
			else:
				assert(entry["art"].get_size() == Vector2(160,160))
		assert(remote.ui._item_buttons["DONUT"].icon == remote.DONUT_ICON)
		await _capture("03 — Галерея, макет наполнения.png")
		remote.ui.category_buttons["Зелья"].pressed.emit()
		assert(remote.ui._item_buttons.size() == 1 and remote.ui._chosen == "HEAL")
		await _capture("04 — Галерея, вкладка зелий.png")
	world.queue_free()
	await process_frame
	print("MEADOWS REMOTE OK: wand size/body, common Luna lines, LMB draft/cancel/apply, Q recolor, self Q, Enter printing/placement/donut")
	quit(0)
