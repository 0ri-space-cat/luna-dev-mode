extends Control
## The two Remote windows share an input shield, editor styling and a single controller.
signal canceled
signal appearance_applied(hue: float, body_size: float)
signal spawn_selected(id: String)
const Hue = preload("res://scripts/meadows/remote_fox_palette.gd")
const Visual = preload("res://scripts/meadows/meadow_fox_visual.gd")
const COAT = preload("res://assets/meadows_slice/characters/fauna_coat.gdshader")
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const MIN_SIZE := .5
const MAX_SIZE := 1.6
const TABS := ["Еда", "Мелочи", "Растения"]

var hue_slider: HSlider
var size_slider: HSlider
var submit: Button
var item_list: ScrollContainer
var category_buttons: Array[Button] = []
var status: Label
var _panel: PanelContainer
var _sheet: CenterContainer
var _preview: TextureRect
var _sample := ShaderMaterial.new()
var _hue_label: Label
var _size_label: Label
var _baseline_hue := -1.0
var _draft_hue := -1.0
var _baseline_size := 1.0
var _entries: Array[Dictionary] = []
var _chosen := ""
var _category := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color("#21153375")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet = CenterContainer.new()
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func _skin(color: Color, rim: Color, radius: int = 8, line: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = rim
	s.set_border_width_all(line)
	s.set_corner_radius_all(radius)
	return s

func _label(words: String, pixels: int = 15, accent := false) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override(&"font_size",pixels)
	l.add_theme_color_override(&"font_color",Color("#f8eafa") if not accent else Color("#e6bcdf"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _button(words: String, primary := false) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size = Vector2(26,35)
	b.add_theme_font_size_override(&"font_size",15)
	b.add_theme_stylebox_override(&"normal",_skin(Color("#a45c90") if primary else Color("#35234f"),Color("#e6a3d8") if primary else Color("#9467a8")))
	b.add_theme_stylebox_override(&"hover",_skin(Color("#a978ad"),Color("#f2bedf")))
	b.add_theme_stylebox_override(&"pressed",_skin(Color("#88537e"),Color("#f2bedf"),8,2))
	b.add_theme_stylebox_override(&"disabled",_skin(Color("#38284f"),Color("#684b80")))
	return b

func place_beside(point: Vector2) -> void:
	var visible_width := get_viewport_rect().size.x
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if point.x + 82 + 375 <= visible_width:
		_sheet.offset_left = point.x + 82
		_sheet.offset_right = _sheet.offset_left + 375 - visible_width
	elif point.x - 82 - 375 >= 0:
		_sheet.offset_left = point.x - 82 - 375
		_sheet.offset_right = point.x - 82 - visible_width


func _layout(title: String, width: float) -> VBoxContainer:
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if is_instance_valid(_panel):
		_sheet.remove_child(_panel)
		_panel.queue_free()
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = minf(width,get_viewport_rect().size.x-32)
	var style := _skin(Color("#4b346c"),Color("#dfa0ec"),11,2)
	style.shadow_color = Color("#251637b0")
	style.shadow_size = 8
	style.shadow_offset = Vector2(0,4)
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel",style)
	_sheet.add_child(_panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override(&"separation",10)
	_panel.add_child(root)
	var top := HBoxContainer.new()
	root.add_child(top)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	var badge := _label("ПУЛЬТ",10,true)
	badge.add_theme_font_override(&"font",PIXEL)
	heading.add_child(badge)
	var name_label := _label(title.to_upper(),15)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.add_theme_font_override(&"font",PIXEL)
	heading.add_child(name_label)
	var close := _button("")
	close.custom_minimum_size = Vector2(30,30)
	close.tooltip_text = "Закрыть"
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(close)
	var cross := Control.new()
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close.add_child(cross)
	cross.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cross.draw.connect(func() -> void:
		var middle := cross.size * .5
		cross.draw_line(middle-Vector2(4,4),middle+Vector2(4,4),Color("#ffeafa"),2,true)
		cross.draw_line(middle-Vector2(4,-4),middle+Vector2(4,-4),Color("#ffeafa"),2,true))
	close.pressed.connect(func() -> void: canceled.emit())
	root.add_child(HSeparator.new())
	show()
	return root

func open_editor(title: String, art: Texture2D, mask: Texture2D, baseline_hue: float, baseline_size: float) -> void:
	var box := _layout(title,375)
	_baseline_hue = baseline_hue
	_baseline_size = baseline_size
	_draft_hue = baseline_hue
	var preview_bg := PanelContainer.new()
	preview_bg.add_theme_stylebox_override(&"panel", _skin(Color("#33224c"),Color("#88629f"),10))
	box.add_child(preview_bg)
	var center := CenterContainer.new()
	center.custom_minimum_size.y = minf(164, maxf(76,get_viewport_rect().size.y-280))
	preview_bg.add_child(center)
	_preview = TextureRect.new()
	_preview.texture = art
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sample = ShaderMaterial.new()
	_sample.shader = COAT
	_sample.set_shader_parameter(&"coat_mask",mask)
	_sample.set_shader_parameter(&"coat_mask_has_trim",false)
	_preview.material = _sample
	center.add_child(_preview)
	_hue_label = _row(box,"Цвет")
	hue_slider = _slider(box,true)
	hue_slider.set_value_no_signal(clampf(baseline_hue,0,1))
	_size_label = _row(box,"Размер")
	size_slider = _slider(box,false)
	size_slider.min_value = minf(MIN_SIZE,baseline_size)
	size_slider.max_value = maxf(MAX_SIZE,baseline_size)
	size_slider.step = .1
	size_slider.set_value_no_signal(baseline_size)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	var reset := _button("Сбросить")
	var apply := _button("Применить",true)
	submit = apply
	row.add_child(reset)
	row.add_child(apply)
	reset.pressed.connect(func() -> void:
		_draft_hue = _baseline_hue
		hue_slider.set_value_no_signal(clampf(_baseline_hue,0,1))
		size_slider.set_value_no_signal(_baseline_size)
		_sync_sample())
	hue_slider.value_changed.connect(func(value: float) -> void:
		_draft_hue = value
		_sync_sample())
	hue_slider.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _draft_hue < 0:
			_draft_hue = hue_slider.value
			_sync_sample())
	size_slider.value_changed.connect(func(_value: float) -> void: _sync_sample())
	apply.pressed.connect(func() -> void: appearance_applied.emit(_draft_hue,size_slider.value))
	_sync_sample()

func _row(box: VBoxContainer,title: String) -> Label:
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := _label(title,17)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var value := _label("",13,true)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return value

func _slider(box: VBoxContainer,spectrum: bool) -> HSlider:
	var shell := Control.new()
	shell.custom_minimum_size.y = 31 if spectrum else 20
	box.add_child(shell)
	if spectrum:
		var ramp := Image.create(248,22,false,Image.FORMAT_RGBA8)
		for y in 22:
			for x in 248:
				var p := float(x)/247.0 * 10
				var idx := mini(floori(p),9)
				var tint := Color(Hue.COLORS[idx]).lerp(Color(Hue.COLORS[idx+1]),p-idx)
				var d := Vector2(maxf(6-minf(x,247-x),0),maxf(6-minf(y,21-y),0))
				tint.a = clampf(6.7-d.length(),0,1)
				ramp.set_pixel(x,y,tint)
		var bar := TextureRect.new()
		bar.texture = ImageTexture.create_from_image(ramp)
		bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shell.add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bar.offset_top = 4
		bar.offset_bottom = -5
	var slider := HSlider.new()
	slider.max_value = 1
	slider.step = .001
	slider.scrollable = false
	slider.add_theme_stylebox_override(&"slider",StyleBoxEmpty.new())
	for key in [&"grabber_area",&"grabber_area_highlight"]:
		slider.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	shell.add_child(slider)
	slider.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not spectrum:
		shell.draw.connect(func() -> void:
			var rail := Rect2(4,shell.size.y*.5-3,shell.size.x-8,6)
			shell.draw_style_box(_skin(Color("#302043"),Color.TRANSPARENT,3,0),rail)
			rail.size.x *= slider.ratio
			shell.draw_style_box(_skin(Color("#bd79a9"),Color.TRANSPARENT,3,0),rail))
		slider.value_changed.connect(func(_value: float) -> void: shell.queue_redraw())
	return slider

func _knob(tone: Color, spectrum := true) -> Texture2D:
	var w := 15 if spectrum else 10
	var h := 30 if spectrum else 18
	var im := Image.create(w,h,false,Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var d := Vector2(maxf(4-minf(x,w-1-x),0),maxf(4-minf(y,h-1-y),0))
			var c := Color("#35234c") if x in [0,w-1] or y in [0,h-1] or d.length()>3.3 else tone
			c.a = clampf(4.7-d.length(),0,1)
			im.set_pixel(x,y,c)
	return ImageTexture.create_from_image(im)

func _sync_sample() -> void:
	var sw := Hue.sample(maxf(_draft_hue,0))
	var enabled := _draft_hue >= 0
	_sample.set_shader_parameter(&"coat_enabled",enabled)
	_sample.set_shader_parameter(&"cream_cooling",1.0)
	for i in 6:
		_sample.set_shader_parameter(Visual.COAT_SLOTS[i],sw["colors"][i])
	var knob := _knob(sw["colors"][1] if enabled else Color("#efbbdc"))
	var size_knob := _knob(Color("#f4c4e7"),false)
	for key in [&"grabber",&"grabber_highlight",&"grabber_disabled"]:
		hue_slider.add_theme_icon_override(key,knob)
		size_slider.add_theme_icon_override(key,size_knob)
	_hue_label.text = sw["label"] if enabled else "Исходный"
	_size_label.text = ("%.1f×" % size_slider.value).replace(".",",")
	var sample_height := clampf(103 * size_slider.value / maxf(.5,_baseline_size),60,145)
	_preview.custom_minimum_size = Vector2(sample_height,sample_height)
	submit.disabled = is_equal_approx(_draft_hue,_baseline_hue) and is_equal_approx(size_slider.value,_baseline_size)

func open_spawner(entries: Array[Dictionary]) -> void:
	_entries = entries
	_chosen = ""
	_category = 0
	var box := _layout("Создать предмет",580)
	var tabs := HBoxContainer.new()
	box.add_child(tabs)
	category_buttons.clear()
	for i in TABS.size():
		var tab := _button(TABS[i])
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(func() -> void:
			_category = i
			_chosen = ""
			_build_list(true))
		category_buttons.append(tab)
		tabs.add_child(tab)
	item_list = ScrollContainer.new()
	item_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	item_list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	item_list.custom_minimum_size.y = clampf(get_viewport_rect().size.y-265,105,343)
	box.add_child(item_list)
	box.add_child(HSeparator.new())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation",12)
	box.add_child(footer)
	var moon := VBoxContainer.new()
	moon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(moon)
	moon.add_child(_label("Луна",12,true))
	status = _label("",14)
	status.custom_minimum_size.x = 95
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	moon.add_child(status)
	submit = _button("Создать",true)
	submit.custom_minimum_size.x = 117
	footer.add_child(submit)
	submit.pressed.connect(func() -> void: spawn_selected.emit(_chosen))
	_build_list(true)

func _build_list(reset_scroll: bool) -> void:
	var prior := 0 if reset_scroll else item_list.scroll_vertical
	for c in item_list.get_children():
		item_list.remove_child(c)
		c.queue_free()
	for i in category_buttons.size():
		category_buttons[i].set_pressed_no_signal(i == _category)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation",8)
	grid.add_theme_constant_override(&"v_separation",8)
	item_list.add_child(grid)
	var quote := ""
	for item in _entries:
		if item["category"] != _category:
			continue
		if _chosen.is_empty():
			_chosen = item["id"]
		var selected: bool = _chosen == item["id"]
		if selected:
			quote = item["quote"]
		var card := _button(item["label"],selected)
		card.icon = item["art"]
		card.expand_icon = true
		card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		card.custom_minimum_size = Vector2(76,88)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(func() -> void:
			_chosen = item["id"]
			_build_list(false))
		grid.add_child(card)
	if grid.get_child_count() == 0:
		grid.columns = 1
		grid.add_child(_label("В этой категории пока ничего нет.",15,true))
	status.text = quote
	submit.disabled = _chosen.is_empty()
	item_list.set_deferred(&"scroll_vertical",prior)
