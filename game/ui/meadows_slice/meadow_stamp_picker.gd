extends CenterContainer
## Bank selection only. This view cannot grant, clone or extend an ability.
signal template_requested(token_id: String)
signal dismissed
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const ART = preload("res://assets/meadows_slice/ui/tools/showcase/stamp.webp")
const ICE := Color("#e8fafa")
const EDGE := Color("#76c9ca")
const INK := Color("#234c58")

var _choices: OptionButton
var _select: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(298,0)
	var panel := StyleBoxFlat.new()
	panel.bg_color = ICE
	panel.border_color = EDGE
	panel.set_corner_radius_all(11)
	panel.set_border_width_all(2)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		panel.set_content_margin(side,10)
	frame.add_theme_stylebox_override("panel",panel)
	add_child(frame)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",9)
	frame.add_child(stack)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",8)
	stack.add_child(header)
	var icon := TextureRect.new()
	icon.texture = ART
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(34,34)
	header.add_child(icon)
	var title := Label.new()
	title.text = "Штамп реальности"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font",PIXEL)
	title.add_theme_font_size_override("font_size",11)
	title.add_theme_color_override("font_color",INK)
	header.add_child(title)
	var close := _button("×")
	close.custom_minimum_size.x = 30
	close.pressed.connect(func(): dismissed.emit())
	header.add_child(close)
	_choices = OptionButton.new()
	_skin(_choices)
	_choices.get_popup().add_theme_font_override("font",PIXEL)
	_choices.get_popup().add_theme_font_size_override("font_size",9)
	_choices.item_selected.connect(_picked)
	stack.add_child(_choices)
	_select = _button("Выбрать")
	_select.pressed.connect(func():
		if not _select.disabled:
			template_requested.emit(str(_choices.get_selected_metadata())))
	stack.add_child(_select)
	hide()


func present(tokens: Array[Dictionary], current := "") -> void:
	_choices.clear()
	var first := -1
	for token in tokens:
		if not token.has("id"): continue
		var idx := _choices.item_count
		_choices.add_item(str(token.get("label","—")))
		_choices.set_item_metadata(idx,token.id)
		var available := bool(token.get("available",true))
		_choices.set_item_disabled(idx,not available)
		if available and (first < 0 or token.id == current):
			first = idx
	_choices.disabled = first < 0
	if _choices.item_count == 0:
		_choices.add_item("Банк пуст")
	_choices.select(maxi(0,first))
	_select.disabled = first < 0
	show()


func _picked(index: int) -> void:
	_select.disabled = _choices.is_item_disabled(index)


func _button(title: String) -> Button:
	var b := Button.new()
	b.text = title
	_skin(b)
	return b


func _skin(button: Button) -> void:
	button.custom_minimum_size.y = 31
	button.add_theme_font_override("font",PIXEL)
	button.add_theme_font_size_override("font_size",9)
	button.add_theme_color_override("font_color",INK)
	button.add_theme_color_override("font_hover_color",INK)
	button.add_theme_color_override("font_pressed_color",INK)
	button.add_theme_color_override("font_disabled_color",Color("#789291"))
	for state in ["normal","pressed","hover","disabled","focus"]:
		var shape := StyleBoxFlat.new()
		shape.bg_color = Color("#d5eeee") if state in ["normal","disabled"] else Color("#ade6e1")
		shape.border_color = EDGE
		shape.set_border_width_all(1)
		shape.set_corner_radius_all(6)
		shape.content_margin_left = 8.0
		shape.content_margin_right = 8.0
		button.add_theme_stylebox_override(state,shape)
