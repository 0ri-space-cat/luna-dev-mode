extends Control
## The two Remote windows share an input shield, editor styling and a single controller.
signal canceled
signal appearance_applied(hue: float)
signal spawn_selected(id: String)
const Hue = preload("res://scripts/meadows/remote_fox_palette.gd")
const Visual = preload("res://scripts/meadows/meadow_fox_visual.gd")
const COAT = preload("res://assets/meadows_slice/characters/fauna_coat.gdshader")
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const TABS := ["Еда", "Мелочи", "Растения"]

# Notebook's four core colors, with lighter surfaces for the Remote.
const INK := Color("#48283c")
const ROSE := Color("#f3a5c5")
const WHITE := Color("#fffafd")
const EDGE := Color("#d28ba9")
const SOFT := Color("#fff1f8")
const SELECTED := Color("#f8c5dd")
const PRESSED := Color("#ec9cbe")
const FOCUS := Color("#ac537c")
const MUTED := Color("#795869")
const RULE := Color("#e9bdd3")

var hue_slider: HSlider
var submit: Button
var item_list: ScrollContainer
var category_buttons: Array[Button] = []
var status: Label
var _panel: PanelContainer
var _sheet: CenterContainer
var _preview: TextureRect
var _sample := ShaderMaterial.new()
var _hue_label: Label
var _baseline_hue := -1.0
var _draft_hue := -1.0
var _entries: Array[Dictionary] = []
var _chosen := ""
var _category := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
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
	l.add_theme_color_override(&"font_color",INK if not accent else MUTED)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _button(words: String, primary := false, selected := false) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size = Vector2(26,35)
	b.add_theme_font_size_override(&"font_size",15)
	for key in [&"font_color", &"font_hover_color", &"font_pressed_color",
			&"font_hover_pressed_color", &"font_focus_color"]:
		b.add_theme_color_override(key, INK)
	b.add_theme_color_override(&"font_disabled_color", MUTED)
	var normal := ROSE if primary else (SELECTED if selected else SOFT)
	var hover := SELECTED if primary else (ROSE if selected else Color("#fce0ee"))
	b.add_theme_stylebox_override(&"normal", _skin(normal, EDGE, 8, 2 if selected or primary else 1))
	b.add_theme_stylebox_override(&"hover", _skin(hover, EDGE, 8, 2))
	b.add_theme_stylebox_override(&"pressed", _skin(PRESSED if primary else SELECTED, FOCUS, 8, 2))
	b.add_theme_stylebox_override(&"hover_pressed", _skin(ROSE, FOCUS, 8, 2))
	b.add_theme_stylebox_override(&"disabled", _skin(Color("#f6e7ef"), RULE))
	b.add_theme_stylebox_override(&"focus", _skin(Color.TRANSPARENT, FOCUS, 8, 2))
	return b


func _divider() -> HSeparator:
	var separator := HSeparator.new()
	separator.add_theme_stylebox_override(&"separator", _skin(RULE, RULE, 1, 0))
	return separator


func _style_scrollbar(scroll: VScrollBar) -> void:
	scroll.custom_minimum_size.x = 9
	scroll.add_theme_stylebox_override(&"scroll", _skin(Color("#fae6f0"), Color.TRANSPARENT, 4, 0))
	scroll.add_theme_stylebox_override(&"scroll_focus", _skin(SOFT, EDGE, 4))
	scroll.add_theme_stylebox_override(&"grabber", _skin(SELECTED, EDGE, 4))
	scroll.add_theme_stylebox_override(&"grabber_highlight", _skin(ROSE, EDGE, 4))
	scroll.add_theme_stylebox_override(&"grabber_pressed", _skin(PRESSED, FOCUS, 4))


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
	var style := _skin(WHITE,EDGE,11,2)
	style.shadow_color = Color("#a7587a58")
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
		cross.draw_line(middle-Vector2(4,4),middle+Vector2(4,4),INK,2,true)
		cross.draw_line(middle-Vector2(4,-4),middle+Vector2(4,-4),INK,2,true))
	close.pressed.connect(func() -> void: canceled.emit())
	root.add_child(_divider())
	show()
	return root

func open_editor(title: String, art: Texture2D, mask: Texture2D, baseline_hue: float) -> void:
	var box := _layout(title,375)
	_baseline_hue = baseline_hue
	_draft_hue = baseline_hue
	var preview_bg := PanelContainer.new()
	preview_bg.add_theme_stylebox_override(&"panel", _skin(Color("#fce9f3"),RULE,10))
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
	hue_slider = _slider(box)
	hue_slider.set_value_no_signal(clampf(baseline_hue,0,1))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	var apply := _button("Применить",true)
	apply.add_theme_font_override(&"font",PIXEL)
	apply.add_theme_font_size_override(&"font_size",12)
	apply.custom_minimum_size.x = 143
	submit = apply
	row.add_child(apply)
	hue_slider.value_changed.connect(func(value: float) -> void:
		_draft_hue = value
		_sync_sample())
	hue_slider.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _draft_hue < 0:
			_draft_hue = hue_slider.value
			_sync_sample())
	apply.pressed.connect(func() -> void: appearance_applied.emit(_draft_hue))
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

func _slider(box: VBoxContainer) -> HSlider:
	var shell := Control.new()
	shell.custom_minimum_size.y = 31
	box.add_child(shell)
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
	return slider

func _knob(tone: Color) -> Texture2D:
	var w := 15
	var h := 30
	var im := Image.create(w,h,false,Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var d := Vector2(maxf(4-minf(x,w-1-x),0),maxf(4-minf(y,h-1-y),0))
			var c := FOCUS if x in [0,w-1] or y in [0,h-1] or d.length()>3.3 else tone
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
	var knob := _knob(sw["colors"][1] if enabled else WHITE)
	for key in [&"grabber",&"grabber_highlight",&"grabber_disabled"]:
		hue_slider.add_theme_icon_override(key,knob)
	_hue_label.text = sw["label"] if enabled else "Исходный"
	_preview.custom_minimum_size = Vector2(110,110)
	submit.disabled = is_equal_approx(_draft_hue,_baseline_hue)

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
	_style_scrollbar(item_list.get_v_scroll_bar())
	item_list.custom_minimum_size.y = clampf(get_viewport_rect().size.y-265,105,343)
	box.add_child(item_list)
	box.add_child(_divider())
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
	submit.add_theme_font_override(&"font",PIXEL)
	submit.add_theme_font_size_override(&"font_size",12)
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
		var card := _button(item["label"],false,selected)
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
