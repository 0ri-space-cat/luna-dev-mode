extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _key(world: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	world._input(event)


func _aim(world: Node, at: Vector2, dragging:=false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	if dragging:event.button_mask=MOUSE_BUTTON_MASK_LEFT
	world._input(event)


func _click(world: Node, at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	world._input(event)


func _art_point(world: Node, id: String) -> Vector2:
	var s: Sprite2D = world._visual_for_target(id)
	return s.get_global_transform_with_canvas() * s.get_rect().get_center()


func _button(notebook: Control, id: String) -> void:
	var button: Button = notebook._controls[id]
	assert(button.visible and not button.disabled)
	button.pressed.emit()
	await process_frame
	await process_frame


func _count_label(node: Node, value: String) -> int:
	var total := int(node is Label and node.text == value)
	for child in node.get_children():
		total += _count_label(child,value)
	return total


func _has_icon(notebook: Control, id: String) -> bool:
	return notebook._controls[id].find_child("ValueIcon", true, false) != null


func _drop_point(world: Node, donut: Node) -> Vector2:
	var h: float = world.actor.motion.elevation
	for radius in [51.0,66.0,81.0,95.0]:
		for i in 32:
			var p: Vector2 = world.actor.position + Vector2.from_angle(i*TAU/32) * radius
			var screen: Vector2 = world.get_viewport().get_canvas_transform() * (p-Vector2(0,h))
			if world._can_drop_at(donut,p,h) and world.hud.hit(screen).is_empty() and world.world_hit(screen).is_empty():
				return screen
	return Vector2.INF


func _drop(world: Node, donut: Node, at: Vector2) -> void:
	var index: int = world.hud.items.find(donut.entity_id)
	assert(index >= 0 and donut.stowed)
	var slot: Vector2 = world.hud.screen(world.hud.slot_rect(index).get_center())
	_click(world,slot,true)
	_aim(world,at,true)
	_click(world,at,false)


func _capture(name: String) -> void:
	var folder := OS.get_environment("NOTEBOOK_CAPTURE")
	if not folder.is_empty():
		await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(folder.path_join(name)) == OK)


func _settle_item(body: Node) -> void:
	for tick: int in 115:
		await physics_frame
		if body.motion.grounded: break
	assert(body.motion.grounded)


func _test() -> void:
	if not OS.get_environment("NOTEBOOK_CAPTURE").is_empty():
		root.content_scale_size = Vector2i(1280,720)
		root.size = Vector2i(1280,720)
	var world := Entry.instantiate()
	world.qa_placeholder_cat = true # The legacy examples include CAT.
	root.add_child(world)
	await physics_frame
	var notebook = world.notebook
	var donut = world.entities.get_entity("DONUT")
	var fox = world._fox
	world.actor.position = fox.position - Vector2(63, 0)
	world.actor.motion.reset_on_surface(world.actor.position,0.0)
	world.cam.position_smoothing_enabled = false
	await physics_frame
	assert(notebook != null and world.hud.activate_tool("laptop"))
	assert(donut.stowed and not fox.get_parameter("asleep"))
	_key(world,KEY_ENTER)
	assert(notebook.mode == "home" and notebook._controls["desktop_exit"].is_visible_in_tree() and notebook._controls["new"].is_visible_in_tree())
	await _capture("01 — Ноутбук.png")
	var original_count: int = notebook.installed.size()
	assert(notebook.REFERENCES.INDEX.size() == 3)
	for id in ["cats","preset","jump"]:
		await _button(notebook,id)
		assert(notebook.mode == "edit" and notebook.installed.size() == original_count)
		assert(notebook._controls.has("install") == (id == "cats"))
		await _button(notebook,"back")
		assert(notebook.mode == "home")

	await _button(notebook,"new")
	assert(notebook.mode == "edit" and notebook.host_id.is_empty() and not notebook._controls.has("install"))
	assert(_count_label(notebook,"Выбрать событие") == 1 and _count_label(notebook,"Результат") == 1)
	assert(notebook._hover_cards["when"].get_index() < notebook._hover_cards["target"].get_index() and notebook._hover_cards["target"].get_index() < notebook._hover_cards["then"].get_index())
	assert(not notebook._controls.has("condition"))
	await process_frame
	for id in ["when","target","then"]:
		assert(notebook._controls["plus_" + id].visible)
	for id in ["when","target","then"]:
		_aim(world,notebook._controls[id].get_global_rect().get_center())
		assert(notebook._controls["plus_" + id].visible)
		var plus_at: Vector2 = notebook._controls["plus_" + id].get_global_rect().get_center()
		_aim(world,plus_at)
		assert(notebook._controls["plus_" + id].visible)
		await _capture("Hover — " + id + ".png")
		_aim(world,Vector2(10,10))
		assert(notebook._controls["plus_" + id].visible)
	assert(_count_label(notebook,"Цель") == 1 and not _has_icon(notebook,"when") and not _has_icon(notebook,"then") and not _has_icon(notebook,"target"))
	await _capture("01а — Новый скрипт.png")
	await _button(notebook,"plus_when")
	assert(_count_label(notebook,"Какое условие?") == 1)
	await _button(notebook,"guard_alive")
	assert(notebook.mode == "edit" and notebook._has_guard())
	_aim(world,notebook._controls["then"].get_global_rect().get_center())
	await _button(notebook,"plus_then")
	assert(notebook.mode == "action_choice" and _count_label(notebook,"Результат") >= 1)
	await _button(notebook,"wake")
	assert(notebook.mode == "edit" and _has_icon(notebook,"then") and not _has_icon(notebook,"when") and not _has_icon(notebook,"target"))
	assert(not notebook._controls.has("install"))
	await _button(notebook,"target")
	assert(notebook.mode == "scope_choice" and notebook._controls.has("species_fox"))
	_key(world,KEY_ESCAPE)
	assert(notebook.mode == "edit" and world.pause_world.mode.is_empty())
	_key(world,KEY_ESCAPE)

	world.hud.bag_open = true
	var point := _drop_point(world,donut)
	assert(point.is_finite())
	_drop(world,donut,point)
	assert(not donut.stowed and not fox.get_parameter("asleep") and notebook.runs == 0)
	await _settle_item(donut)
	world.hud.bag_open = false
	_aim(world,_art_point(world,"DONUT"))
	assert(world._preview_body(_art_point(world,"DONUT")).entity_id == "DONUT")
	_key(world,KEY_E)
	assert(notebook.mode == "transfer" and not notebook._controls.has("new"))
	_key(world,KEY_ESCAPE)
	_key(world,KEY_ENTER)
	await _button(notebook,"new")
	await _button(notebook,"when")
	await _button(notebook,"drop_event")
	_click(world,_art_point(world,"DONUT"),true)
	assert(notebook.mode == "edit" and notebook.host_id == "DONUT")
	assert(_has_icon(notebook,"when") and not _has_icon(notebook,"then") and not _has_icon(notebook,"target"))
	assert(not notebook._controls.has("toggle_DONUT") and not notebook._controls.has("delete_DONUT"))
	assert(notebook._name_entry.placeholder_text == "Новый скрипт")
	notebook._name_entry.grab_focus()
	var title := "Сонный лисий пончик"
	for i in title.length():
		var letter := InputEventKey.new()
		letter.pressed = true
		letter.unicode = title.unicode_at(i)
		root.push_input(letter,true)
	await process_frame
	assert(notebook._name_entry.text == title and notebook._script_name == title, str([notebook._name_entry.text, notebook._script_name, notebook._name_entry.has_focus()]))
	await _button(notebook,"then")
	await _button(notebook,"sleep")
	await _button(notebook,"target")
	await _button(notebook,"species_fox")
	await _button(notebook,"scope_one")
	assert(notebook.mode == "fox_pick" and world.pause_world.mode == "editor")
	assert(_count_label(notebook,"Кого?") == 1 and _count_label(notebook,"на поляне") == 0)
	var target := _art_point(world,fox.entity_id)
	_aim(world,target)
	assert(notebook._hover == fox.entity_id)
	await _capture("02 — Выбор лисички.png")
	_click(world,target,true)
	assert(notebook.target_id == fox.entity_id and world.pause_world.mode.is_empty() and _has_icon(notebook,"target"))
	await _button(notebook,"code")
	assert(notebook.mode == "code")
	await _capture("03 — Код скрипта.png")
	notebook._code.text = "WHEN SELF.DROPPED THEN MOVE FOX TO STATION"
	await _button(notebook,"done")
	assert(notebook.mode == "code" and not notebook._error.text.is_empty())
	notebook._code.text = "  when self . dropped\n   then set FOX . is_asleep=ON "
	await _button(notebook,"done")
	assert(notebook.mode == "edit" and not fox.get_parameter("asleep"))
	await _capture("03а — Собранный скрипт.png")
	assert(notebook._controls["install"].text == "Создать" and _count_label(notebook,"В пончик") == 0)
	if notebook._desktop_session:
		assert(notebook._controls.install.get_theme_font_size("font_size")==15 and notebook._controls.code.text=="Код")
	else:
		assert(notebook._controls["install"].get_theme_font("font") == notebook.PIXEL and notebook._controls["code"].icon != null)
	await _button(notebook,"install")
	assert(notebook.mode == "edit" and notebook.installs == 1 and notebook.runs == 0)
	assert(notebook._name_entry.text == title and notebook.installed["DONUT"]["name"] == title)
	assert(notebook._controls["install"].text == "Сохранить" and notebook._controls["install"].disabled)
	assert(not notebook._controls.has("toggle_DONUT") and not notebook._controls.has("delete_DONUT"))
	assert(_has_icon(notebook,"when") and _has_icon(notebook,"target") and _has_icon(notebook,"then"))
	assert(_count_label(notebook,"Когда бросаешь пончик, лисичка засыпает.") == 0)
	await _capture("03б — Готовый скрипт.png")

	_key(world,KEY_ESCAPE)
	world.hud.bag_open = true
	var slot: int = world.hud.items.find("")
	assert(slot >= 0)
	var empty: Vector2 = world.hud.screen(world.hud.slot_rect(slot).get_center())
	_click(world,_art_point(world,"DONUT"),true)
	_aim(world,empty,true)
	_click(world,empty,false)
	assert(donut.stowed)
	_drop(world,donut,point)
	assert(not donut.motion.grounded and notebook.runs == 0, "Mouse release is not a landing event.")
	await _settle_item(donut)
	assert(not donut.stowed and fox.get_parameter("asleep") and notebook.runs == 1)
	assert(world.entities.get_entity("DONUT") == donut and world.entities.get_entity(fox.entity_id) == fox)
	world.hud.bag_open = false
	await physics_frame
	await _capture("04 — Лисичка уснула.png")
	fox.set_parameter("asleep",false)
	world.hud.bag_open = false
	_aim(world,_art_point(world,"DONUT"))
	assert(world._preview_body(_art_point(world,"DONUT")).entity_id == "DONUT")
	_key(world,KEY_E)
	assert(notebook.mode == "transfer" and notebook._controls.has("toggle_DONUT"))
	_key(world,KEY_ESCAPE)
	_key(world,KEY_ENTER)
	await _button(notebook,"open_DONUT")
	assert(notebook.mode == "edit" and notebook._name_entry.text == title)
	assert(not notebook._controls.has("toggle_DONUT") and not notebook._controls.has("delete_DONUT"))
	await _button(notebook,"back")
	assert(notebook.mode == "home" and _count_label(notebook,title) == 1)
	assert(notebook._controls.has("toggle_DONUT") and notebook._controls.has("delete_DONUT"))
	await _capture("05 — Мои скрипты.png")
	await _button(notebook,"toggle_DONUT")
	assert(not notebook.installed["DONUT"]["enabled"])
	await _button(notebook,"open_DONUT")
	assert(notebook.mode == "edit" and notebook._name_entry.text == title and notebook._controls["install"].disabled)
	notebook._name_entry.text = "Сонный пончик"
	notebook._name_entry.text_changed.emit(notebook._name_entry.text)
	assert(notebook._controls["install"].text == "Сохранить" and not notebook._controls["install"].disabled)
	await _button(notebook,"install")
	assert(not notebook.installed["DONUT"]["enabled"] and notebook.installed["DONUT"]["name"] == "Сонный пончик")
	_key(world,KEY_ESCAPE)
	world.hud.bag_open = true
	slot = world.hud.items.find("")
	empty = world.hud.screen(world.hud.slot_rect(slot).get_center())
	_click(world,_art_point(world,"DONUT"),true)
	_aim(world,empty,true)
	_click(world,empty,false)
	assert(donut.stowed)
	_drop(world,donut,point)
	assert(not donut.stowed and not fox.get_parameter("asleep") and notebook.runs == 1)
	world.hud.bag_open = false
	_key(world,KEY_ENTER)
	await _button(notebook,"delete_DONUT")
	assert(not notebook.installed.has("DONUT") and notebook.mode == "home")
	world.queue_free()
	await process_frame
	print("MEADOWS NOTEBOOK OK: physical donut, repaired draft, exact fox, enabled vs disabled, no copy.")
	quit()

func _drag_script(book: Control, key: String, inside := true, destination: Control = null, proof := "drag.png") -> void:
	await process_frame
	await process_frame
	var start: Vector2 = book._drag_sources[key].get_global_rect().get_center()
	var end: Vector2 = book._drop_zone.get_global_rect().get_center() if inside else Vector2(18,16)
	if is_instance_valid(destination):
		end = destination.get_global_rect().position + Vector2(34.0, destination.size.y * .5)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = start
	down.pressed = true
	root.push_input(down,true)
	for step in range(1,7):
		var move := InputEventMouseMotion.new()
		move.position = start.lerp(end,step / 6.0)
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(move,true)
		await process_frame
	assert(is_instance_valid(book._ghost))
	assert((book._drop_hint.text == "Добавить") == inside)
	await _capture(proof)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = end
	up.pressed = false
	root.push_input(up,true)
	await process_frame
	await process_frame
