extends CenterContainer
## Holographic pages for known, summonable forms. The controller owns all game state.
signal dismissed
signal summon_requested(form_id: String, color_id: String, token_ids: Array[String], settings: Dictionary)

const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const Specimen = preload("res://ui/meadows_slice/meadow_specimen_display.gd")
const FOX_IDLE_SHADER = preload("res://assets/meadows_slice/characters/fox/scanner_idle.gdshader")
const Fauna = preload("res://scripts/meadows/meadow_fox_visual.gd")
const INK := Color("#163b5b")
const MIST := Color("#456780")
const OUTLINE := Color("#92c8e9")
const PAGE := Color("#eff8ff")
const SELECTED := Color("#c4e7fc")
const ACTION := Color("#18618b")
const LINE := Color("#3d95c9")
const SOFT_BLUE := Color("#dbeefa")
const CARD_SIZE := Vector2(286,316)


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
var _cards := {}
var _deck_motion: Tween
var _empty_deck: Label
var _configuring := false
var _crop_cache := {}
var _search: LineEdit
var _title: Label
var _group: Label
var _portrait: TextureRect
var _stage: Panel
var _fox_elapsed := 0.0
var _palette: HSlider
var _color_reset: Button
var _colors_header: HBoxContainer
var _empty_bank: Label
var _abilities: GridContainer
var _bank_scroll: ScrollContainer
var _summon: Button
var _hint: Label
var _parameters: HBoxContainer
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


class PropertyCard extends Button:
	var property_title: String
	var description: String

	func _make_custom_tooltip(_for_text: String) -> Object:
		var panel := PanelContainer.new()
		var surface := StyleBoxFlat.new()
		surface.bg_color = PAGE
		surface.border_color = OUTLINE
		surface.set_border_width_all(1)
		surface.set_corner_radius_all(5)
		surface.shadow_color = Color("#163b5b30")
		surface.shadow_size = 3
		surface.shadow_offset = Vector2(0,2)
		for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
			surface.set_content_margin(side,10.0 if side in [SIDE_LEFT,SIDE_RIGHT] else 7.0)
		panel.add_theme_stylebox_override("panel",surface)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation",4)
		panel.add_child(column)
		var heading := Label.new()
		heading.text = property_title
		heading.add_theme_font_override("font",PIXEL)
		heading.add_theme_font_size_override("font_size",10)
		heading.add_theme_color_override("font_color",INK)
		column.add_child(heading)
		var body := Label.new()
		body.text = description
		body.custom_minimum_size.x = 205
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size",13)
		body.add_theme_color_override("font_color",MIST)
		column.add_child(body)
		return panel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = Theme.new()
	theme.set_stylebox("panel","TooltipPanel",StyleBoxEmpty.new())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cover := HoloFrame.new()
	_cover = cover
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.custom_minimum_size = Vector2(858,584)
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
	_stack_art.custom_minimum_size = Vector2(0,348)
	_stack_art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_deck.add_child(_stack_art)
	_stack_art.resized.connect(_draw_deck)

	var turn := HBoxContainer.new()
	turn.alignment = BoxContainer.ALIGNMENT_CENTER
	turn.add_theme_constant_override("separation",13)
	_deck.add_child(turn)
	_open_card = _button("Выбрать",11,true)
	_open_card.custom_minimum_size = Vector2(154,38)
	_open_card.pressed.connect(open_record)
	turn.add_child(_open_card)

	_settings = HBoxContainer.new()
	_settings.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings.add_theme_constant_override("separation",12)
	stack.add_child(_settings)

	var specimen := _page(_settings,402,true)
	specimen.add_theme_constant_override("separation",7)
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	specimen.add_child(center)
	_stage = Specimen.chamber()
	_stage.clip_contents = true
	center.add_child(_stage)
	_portrait = _image(null,Vector2.ZERO)
	_portrait.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_stage.add_child(_portrait)
	_title = Specimen.nameplate(_stage)

	_parameters = HBoxContainer.new()
	_parameters.add_theme_constant_override("separation",8)
	specimen.add_child(_parameters)
	_size_slider = _parameter("Размер",.5,2.0)
	_size_slider.value_changed.connect(func(_value: float): _layout_portrait())
	_speed_slider = _parameter("Скорость",0.0,5.0)

	_colors_header = HBoxContainer.new()
	specimen.add_child(_colors_header)
	var color_title := _label("Цвет",9)
	color_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_colors_header.add_child(color_title)
	_group = _label("",10,MIST)
	_colors_header.add_child(_group)
	_color_reset = _button("Исходный цвет",8)
	_color_reset.toggle_mode = true
	_color_reset.pressed.connect(_select_color.bind(0))
	_colors_header.add_child(_color_reset)
	_palette = HSlider.new()
	_palette.custom_minimum_size.y = 26
	_palette.step = 1
	_palette.tooltip_text = "Цвет"
	_palette.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["grabber_area","grabber_area_highlight"]:
		_palette.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var grip := GradientTexture2D.new()
	grip.width = 26
	grip.height = 26
	grip.fill = GradientTexture2D.FILL_RADIAL
	grip.fill_from = Vector2(.5,.5)
	grip.fill_to = Vector2(1,.5)
	var stops := Gradient.new()
	stops.offsets = PackedFloat32Array([0.0,.49,.6,.73,.83,.95,1.0])
	stops.colors = PackedColorArray([PAGE,PAGE,INK,INK,PAGE,PAGE,Color.TRANSPARENT])
	grip.gradient = stops
	_palette.add_theme_icon_override("grabber",grip)
	_palette.add_theme_icon_override("grabber_highlight",grip)
	_palette.value_changed.connect(func(value: float): _select_color(int(value)))
	specimen.add_child(_palette)

	_bank_row = _page(_settings,395,false)
	_bank_row.add_theme_constant_override("separation",8)
	_bank_row.add_child(_label("Банк свойств",14))
	_bank_scroll = ScrollContainer.new()
	_bank_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bank_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bank_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_bank_row.add_child(_bank_scroll)
	_abilities = GridContainer.new()
	_abilities.columns = 6
	_abilities.add_theme_constant_override("h_separation",7)
	_abilities.add_theme_constant_override("v_separation",7)
	_bank_scroll.add_child(_abilities)
	_empty_bank = _label("Банк пуст",12,MIST)
	_bank_row.add_child(_empty_bank)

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
## Bank: {id, label, description?, icon?, available?, forms?}; id is the real unique token, not ability type.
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
	_clear(_stack_art)
	_cards.clear()
	_empty_deck = null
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
	var animate := not _selected.is_empty() and _selected != entry and is_visible_in_tree()
	_selected = entry
	_color = ""
	_tokens.clear()
	_draw_deck(animate)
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


func _deck_card(form: Dictionary) -> Panel:
	var card := Panel.new()
	_deck_put(_stack_art,card,Rect2(Vector2.ZERO,CARD_SIZE))
	card.pivot_offset = CARD_SIZE*.5
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if form == _selected:
				open_record()
			else:
				_select(form)
			card.accept_event())
	var sheen := Panel.new()
	sheen.add_theme_stylebox_override("panel",_plate(Color("#dceefd"),Color("#c1def2"),5,1,0,0))
	_deck_put(card,sheen,Rect2(11,11,264,181))
	var art := _image(_portrait_crop(form.get("portrait") as Texture2D),Vector2.ZERO)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_deck_put(card,art,Rect2(54,22,178,158))
	var title := _label(str(form.get("label","")),16)
	_deck_put(card,title,Rect2(10,202,266,31))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var copy := _label(_deck_description(form),14,MIST)
	copy.remove_theme_font_override("font")
	copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	copy.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	copy.add_theme_constant_override("line_spacing",-3)
	_deck_put(card,copy,Rect2(19,241,248,53))
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.set_deferred("size",Vector2(248,53))
	return card


func _draw_deck(animate := false) -> void:
	if _open_card == null:
		return
	if _deck_motion != null:
		_deck_motion.kill()
	var index := _filtered.find(_selected)
	_open_card.disabled = index < 0
	if not is_instance_valid(_empty_deck):
		_empty_deck = _label("",13,MIST)
		_empty_deck.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_deck_put(_stack_art,_empty_deck,Rect2(Vector2.ZERO,_stack_art.size))
	_empty_deck.visible = index < 0
	_empty_deck.size = _stack_art.size
	_empty_deck.text = "Нет изученных форм" if _search.text.is_empty() else "Ничего не найдено"
	var order: Array[Dictionary] = []
	for card: Panel in _cards.values():
		card.hide()
	if index < 0:
		return
	var count := _filtered.size()
	for i in count:
		var step := i-index
		if step > count/2.0: step -= count
		if step < -count/2.0: step += count
		if absi(step) <= 2:
			order.append({"step":step,"form":_filtered[i]})
	order.sort_custom(func(a: Dictionary,b: Dictionary): return absi(a.step) > absi(b.step))
	_deck_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT) if animate else null
	var origin := (_stack_art.size-CARD_SIZE)*.5
	for item: Dictionary in order:
		var step: int = item.step
		var form: Dictionary = item.form
		var id: String = form.id
		var existing: bool = _cards.has(id)
		var card: Panel = _cards[id] if existing else _deck_card(form)
		_cards[id] = card
		card.show()
		_stack_art.move_child(card,-1)
		var level := absi(step)
		var slide := 0.0 if step == 0 else signf(float(step))*(159.0+111.0*(level-1))
		var at := origin+Vector2(slide,level*9.0)
		var k := Vector2.ONE*(1.0-.12*level)
		var angle := step*5.0
		var shade := Color("#ffffff") if level == 0 else Color("#dcf0fd")
		card.add_theme_stylebox_override("panel",_plate(PAGE if level == 0 else SOFT_BLUE,LINE if level == 0 else OUTLINE,7,2 if level == 0 else 1,0,0))
		if _deck_motion != null and existing:
			_deck_motion.tween_property(card,"position",at,.28)
			_deck_motion.tween_property(card,"scale",k,.28)
			_deck_motion.tween_property(card,"rotation_degrees",angle,.28)
			_deck_motion.tween_property(card,"modulate",shade,.28)
		else:
			card.position = at
			card.scale = k
			card.rotation_degrees = angle
			card.modulate = shade


func _refresh_options() -> void:
	_fox_elapsed = 0.0
	_title.text = str(_selected.get("label",""))
	_group.text = ""
	_portrait.texture = _selected.get("portrait") as Texture2D
	_portrait.material = null
	set_hint("")
	_clear(_abilities)
	_parameters.visible = not _selected.is_empty()
	_size_slider.value = float(_selected.get("default_size",1.0))
	_speed_slider.value = float(_selected.get("default_speed",2.0))
	var colors: Array = _selected.get("colors",[])
	_palette.visible = colors.size() > 1
	_colors_header.visible = _palette.visible
	if _palette.visible:
		_refresh_palette(colors)
	_select_color(0)
	var maximum := clampi(int(_selected.get("slots",1)),0,4)
	var seen := {}
	var selected_types := {}
	if maximum > 0:
		for item: Dictionary in _bank:
			var id := str(item.get("id",""))
			var compatible: Array = item.get("forms",[])
			if id.is_empty() or seen.has(id) or (not compatible.is_empty() and not compatible.has(_selected.get("id",""))):
				continue
			seen[id] = true
			var title := str(item.get("label",""))
			var ability := str(item.get("ability_id",id))
			var token := PropertyCard.new()
			_style_button(token,10)
			token.property_title = title
			token.description = str(item.get("description",""))
			token.custom_minimum_size = Vector2(54,54)
			token.tooltip_text = title
			token.toggle_mode = true
			token.disabled = not bool(item.get("available",false))
			token.add_theme_stylebox_override("pressed",_plate(SELECTED,LINE,4,2,0,0))
			token.add_theme_stylebox_override("hover_pressed",_plate(SELECTED,LINE,4,2,0,0))
			var illustration := _image(item.get("icon") as Texture2D,Vector2.ZERO)
			_deck_put(token,illustration,Rect2(5,5,44,44))
			token.toggled.connect(func(on: bool):
				if on and (_tokens.size() >= maximum or selected_types.has(ability)):
					token.set_pressed_no_signal(false)
				elif on:
					_tokens.append(id)
					selected_types[ability] = id
				else:
					_tokens.erase(id)
					if selected_types.get(ability) == id: selected_types.erase(ability))
			_abilities.add_child(token)
	_empty_bank.visible = seen.is_empty()
	_bank_scroll.visible = not seen.is_empty()
	_summon.disabled = not _enabled or not _selected.get("available",false)


func _refresh_palette(colors: Array) -> void:
	var ramp := Gradient.new()
	var offsets := PackedFloat32Array()
	var shades := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i)/(colors.size()-1))
		shades.append(Color(colors[i].get("tint",PAGE)))
	ramp.offsets = offsets
	ramp.colors = shades
	var art := GradientTexture2D.new()
	art.width = 512
	art.height = 18
	art.gradient = ramp
	var bar := StyleBoxTexture.new()
	bar.texture = art
	bar.set_content_margin(SIDE_TOP,9.0)
	bar.set_content_margin(SIDE_BOTTOM,9.0)
	_palette.add_theme_stylebox_override("slider",bar)
	_palette.max_value = colors.size()-1


func _select_color(index: int) -> void:
	var colors: Array = _selected.get("colors",[])
	var value: Dictionary = colors[index] if index >= 0 and index < colors.size() else {}
	_color = str(value.get("id",""))
	var variant := value.get("portrait") as Texture2D
	_portrait.texture = variant if variant != null else _selected.get("portrait") as Texture2D
	_apply_coat_preview(value)
	_layout_portrait()
	_group.text = str(value.get("label","")) if index > 0 else ""
	_palette.set_value_no_signal(index)
	_color_reset.set_pressed_no_signal(index == 0)
	_sync_fox_idle()
	set_hint("")


func _layout_portrait() -> void:
	var art := _portrait.texture if is_instance_valid(_portrait) else null
	if art == null or not is_instance_valid(_size_slider) or _stage.size.y < 1.0:
		return
	var crop := _portrait_crop(art) as AtlasTexture
	var used := crop.region if crop != null else Rect2(Vector2.ZERO,art.get_size())
	var base := Specimen.ART_BOX
	var natural := minf(base.size.x/used.size.x,base.size.y/used.size.y)
	var pin := Fauna.STANDING_CONTACT if _selected.get("id") == "fox" else Vector2(.5,.985)
	var support := base.get_center()+(pin-Vector2(.5,.5))*used.size*natural
	var ratio := pow(_size_slider.value/float(_selected.get("default_size",1.0)),.45)
	var fit := minf(natural*ratio,minf((support.y-5.0)/(used.size.y*pin.y),(_stage.size.x-18.0)/used.size.x))
	_portrait.size = art.get_size()*fit
	# Keep full texture UVs for coat masks while anchoring the visible sprite to the platform.
	_portrait.position = support-(used.position+used.size*pin)*fit


func _process(delta: float) -> void:
	if not _configuring or not is_visible_in_tree() or _portrait.texture != Fauna.IDLE_CEL:
		return
	_fox_elapsed += delta
	_sync_fox_idle()


func _sync_fox_idle() -> void:
	if _portrait.texture != Fauna.IDLE_CEL or _portrait.material == null:
		return
	_portrait.material.set_shader_parameter("tail_phase",_fox_elapsed*Fauna.IDLE_TAIL_SPEED)
	_portrait.material.set_shader_parameter("eyelid",Fauna.idle_eyelid(_fox_elapsed))


func _apply_coat_preview(value: Dictionary) -> void:
	var mask := _selected.get("coat_mask") as Texture2D
	var swatches: Array = value.get("swatches",[])
	var fox := _portrait.texture == Fauna.IDLE_CEL
	var tinted := mask != null and not swatches.is_empty()
	_portrait.material = null
	if not fox and not tinted:
		return
	var coat := ShaderMaterial.new()
	coat.shader = FOX_IDLE_SHADER if fox else Fauna.FAUNA_COAT
	if fox:
		coat.set_shader_parameter("lids_cel",Fauna.BLINK_CEL)
		coat.set_shader_parameter("tail_amount",Fauna.IDLE_TAIL_AMOUNT)
	if tinted:
		coat.set_shader_parameter("coat_enabled",true)
		coat.set_shader_parameter("coat_mask",mask)
		coat.set_shader_parameter("coat_mask_has_trim",swatches.size() == 9)
		coat.set_shader_parameter("cream_cooling",float(value.get("cooling",0.0)))
		for i: int in swatches.size():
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
	_style_button(button,pts,primary)
	return button


func _style_button(button: Button, pts: int, primary := false) -> void:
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
