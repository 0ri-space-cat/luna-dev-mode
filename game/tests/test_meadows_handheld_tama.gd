extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const TOOL := "tamagotchi-care"
const BALL := "tamagotchi"


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	root.size = Vector2i(1280,800)
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var tools = world.utility_artifacts
	var hud = world.hud
	var pet = world._fox
	var shell = tools.tama_shell
	assert(hud.available_tools.has(TOOL) and hud.available_tools.has(BALL))
	var property_art = preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
	var bank_card: Dictionary = property_art.review_bank().instances.get("QA_SCANNER_STAR_BRIDGE",{})
	assert(property_art.icon("STAR_BRIDGE") != null and not bank_card.get("enabled",true))
	assert(tools.Icons.species("deerfox") != null)
	assert(not tools._encountered.has("deerfox"))

	assert(hud.showcase_tool_art(TOOL) != null)
	assert(hud.showcase_tool_art(TOOL) != hud.showcase_tool_art(BALL))
	for part: String in ["ball","handheld"]:
		for palette: String in tools.ToolColors.IDS:
			assert(ResourceLoader.exists(tools.ToolColors._path(part,palette,false)), "%s %s empty" % [part,palette])
			assert(ResourceLoader.exists(tools.ToolColors._path(part,palette,true)), "%s %s full" % [part,palette])

	await _click(hud.tool_center())
	await _click(hud.screen(hud.wheel_center()))
	assert(hud.catalog_open)
	var rect: Rect2 = hud.catalog_tile(hud.available_tools.find(TOOL))
	var visible: Vector2 = hud.get_viewport_rect().size
	await _click(visible*.5 + (rect.get_center()-hud.DESIGN*.5)*hud.vitals_scale(visible))
	assert(hud.active_tool() == TOOL and not hud.catalog_open)
	await _key(KEY_Q)
	assert(not tools.has_window())
	await _proof("01-tool.png")
	await _key(KEY_ENTER)
	assert(tools.has_window() and shell.visible and shell._empty.text == "Покебол пуст")
	assert(not shell._care["treat"].visible and not tools.tama_creation.visible)
	var prefs: String = "user://test_tama_palette_%d.cfg" % OS.get_process_id()
	tools.tool_colors.preferences_path = prefs
	var clean_ball: Texture2D = hud.showcase_tool_art(BALL)
	var clean_handheld: Texture2D = hud.showcase_tool_art(TOOL)
	await _click(shell._palette_button.get_global_rect().get_center())
	assert(shell.palette_open() and shell._palette_button.icon != null)
	assert(shell._palette_button.text.is_empty() and shell._palette_button.tooltip_text == "Тема")
	var warm_room: PackedColorArray = shell._room_wash.gradient.colors
	for row in [["ball","mint"],["handheld","lilac"],["window","sky"]]:
		var swatch: Button = shell._palette._states[row[0]][row[1]]
		await _click(swatch.get_global_rect().get_center())
		assert(tools.tool_colors.selected(row[0]) == row[1] and swatch.button_pressed)
	assert(shell._window_palette == "sky")
	assert(shell._room_wash.gradient.colors != warm_room and shell._room_color(8) != Color("#ffebbd"))
	var checked := {}
	var meter_pairs := {}
	var care_fill: Color = shell._care["treat"].get_theme_stylebox("normal").bg_color
	var close_fill: Color = shell._close.get_theme_stylebox("normal").bg_color
	for theme: String in tools.ToolColors.IDS:
		shell._apply_room_theme(theme)
		var stage_color: Color = shell._room_wash.gradient.colors[2]
		assert(not checked.has(stage_color))
		checked[stage_color] = true
		var pair: Array = shell._meter_surfaces()
		assert(not meter_pairs.has(pair) and pair[0] != pair[1])
		assert(shell._care["treat"].get_theme_stylebox("normal").bg_color == care_fill)
		assert(shell._close.get_theme_stylebox("normal").bg_color == close_fill)
		meter_pairs[pair] = true
	shell.set_tool_colors(tools.tool_colors)
	assert(hud.showcase_tool_art(BALL) != clean_ball and hud.showcase_tool_art(TOOL) != clean_handheld)
	assert(hud.showcase_tool_art(TOOL).get_image().get_pixel(0,0).a == 0.0)
	assert(hud.showcase_tool_art(BALL).get_image().get_pixel(0,0).a == 0.0)
	var painted_empty_ball: Texture2D = hud.showcase_tool_art(BALL)
	var painted_empty_tama: Texture2D = hud.showcase_tool_art(TOOL)
	var next: RefCounted = tools.ToolColors.new()
	next.preferences_path = prefs
	next.load_preferences()
	assert(next.selected("ball") == "mint" and next.selected("handheld") == "lilac" and next.selected("window") == "sky")
	await _proof("Palette.png")
	await _key(KEY_ESCAPE)
	assert(tools.has_window() and not shell.palette_open())
	await _key(KEY_ESCAPE)
	assert(not tools.has_window() and hud.visible)
	assert(hud.activate_tool(BALL))
	await _key(KEY_ENTER)
	assert(not tools.has_window(), "Pokeball never opens the handheld")
	# Fixture only places Luna within comfortable reach; the gameplay click
	# uses the real pointer, camera, tool and capture state machine.
	var near: Vector2 = pet.position-Vector2(65,0)
	world.actor.position = near
	world.actor.motion.reset_on_surface(near,pet.motion.elevation)
	world.actor.location_id = pet.location_id
	world._update_camera()
	world.cam.reset_smoothing()
	world.cam.force_update_scroll()
	assert(pet.set_parameter("ai_enabled",false))
	assert(pet.set_parameter("speed",1.3))
	assert(pet.record.set_parameter("health",47))
	await physics_frame
	await process_frame
	await _aim_interact(world._hack_pick_rect(pet).get_center())
	assert(tools.capsule.busy())
	assert(tools.capsule._arc.ball.texture == hud.showcase_tool_art(BALL))
	await _settle(tools.capsule)
	assert(tools.capsule.body == pet and pet.stowed)
	assert(hud.showcase_tool_art(BALL) != painted_empty_ball and hud.showcase_tool_art(TOOL) != painted_empty_tama)
	await create_timer(.4).timeout
	assert(not tools.has_window() and pet.get_parameter("health") == 47)
	assert(hud.activate_tool(TOOL))
	await _key(KEY_ENTER)
	assert(tools.has_window() and shell.visible and shell._heading.text == pet.record.display_name)
	assert(near_equal_health(shell,pet))
	assert(shell._middle_meter_title.text == "Энергия" and shell._meters.visible)
	for action in ["treat","wash","play","sleep"]:
		assert(shell._care[action].visible and not shell._care[action].disabled)
	assert(not tools.tama_creation.visible)
	await _proof("02-handheld.png")
	var previous_health: int = pet.get_parameter("health")
	var before: Vector2 = tools._tama_meters(pet)
	await _click(shell._care["treat"].get_global_rect().get_center())
	assert(pet.get_parameter("health") == previous_health + 10)
	assert(near_equal_health(shell,pet) and shell._care_symbol.visible)
	assert(tools._tama_meters(pet) == before)
	await _click(shell._care["wash"].get_global_rect().get_center())
	assert(is_equal_approx(tools._tama_meters(pet).x, before.x + .15))
	await _click(shell._care["play"].get_global_rect().get_center())
	assert(is_equal_approx(tools._tama_meters(pet).y, before.y + .30))
	await _click(shell._care["sleep"].get_global_rect().get_center())
	assert(tools._tama_meters(pet).x == 1.0)
	var after: Vector2 = tools._tama_meters(pet)
	await _proof("03-healed.png")
	await _key(KEY_ENTER)
	assert(not tools.has_window() and hud.visible and pet.stowed)
	assert(hud.activate_tool(BALL))
	var support: Vector2 = tools.summons.find_support(pet.body_size)
	assert(support.is_finite())
	await _aim_interact(root.get_canvas_transform()*support)
	await _settle(tools.capsule)
	assert(not tools.capsule.occupied() and not pet.stowed and pet.visible)
	assert(pet.get_parameter("health") == previous_health + 10 and tools._tama_meters(pet) == after)
	assert(is_equal_approx(pet.get_parameter("speed"),1.3) and not pet.get_parameter("ai_enabled"))
	assert(pet.companion_owner.is_empty() and pet.companion_mood == 1.0)
	assert(world.entities.get_entity(pet.entity_id) == pet)
	assert(DirAccess.remove_absolute(prefs) == OK)
	print("MEADOWS HANDHELD OK: independent saved palettes, same tint in live throw, opt-in care, same healed fox released")
	quit()


func near_equal_health(shell: Control, pet: Node) -> bool:
	return is_equal_approx(shell._health, float(pet.get_parameter("health")) / pet.get_parameter("max_health"))


func _settle(capsule: Node) -> void:
	for i in 150:
		if not capsule.busy(): break
		await process_frame
	assert(not capsule.busy())


func _click(point: Vector2) -> void:
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event,true)
	await process_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	await process_frame


func _proof(name: String) -> void:
	var path := OS.get_environment("TAMA_PROOF")
	if path.is_empty(): return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path.path_join(name)) == OK)

func _aim_interact(point:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=point
	root.push_input(e,true)
	await process_frame
	await _key(KEY_E)
