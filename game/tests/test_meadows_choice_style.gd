extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var capture := OS.get_environment("MEADOW_CHOICES_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _tap(point: Vector2) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position = point
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse, true)
	mouse.pressed = false
	root.push_input(mouse, true)


func _capture(name: String) -> void:
	if capture.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(capture.path_join(name + ".png")) == OK)


func _appearance(drop: OptionButton) -> Array:
	var popup := drop.get_popup()
	var style := popup.get_theme_stylebox("panel") as StyleBoxFlat
	var hover := popup.get_theme_stylebox("hover") as StyleBoxFlat
	var face := drop.get_theme_stylebox("normal") as StyleBoxFlat
	return [drop.get_theme_font("font"), drop.get_theme_font_size("font_size"),
		face.bg_color, face.border_color, popup.get_theme_font("font"),
		popup.get_theme_font_size("font_size"), style.bg_color, style.border_color, hover.bg_color]


func _test() -> void:
	root.size = Vector2i(1280,800)
	meadow = Entry.instantiate()
	root.add_child(meadow)
	for i in 5: await physics_frame
	var fox = meadow._fox
	assert(fox.set_parameter("behavior_mode","IDLE"))
	meadow.cam.position_smoothing_enabled = false
	meadow.actor.position = Vector2(700,474)
	meadow.actor.motion.reset_on_surface(meadow.actor.position,0.0)
	fox.position = Vector2(620,474)
	fox.motion.reset_on_surface(fox.position,0.0)
	for i in 8: await physics_frame
	_tap(meadow._hack_pick_rect(fox).get_center())
	var editor = meadow.editor
	assert(editor.visible and meadow._target == fox.entity_id)
	for i in 28: await process_frame
	editor.show_tab("Отношения")
	await process_frame
	var relation := editor.find_child("RelationValue",true,false) as OptionButton
	assert(is_instance_valid(relation))
	var reference := _appearance(relation)
	editor.show_tab("Поведение")
	await process_frame
	var behavior := editor.controls["behavior_mode"] as OptionButton
	assert(_appearance(behavior) == reference)
	_tap(behavior.get_global_rect().get_center())
	await process_frame
	assert(behavior.get_popup().visible and behavior.get_popup().item_count >= 5)
	await _capture("01-поведение")
	behavior.get_popup().hide()
	var follow := 0
	while behavior.get_item_metadata(follow) != "FOLLOW":
		follow += 1
	behavior.select(follow)
	behavior.item_selected.emit(follow)
	for i in 2: await process_frame
	assert(editor.pending["behavior_mode"] == "FOLLOW")
	var target := editor.controls["target_group"] as OptionButton
	assert(_appearance(target) == reference)
	_tap(target.get_global_rect().get_center())
	await process_frame
	assert(target.get_popup().visible)
	await _capture("02-цель")
	target.get_popup().hide()
	editor.show_tab("Разум")
	editor.controls["ai_enabled"].button_pressed = false
	for i in 2: await process_frame
	var control := editor.controls["control_source"] as OptionButton
	assert(_appearance(control) == reference)
	_tap(control.get_global_rect().get_center())
	await process_frame
	assert(control.get_popup().visible)
	await _capture("03-источник")
	control.get_popup().hide()
	print("MEADOWS CHOICE STYLE OK: behavior, target, control source share the Relationships design")
	quit(0)
