extends CenterContainer
## Presentation only. The caller resolves the recipe and authorizes filling.
signal recipe_changed(elements: Array[String])
signal brew_requested(elements: Array[String])
signal dismissed

const FONT = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const ART = preload("res://assets/meadows_slice/ui/tools/showcase/mia-lab.webp")
const INK := Color("#163456")
const ICE := Color("#eef8ff")
const BLUE := Color("#3d75b6")
const RIM := Color("#7ba9d5")
var _picks: Array[String] = []
var _elements := {}
var _choices: GridContainer
var _slots: HBoxContainer
var _result: Label
var _flask: TextureRect
var _brew: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(560,0)
	frame.add_theme_stylebox_override("panel",_skin(ICE,RIM,13))
	add_child(frame)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",10)
	frame.add_child(stack)
	var bar := HBoxContainer.new()
	stack.add_child(bar)
	var crest := _art(ART,Vector2(42,36))
	bar.add_child(crest)
	var title := _label("Лаборатория Мии",15)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	var cross := _button("×")
	cross.custom_minimum_size.x = 34
	cross.pressed.connect(func(): dismissed.emit())
	bar.add_child(cross)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation",12)
	stack.add_child(split)
	var ingredients := VBoxContainer.new()
	ingredients.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(ingredients)
	ingredients.add_child(_label("Состав",10))
	_slots = HBoxContainer.new()
	ingredients.add_child(_slots)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 185
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ingredients.add_child(scroll)
	_choices = GridContainer.new()
	_choices.columns = 3
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_choices)
	var plate := PanelContainer.new()
	plate.custom_minimum_size.x = 163
	plate.add_theme_stylebox_override("panel",_skin(Color("#d8eafd"),RIM,10))
	split.add_child(plate)
	var preview := VBoxContainer.new()
	plate.add_child(preview)
	preview.add_child(_label("Результат",10))
	_flask = _art(null,Vector2(100,91))
	preview.add_child(_flask)
	_result = _label("",10)
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result.custom_minimum_size.y = 54
	preview.add_child(_result)
	_brew = _button("Приготовить",true)
	preview.add_child(_brew)
	_brew.pressed.connect(func():
		if not _brew.disabled: brew_requested.emit(_picks.duplicate()))
	hide()

## Entries: {id, label, icon?, available?}. No recipe knowledge lives in this panel.
func present(elements: Array[Dictionary], selected: Array[String] = []) -> void:
	_elements.clear()
	_picks.clear()
	for entry: Dictionary in elements:
		var id := str(entry.get("id",""))
		if not id.is_empty() and not _elements.has(id): _elements[id] = entry
	for id: String in selected:
		if _picks.size() < 3 and _elements.has(id) and not _picks.has(id): _picks.append(id)
	_rebuild()
	show()
	recipe_changed.emit(_picks.duplicate())

## Display only what the recipe resolver allows the player to know.
func set_result(label: String, portrait: Texture2D = null, can_brew := false) -> void:
	_result.text = label
	_flask.texture = portrait
	_brew.disabled = not can_brew or _picks.is_empty()

func _change(id: String) -> void:
	if _picks.has(id):
		_picks.erase(id)
	elif _picks.size() < 3 and _elements[id].get("available",true):
		_picks.append(id)
	else:
		return
	_rebuild()
	recipe_changed.emit(_picks.duplicate())

func _rebuild() -> void:
	for holder: Control in [_slots,_choices]:
		for child: Node in holder.get_children():
			holder.remove_child(child)
			child.queue_free()
	for i: int in 3:
		var id := _picks[i] if i < _picks.size() else ""
		var cell := _button("·" if id.is_empty() else str(_elements[id].get("label",id))+" ×")
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.disabled = id.is_empty()
		cell.pressed.connect(_change.bind(id))
		_slots.add_child(cell)
	for id: String in _elements:
		var entry: Dictionary = _elements[id]
		var choice := _button(str(entry.get("label",id)),_picks.has(id))
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.icon = entry.get("icon")
		choice.add_theme_constant_override("icon_max_width",15)
		choice.disabled = not _picks.has(id) and (not entry.get("available",true) or _picks.size() >= 3)
		choice.pressed.connect(_change.bind(id))
		_choices.add_child(choice)
	set_result("")

func _label(words: String, pts: int) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font",FONT)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",INK)
	return label

func _art(texture: Texture2D, edge: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.custom_minimum_size = edge
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

func _button(words: String, primary := false) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 31
	button.add_theme_font_override("font",FONT)
	button.add_theme_font_size_override("font_size",9)
	button.add_theme_color_override("font_color",Color.WHITE if primary else INK)
	button.add_theme_stylebox_override("normal",_skin(BLUE if primary else Color("#f7fcff"),RIM,6))
	button.add_theme_stylebox_override("hover",_skin(Color("#6799ca") if primary else Color("#c1ddfa"),BLUE,6))
	button.add_theme_stylebox_override("disabled",_skin(Color("#e1ebf5"),Color("#abc3dd"),6))
	return button

func _skin(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	for side: int in 4: box.set_content_margin(side,8)
	return box
