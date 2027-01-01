extends PanelContainer
## The wand's ordinary loadout view, separate from the world-parameter editor.
signal spell_selected(slot: int)
signal dismissed

const PIXEL = preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
var _slots := VBoxContainer.new()


func _ready() -> void:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#49316b")
	plate.border_color = Color("#dfb4ff")
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(12)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		plate.set_content_margin(side, 14)
	add_theme_stylebox_override("panel", plate)
	custom_minimum_size.x = 244
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 9)
	add_child(col)
	var title := HBoxContainer.new()
	col.add_child(title)
	var nameplate := Label.new()
	nameplate.text = "Палочка Луны"
	nameplate.add_theme_font_override("font", PIXEL)
	nameplate.add_theme_font_size_override("font_size", 12)
	nameplate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(nameplate)
	var close := Button.new()
	close.text = "×"
	close.tooltip_text = "Закрыть"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): dismissed.emit())
	title.add_child(close)
	col.add_child(_slots)
	hide()


func present(magic, near: Vector2, screen: Vector2) -> void:
	for node in _slots.get_children():
		_slots.remove_child(node)
		node.queue_free()
	for slot in magic.slots.size():
		var spell: int = magic.slots[slot]
		if spell < 0:
			continue
		var button := Button.new()
		button.text = "%d   %s" % [slot + 1, magic.catalogue()[spell]["name"]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.button_pressed = spell == magic.selected
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(spell_selected.emit.bind(slot))
		_slots.add_child(button)
	show()
	reset_size()
	place_near(near, screen)


func place_near(near: Vector2, screen: Vector2) -> void:
	var panel_size := get_combined_minimum_size()
	position = Vector2(
		clampf(near.x - panel_size.x, 12.0, maxf(12.0, screen.x - panel_size.x - 12.0)),
		clampf(near.y - panel_size.y - 78.0, 12.0, maxf(12.0, screen.y - panel_size.y - 12.0))
	)
