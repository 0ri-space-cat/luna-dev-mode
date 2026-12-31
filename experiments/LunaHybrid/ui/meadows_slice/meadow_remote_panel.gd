extends Control
## The two Remote windows share an input shield, editor styling and a single controller.
signal canceled
signal appearance_applied(hue: float)
signal spawn_selected(id: String)
const Hue = preload("res://scripts/meadows/remote_fox_palette.gd")
const TargetPaint=preload("res://scripts/meadows/meadow_remote_paint.gd")
const TurtleCoat=preload("res://scripts/meadows/turtle_coat_profile.gd")
const Visual = preload("res://scripts/meadows/meadow_fox_visual.gd")
const HYBRID_PAINT=preload("res://ui/meadows_slice/hybrid_remote_preview.gdshader")
const HYBRID_COLORS=["#e2647b","#e99b69","#eac866","#a3c963","#69c183","#61c5b7","#8dbfff","#718ee2","#ac83e4","#e18fc5","#e2647b"]
const COAT = preload("res://assets/meadows_slice/characters/fauna_coat.gdshader")
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")


# Notebook's four core colors, with lighter surfaces for the Remote.
const INK := Color("#48283c")
const CTA := Color("#a94772")
const CTA_HOVER := Color("#a04570")
const CTA_PRESSED := Color("#873657")
const ROSE := Color("#f3a5c5")
const WHITE := Color("#fffafd")
const EDGE := Color("#d28ba9")
const SOFT := Color("#fff1f8")
const SELECTED := Color("#f8c5dd")
const PRESSED := Color("#ec9cbe")
const FOCUS := Color("#ac537c")
const MUTED := Color("#795869")
const RULE := Color("#e9bdd3")

class ColorRing extends Control:
	signal changed(hue: float)
	const OFFSET := -PI * .5
	const WheelPalette = preload("res://scripts/meadows/remote_fox_palette.gd")
	var value := -1.0
	var _dragging := false
	var _ramp: Texture2D

	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var map := Image.create(256,256,false,Image.FORMAT_RGBA8)
		for y in 256:
			for x in 256:
				var delta := Vector2(x + .5,y + .5) - Vector2(128,128)
				var radius := delta.length()
				if radius < 96 or radius > 122:
					continue
				var t := fposmod(delta.angle() - OFFSET,TAU) / TAU * 10.0
				var i := mini(floori(t),9)
				var tone := pigment(i).lerp(pigment(i + 1),t - i)
				tone.a = clampf(minf(radius - 96,122 - radius),0,1)
				map.set_pixel(x,y,tone)
		_ramp = ImageTexture.create_from_image(map)
		queue_redraw()

	static func pigment(index: int) -> Color:
		var tint := Color(WheelPalette.COLORS[index])
		var vivid := Color.from_hsv(tint.h, clampf(tint.s + .27, .73, .94), minf(tint.v * 1.06, .98))
		var light := .44 if index in [6, 7, 8] else .34
		return vivid.lerp(Color("#fff7fb"),light)


	func _draw() -> void:
		var center := size * .5
		var unit := minf(size.x,size.y) / 256
		draw_circle(center, 95 * unit, Color("#fff7fc"), true, -1, true)
		draw_circle(center, 95 * unit, Color("#e9bdd3"), false, 1, true)
		if _ramp:
			var side := 256 * unit
			draw_texture_rect(_ramp,Rect2(center - Vector2.ONE * side * .5,Vector2.ONE * side),false)
		if value >= 0:
			var mark := center + Vector2.from_angle(OFFSET + TAU * value) * (109 * unit)
			draw_circle(mark, 8, Color("#6f3d58"), true, -1, true)
			draw_circle(mark, 6, Color("#fffafd"), true, -1, true)
			draw_circle(mark, 3.5, pigment(roundi(value * 10)), true, -1, true)

	func _choose(at: Vector2) -> void:
		var delta := at - size * .5
		if delta.length_squared() < 1:
			return
		value = fposmod(delta.angle() - OFFSET,TAU) / TAU
		changed.emit(value)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed:
				_dragging = false
				return
			var radius: float = event.position.distance_to(size * .5) / minf(size.x,size.y)
			if radius < .35 or radius > .49:
				return
			_dragging = true
			_choose(event.position)
			accept_event()
		elif event is InputEventMouseMotion and _dragging:
			if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
				_dragging = false
				return
			_choose(event.position)
			accept_event()


var hue_slider: HSlider
var hue_wheel: ColorRing
var submit: Button
var item_list: ScrollContainer
var category_buttons: Dictionary = {}
const GALLERY_CARD_WIDTH := 126.0
const GALLERY_CARD_GAP := 10
const GALLERY_CATEGORIES := ["Еда", "Растения", "Зелья", "Декор", "Предметы"]
var _item_buttons: Dictionary = {}
var _item_title: Label
var _item_preview: TextureRect
var status: Label
var _panel: PanelContainer
var _sheet: CenterContainer
var _preview: TextureRect
var _sample := ShaderMaterial.new()
var _hue_label: Label
var _paint_kind:="fox"
var _baseline_hue := -1.0
var _draft_hue := -1.0
var _entries: Array[Dictionary] = []
var _chosen := ""
var _category := ""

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

func _button(words: String, primary := false) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size = Vector2(26,35)
	b.add_theme_font_size_override(&"font_size",15)
	for key in [&"font_color", &"font_hover_color", &"font_pressed_color",
			&"font_hover_pressed_color", &"font_focus_color"]:
		b.add_theme_color_override(key, Color.WHITE if primary else INK)
	b.add_theme_color_override(&"font_disabled_color", MUTED)
	if primary:
		b.add_theme_color_override(&"font_outline_color", Color("#874360"))
		b.add_theme_constant_override(&"outline_size", 2)
	var normal := CTA if primary else SOFT
	var hover := CTA_HOVER if primary else Color("#fce0ee")
	b.add_theme_stylebox_override(&"normal", _skin(normal, EDGE, 8, 2 if primary else 1))
	b.add_theme_stylebox_override(&"hover", _skin(hover, EDGE, 8, 2))
	b.add_theme_stylebox_override(&"pressed", _skin(CTA_PRESSED if primary else SELECTED, FOCUS, 8, 2))
	b.add_theme_stylebox_override(&"hover_pressed", _skin(CTA_PRESSED if primary else ROSE, FOCUS, 8, 2))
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

func open_editor(title: String, art: Texture2D, mask: Texture2D, baseline_hue: float, paint_kind:="fox", preview_phase:=0.0) -> void:
	var box := _layout(title,375)
	_paint_kind=paint_kind
	_baseline_hue = baseline_hue
	_draft_hue = baseline_hue
	var preview_bg := PanelContainer.new()
	preview_bg.add_theme_stylebox_override(&"panel", _skin(Color("#fce9f3"),RULE,10))
	box.add_child(preview_bg)
	var wheel_trial := OS.get_environment("LUNA_REMOTE_COLOR_WHEEL") != "0"
	hue_slider = null
	hue_wheel = null
	var center := CenterContainer.new()
	center.custom_minimum_size.y = minf(218 if wheel_trial else 164, maxf(145,get_viewport_rect().size.y-260))
	preview_bg.add_child(center)
	var host: Control = center
	if wheel_trial:
		hue_wheel = ColorRing.new()
		var edge := center.custom_minimum_size.y
		hue_wheel.custom_minimum_size = Vector2(edge,edge)
		hue_wheel.value = baseline_hue
		hue_wheel.changed.connect(_change_hue)
		center.add_child(hue_wheel)
		host = hue_wheel
	_preview = TextureRect.new()
	_preview.texture = art
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sample = ShaderMaterial.new()
	_sample.shader = HYBRID_PAINT if paint_kind.begins_with("hybrid_") else (TargetPaint.EMOT if paint_kind=="emot" else (TargetPaint.SPRITE if paint_kind in ["pigment","hero"] else COAT))
	if paint_kind=="emot":_sample.set_shader_parameter(&"phase",preview_phase)
	if paint_kind=="hero":_sample.set_shader_parameter("hero_preview",true)
	if paint_kind.begins_with("hybrid_"):
		_sample.set_shader_parameter(&"pigment_mask",mask)
	elif paint_kind not in ["pigment","emot","hero"]:
		_sample.set_shader_parameter(&"coat_mask",mask)
	_preview.material = _sample
	host.add_child(_preview)
	if wheel_trial:
		var pad := hue_wheel.custom_minimum_size.x * .20
		_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_preview.offset_left = pad
		_preview.offset_top = pad
		_preview.offset_right = -pad
		_preview.offset_bottom = -pad
	_hue_label = _row(box,"Цвет")
	if not wheel_trial:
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
	var reset := _button("")
	reset.name = "RestoreOriginalColor"
	reset.custom_minimum_size = Vector2(38,35)
	reset.tooltip_text = "Исходный цвет"
	reset.draw.connect(func():
		# One continuous counterclockwise reset mark. The arrowhead is
		# derived from the exact arc tangent, not drawn as a detached chevron.
		var c := reset.size*.5 + Vector2(0,0.5)
		var start := -PI*.64
		var radius := 7.5
		var normal := Vector2.from_angle(start)
		var tangent := Vector2(-normal.y,normal.x)
		var tip := c+normal*radius
		var wing := tip+tangent*4.8
		reset.draw_arc(c,radius,start,start+TAU-1.30,32,INK,2.,true)
		reset.draw_polyline(PackedVector2Array([wing+normal*3.1,tip,wing-normal*3.1]),INK,2.,true))
	reset.pressed.connect(func():
		if is_instance_valid(hue_wheel):
			hue_wheel.value = -1.0
			hue_wheel.queue_redraw()
		if is_instance_valid(hue_slider):hue_slider.set_value_no_signal(0.)
		_change_hue(-1.0))
	row.add_child(reset)
	row.add_child(apply)
	if not wheel_trial:
		hue_slider.value_changed.connect(_change_hue)
		hue_slider.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _draft_hue < 0:
				_change_hue(hue_slider.value))
	apply.pressed.connect(func() -> void: appearance_applied.emit(_draft_hue))
	_sync_sample()

func _change_hue(value: float) -> void:
	_draft_hue = value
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
	if _paint_kind.begins_with("hybrid_"):
		var p:=clampf(_draft_hue,0.,1.)*10.
		var i:=mini(9,floori(p))
		_sample.set_shader_parameter("pigment",Color(HYBRID_COLORS[i]).lerp(Color(HYBRID_COLORS[i+1]),p-i))
		_sample.set_shader_parameter("enabled",enabled)
	elif _paint_kind in ["pigment","emot","hero"]:
		TargetPaint.configure_pigment(_sample,_draft_hue)
	else:
		var turtle := _paint_kind=="turtle"
		var colors: Array = TurtleCoat.swatches_at(maxf(_draft_hue,0)) if turtle else sw["colors"]
		Visual.configure_coat(_sample,colors if enabled else [],0.0 if turtle else 1.0,_paint_kind=="fox",turtle)
	if is_instance_valid(hue_slider):
		var knob := _knob(sw["colors"][1] if enabled else WHITE)
		for key in [&"grabber",&"grabber_highlight",&"grabber_disabled"]:
			hue_slider.add_theme_icon_override(key,knob)
	_hue_label.text = sw["label"] if enabled else "Исходный"
	if not is_instance_valid(hue_wheel):
		_preview.custom_minimum_size = Vector2(110,110)
	submit.disabled = is_equal_approx(_draft_hue,_baseline_hue)

func open_spawner(entries: Array[Dictionary], include_empty_categories := true) -> void:
	_entries = entries
	_chosen = ""
	_category = ""
	var box := _layout("Создать предмет",770)
	var body := HBoxContainer.new()
	body.add_theme_constant_override(&"separation",14)
	box.add_child(body)

	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 143
	side.add_theme_constant_override(&"separation",6)
	body.add_child(side)
	var groups: Array[String] = [""]
	if include_empty_categories: groups.append_array(GALLERY_CATEGORIES)
	for entry in entries:
		var group := str(entry.get("category",""))
		if not groups.has(group):
			groups.append(group)
	category_buttons.clear()
	for group in groups:
		var button := _button("Все предметы" if group.is_empty() else group)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		_inset(button,10)
		button.pressed.connect(_show_category.bind(group))
		side.add_child(button)
		category_buttons[group] = button

	item_list = ScrollContainer.new()
	item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	item_list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	item_list.custom_minimum_size.y = clampf(get_viewport_rect().size.y - 235,248,356)
	_style_scrollbar(item_list.get_v_scroll_bar())
	body.add_child(item_list)
	box.add_child(_divider())

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation",12)
	box.add_child(footer)
	var icon_frame := PanelContainer.new()
	icon_frame.add_theme_stylebox_override(&"panel",_skin(SOFT,RULE,8))
	icon_frame.custom_minimum_size = Vector2(44,44)
	icon_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(icon_frame)
	_item_preview = TextureRect.new()
	_item_preview.custom_minimum_size = Vector2(36,36)
	_item_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_frame.add_child(_item_preview)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_child(copy)
	_item_title = _label("",13)
	_item_title.add_theme_font_override(&"font",PIXEL)
	copy.add_child(_item_title)
	status = _label("",14,true)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(status)
	submit = _button("Создать",true)
	submit.add_theme_font_override(&"font",PIXEL)
	submit.add_theme_font_size_override(&"font_size",12)
	submit.custom_minimum_size.x = 120
	submit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(submit)
	submit.pressed.connect(func() -> void: spawn_selected.emit(_chosen))
	_show_category("")


func _inset(button: Button, padding: float) -> void:
	for state in [&"normal",&"hover",&"pressed",&"hover_pressed",&"focus"]:
		var skin := button.get_theme_stylebox(state)
		skin.content_margin_left = padding
		skin.content_margin_right = padding


func _show_category(group: String) -> void:
	_category = group
	for name in category_buttons:
		category_buttons[name].set_pressed_no_signal(name == group)
	_build_list(true)


func _build_list(reset_scroll: bool) -> void:
	var prior := 0 if reset_scroll else item_list.scroll_vertical
	for child in item_list.get_children():
		item_list.remove_child(child)
		child.queue_free()
	_item_buttons.clear()
	var grid := GridContainer.new()
	var width := minf(770.0,get_viewport_rect().size.x - 32.0) - 207.0
	grid.columns = clampi(floori((width + GALLERY_CARD_GAP) / (GALLERY_CARD_WIDTH + GALLERY_CARD_GAP)),1,4)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation",GALLERY_CARD_GAP)
	grid.add_theme_constant_override(&"v_separation",GALLERY_CARD_GAP)
	item_list.add_child(grid)
	var visible_entries: Array[Dictionary] = []
	for entry in _entries:
		if _category.is_empty() or entry.get("category","") == _category:
			visible_entries.append(entry)
	if not visible_entries.any(func(entry: Dictionary) -> bool: return entry["id"] == _chosen):
		_chosen = "" if visible_entries.is_empty() else visible_entries[0]["id"]
	for entry in visible_entries:
		var card := _button("")
		card.custom_minimum_size = Vector2(GALLERY_CARD_WIDTH,122)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.icon = entry["art"]
		card.expand_icon = true
		card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		card.add_theme_constant_override(&"icon_max_width",57)
		for state in [&"normal",&"hover",&"pressed",&"hover_pressed",&"focus"]:
			var skin := card.get_theme_stylebox(state)
			skin.content_margin_top = 12
			skin.content_margin_bottom = 49
		var caption := _label(entry["label"])
		caption.add_theme_constant_override(&"line_spacing",1)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(caption)
		caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		caption.offset_left = 10
		caption.offset_right = -10
		caption.offset_top = 71
		caption.offset_bottom = -10
		card.toggle_mode = true
		card.pressed.connect(func() -> void: _select_item(entry))
		grid.add_child(card)
		_item_buttons[entry["id"]] = card
	for entry in visible_entries:
		if entry["id"] == _chosen:
			_select_item(entry)
			break
	if visible_entries.is_empty():
		_select_item({})
		grid.add_child(_label("Пока пусто",15,true))
	item_list.set_deferred(&"scroll_vertical",prior)


func _select_item(entry: Dictionary) -> void:
	_chosen = entry.get("id","")
	for id in _item_buttons:
		_item_buttons[id].set_pressed_no_signal(id == _chosen)
	_item_title.text = entry.get("label","")
	_item_preview.texture = entry.get("art")
	_item_preview.get_parent().visible = not entry.is_empty()
	status.text = entry.get("description","")
	submit.disabled = _chosen.is_empty()
