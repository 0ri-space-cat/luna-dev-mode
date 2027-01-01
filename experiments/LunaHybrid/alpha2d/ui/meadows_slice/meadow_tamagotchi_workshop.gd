extends Control
## Caller supplies compatible parts, a live preview and valid action availability.
signal part_requested(slot: String, part_id: String)
signal color_requested(color_id: String)
signal pose_requested(pose_id: String)
signal module_requested(module_id: String)
signal committed
signal dismissed

const Warm = preload("res://alpha2d/ui/meadows_slice/meadow_tamagotchi_theme.gd")
const PIXEL = Warm.PIXEL
const BOX := Vector2(876, 477)
const INK := Warm.INK
const PARTS := {"skin":"Покров","body":"Тело","head":"Голова","ears":"Уши","paws":"Лапы","tail":"Хвост"}
const POSES := {"idle":"Покой","walk":"Шаг","run":"Бег","jump":"Прыжок","sleep":"Сон"}
var _title: Label
var _picture: TextureRect
var _parts := {}
var _active_slot := "body"
var _source_banks := {}
var _selection := {}
var _cards: GridContainer
var _card_title: Label
var _no_options: Label
var _pose_selection := ""
var _color_label: Label
var _swatches: HBoxContainer
var _poses: HBoxContainer
var _module_rows: VBoxContainer
var _drawer: Panel
var _drawer_button: Button
var _apply: Button


func _ready() -> void:
	size = BOX
	mouse_filter = Control.MOUSE_FILTER_STOP
	_title = _label("Мастерская",Rect2(24,14,720,30),19)
	_button("×", Rect2(816,13,35,30)).pressed.connect(func(): dismissed.emit())
	for key: String in PARTS:
		var y := 72.0 + _parts.size()*48.0
		var tab := _button(PARTS[key],Rect2(27,y,151,35))
		tab.toggle_mode = true
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.add_theme_constant_override("h_separation",10)
		var glyph := SlotGlyph.new()
		glyph.slot = key
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.add_child(glyph)
		glyph.position = Vector2(115,6)
		glyph.size = Vector2(23,23)
		tab.pressed.connect(func():
			_active_slot = key
			_show_parts())
		_parts[key] = tab
	_color_label = _label("Цвет",Rect2(31,395,61,24),9)
	_swatches = _row(Rect2(96,393,173,27))
	_card_title = _label("",Rect2(637,66,201,23),12)
	_no_options = _label("Нет доступных деталей",Rect2(633,177,213,50),9)
	_no_options.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var part_list := ScrollContainer.new()
	part_list.position = Vector2(633,102)
	part_list.size = Vector2(213,259)
	part_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(part_list)
	_cards = GridContainer.new()
	_cards.columns = 2
	_cards.add_theme_constant_override("h_separation",8)
	_cards.add_theme_constant_override("v_separation",8)
	part_list.add_child(_cards)
	_picture = TextureRect.new()
	add_child(_picture)
	_picture.position = Vector2(265,81)
	_picture.size = Vector2(276,234)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poses = _row(Rect2(204,387,398,32))
	_poses.alignment = BoxContainer.ALIGNMENT_CENTER
	_drawer_button = _button("Способности",Rect2(618,380,215,34))
	_drawer_button.pressed.connect(func(): _toggle_drawer())
	_apply = _button("Сохранить",Rect2(681,428,165,33))
	Warm.button(_apply,true)
	_apply.pressed.connect(func(): committed.emit())
	_drawer = Panel.new()
	_drawer.position = Vector2(624,56)
	_drawer.size = Vector2(229,316)
	_drawer.add_theme_stylebox_override("panel",Warm.plate(Warm.VANILLA,Warm.EDGE,8))
	add_child(_drawer)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(16,54)
	scroll.size = Vector2(197,245)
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
	_title.text = "Мастерская" if pet_name.is_empty() else "Мастерская / " + pet_name
	set_preview(preview)
	_source_banks = banks
	_selection = selection
	_show_parts()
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
	_color_label.visible = _swatches.get_child_count() > 0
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
		empty.add_theme_color_override("font_color",Warm.MUTED)
		_module_rows.add_child(empty)
	_drawer.hide()
	_drawer_button.text = "Способности"
	_apply.disabled = not can_commit
	var viewport := get_viewport_rect().size
	scale = Vector2.ONE * minf(1.0, minf((viewport.x-20.0)/BOX.x,(viewport.y-20.0)/BOX.y))
	position = (viewport-BOX*scale)*.5
	show()


func _show_parts() -> void:
	for key: String in _parts:
		_parts[key].set_pressed_no_signal(key == _active_slot)
	_card_title.text = PARTS[_active_slot]
	_clear(_cards)
	for entry: Dictionary in _source_banks.get(_active_slot, []):
		var id := str(entry.get("id",""))
		if id.is_empty():
			continue
		var card := Button.new()
		card.text = str(entry.get("label",id))
		card.custom_minimum_size = Vector2(96,82)
		card.clip_text = true
		card.toggle_mode = true
		card.set_pressed_no_signal(_selection.get(_active_slot,"") == id)
		card.disabled = not entry.get("available",true)
		var art := entry.get("art",entry.get("icon")) as Texture2D
		if art != null:
			card.icon = art
			card.expand_icon = true
			card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			card.add_theme_constant_override("icon_max_width",42)
		_skin_button(card)
		_cards.add_child(card)
		card.pressed.connect(func(): part_requested.emit(_active_slot,id))
	_no_options.visible = _cards.get_child_count() == 0


func set_preview(texture: Texture2D) -> void:
	if is_instance_valid(_picture):
		if texture == null or texture is AtlasTexture:
			_picture.texture = texture
			return
		var pixels := texture.get_image()
		if pixels == null or not pixels.get_used_rect().has_area():
			_picture.texture = texture
			return
		var crop := AtlasTexture.new()
		crop.atlas = texture
		crop.region = Rect2(pixels.get_used_rect())
		crop.filter_clip = true
		_picture.texture = crop
		_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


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
	Warm.button(button,false,10)


func _draw() -> void:
	Warm.frame(self,BOX)
	draw_line(Vector2(23,50),Vector2(851,50),Warm.LINE,1)
	draw_style_box(Warm.plate(Color("#f8e9c6"),Warm.LINE,8),Rect2(17,56,170,323))
	draw_style_box(Warm.plate(Color("#fff0c1"),Warm.LINE,9),Rect2(195,56,414,318))
	draw_style_box(Warm.plate(Warm.VANILLA,Warm.LINE,8),Rect2(618,56,238,318))
	draw_set_transform(Vector2(402,312),0.0,Vector2(1,.17))
	draw_circle(Vector2.ZERO,94,Color("#d49c5445"),true,-1,true)
	draw_set_transform(Vector2.ZERO)


class SlotGlyph extends Control:
	var slot := ""
	func _draw() -> void:
		var c := Color("#9b6336")
		match slot:
			"skin": draw_polyline(PackedVector2Array([Vector2(4,17),Vector2(7,8),Vector2(11,11),Vector2(14,5),Vector2(18,9)]),c,2,true)
			"body":
				draw_arc(Vector2(12,13),7,0,TAU,24,c,2,true)
				draw_line(Vector2(12,18),Vector2(12,6),c,1,true)
			"head":
				draw_arc(Vector2(12,12),7,0,TAU,24,c,2,true)
				draw_circle(Vector2(10,11),1,c)
				draw_circle(Vector2(14,11),1,c)
			"ears": draw_polyline(PackedVector2Array([Vector2(5,18),Vector2(5,5),Vector2(11,11),Vector2(18,5),Vector2(18,18)]),c,2,true)
			"paws":
				draw_circle(Vector2(12,15),4,c)
				for x in [7,12,17]: draw_circle(Vector2(x,8),2,c)
			"tail": draw_arc(Vector2(10,11),7,-1.7,1.9,24,c,2,true)
