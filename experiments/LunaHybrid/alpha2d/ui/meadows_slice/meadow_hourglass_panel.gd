extends PanelContainer
## Small artifact view. The controller applies each request and calls set_pace.
signal pace_requested(pace: String)
signal dismissed

const PIXEL = preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
const HOURGLASS = preload("res://alpha2d/assets/meadows_slice/ui/tools/showcase/hourglass.webp")
const MODES := ["SLOW", "NORMAL", "FAST"]
const CAPTIONS := ["Медленно", "Обычно", "Быстро"]

const FRAME := Color("#34274d")
const EDGE := Color("#a389ca")
const TEXT := Color("#f1e8fb")
const SAND := Color("#f2c77f")

var _buttons: Dictionary = {}
var _pace := "NORMAL"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(268, 0)
	add_theme_stylebox_override("panel", _plate(FRAME, EDGE, 10, 2, 10))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	add_child(stack)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 7)
	stack.add_child(header)
	var icon := TextureRect.new()
	icon.texture = HOURGLASS
	icon.custom_minimum_size = Vector2(31, 31)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(icon)
	var title := Label.new()
	title.text = "Песочные часы"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", PIXEL)
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", TEXT)
	header.add_child(title)
	var close := _button("×", 10)
	close.custom_minimum_size = Vector2(24, 23)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.tooltip_text = "Закрыть"
	close.pressed.connect(_dismiss)
	header.add_child(close)

	var selector := HBoxContainer.new()
	selector.add_theme_constant_override("separation", 4)
	stack.add_child(selector)
	var group := ButtonGroup.new()
	group.allow_unpress = false
	for i in MODES.size():
		var mode: String = MODES[i]
		var choice := _button(CAPTIONS[i], 10)
		choice.custom_minimum_size = Vector2(0, 29)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.toggle_mode = true
		choice.button_group = group
		choice.pressed.connect(_request.bind(mode))
		selector.add_child(choice)
		_buttons[mode] = choice
	set_pace(_pace)
	hide()


func present(pace: String, near: Vector2, screen: Vector2) -> void:
	set_pace(pace)
	show()
	reset_size()
	place_near(near, screen)


func set_pace(pace: String) -> void:
	if not MODES.has(pace):
		return
	_pace = pace
	for mode: String in _buttons:
		(_buttons[mode] as Button).set_pressed_no_signal(mode == _pace)


func place_near(near: Vector2, screen: Vector2) -> void:
	var panel_size := get_combined_minimum_size()
	if not near.is_finite():
		near = screen * .5
	position = Vector2(
		clampf(near.x + 30.0 - panel_size.x, 12.0, maxf(12.0, screen.x - panel_size.x - 12.0)),
		clampf(near.y - panel_size.y - 67.0, 12.0, maxf(12.0, screen.y - panel_size.y - 12.0))
	).round()


func _request(mode: String) -> void:
	# A rejected or delayed request must not leave the wrong button selected.
	set_pace(_pace)
	if mode != _pace:
		pace_requested.emit(mode)


func _dismiss() -> void:
	hide()
	dismissed.emit()


func _button(caption: String, font_size: int) -> Button:
	var button := Button.new()
	button.text = caption
	button.add_theme_font_override("font", PIXEL)
	button.add_theme_font_size_override("font_size", font_size)
	for key: String in ["font_color", "font_hover_color", "font_focus_color"]:
		button.add_theme_color_override(key, TEXT)
	for key: String in ["font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, SAND)
	button.add_theme_stylebox_override("normal", _plate(Color("#3d2e56"), Color("#675381"), 4, 1, 5))
	button.add_theme_stylebox_override("hover", _plate(Color("#523e6c"), EDGE, 4, 1, 5))
	button.add_theme_stylebox_override("pressed", _plate(Color("#60487b"), SAND, 4, 1, 5))
	button.add_theme_stylebox_override("hover_pressed", _plate(Color("#684f85"), SAND, 4, 1, 5))
	var focus := _plate(Color.TRANSPARENT, Color("#ead3f9"), 4, 1, 0)
	focus.draw_center = false
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		focus.set_expand_margin(side, 2)
	button.add_theme_stylebox_override("focus", focus)
	return button


static func _plate(fill: Color, rim: Color, corner: int, border: int, inset: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_corner_radius_all(corner)
	style.set_border_width_all(border)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, inset)
	return style
