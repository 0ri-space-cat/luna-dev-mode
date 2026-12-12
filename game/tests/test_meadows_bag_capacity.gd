extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var hud


func _initialize() -> void:
	call_deferred("_test")


func _mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = point
	meadow._input(event)

func _edit() -> void:
	var point := root.get_visible_rect().size * Vector2(.61, .72)
	assert(meadow.press_tab(point))
	meadow.hold_step(3.1)
	assert(meadow.open_target("BACKPACK"))
	assert(meadow.editor.tabs == null and meadow.editor.size.y < 250)
	assert(meadow.editor.get_node("TargetPortrait").texture == meadow.editor.BAG_PORTRAIT)
	var actions: Array[String] = []
	for child in meadow.editor.get_children():
		if child is Button:
			actions.append(child.tooltip_text)
	assert(actions == ["Закрыть", "Сохранить"])
	var selection = meadow.selection
	assert(selection.hud_face.visible and selection.hud_face.texture == hud._bag_art.texture)
	assert(selection.bounds.is_equal_approx(hud._bag_art.get_global_rect()))
	selection.step(selection.CURSOR_IN)
	assert(selection.pointer.scale.is_equal_approx(Vector2(.5, .5)))
	assert(selection.pointer.position.is_equal_approx(selection.points(0)[0]))
	var cube: PackedVector2Array = selection.points(selection.GROW)
	for corner in cube:
		assert(root.get_visible_rect().has_point(corner))
	assert(Rect2(cube[4], cube[6] - cube[4]).encloses(selection.bounds))


func _submit(n: int) -> void:
	_edit()
	var slider: HSlider = meadow.editor.controls["SLOT_CAPACITY"]
	slider.value = n
	meadow.editor.submitted.emit("BACKPACK", meadow.editor.pending.duplicate())
	assert(not meadow.editor.visible)
	assert(hud.items.size() == n and hud.items == meadow.backpack.items.slice(0,n))


func _test() -> void:
	meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	hud = meadow.hud
	_edit()
	meadow.close_target()
	assert(not meadow.selection.hud_face.visible)
	# A single editable field on a creature still uses the full v36 shell.
	meadow.editor.open_target("MEADOWS_FOX", {"tabs":{"Общее":[{"id":"alive","kind":"bool","value":true}]}}, Vector2.ZERO, root.get_visible_rect().size)
	assert(meadow.editor.size == Vector2(318,410) and meadow.editor.tabs != null)
	assert(meadow.editor._art_origin.texture == meadow.editor.CHROME)
	meadow.editor.hide()
	var bag: Vector2 = hud.screen(hud.bag_rect().get_center())
	_mouse(bag, true)
	_mouse(bag, false)
	assert(hud.bag_open)
	for n in [7, 13, 60]:
		_submit(n)
		for i in n:
			var card: Rect2 = hud.slot_visual_rect(i)
			assert(root.get_visible_rect().encloses(card))
			assert(card.position.y > hud.vital_row_rect(2).end.y * hud.vital_block_scale())
			assert(meadow._bag_slot_at(card.get_center()) == i)
			if i >= 6:
				assert(card.end.y < hud.slot_visual_rect(i - 6).position.y)
				assert(hud.hit(card.get_center()) == "BACKPACK_SLOT_%d" % i)
		var proof := OS.get_environment("LUNA_BAG_PROOF")
		if not proof.is_empty():
			for tick in 20: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(proof + str(n) + ".png")
	_mouse(hud.slot_visual_rect(2).get_center(), true)
	_mouse(hud.slot_visual_rect(59).get_center(), false)
	assert(hud.items[59] == "DONUT")
	_edit()
	var slider: HSlider = meadow.editor.controls["SLOT_CAPACITY"]
	var box: LineEdit = slider.get_parent().get_node("ValueInput")
	await process_frame
	var row: Rect2 = slider.get_parent().get_global_rect()
	assert(row.encloses(slider.get_global_rect()) and row.encloses(box.get_global_rect()))
	assert(not slider.get_global_rect().intersects(box.get_global_rect()))
	var frame: TextureRect = slider.get_parent().get_node("ValueFrame")
	box.grab_focus()
	box.text = "1234567890"
	await process_frame
	assert(row.encloses(frame.get_global_rect()))
	assert(frame.get_global_rect().grow(-2).encloses(box.get_global_rect()))
	assert(not frame.get_global_rect().intersects(slider.get_global_rect()))
	for invalid in ["", "7.5", "-", "oops"]:
		box.text_changed.emit(invalid)
		meadow.editor.submitted.emit("BACKPACK", meadow.editor.pending.duplicate())
		assert(meadow.editor.visible and hud.items.size() == 60)
		assert(not meadow.editor.validation_error.is_empty())
	meadow.close_target()
	var original = meadow.entities.get_entity("DONUT")
	for text in ["0", "000007", "61", "1000000", "9".repeat(100)]:
		_edit()
		var input: LineEdit = meadow.editor.controls["SLOT_CAPACITY"].get_parent().get_node("ValueInput")
		input.text = text
		input.text_changed.emit(text)
		meadow.editor.submitted.emit("BACKPACK", meadow.editor.pending.duplicate())
		assert(not meadow.editor.visible and meadow.backpack.items.size() == 60)
		assert(meadow.backpack.items[59] == "DONUT" and original.stowed)
		var expected := 0 if text == "0" else (7 if text == "000007" else 60)
		assert(hud.items.size() == expected)
		if expected == 0:
			assert(hud.slot_selected == -1 and meadow._bag_slot_at(hud.slot_visual_rect(0).get_center()) == -1)
			assert(meadow.target_schema("ITEM_DONUT").is_empty())
		_edit()
		assert(meadow.editor.controls["SLOT_CAPACITY"].get_parent().get_node("ValueInput").text == text)
		meadow.close_target()
	assert(meadow.entities.get_entity("DONUT") == original and hud.items[59] == "DONUT")
	_mouse(hud.slot_visual_rect(59).get_center(), true)
	_mouse(hud.slot_visual_rect(2).get_center(), false)
	assert(hud.items[2] == "DONUT")
	assert(meadow.backpack.set_solid(59, false))
	_edit()
	assert(meadow.commit_target("BACKPACK", {"SLOT_CAPACITY": 0}))
	_submit(60)
	assert(not meadow.backpack.slot_solid(59))
	assert(meadow.backpack.set_solid(59, true))
	_submit(6)
	assert(hud.items[2] == "DONUT")
	for value in ["-0", "-1", "-00017", "-" + "8".repeat(100)]:
		_edit()
		var origin: Vector2 = meadow.actor.position
		var clock: Dictionary = meadow.world_clock.snapshot()
		assert(meadow.commit_target("BACKPACK", {"SLOT_CAPACITY":value}))
		assert(hud.items.is_empty())
		if value != "-0":
			var visit = meadow.vortex
			assert(visit != null and not meadow.can_pick_advanced())
			assert(visit.duration == 9.0)
			meadow.set_test_input(Vector2.RIGHT)
			for i in 145: await process_frame
			assert(visit.travel.x > 0 and not hud.visible)
			meadow.set_test_input(Vector2.ZERO)
			assert(meadow.world_clock.snapshot() == clock)
			var landing_frames := {}
			for i in 800:
				if meadow.vortex == null: break
				if visit.cutout.frame >= 3: landing_frames[visit.cutout.frame] = true
				await process_frame
			assert(landing_frames.keys() == [3,4,5])
		assert(meadow._bag_capacity == "0")
		assert(meadow.vortex == null and hud.visible and meadow.moon.visible)
		assert(meadow.actor.position.is_equal_approx(origin))
		_submit(6)
		assert(hud.items[2] == "DONUT" and meadow.entities.get_entity("DONUT") == original)
	print("MEADOWS BAG OK: hidden slots, zero, negatives, huge decimal, drag and restore")
	meadow.queue_free()
	await process_frame
	quit()
