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
	assert(hud.showcase_tool_art(TOOL) != null)
	assert(hud.showcase_tool_art(TOOL) != hud.showcase_tool_art(BALL))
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
	await _click(world._hack_pick_rect(pet).get_center())
	assert(tools.capsule.busy())
	await _settle(tools.capsule)
	assert(tools.capsule.body == pet and pet.stowed)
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
	await _click(root.get_canvas_transform()*support)
	await _settle(tools.capsule)
	assert(not tools.capsule.occupied() and not pet.stowed and pet.visible)
	assert(pet.get_parameter("health") == previous_health + 10 and tools._tama_meters(pet) == after)
	assert(is_equal_approx(pet.get_parameter("speed"),1.3) and not pet.get_parameter("ai_enabled"))
	assert(pet.companion_owner.is_empty() and pet.companion_mood == 1.0)
	assert(world.entities.get_entity(pet.entity_id) == pet)
	print("MEADOWS HANDHELD OK: independent tools, opt-in care, no upkeep, same healed fox released")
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
