extends CenterContainer
## Holographic pages for known, summonable forms. The controller owns all game state.
signal dismissed
signal summon_requested(form_id: String, color_id: String, token_ids: Array[String], settings: Dictionary)

const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const Fauna = preload("res://scripts/meadows/meadow_fox_visual.gd")
const INK := Color("#163d49")
const MIST := Color("#51717e")
const OUTLINE := Color("#74cdd0")
const ICE := Color("#edfaff")
const PAGE := Color("#f8feff")
const SELECTED := Color("#c1eee9")
const ACTION := Color("#187c86")

var _forms: Array[Dictionary] = []
var _bank: Array[Dictionary] = []
var _selected := {}
var _color := ""
var _tokens: Array[String] = []
var _enabled := false
var _filtered_list: VBoxContainer
var _search: LineEdit
var _title: Label
var _group: Label
var _portrait: TextureRect
var _colors: HBoxContainer
var _abilities: HBoxContainer
var _bank_scroll: ScrollContainer
var _summon: Button
var _hint: Label
var _parameters: HBoxContainer
var _size_slider: HSlider
var _speed_slider: HSlider
var _bank_row: HBoxContainer
var _cover: PanelContainer
var _entrance: Tween


class Hologram extends Control:
	var t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			t = fposmod(t+dt,4.0)
			queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x*.5,size.y*.82)
		# Glass field behind the portrait; no overlay on the critter or its colors.
		for i: int in 24:
			var pct := float(i)/23.0
			var top := 5.0 + pct*(size.y-10.0)
			draw_rect(Rect2(5,top,size.x-10,(size.y-10)/23.0+1),
				Color("#c7eef6").lerp(Color("#eafbfa"),pct))
		for y: float in [0.0,12.0,27.0]:
			draw_line(Vector2(24,c.y+y),Vector2(size.x-24,c.y+y),Color("#77c8ce34"),1,true)
		for i: int in range(-5,6):
			draw_line(Vector2(c.x+i*16,c.y-14),Vector2(c.x+i*30,c.y+31),Color("#77c8ce34"),1,true)
		for edge: Vector2 in [Vector2(70,13),Vector2(105,23)]:
			var points := PackedVector2Array()
			for i: int in 65:
				points.append(c+Vector2.from_angle(i*TAU/64)*edge)
			draw_polyline(points,Color("#4acac68f"),1.2,true)
		var scan := lerpf(14,c.y,t/4.0)
		draw_line(Vector2(15,scan),Vector2(size.x-15,scan),Color("#52b7c153"),1,true)
		for side: int in [-1,1]:
			var x := size.x*.5 + side*(size.x*.5-13)
			for edge: int in [-1,1]:
				var y := size.y*.5 + edge*(size.y*.5-13)
				draw_polyline(PackedVector2Array([Vector2(x-side*12,y),Vector2(x,y),Vector2(x,y-edge*12)]),
					Color("#5cb6b5"),1.5,true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cover := PanelContainer.new()
	_cover = cover
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.custom_minimum_size = Vector2(676,436)
	var binding := _plate(ICE,OUTLINE,14,2,14,11)
	binding.shadow_color = Color("#183c5670")
	binding.shadow_size = 8
	binding.shadow_offset = Vector2(0,4)
	cover.add_theme_stylebox_override("panel",binding)
	add_child(cover)
	cover.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",10)
	cover.add_child(stack)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",10)
	stack.add_child(header)
	var name := _label("Каталог Ори",16)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name)
	var close := _button("×",12)
	close.custom_minimum_size = Vector2(33,28)
	close.tooltip_text = "Закрыть"
	close.pressed.connect(func(): hide(); dismissed.emit())
	header.add_child(close)

	var book := HBoxContainer.new()
	book.size_flags_vertical = Control.SIZE_EXPAND_FILL
	book.add_theme_constant_override("separation",8)
	stack.add_child(book)

	var index := _page(book,244,false)
	_search = LineEdit.new()
	_search.placeholder_text = "Поиск"
	_search.add_theme_font_override("font",PIXEL)
	_search.add_theme_font_size_override("font_size",9)
	_search.add_theme_color_override("font_color",INK)
	_search.add_theme_color_override("font_placeholder_color",MIST)
	_search.add_theme_stylebox_override("normal",_plate(Color("#e4f4f9"),OUTLINE,6,1,7,5))
	_search.text_changed.connect(func(_value: String): _populate_index())
	index.add_child(_search)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	index.add_child(scroll)
	_filtered_list = VBoxContainer.new()
	_filtered_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filtered_list.add_theme_constant_override("separation",4)
	scroll.add_child(_filtered_list)

	var spine := ColorRect.new()
	spine.color = Color("#84ced2")
	spine.custom_minimum_size.x = 2
	spine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book.add_child(spine)

	var specimen := _page(book,320,true)
	var specimen_header := HBoxContainer.new()
	specimen.add_child(specimen_header)
	_title = _label("",13)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	specimen_header.add_child(_title)
	_group = _label("",8,MIST)
	specimen_header.add_child(_group)
	var chamber := PanelContainer.new()
	chamber.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chamber.custom_minimum_size.y = 176
	chamber.add_theme_stylebox_override("panel",_plate(Color("#dff6f7"),Color("#acdfe1"),9,1,7,7))
	specimen.add_child(chamber)
	chamber.add_child(Hologram.new())
	_portrait = _image(null,Vector2(164,139))
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chamber.add_child(_portrait)
	_colors = HBoxContainer.new()
	_colors.add_theme_constant_override("separation",5)
	specimen.add_child(_colors)
	_parameters = HBoxContainer.new()
	_parameters.add_theme_constant_override("separation",7)
	specimen.add_child(_parameters)
	_size_slider = _parameter("Размер",.5,2.0)
	_size_slider.value_changed.connect(_preview_size)
	_portrait.resized.connect(func(): _preview_size(_size_slider.value))
	_speed_slider = _parameter("Скорость",0.0,5.0)
	_bank_row = HBoxContainer.new()
	_bank_row.add_theme_constant_override("separation",8)
	specimen.add_child(_bank_row)
	var bank_label := _label("Свойства",8,MIST)
	bank_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bank_row.add_child(bank_label)
	var bank_scroll := ScrollContainer.new()
	_bank_scroll = bank_scroll
	bank_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bank_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bank_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bank_scroll.custom_minimum_size.y = 31
	_bank_row.add_child(bank_scroll)
	_abilities = HBoxContainer.new()
	_abilities.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_abilities.add_theme_constant_override("separation",5)
	bank_scroll.add_child(_abilities)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	stack.add_child(footer)
	_hint = _label("",9,MIST)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_hint)
	_summon = _button("Призвать",10,true)
	_summon.custom_minimum_size = Vector2(126,32)
	_summon.pressed.connect(_emit_summon)
	footer.add_child(_summon)
	hide()


## Forms: {id, label, group?, portrait?, studied, boss?, available?, colors?, slots?, default_size?, default_speed?}.
## Colors: {id, label, tint?, portrait?}; use authored texture variants for exact preview.
## Bank: {id, label, icon?, available?, forms?}; id is the real unique token, not ability type.
func present(forms: Array, bank: Array, summon_allowed: bool) -> void:
	if not is_node_ready():
		return
	_forms.clear()
	var known := {}
	for entry: Variant in forms:
		if not entry is Dictionary:
			continue
		var form: Dictionary = entry
		var id := str(form.get("id",""))
		if id.is_empty() or known.has(id) or not form.get("studied",false) or form.get("boss",false):
			continue
		known[id] = true
		_forms.append(form.duplicate(true))
	_bank.assign(bank.filter(func(item): return item is Dictionary).duplicate(true))
	_enabled = summon_allowed
	_selected = {}
	_color = ""
	_tokens.clear()
	_search.set_block_signals(true)
	_search.clear()
	_search.set_block_signals(false)
	_populate_index()
	show()
	if _entrance != null: _entrance.kill()
	_cover.modulate.a = 0.0
	_entrance = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_entrance.tween_property(_cover,"modulate:a",1.0,.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func set_hint(words: String) -> void:
	_hint.text = words


func _populate_index() -> void:
	_clear(_filtered_list)
	var query := _search.text.strip_edges().to_lower()
	var grouped := {}
	for entry: Dictionary in _forms:
		var label := str(entry.get("label",""))
		var group := str(entry.get("group",""))
		if query.is_empty() or label.to_lower().contains(query) or group.to_lower().contains(query):
			if not grouped.has(group): grouped[group] = []
			grouped[group].append(entry)
	var keep := false
	var first := {}
	for group: String in grouped:
		if not group.is_empty():
			_filtered_list.add_child(_label(group,8,MIST))
		for entry: Dictionary in grouped[group]:
			if first.is_empty(): first = entry
			if _selected.get("id","") == entry["id"]: keep = true
			var row := _button(str(entry.get("label",entry["id"])),9)
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.custom_minimum_size.y = 38
			row.icon = entry.get("icon") as Texture2D
			row.add_theme_constant_override("icon_max_width",27)
			row.add_theme_constant_override("h_separation",7)
			row.pressed.connect(_select.bind(entry))
			row.set_meta("form_id",entry["id"])
			_filtered_list.add_child(row)
	if not keep:
		_select(first)
	else:
		_refresh_index()
	if grouped.is_empty():
		_filtered_list.add_child(_label("Нет изученных форм" if query.is_empty() else "Ничего не найдено",8,MIST))


func _select(entry: Dictionary) -> void:
	_selected = entry
	_color = ""
	_tokens.clear()
	_refresh_index()
	_refresh_options()


func _refresh_index() -> void:
	for child in _filtered_list.get_children():
		if child is Button:
			child.add_theme_stylebox_override("normal",_plate(SELECTED if child.get_meta("form_id") == _selected.get("id","") else PAGE,OUTLINE,6,1,8,2))


func _refresh_options() -> void:
	_title.text = str(_selected.get("label",""))
	_group.text = ""
	_portrait.texture = _selected.get("portrait") as Texture2D
	_portrait.material = null
	set_hint("")
	_clear(_colors)
	_clear(_abilities)
	_bank_row.visible = not _selected.is_empty()
	_parameters.visible = not _selected.is_empty()
	_size_slider.value = float(_selected.get("default_size",1.0))
	_speed_slider.value = float(_selected.get("default_speed",2.0))
	if _selected.is_empty():
		_summon.disabled = true
		return
	var colors: Array = _selected.get("colors",[])
	if not colors.is_empty():
		_colors.add_child(_label("Цвет",8,MIST))
		var group := ButtonGroup.new()
		for value: Dictionary in colors:
			var id := str(value.get("id",""))
			if id.is_empty():
				continue
			var button := _button("",9)
			button.custom_minimum_size = Vector2(28,27)
			var chip := Panel.new()
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			chip.offset_left = 6; chip.offset_top = 6; chip.offset_right = -6; chip.offset_bottom = -6
			var tint: Color = value.get("tint",ACTION)
			chip.add_theme_stylebox_override("panel",_plate(tint,tint.darkened(.19),4,1,0,0))
			button.add_child(chip)
			button.add_theme_stylebox_override("pressed",_plate(Color("#9dded6"),ACTION,6,2,7,3))
			button.toggle_mode = true
			button.button_group = group
			button.set_pressed_no_signal(id == "original")
			button.tooltip_text = str(value.get("label",""))
			button.pressed.connect(func():
				_color = id
				var variant := value.get("portrait") as Texture2D
				_portrait.texture = variant if variant != null else _selected.get("portrait") as Texture2D
				_apply_coat_preview(value)
				_group.text = str(value.get("label",""))
				set_hint(""))
			_colors.add_child(button)
	var maximum := clampi(int(_selected.get("slots",1)),0,4)
	var seen := {}
	if maximum > 0:
		for item: Dictionary in _bank:
			var id := str(item.get("id",""))
			var compatible: Array = item.get("forms",[])
			if id.is_empty() or seen.has(id) or not item.get("available",false) or (not compatible.is_empty() and not compatible.has(_selected["id"])):
				continue
			seen[id] = true
			var token := _button(str(item.get("label","")),8)
			token.icon = item.get("icon") as Texture2D
			token.add_theme_constant_override("icon_max_width",15)
			token.toggle_mode = true
			token.toggled.connect(func(on: bool):
				if on and _tokens.size() >= maximum:
					token.set_pressed_no_signal(false)
				elif on:
					_tokens.append(id)
				else:
					_tokens.erase(id))
			_abilities.add_child(token)
	if _abilities.get_child_count() == 0:
		var empty := _label("Банк пуст",8,MIST)
		empty.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_abilities.add_child(empty)
	_summon.disabled = not _enabled or not _selected.get("available",false)


func _preview_size(value: float) -> void:
	# Leave room for the largest silhouette without moving its contact off the hologram.
	var fit := lerpf(.68,1.12, inverse_lerp(.5,2.0,value))
	_portrait.pivot_offset = _portrait.size*Vector2(.5,.91)
	_portrait.scale = Vector2.ONE*fit


func _apply_coat_preview(value: Dictionary) -> void:
	_portrait.material = null
	var mask := _selected.get("coat_mask") as Texture2D
	var swatches: Array = value.get("swatches",[])
	if mask == null or swatches.is_empty():
		return
	var coat := ShaderMaterial.new()
	coat.shader = Fauna.FAUNA_COAT
	coat.set_shader_parameter("coat_enabled",true)
	coat.set_shader_parameter("coat_mask",mask)
	coat.set_shader_parameter("coat_mask_has_trim",swatches.size() == 9)
	coat.set_shader_parameter("cream_cooling",float(value.get("cooling",0.0)))
	for i in swatches.size():
		coat.set_shader_parameter(Fauna.COAT_SLOTS[i],Color(swatches[i]))
	_portrait.material = coat


func _emit_summon() -> void:
	if not _selected.is_empty() and not _summon.disabled:
		summon_requested.emit(_selected["id"],_color,_tokens.duplicate(),{
			"size":_size_slider.value, "speed":_speed_slider.value})


func _parameter(caption: String, low: float, high: float) -> HSlider:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel",_plate(Color("#e8f7f9"),Color("#acdfe1"),7,1,7,3))
	_parameters.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",2)
	card.add_child(column)
	var row := HBoxContainer.new()
	column.add_child(row)
	var title := _label(caption,9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var number := _label("",9,ACTION)
	row.add_child(number)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = .1
	slider.custom_minimum_size.y = 18
	slider.tooltip_text = caption
	slider.add_theme_stylebox_override("slider",_plate(Color("#c5e1e6"),Color("#c5e1e6"),3,0,2,2))
	slider.add_theme_stylebox_override("grabber_area",_plate(Color("#78c8cf"),Color("#78c8cf"),3,0,2,2))
	slider.add_theme_stylebox_override("grabber_area_highlight",_plate(Color("#49a6ae"),Color("#49a6ae"),3,0,2,2))
	var dot := GradientTexture2D.new()
	dot.width = 12
	dot.height = 12
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(.5,.5)
	dot.fill_to = Vector2(1,.5)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0,.62,.75,.91,1.0])
	ramp.colors = PackedColorArray([PAGE,PAGE,ACTION,ACTION,Color.TRANSPARENT])
	dot.gradient = ramp
	slider.add_theme_icon_override("grabber",dot)
	slider.add_theme_icon_override("grabber_highlight",dot)
	slider.value_changed.connect(func(value: float):
		number.text = "%.1f" % value
		set_hint(""))
	number.text = "%.1f" % slider.value
	column.add_child(slider)
	return slider


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _page(parent: HBoxContainer, width: float, expand: bool) -> VBoxContainer:
	var page := PanelContainer.new()
	page.custom_minimum_size.x = width
	if expand: page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_stylebox_override("panel",_plate(PAGE,OUTLINE,10,1,9,8))
	parent.add_child(page)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",6)
	page.add_child(column)
	return column


func _label(words: String, pts: int, color: Color = INK) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font",PIXEL)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _image(art: Texture2D, extent: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = art
	rect.custom_minimum_size = extent
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _button(words: String, pts: int, primary := false) -> Button:
	var button := Button.new()
	button.text = words
	button.add_theme_font_override("font",PIXEL)
	button.add_theme_font_size_override("font_size",pts)
	for state: String in ["normal","hover","pressed","disabled","focus"]:
		var fill := ACTION if primary and state == "normal" else (PAGE if state == "normal" else SELECTED)
		button.add_theme_stylebox_override(state,_plate(fill,OUTLINE,6,1,7,3))
		button.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color",Color.WHITE if primary and state == "normal" else INK)
	button.add_theme_color_override("font_disabled_color",MIST)
	return button


func _plate(fill: Color, edge: Color, corner: int, border: int, h: float, v: float) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = fill
	skin.border_color = edge
	skin.set_corner_radius_all(corner)
	skin.set_border_width_all(border)
	skin.content_margin_left = h
	skin.content_margin_right = h
	skin.content_margin_top = v
	skin.content_margin_bottom = v
	return skin
