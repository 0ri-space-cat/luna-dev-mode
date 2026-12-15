extends Control
## Caller supplies compatible parts, a live preview and valid action availability.
signal part_requested(slot: String, part_id: String)
signal color_requested(color_id: String)
signal pose_requested(pose_id: String)
signal module_requested(module_id: String)
signal committed
signal dismissed

const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const BOX := Vector2(758, 477)
const INK := Color("#4b3424")
const LEAF := Color("#647d3e")
const PARTS := {"skin":"Покров","body":"Тело","head":"Голова","ears":"Уши","paws":"Лапы","tail":"Хвост"}
const POSES := {"idle":"Покой","walk":"Шаг","run":"Бег","jump":"Прыжок","sleep":"Сон"}
var _title: Label
var _picture: TextureRect
var _parts := {}
var _swatches: HBoxContainer
var _poses: HBoxContainer
var _module_rows: VBoxContainer
var _drawer: Panel
var _drawer_button: Button
var _apply: Button


func _ready() -> void:
	size = BOX
	mouse_filter = Control.MOUSE_FILTER_STOP
	_title = _label("Мастерская",Rect2(24,16,600,27),16)
	_button("×", Rect2(696,13,35,30)).pressed.connect(func(): dismissed.emit())
	_label("Детали",Rect2(31,63,205,23),12)
	for key: String in PARTS:
		var y := 100.0 + _parts.size()*48.0
		_label(PARTS[key],Rect2(31,y,93,30),9)
		var drop := OptionButton.new()
		_skin_button(drop)
		drop.fit_to_longest_item = false
		drop.clip_text = true
		drop.get_popup().add_theme_font_override("font", PIXEL)
		drop.get_popup().add_theme_font_size_override("font_size", 9)
		add_child(drop)
		drop.position = Vector2(128,y)
		drop.size = Vector2(153,30)
		drop.item_selected.connect(func(index: int):
			part_requested.emit(key, str(drop.get_item_metadata(index))))
		_parts[key] = drop
	_label("Цвет",Rect2(31,394,61,24),9)
	_swatches = _row(Rect2(96,393,180,27))
	_picture = TextureRect.new()
	add_child(_picture)
	_picture.position = Vector2(380,100)
	_picture.size = Vector2(270,237)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poses = _row(Rect2(324,370,401,32))
	_poses.alignment = BoxContainer.ALIGNMENT_CENTER
	_drawer_button = _button("Способности",Rect2(316,424,166,33))
	_drawer_button.pressed.connect(func(): _toggle_drawer())
	_apply = _button("Сохранить",Rect2(565,424,165,33))
	_apply.pressed.connect(func(): committed.emit())
	_drawer = Panel.new()
	_drawer.position = Vector2(305,56)
	_drawer.size = Vector2(425,357)
	_drawer.add_theme_stylebox_override("panel",_style(Color("#fff6d8"),Color("#bd8845"),14))
	add_child(_drawer)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(16,54)
	scroll.size = Vector2(392,288)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_drawer.add_child(scroll)
	_module_rows = VBoxContainer.new()
	_module_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_module_rows)
	var header := _label("Общий банк",Rect2(21,13,340,26),13)
	header.reparent(_drawer,false)
	_drawer.hide()
	hide()


## Part rows: {id, label, available?}; colors: {id, color, label?}; modules: {id,label,available?}.
func present(pet_name: String, preview: Texture2D, banks: Dictionary = {}, selection: Dictionary = {},
		swatches: Array[Dictionary] = [], poses: Array[String] = [],
		modules: Array[Dictionary] = [], can_commit := false) -> void:
	if not is_node_ready():
		return
	_title.text = "Мастерская" if pet_name.is_empty() else pet_name + "  /  Мастерская"
	set_preview(preview)
	for slot: String in PARTS:
		var drop: OptionButton = _parts[slot]
		drop.clear()
		for value: Dictionary in banks.get(slot, []):
			var id := str(value.get("id",""))
			if id.is_empty():
				continue
			drop.add_item(str(value.get("label",id)))
			var n := drop.item_count-1
			drop.set_item_metadata(n,id)
			drop.set_item_disabled(n,not value.get("available",true))
			if id == selection.get(slot,""):
				drop.select(n)
		drop.disabled = drop.item_count == 0
		if drop.disabled:
			drop.add_item("—")
	_clear(_swatches)
	for entry: Dictionary in swatches:
		var id := str(entry.get("id",""))
		var tone: Variant = entry.get("color")
		if id.is_empty() or not tone is Color:
			continue
		var b := Button.new()
		b.custom_minimum_size = Vector2(24,24)
		b.tooltip_text = str(entry.get("label",""))
		b.add_theme_stylebox_override("normal",_style(tone,INK if id == selection.get("color") else Color("#bc8840"),8))
		b.add_theme_stylebox_override("hover",_style(tone.lightened(.18),INK,8))
		b.add_theme_stylebox_override("pressed",_style(tone.darkened(.1),INK,8))
		_swatches.add_child(b)
		b.pressed.connect(func(): color_requested.emit(id))
	_clear(_poses)
	for id: String in POSES:
		var b := Button.new()
		b.text = POSES[id]
		_skin_button(b)
		b.disabled = not poses.has(id)
		_poses.add_child(b)
		b.pressed.connect(func(): pose_requested.emit(id))
	_clear(_module_rows)
	for entry: Dictionary in modules:
		var id := str(entry.get("id",""))
		if id.is_empty():
			continue
		var b := Button.new()
		b.text = str(entry.get("label",id))
		b.custom_minimum_size.y = 31
		_skin_button(b)
		b.disabled = not entry.get("available",true)
		_module_rows.add_child(b)
		b.pressed.connect(func(): module_requested.emit(id))
	if _module_rows.get_child_count() == 0:
		var empty := Label.new()
		empty.text = "Банк пуст"
		empty.add_theme_font_override("font",PIXEL)
		empty.add_theme_font_size_override("font_size",10)
		empty.add_theme_color_override("font_color",LEAF)
		_module_rows.add_child(empty)
	_drawer.hide()
	_drawer_button.text = "Способности"
	_apply.disabled = not can_commit
	var viewport := get_viewport_rect().size
	scale = Vector2.ONE * minf(1.0, minf((viewport.x-20.0)/BOX.x,(viewport.y-20.0)/BOX.y))
	position = (viewport-BOX*scale)*.5
	show()


func set_preview(texture: Texture2D) -> void:
	if is_instance_valid(_picture):
		_picture.texture = texture


func _toggle_drawer() -> void:
	_drawer.visible = not _drawer.visible
	_drawer_button.text = "К облику" if _drawer.visible else "Способности"


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _row(area: Rect2) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	add_child(row)
	row.position = area.position
	row.size = area.size
	return row


func _label(words: String, area: Rect2, pts: int) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font",PIXEL)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",INK)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.position = area.position
	label.size = area.size
	return label


func _button(words: String, area: Rect2) -> Button:
	var button := Button.new()
	button.text = words
	_skin_button(button)
	add_child(button)
	button.position = area.position
	button.size = area.size
	return button


func _style(fill: Color, outline: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 9
	style.content_margin_right = 9
	return style


func _skin_button(button: Button) -> void:
	button.add_theme_font_override("font",PIXEL)
	button.add_theme_font_size_override("font_size",10)
	button.add_theme_color_override("font_color",INK)
	button.add_theme_color_override("font_hover_color",INK)
	button.add_theme_color_override("font_pressed_color",INK)
	button.add_theme_color_override("font_disabled_color",Color("#827254"))
	for state: String in ["normal","hover","pressed","disabled","focus"]:
		var tone: Color = {"normal":Color("#ffce64"),"hover":Color("#ffe6a1"),"pressed":Color("#efb04d"),"disabled":Color("#efdfae"),"focus":Color("#fff5d5")}[state]
		button.add_theme_stylebox_override(state,_style(tone,Color("#b58445"),8))


func _draw() -> void:
	draw_style_box(_style(Color("#8c672a87"),Color("#8c672a00"),19),Rect2(2,7,758,478))
	draw_style_box(_style(Color("#f8ce72"),Color("#7f552a"),18),Rect2(Vector2.ZERO,BOX))
	draw_style_box(_style(Color("#fff3c8"),Color("#c79d55"),12),Rect2(17,54,277,364))
	draw_style_box(_style(Color("#fcf6d8"),Color("#c79d55"),12),Rect2(306,54,425,359))
	draw_style_box(_style(Color("#e8efc7"),Color("#c4cfa4"),12),Rect2(321,68,395,291))
	draw_line(Vector2(351,333),Vector2(686,333),Color("#aeb781"),1.0,true)
