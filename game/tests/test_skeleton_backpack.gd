extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Adventure = preload("res://scripts/skeleton/adventure.gd")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Bag = preload("res://scripts/skeleton/backpack_2d.gd")
const CUP := "C1_CLEANUP_BLUE"

var game: Adventure
var profile := "user://luna_backpack_%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _open() -> void:
	game = Scene.instantiate()
	game.profile_path = profile
	root.add_child(game)


func _button(point: Vector2, down: bool, twice: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = down
	event.double_click = twice
	root.push_input(event, true)


func _drag(start: Vector2, end: Vector2) -> void:
	_button(start, true)
	var event := InputEventMouseMotion.new()
	event.position = end
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)
	_button(end, false)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


func _screen(world: Vector2) -> Vector2:
	game.home._camera.force_update_scroll()
	return game.home.get_global_transform_with_canvas() * world


func _slot(index: int) -> Vector2:
	var bag := game.home.backpack
	return bag.get_global_transform_with_canvas() * bag.slot_rect(index).get_center()


func _body(id: String) -> Island.EntityBody:
	return game.home.entities.get_entity(id) as Island.EntityBody


func _handle(body: Island.EntityBody) -> Vector2:
	return _screen(body.position - Vector2(0, body.motion.elevation + body.body_height() * 0.35))


func _toggle_bag() -> void:
	var position := game.home.backpack.get_global_transform_with_canvas() * Vector2(35, 15)
	_button(position, true)
	_button(position, false)


func _open_luna_cursor() -> void:
	var home := game.home
	assert(home.access.set_wand_mode(home.AccessState.DEVELOPER))
	assert(home._try_open_cursor_editor(_screen(home.actor.position - Vector2(0, 12))))
	for toggle in home._debug_editor.find_children("*", "CheckBox", true, false):
		toggle.button_pressed = true
	_key(KEY_ESCAPE)
	assert(game.system_pause.mode.is_empty())


func _run() -> void:
	_open()
	await physics_frame
	var home := game.home
	var bag := home.backpack
	assert(bag.items.size() == 9 and not bag.opened)
	var old := home.make_snapshot()
	old.erase("backpack")
	assert(home.apply_snapshot(old) and bag.items.size() == 9)

	var cup := _body(CUP)
	home._move_home_travelers(cup.position + Vector2(0, -26), home.City.CITY_ID)
	_toggle_bag()
	assert(bag.opened)
	_drag(_handle(cup), _slot(0))
	assert(bag.items[0] == CUP and cup.stowed and not cup.visible)
	assert(_body(CUP) == cup and not home.interact_with_attachment(CUP))
	assert(not home.entities.candidates_2d(home.ENTITY_ID, cup.position, "ANY", 9.0, home.City.CITY_ID).any(func(candidate): return candidate["id"] == CUP))
	var malformed := home.make_snapshot()
	malformed["backpack"]["items"][1] = CUP
	assert(not home.apply_snapshot(malformed) and cup.stowed)
	assert(game.save_game())
	game.queue_free()
	await process_frame
	_open()
	home = game.home
	bag = home.backpack
	cup = _body(CUP)
	assert(game._profile_valid and cup.stowed and bag.items[0] == CUP and not bag.opened)
	_toggle_bag()
	_drag(_slot(0), _slot(4))
	assert(bag.items[0].is_empty() and bag.items[4] == CUP and cup.stowed)
	var drop := home.actor.position + Vector2(30, 0)
	_drag(_slot(4), _screen(drop))
	assert(bag.items[4].is_empty() and not cup.stowed and cup.position.distance_to(drop) < 1.0)

	_open_luna_cursor()
	var cat := _body(home.City.CAT)
	home._move_home_travelers(cat.position + Vector2(0, 30), home.City.CITY_ID)
	_drag(_handle(cat), _slot(4))
	assert(cat.stowed and bag.items[4] == cat.entity_id)
	assert(home.access.set_wand_mode(home.AccessState.ORDINARY))
	_drag(_slot(4), _screen(home.actor.position + Vector2(30, 0)))
	assert(not cat.stowed and bag.items[4].is_empty())
	assert(home.access.set_wand_mode(home.AccessState.DEVELOPER))

	home._toggle_debug_editor(Bag.CAPACITY_ID)
	assert(is_instance_valid(home._debug_editor))
	var capacities := home._debug_editor.find_children("*", "OptionButton", true, false)
	assert(capacities.size() == 1)
	capacities[0].item_selected.emit(1)
	_key(KEY_ESCAPE)
	assert(bag.items.size() == 18)
	var page_next := bag.get_global_transform_with_canvas() * Vector2(206, 16)
	_button(page_next, true)
	_button(page_next, false)
	assert(bag.page == 1)

	var traveler := home.actor as Island.EntityBody
	var origin := traveler.position
	var camera_zoom := home._camera.zoom
	var wand := home.wand_pair.snapshot()
	_drag(_handle(traveler), _slot(9))
	assert(home.is_inside_backpack() and bag.active_slot == 9 and bag.get_parent() == home)
	assert(home.actor == traveler and home.wand_pair.snapshot() == wand)
	assert(home._camera.zoom.x > camera_zoom.x)
	Input.action_press("ui_right")
	for tick in 17:
		await physics_frame
	Input.action_release("ui_right")
	assert(home.is_inside_backpack() and traveler.position.x > origin.x + 5.0)
	assert(bag._cell.has_point(traveler.position) and bag.slot_solid(9))

	_key(KEY_TAB)
	assert(is_instance_valid(home._debug_editor) and game.system_pause.mode == game.SystemPause.EDITOR)
	var toggles := home._debug_editor.find_children("*", "CheckBox", true, false)
	assert(toggles.size() == 1)
	toggles[0].button_pressed = false
	assert(not bag.slot_solid(9))
	_key(KEY_ESCAPE)
	assert(game.save_game())
	var stable := game._store.read_snapshot(profile)
	assert(stable["state"]["backpack"]["broken"].size() == 1 and int(stable["state"]["backpack"]["broken"][0]) == 9)
	assert(game._simulation_suspended() and not game.demonstrate_overload())
	Input.action_press("ui_right")
	for tick in 50:
		if not home.is_inside_backpack():
			break
		await physics_frame
	Input.action_release("ui_right")
	assert(not home.is_inside_backpack() and traveler.position.is_equal_approx(origin))
	assert(home._camera.zoom.is_equal_approx(camera_zoom) and home.wand_pair.snapshot() == wand)

	cat = _body(home.City.CAT)
	var cat_origin := cat.position
	_drag(_handle(cat), _slot(9))
	assert(not cat.stowed and bag.items[9].is_empty() and not bag.slot_solid(9))
	assert(not cat.position.is_equal_approx(cat_origin))
	_button(_slot(9), true, true)
	assert(is_instance_valid(home._debug_editor))
	home._debug_editor.find_children("*", "CheckBox", true, false)[0].button_pressed = true
	_key(KEY_ESCAPE)
	assert(bag.slot_solid(9))
	_drag(_handle(traveler), _slot(9))
	assert(home.is_inside_backpack() and game.load_game())
	assert(not home.is_inside_backpack() and home.actor.position.is_equal_approx(origin))
	assert(not bag.slot_solid(9) and home.wand_pair.snapshot() == wand)
	assert(not game.white_discovered and not game.meta.merged)

	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	print("Backpack: real item and animal, repairable collision, actual Luna and safe save/load")
	quit()
