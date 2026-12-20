extends CenterContainer
## Holographic pages for known, summonable forms. The controller owns all game state.
signal dismissed
signal summon_requested(form_id: String, color_id: String, token_ids: Array[String], settings: Dictionary)

const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const Fauna = preload("res://scripts/meadows/meadow_fox_visual.gd")
const INK := Color("#163b5b")
const MIST := Color("#456780")
const OUTLINE := Color("#92c8e9")
const PAGE := Color("#eff8ff")
const SELECTED := Color("#c4e7fc")
const ACTION := Color("#18618b")
const LINE := Color("#3d95c9")
const SOFT_BLUE := Color("#dbeefa")

var _forms: Array[Dictionary] = []
var _bank: Array[Dictionary] = []
var _selected := {}
var _color := ""
var _tokens: Array[String] = []
var _enabled := false
var _filtered: Array[Dictionary] = []
var _deck: VBoxContainer
var _settings: HBoxContainer
var _footer: HBoxContainer
var _stack_art: Control
var _back: Button
var _heading_text: Label
var _open_card: Button
var _left: Button
var _right: Button
var _page_number: Label
var _configuring := false
var _crop_cache := {}
var _search: LineEdit
var _title: Label
var _group: Label
var _portrait: TextureRect
var _colors: GridContainer
var _color_heading: Label
var _abilities: GridContainer
var _bank_scroll: ScrollContainer
var _summon: Button
var _hint: Label
var _parameters: VBoxContainer
var _size_slider: HSlider
var _speed_slider: HSlider
var _bank_row: VBoxContainer
var _cover: PanelContainer
var _entrance: Tween


class HoloFrame extends PanelContainer:
	func _ready() -> void:
		resized.connect(queue_redraw)

	func _stepped(rect: Rect2, k: float) -> PackedVector2Array:
		var w := rect.size.x
		var h := rect.size.y
		var path := PackedVector2Array([
			Vector2(0,20),Vector2(4,20),Vector2(4,13),Vector2(11,13),
			Vector2(11,6),Vector2(20,6),Vector2(20,0),
		])
		var out := PackedVector2Array()
		for q in 4:
			for i in path.size():
				var p := path[i if q % 2 == 0 else path.size()-1-i]*k
				if q in [1,2]: p.x = w-p.x
				if q >= 2: p.y = h-p.y
				out.append(rect.position+p)
		return out

	func _stroke(points: PackedVector2Array, tint: Color, width: float) -> void:
		points = points.duplicate()
		points.append(points[0])
		draw_polyline(points,tint,width)

	func _draw() -> void:
		var r := Rect2(Vector2(1,1),size-Vector2(2,2))
		var outline := _stepped(r,1.0)
		draw_colored_polygon(_stepped(Rect2(r.position+Vector2(1,7),r.size),1.0),Color("#15375670"))
		draw_colored_polygon(outline,Color("#eaf6ff"))
		_stroke(outline,Color("#396e9a"),2)
		_stroke(_stepped(r.grow(-5),.85),Color("#99c9e6"),1)
		for y: float in [1.5,size.y-1.5]:
			var x := size.x*.5
			draw_line(Vector2(x-48,y),Vector2(x+48,y),Color("#51c4ef"),2)
			draw_line(Vector2(x-25,y),Vector2(x+25,y),Color("#d1fcff"),2)


class Hologram extends Control:
	var t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			t += dt
			queue_redraw()

	func _arc(at: Vector2, axis: Vector2, start: float, length: float, color: Color, width := 1.0) -> void:
		var points := PackedVector2Array()
		for i in 65:
			points.append(at+Vector2.from_angle(start+length*i/64.0)*axis)
		draw_polyline(points,color,width,true)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c := Vector2(w*.5,h*.79)
		var upper := Color("#c7e4f8")
		var lower := Color("#edfaff")
		draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(w,0),size,Vector2(0,h)]),
			PackedColorArray([upper,upper,lower,lower]))
		_arc(c,Vector2(w*.29,17),0.0,TAU,Color(.25,.68,.9,.80+.18*cos(t*1.7)),1.6)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cover := HoloFrame.new()
	_cover = cover
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.custom_minimum_size = Vector2(830,524)
	var binding := _plate(Color.TRANSPARENT,Color.TRANSPARENT,0,0,22,17)
	cover.add_theme_stylebox_override("panel",binding)
	add_child(cover)
	cover.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",12)
	cover.add_child(stack)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",10)
	stack.add_child(header)
	_back = _button("‹  Каталог",10)
	_back.custom_minimum_size = Vector2(115,32)
	_back.pressed.connect(return_to_deck)
	header.add_child(_back)
	_heading_text = _label("Каталог Ори",22)
	_heading_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_heading_text)
	var close := _button("×",12)
	close.custom_minimum_size = Vector2(36,32)
	close.tooltip_text = "Закрыть"
	close.pressed.connect(func(): hide(); dismissed.emit())
	header.add_child(close)
	var header_rule := ColorRect.new()
	header_rule.color = OUTLINE
	header_rule.custom_minimum_size.y = 1
	header_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(header_rule)

	_deck = VBoxContainer.new()
	_deck.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_deck.add_theme_constant_override("separation",10)
	stack.add_child(_deck)

	var search_row := HBoxContainer.new()
	_deck.add_child(search_row)
	_search = LineEdit.new()
	_search.placeholder_text = "Поиск"
	_search.add_theme_font_size_override("font_size",13)
	_search.custom_minimum_size = Vector2(212,32)
	_search.add_theme_color_override("font_color",INK)
	_search.add_theme_color_override("font_placeholder_color",MIST)
	_search.add_theme_stylebox_override("normal",_plate(Color("#e6f4ff"),OUTLINE,4,1,10,5))
	_search.text_changed.connect(func(_value: String): _populate_index())
	search_row.add_child(_search)

	_stack_art = Control.new()
	_stack_art.custom_minimum_size = Vector2(0,311)
	_stack_art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_deck.add_child(_stack_art)
	_stack_art.resized.connect(_draw_deck)

	var turn := HBoxContainer.new()
	turn.alignment = BoxContainer.ALIGNMENT_CENTER
	turn.add_theme_constant_override("separation",13)
	_deck.add_child(turn)
	_left = _button("‹",15)
	_left.custom_minimum_size = Vector2(36,34)
	_left.pressed.connect(_step.bind(-1))
	turn.add_child(_left)
	_page_number = _label("",10,MIST)
	_page_number.custom_minimum_size.x = 53
	_page_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn.add_child(_page_number)
	_right = _button("›",15)
	_right.custom_minimum_size = Vector2(36,34)
	_right.pressed.connect(_step.bind(1))
	turn.add_child(_right)
	_open_card = _button("Открыть",10,true)
	_open_card.custom_minimum_size = Vector2(124,34)
	_open_card.pressed.connect(open_record)
	turn.add_child(_open_card)

	_settings = HBoxContainer.new()
	_settings.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings.add_theme_constant_override("separation",12)
	stack.add_child(_settings)

	var specimen := _page(_settings,405,true)
	var specimen_header := HBoxContainer.new()
	specimen.add_child(specimen_header)
	_title = _label("",15)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	specimen_header.add_child(_title)
	_group = _label("",10,MIST)
	specimen_header.add_child(_group)
	var chamber := PanelContainer.new()
	chamber.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chamber.custom_minimum_size.y = 232
	chamber.add_theme_stylebox_override("panel",_plate(Color("#d5edff"),Color("#8fbde0"),3,1,4,4))
	specimen.add_child(chamber)
	chamber.add_child(Hologram.new())
	_portrait = _image(null,Vector2(218,173))
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chamber.add_child(_portrait)
	var options := _page(_settings,332,false)
	options.add_theme_constant_override("separation",10)
	_color_heading = _label("Цвет",13)
	options.add_child(_color_heading)
	_colors = GridContainer.new()
	_colors.columns = 6
	_colors.add_theme_constant_override("h_separation",7)
	_colors.add_theme_constant_override("v_separation",6)
	options.add_child(_colors)
	_parameters = VBoxContainer.new()
	_parameters.add_theme_constant_override("separation",8)
	options.add_child(_parameters)
	_size_slider = _parameter("Размер",.5,2.0)
	_size_slider.value_changed.connect(_preview_size)
	_portrait.resized.connect(func(): _preview_size(_size_slider.value))
	_speed_slider = _parameter("Скорость",0.0,5.0)
	_bank_row = VBoxContainer.new()
	_bank_row.add_theme_constant_override("separation",7)
	options.add_child(_bank_row)
	_bank_row.add_child(_label("Банк свойств",12))
	var bank_scroll := ScrollContainer.new()
	_bank_scroll = bank_scroll
	bank_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bank_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bank_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bank_scroll.custom_minimum_size.y = 74
	_bank_row.add_child(bank_scroll)
	_abilities = GridContainer.new()
	_abilities.columns = 2
	_abilities.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_abilities.add_theme_constant_override("h_separation",7)
	_abilities.add_theme_constant_override("v_separation",6)
	bank_scroll.add_child(_abilities)

	var footer := HBoxContainer.new()
	_footer = footer
	footer.alignment = BoxContainer.ALIGNMENT_END
	stack.add_child(footer)
	_hint = _label("",10,MIST)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_hint)
	_summon = _button("Призвать",10,true)
	_summon.custom_minimum_size = Vector2(152,36)
	_summon.pressed.connect(_emit_summon)
	footer.add_child(_summon)
	return_to_deck()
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
	return_to_deck()
	_populate_index()
	show()
	if _entrance != null: _entrance.kill()
	_cover.modulate.a = 0.0
	_entrance = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_entrance.tween_property(_cover,"modulate:a",1.0,.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func set_hint(words: String) -> void:
	_hint.text = words


func _populate_index() -> void:
	_filtered.clear()
	var query := _search.text.strip_edges().to_lower()
	var keep := false
	for entry: Dictionary in _forms:
		var label := str(entry.get("label",""))
		var group := str(entry.get("group",""))
		if query.is_empty() or label.to_lower().contains(query) or group.to_lower().contains(query):
			_filtered.append(entry)
			keep = keep or _selected.get("id","") == entry.get("id","")
	if not keep:
		_select(_filtered[0] if not _filtered.is_empty() else {})
	else:
		_draw_deck()


func _select(entry: Dictionary) -> void:
	_selected = entry
	_color = ""
	_tokens.clear()
	_draw_deck()
	_refresh_options()


func _step(by: int) -> void:
	if _filtered.size() <= 1:
		return
	var index := _filtered.find(_selected)
	_select(_filtered[posmod(index+by,_filtered.size())])


func open_record() -> bool:
	if not visible or _selected.is_empty() or _configuring:
		return false
	_configuring = true
	_deck.hide()
	_settings.show()
	_footer.show()
	_back.show()
	_heading_text.text = "Настройки формы"
	_back.grab_focus()
	return true


func return_to_deck() -> bool:
	var changed := _configuring
	_configuring = false
	_deck.show()
	_settings.hide()
	_footer.hide()
	_back.hide()
	_heading_text.text = "Каталог Ори"
	if changed and _open_card.is_visible_in_tree() and not _open_card.disabled:
		_open_card.grab_focus()
	return changed


func _portrait_crop(texture: Texture2D) -> Texture2D:
	if texture == null or texture is AtlasTexture:
		return texture
	if not _crop_cache.has(texture):
		var pixels := texture.get_image()
		if pixels == null or not pixels.get_used_rect().has_area():
			return texture
		var crop := AtlasTexture.new()
		crop.atlas = texture
		crop.region = Rect2(pixels.get_used_rect())
		crop.filter_clip = true
		_crop_cache[texture] = crop
	return _crop_cache[texture]


func _deck_description(form: Dictionary) -> String:
	match str(form.get("id","")):
		"fox": return "Луговая лиса с большими ушами и пушистым хвостом."
		"turtle": return "Невысокая черепашья форма с округлым силуэтом."
		"cat": return "Компактная кошачья форма с круглыми лапками."
	return str(form.get("description",""))


func _deck_put(parent: Control,child: Control,bounds: Rect2) -> void:
	parent.add_child(child)
	child.position = bounds.position
	child.size = bounds.size
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _deck_card(form: Dictionary, position_: Vector2, rear: bool) -> void:
	var card := Panel.new()
	card.add_theme_stylebox_override("panel",_plate(Color("#deeffa") if rear else PAGE,OUTLINE if rear else LINE,7,1 if rear else 2,0,0))
	_deck_put(_stack_art,card,Rect2(position_,Vector2(322,292)))
	if rear:
		card.pivot_offset = Vector2(161,146)
		card.rotation_degrees = -7.0 if position_.x < _stack_art.size.x*.5-161.0 else 7.0
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_select(form))
	else:
		var sheen := Panel.new()
		sheen.add_theme_stylebox_override("panel",_plate(Color("#dfF0fc"),Color("#c1def2"),5,1,0,0))
		_deck_put(card,sheen,Rect2(11,11,300,178))
	var neighbor_left := position_.x < _stack_art.size.x*.5-161.0
	var art_width := 133 if rear else 184
	var art_x := (18 if neighbor_left else 171) if rear else 69
	var art := _image(_portrait_crop(form.get("portrait") as Texture2D),Vector2.ZERO)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_deck_put(card,art,Rect2(art_x,22,art_width,150 if rear else 158))
	var title := _label(str(form.get("label","")),17 if not rear else 14)
	_deck_put(card,title,Rect2(10 if neighbor_left else 166,194,143,29) if rear else Rect2(15,194,292,29))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not rear:
		var copy := _label(_deck_description(form),14,MIST)
		copy.remove_theme_font_override("font")
		copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		copy.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		copy.add_theme_constant_override("line_spacing",-3)
		_deck_put(card,copy,Rect2(23,229,276,42))
		copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		copy.set_deferred("size",Vector2(276,42))
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				open_record())


func _draw_deck() -> void:
	if _open_card == null:
		return
	_clear(_stack_art)
	var index := _filtered.find(_selected)
	_open_card.disabled = index < 0
	_left.disabled = _filtered.size() <= 1
	_right.disabled = _left.disabled
	_page_number.text = "%d / %d" % [index+1,_filtered.size()] if index >= 0 else ""
	if index < 0:
		var empty := _label("Нет изученных форм" if _search.text.is_empty() else "Ничего не найдено",13,MIST)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_deck_put(_stack_art,empty,Rect2(Vector2.ZERO,_stack_art.size))
		return
	var origin := (_stack_art.size-Vector2(322,292))*.5
	if _filtered.size() > 1:
		_deck_card(_filtered[posmod(index-1,_filtered.size())],origin+Vector2(-173,0),true)
	if _filtered.size() > 2:
		_deck_card(_filtered[posmod(index+1,_filtered.size())],origin+Vector2(173,0),true)
	_deck_card(_selected,origin,false)


func _refresh_options() -> void:
	_title.text = str(_selected.get("label",""))
	_group.text = ""
	_portrait.texture = _selected.get("portrait") as Texture2D
	_portrait.material = null
	set_hint("")
	_clear(_colors)
	_clear(_abilities)
	_bank_row.visible = not _selected.is_empty() and int(_selected.get("slots",0)) > 0
	_parameters.visible = not _selected.is_empty()
	_size_slider.value = float(_selected.get("default_size",1.0))
	_speed_slider.value = float(_selected.get("default_speed",2.0))
	if _selected.is_empty():
		_summon.disabled = true
		return
	var colors: Array = _selected.get("colors",[])
	_color_heading.visible = not colors.is_empty()
	_colors.visible = not colors.is_empty()
	if not colors.is_empty():
		var group := ButtonGroup.new()
		for value: Dictionary in colors:
			var id := str(value.get("id",""))
			if id.is_empty():
				continue
			var button := _button("",9)
			button.custom_minimum_size = Vector2(38,28)
			var chip := Panel.new()
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			chip.offset_left = 6; chip.offset_top = 6; chip.offset_right = -6; chip.offset_bottom = -6
			var tint: Color = value.get("tint",ACTION)
			chip.add_theme_stylebox_override("panel",_plate(tint,tint.darkened(.19),4,1,0,0))
			button.add_child(chip)
			button.add_theme_stylebox_override("pressed",_plate(Color("#a8dafa"),ACTION,6,2,7,3))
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
			var token := _button(str(item.get("label","")),12)
			token.remove_theme_font_override("font")
			token.add_theme_stylebox_override("pressed",_plate(SELECTED,LINE,4,2,9,4))
			token.icon = item.get("icon") as Texture2D
			token.add_theme_constant_override("icon_max_width",23)
			token.custom_minimum_size.y = 32
			token.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	if _configuring and not _selected.is_empty() and not _summon.disabled:
		summon_requested.emit(_selected["id"],_color,_tokens.duplicate(),{
			"size":_size_slider.value, "speed":_speed_slider.value})


func _parameter(caption: String, low: float, high: float) -> HSlider:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel",_plate(SOFT_BLUE,OUTLINE,4,1,7,3))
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
	slider.add_theme_stylebox_override("slider",_plate(Color("#b7d5ea"),Color("#b7d5ea"),3,0,2,2))
	slider.add_theme_stylebox_override("grabber_area",_plate(Color("#74b7e5"),Color("#74b7e5"),3,0,2,2))
	slider.add_theme_stylebox_override("grabber_area_highlight",_plate(Color("#438fc3"),Color("#438fc3"),3,0,2,2))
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
	page.add_theme_stylebox_override("panel",_plate(PAGE,OUTLINE,4,1,12,10))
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
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font",PIXEL)
	button.add_theme_font_size_override("font_size",pts)
	for state: String in ["normal","hover","pressed","disabled","focus"]:
		var fill := PAGE if state == "normal" else SELECTED
		var edge := OUTLINE
		if primary and state != "disabled":
			fill = ACTION if state == "normal" else Color("#267ca8")
			edge = Color("#62badf")
		if state == "disabled":
			fill = Color("#e0eef8")
		if state == "focus":
			fill = Color.TRANSPARENT
			edge = LINE
		button.add_theme_stylebox_override(state,_plate(fill,edge,4,1,9,4))
		button.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color",Color.WHITE if primary else INK)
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
