extends "res://tests/test_meadows_scanner_transfer.gd"

const FoxVisual = preload("res://scripts/meadows/meadow_fox_visual.gd")
const Properties = preload("res://ui/meadows_slice/meadow_scanner_properties.gd")


func _test() -> void:
	var m = Entry.instantiate()
	var compact := "--qa-compact" in OS.get_cmdline_user_args()
	root.size = Vector2i(1024,640) if compact else Vector2i(1280,800)
	root.add_child(m)
	await process_frame
	await process_frame
	var tools = m.utility_artifacts
	var service = tools.module_bank
	var panel = tools.scanner_panel
	var holder: String = m.actor.entity_id
	var launch_flag := "--qa-scanner-ui" in OS.get_cmdline_user_args()
	if not launch_flag:
		assert(m.actor.record.get_component("ABILITY_BANK").is_empty(), "Normal Meadows has no free modules")
		assert(not panel.visible)
		tools._open_scanner_review()
	await process_frame
	await process_frame
	assert(panel.visible)
	assert(panel._entries.size() == Properties.ROWS.size())
	assert(panel._bank_rows.get_child_count() == maxi(16,ceili(float(Properties.ROWS.size())/4.0)*4))
	assert(panel._bank_scroll.get_v_scroll_bar().visible)
	var seen := {}
	for entry: Dictionary in panel._entries:
		assert(not seen.has(entry.id) and entry.side == 1)
		seen[entry.id] = true
		assert(Properties.icon(entry.id) != null and service.amount(holder,entry.id) == 1)
		assert(not entry.description.is_empty())
	assert(panel._bank_rows.size.x <= panel._bank_scroll.size.x - panel._bank_scroll.get_v_scroll_bar().size.x)
	for id: String in Properties.ROWS:
		panel._select(1,id)
		await process_frame
		await process_frame
		assert(panel._description_panel.visible and panel._description_badge.visible)
		assert(panel._description_icon.texture == Properties.icon(id))
		var card: Rect2 = panel._description_panel.get_global_rect()
		var icon: Rect2 = panel._description_badge.get_global_rect()
		var title: Rect2 = panel._description_title.get_global_rect()
		var copy: Rect2 = panel._description.get_global_rect()
		assert(icon.position.x - card.position.x >= 10.0)
		assert(title.position.x - icon.end.x >= 8.0)
		assert(title.position.y - card.position.y >= 5.0)
		assert(copy.end.y <= card.end.y - 5.0, "Property description fits: " + id)
	panel._select(1,"FLY")
	assert(panel._description_panel.visible)
	await _capture("TOP")
	var size_before: int = m.actor.record.get_component("ABILITY_BANK").instances.size()
	await _drag(panel._entries[0].button,panel._target_rows.get_child(0).get_global_rect().get_center())
	assert(m._fox.can_fly() and service.amount(holder,"FLY") == 0)
	await _drag(panel._entries[0].button,panel._bank_rows.get_child(0).get_global_rect().get_center())
	assert(not m._fox.can_fly() and service.amount(holder,"FLY") == 1)
	assert(m.actor.record.get_component("ABILITY_BANK").instances.size() == size_before)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = panel._bank_scroll.get_global_rect().get_center()
	for i in 25:
		root.push_input(wheel,true)
		await process_frame
	assert(panel._bank_scroll.scroll_vertical > 300)
	panel._select(1,"WATER_STREAM")
	assert(panel._description_title.text == "Поток воды")
	await _capture("BOTTOM")
	panel.close()
	assert(not panel.visible and not tools.has_window())
	tools._open_scanner_review()
	assert(panel.visible and m.actor.record.get_component("ABILITY_BANK").instances.size() == Properties.ROWS.size())
	await _check_fox_idle(m,panel)
	print("MEADOWS SCANNER FOX OK: shared tail motion, registered blink, world still frozen")
	print("MEADOWS SCANNER REVIEW OK: %d distinct icons, wheel browsing, one module transferred and restored" % Properties.ROWS.size())
	quit()


func _check_fox_idle(world, panel: Control) -> void:
	var actor_visual = world._fox_cel
	assert(panel._target_fox.visible and panel._target_art.texture == null)
	var proof := OS.get_environment("MEADOWS_SCANNER_PORTRAIT")
	var world_before: float = actor_visual.phase
	var footprint: Transform2D = panel._target_fox.transform
	var anchor: Vector2 = panel._target_fox.offset
	var blink_seen := false
	var reopened_eyes := false
	var previous_tail_phase: float = panel._fox_material.get_shader_parameter("tail_phase")
	var number := 0
	while panel._fox_elapsed < FoxVisual.IDLE_BLINK_PERIOD + .25:
		await process_frame
		assert(panel._target_fox.transform == footprint and panel._target_fox.offset == anchor)
		assert(panel._target_fox.texture == FoxVisual.IDLE_CEL)
		var lid: float = panel._fox_material.get_shader_parameter("eyelid")
		if lid > .99:
			blink_seen = true
		elif blink_seen and lid == 0.0:
			reopened_eyes = true
		if not proof.is_empty() and number % 2 == 0:
			await RenderingServer.frame_post_draw
			var chamber := (panel._target_art.get_parent() as Control).get_global_rect()
			var frame := root.get_texture().get_image().get_region(Rect2i(chamber))
			assert(frame.save_png(proof.path_join("%04d.png" % (number >> 1))) == OK)
		number += 1
	assert(blink_seen and reopened_eyes,"Eyelids close and open without swapping the standing cel")
	assert(float(panel._fox_material.get_shader_parameter("tail_phase")) > previous_tail_phase)
	assert(is_equal_approx(actor_visual.phase,world_before),"The live fox stays paused")
	panel.close()
	assert(not panel.is_processing())


func _capture(part: String) -> void:
	var dest := OS.get_environment("MEADOWS_SCANNER_" + part)
	if not dest.is_empty():
		await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(dest) == OK)
