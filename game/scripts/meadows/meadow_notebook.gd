extends Control
## Cards and code edit a draft. Only committed programs subscribe to game events.
const Art = preload("res://scripts/meadows/yuki_action_art.gd")
var waves := preload("res://scripts/meadows/yuki_cat_waves.gd").new()
var doors: Array
var floating := {}
var _item_context := ""
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const Language = preload("res://scripts/runtime2d/yuki_script_language_v1.gd")
const Pause = preload("res://scripts/runtime2d/system_pause_2d.gd")
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const PRESET := preload("res://scripts/meadows/yuki_reference_scripts.gd").SLEEP
const INK := Color("#48283c")
const ROSE := Color("#f3a5c5")
const WHITE := Color("#fffafd")
const EDGE := Color("#d28ba9")
const F = preload("res://assets/meadows_slice/ui/minimap/clean/fox.svg")
const D = preload("res://assets/meadows_slice/ui/minimap/clean/donut.svg")
const CAT = preload("res://assets/meadows_slice/ui/minimap/clean/cat.svg")
const LUNA = preload("res://assets/meadows_slice/ui/minimap/clean/luna.svg")
const BOOK = preload("res://assets/meadows_slice/ui/notebook/book.svg")
const JOIN = preload("res://assets/meadows_slice/ui/notebook/join.svg")
const BIN = preload("res://assets/meadows_slice/ui/notebook/bin.svg")
var _shade := ColorRect.new()
var _palette: PanelContainer
var _copy_origin := ""
var _draft_before_copy := {}
var _badges := {}
const FRAME = preload("res://assets/meadows_slice/ui/notebook/window_frame.svg")
const CLOSE_ART = preload("res://assets/meadows_slice/ui/notebook/button_close.svg")
const CODE_ART = preload("res://assets/meadows_slice/ui/notebook/button_code.svg")
const PLUS_ART = preload("res://assets/meadows_slice/ui/notebook/button_new.svg")
const PRIMARY_ART = preload("res://assets/meadows_slice/ui/notebook/button_primary.svg")
const REFERENCES = preload("res://scripts/meadows/yuki_reference_scripts.gd")
const MAX_INSTALLED := 16

var view: Node
var mode := ""
var host_id := ""
var target_id := ""
var installed: Dictionary = {}
var source := PRESET
var _when_set := false
var _action_chosen := false
var installs := 0
var runs := 0
var _language := Language.new()
var _hover := ""
var _shell := PanelContainer.new()
var _content := VBoxContainer.new()
var _name_entry: LineEdit
var _script_name := ""
var _code: CodeEdit
var _error: Label
var _paused_for_pick := false
var _controls: Dictionary = {}
var _hover_cards: Dictionary = {}
var _editing_existing := false
var _editing_host := ""



func setup(world: Node, hud_layer: CanvasLayer) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view = world
	doors = JSON.parse_string(FileAccess.get_file_as_string(view.Catalog)).doors
	hud_layer.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 32
	_shell.name = "NotebookWindow"
	_shade.color = Color("#2411325c")
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_shell)
	var border := _texture_skin(FRAME,24.0,23.0,19.0)
	_shell.add_theme_stylebox_override(&"panel", border)
	_shell.add_child(_content)
	_content.add_theme_constant_override(&"separation", 9)
	resized.connect(_layout_window)
	hide()


func has_focus_mode() -> bool:
	return not mode.is_empty()


func _texture_skin(texture: Texture2D, slice: float, horizontal: float, vertical: float, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.set_texture_margin_all(slice)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	style.modulate_color = tint
	return style


func _art_button(id: String, tip: String, parent: Control, art: Texture2D, edge: float, action: Callable) -> Button:
	var button := _button(id,"",parent,action,false,art)
	button.tooltip_text = tip
	button.custom_minimum_size = Vector2(edge,edge)
	button.add_theme_constant_override(&"icon_max_width",int(edge))
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in [&"normal",&"hover",&"pressed",&"focus"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	button.mouse_entered.connect(func(): button.modulate = Color("#f9e3ee"))
	button.mouse_exited.connect(func(): button.modulate = Color.WHITE)
	return button


func _script_primary(parent: Control) -> void:
	var button := _button("install","Создать",parent,_install,true)
	button.custom_minimum_size = Vector2(126,39)
	button.add_theme_font_override(&"font", PIXEL)
	button.add_theme_font_size_override(&"font_size", 12)
	button.add_theme_stylebox_override(&"normal", _texture_skin(PRIMARY_ART,12,16,7))
	button.add_theme_stylebox_override(&"hover", _texture_skin(PRIMARY_ART,12,16,7,Color("#fff0f8")))
	button.add_theme_stylebox_override(&"pressed", _texture_skin(PRIMARY_ART,12,16,7,Color("#e3b7cc")))
	button.add_theme_stylebox_override(&"disabled", _texture_skin(PRIMARY_ART,12,16,7,Color("#eddfed")))
	button.add_theme_color_override(&"font_disabled_color", Color("#795869"))
	_refresh_create()


func _title_bar() -> HBoxContainer:
	var bar := PanelContainer.new()
	var rose := _skin(Color("#f8e2ee"),Color("#f8e2ee"),8)
	rose.content_margin_top = 3
	rose.content_margin_bottom = 3
	bar.add_theme_stylebox_override(&"panel",rose)
	_content.add_child(bar)
	var title := HBoxContainer.new()
	title.add_theme_constant_override(&"separation",7)
	bar.add_child(title)
	return title


func _skin(fill: Color, edge: Color, radius: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	style.content_margin_left = 10
	style.content_margin_right = 10
	return style


func _label(text: String, pixel: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override(&"font_color", INK)
	label.add_theme_font_size_override(&"font_size", 13 if pixel else 16)
	if pixel:
		label.add_theme_font_override(&"font", PIXEL)
	return label


func _button(id: String, title: String, parent: Control, action: Callable, strong: bool = false, art: Texture2D = null) -> Button:
	var button := Button.new()
	button.text = title
	button.icon = art
	button.add_theme_constant_override(&"icon_max_width", 32)
	button.custom_minimum_size.y = 36
	button.add_theme_font_size_override(&"font_size", 16)
	for state in [&"font_color",&"font_pressed_color",&"font_hover_color",&"font_focus_color",&"font_disabled_color"]:
		button.add_theme_color_override(state, INK)
	button.add_theme_stylebox_override(&"normal", _skin(ROSE if strong else Color("#fff1f8"), EDGE))
	button.add_theme_stylebox_override(&"disabled", _skin(ROSE if strong else Color("#fff1f8"), EDGE))
	button.add_theme_stylebox_override(&"hover", _skin(Color("#f8c5dd"), EDGE))
	button.add_theme_stylebox_override(&"pressed", _skin(Color("#ec9cbe"), EDGE))
	button.add_theme_stylebox_override(&"focus", _skin(Color.TRANSPARENT, Color("#ac537c")))
	button.pressed.connect(action, CONNECT_DEFERRED)
	parent.add_child(button)
	_controls[id] = button
	return button


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 9)
	_content.add_child(row)
	return row


func _section(parent: Control, text: String) -> Label:
	var label := _label(text)
	label.add_theme_font_size_override(&"font_size",15)
	label.add_theme_color_override(&"font_color",Color("#854767"))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _picture(parent: Control, texture: Texture2D, edge: int) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.custom_minimum_size = Vector2(edge,edge)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(image)
	return image


func _raised(fill: Color, edge: Color) -> StyleBoxFlat:
	var skin := _skin(fill,edge,12)
	skin.set_border_width_all(2)
	skin.border_width_bottom = 4
	return skin


func _card(id: String, caption: String, value: String, parent: HBoxContainer, action: Callable,
		fill: Color, edge: Color, art: Texture2D, picking: bool) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation",1)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(column)
	_hover_cards[id] = column
	var button := _button(id,"",column,action)
	button.custom_minimum_size.y = 114
	button.add_theme_stylebox_override(&"normal",_raised(fill,edge.darkened(.24) if picking else edge))
	button.add_theme_stylebox_override(&"hover",_raised(fill.lightened(.22),edge.darkened(.15)))
	button.add_theme_stylebox_override(&"pressed",_raised(fill.darkened(.04),edge))
	var top := _label(caption,true)
	top.visible = art != null
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.set_anchors_preset(PRESET_TOP_WIDE)
	top.offset_top = 12
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_theme_font_size_override(&"font_size",11)
	top.add_theme_color_override(&"font_color",edge.darkened(.52))
	button.add_child(top)
	var slot := PanelContainer.new()
	slot.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(slot)
	slot.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	slot.offset_left = 9
	slot.offset_right = -9
	slot.offset_top = 36 if art else 9
	slot.offset_bottom = -12
	var skin := _skin(Color("#fffcfe"),edge,8)
	skin.content_margin_left = 6
	skin.content_margin_right = 6
	slot.add_theme_stylebox_override(&"panel",skin)
	var inner := HBoxContainer.new()
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.mouse_filter = MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override(&"separation",5)
	slot.add_child(inner)
	if art != null:
		_picture(inner,art,44).name = "ValueIcon"
	var bottom := _label(value,art == null)
	bottom.mouse_filter = MOUSE_FILTER_IGNORE
	bottom.add_theme_font_size_override(&"font_size",16 if art else 11)
	bottom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if not art:
		bottom.add_theme_color_override(&"font_color",edge.darkened(.54))
	inner.add_child(bottom)
	var lane := CenterContainer.new()
	lane.custom_minimum_size.y = 29
	lane.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(lane)
	if mode != "edit":
		return
	var plus := _button("plus_" + id,"+",lane,action)
	plus.custom_minimum_size = Vector2(27,27)
	plus.focus_mode = Control.FOCUS_NONE
	plus.add_theme_stylebox_override(&"normal", _plus_style(Color("#fce5f1")))
	plus.add_theme_stylebox_override(&"hover", _plus_style(Color("#f4b5d2")))
	plus.add_theme_stylebox_override(&"pressed", _plus_style(Color("#eda2c5")))
	plus.hide()


func _plus_style(fill: Color) -> StyleBoxFlat:
	var style := _skin(fill, Color("#d899b9"), 14)
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	style.content_margin_left = 0
	style.content_margin_right = 0
	return style


func _refresh_card_pluses(at: Vector2) -> void:
	for id: String in _hover_cards:
		var column: Control = _hover_cards[id]
		var plus := _controls.get("plus_" + id) as Button
		if is_instance_valid(plus):
			plus.visible = column.get_global_rect().has_point(at)


func _card_arrow(row: HBoxContainer) -> void:
	var holder := VBoxContainer.new()
	row.add_child(holder)
	_picture(holder,JOIN,28).custom_minimum_size.y = 114


func _layout_window() -> void:
	var w := 736.0 if mode == "home" else 860.0
	_shell.custom_minimum_size.x = minf(w,size.x - 24)
	_shell.reset_size()
	var y := (size.y - _shell.size.y) * .5 if mode == "home" else size.y - _shell.size.y - 42
	_shell.position = Vector2(roundf((size.x - _shell.size.x)*.5),maxf(10,roundf(y)))
	if is_instance_valid(_palette):
		_palette.reset_size()
		var p := _shell.position - Vector2(0,_palette.size.y + 6)
		if mode == "action_choice":
			p.x += _shell.size.x - _palette.size.x
		if mode in ["host_pick","fox_pick"]:
			p = Vector2(24,150)
			var ids: Array = view._inventory_bodies.keys() if mode == "host_pick" or _kind(_validate_source(source)) == "cats" else [view.FOX_ID,"LUNA"]
			for id in ids:
				var art: Sprite2D = view._visual_for_target(id)
				if is_instance_valid(art) and art.is_visible_in_tree() and Rect2(p,_palette.size).intersects(art.get_global_transform_with_canvas()*art.get_rect()):
					p.x = size.x - _palette.size.x - 24
					break
		_palette.position = Vector2(p.x,maxf(8,p.y))
	queue_redraw()


func _screen(next: String) -> void:
	mode = next
	_hover = ""
	_controls.clear()
	_hover_cards.clear()
	if is_instance_valid(_palette):
		_palette.hide()
		_palette.queue_free()
		_palette = null
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	show()
	var picking := mode in ["host_pick","fox_pick"]
	_shell.visible = not picking
	_shade.visible = not picking
	if picking:
		_pick_menu()
		_layout_window.call_deferred()
		return
	var title := _title_bar()
	if mode == "home":
		var copying := not _item_context.is_empty()
		_picture(title,D if copying else BOOK,43)
		var heading := _label("Для пончика" if copying else "Ноутбук Юки",true)
		heading.size_flags_horizontal = SIZE_EXPAND_FILL
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.add_child(heading)
		if not copying:
			_art_button("new","Новый скрипт",title,PLUS_ART,39,_new_script)
	else:
		_button("back","‹",title,_go_home).tooltip_text = "К выбору скрипта" if _draft_before_copy else "Мои скрипты"
		_add_name_field(title)
		if _is_donut(host_id):
			if _draft_before_copy:
				_section(title,"Копия для пончика")
			_picture(title,D,36)
		if mode != "code":
			_art_button("code","Код",title,CODE_ART,32,_open_code)
	var exit_action := _cancel_copy if not _draft_before_copy.is_empty() else _close
	_art_button("close","Закрыть",title,CLOSE_ART,32,exit_action)
	match mode:
		"home":
			_show_script_list()
		"edit","action_choice","condition_choice":
			_show_draft_cards()
			var footer := _row()
			_condition_button(footer,_screen.bind("condition_choice"),_has_guard())
			var spacer := Control.new()
			spacer.size_flags_horizontal = SIZE_EXPAND_FILL
			footer.add_child(spacer)
			if _is_donut(host_id) and _draft_before_copy.is_empty():
				_button("library","Из коллекции",footer,_copy_menu,false,BOOK)
			if _action_chosen and _binding_ok():
				if not _editing_existing and installed.size() >= MAX_INSTALLED:
					footer.add_child(_label("Нет места для скрипта"))
				else:
					_script_primary(footer)
			if mode == "action_choice":
				_options()
			elif mode == "condition_choice":
				_condition_options()
		"code":
			_code = CodeEdit.new()
			_code.text = source
			if not _action_chosen:
				_code.text = source.get_slice("THEN",0) + "THEN " if _when_set or host_id or _has_guard() else ""
			_code.add_theme_color_override(&"caret_color",INK)
			_code.add_theme_color_override(&"current_line_color",Color("#fce6f2"))
			_code.add_theme_color_override(&"line_number_color",Color("#956987"))
			_code.highlight_current_line = true
			_code.add_theme_color_override(&"completion_background_color",Color("#fff6fb"))
			_code.add_theme_color_override(&"completion_selected_color",Color("#f3d9ee"))
			_code.add_theme_color_override(&"completion_font_color",INK)
			_code.add_theme_color_override(&"completion_existing_color",Color("#ffbcd366"))
			_code.custom_minimum_size.y = 168
			_code.gutters_draw_line_numbers = true
			_code.indent_automatic = true
			_code.indent_use_spaces = true
			_code.indent_size = 3
			_code.add_theme_color_override(&"font_color", INK)
			_code.add_theme_stylebox_override(&"normal", _skin(Color("#fcf6fa"), EDGE))
			var colors := CodeHighlighter.new()
			for word in ["WHEN","IF","THEN","EVERY","MIN"]:
				colors.add_keyword_color(word,Color("#a23176"))
			for word in ["SELF","FOX","ACTOR","LUNA","CAT"]:
				colors.add_keyword_color(word,Color("#226385"))
			colors.number_color = Color("#187657")
			colors.symbol_color = INK
			colors.add_keyword_color("SPAWN",Color("#157568"))
			colors.add_keyword_color("JUMPED",Color("#925a21"))
			colors.add_keyword_color("GRAVITY_SCALE",Color("#6545a0"))
			colors.add_keyword_color("DROPPED",Color("#925a21"))
			colors.add_keyword_color("SET",Color("#157568"))
			colors.add_keyword_color("IS_ASLEEP",Color("#6545a0"))
			colors.add_keyword_color("IS_ALIVE",Color("#6545a0"))
			colors.add_keyword_color("ON",Color("#187657"))
			colors.add_keyword_color("OFF",Color("#187657"))
			_code.syntax_highlighter = colors
			_code.code_completion_enabled = true
			_code.code_completion_prefixes = ["."," "]
			_code.code_completion_requested.connect(_complete)
			_content.add_child(_code)
			var footer := _row()
			_error = _label("")
			_error.size_flags_horizontal = SIZE_EXPAND_FILL
			footer.add_child(_error)
			_button("done","Готово",footer,_accept_code,true)
	_layout_window.call_deferred()


func _condition_button(parent: Control, action: Callable, enabled: bool) -> void:
	var caption := "Новое условие"
	if enabled:
		var guard: Dictionary = _validate_source(source).condition
		caption = "Если " + _guard_name().to_lower()
		if not guard.value:
			caption = caption.replace(" жив"," не жив")
	var button := _button("condition",caption,parent,action)
	button.add_theme_stylebox_override(&"normal", _skin(Color("#edf5ff"),Color("#b6cee3")))
	button.add_theme_stylebox_override(&"hover", _skin(Color("#e3efff"),Color("#97bad6")))


func _property(key: String) -> String:
	return view.parameters.get_spec("fox",key).display_name


func _icon(key: String) -> Texture2D:
	# Keep the hack glyph intact. Its pale lines need a dark backing on pink paper.
	if not _badges.has(key):
		var glyph: AtlasTexture = view.editor._parameter_icon(key)
		var pixels := glyph.atlas.get_image()
		if pixels.is_compressed():
			pixels.decompress()
		var mark := pixels.get_region(Rect2i(glyph.region))
		mark.convert(Image.FORMAT_RGBA8)
		mark.resize(52,52,Image.INTERPOLATE_LANCZOS)
		var badge := Image.create_empty(64,64,false,Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var radius := Vector2(x-31.5,y-31.5).length()
				if radius < 30:
					badge.set_pixel(x,y,Color("#392444") if radius >= 27 else Color("#594069"))
		badge.blend_rect(mark,Rect2i(0,0,52,52),Vector2i(6,6))
		_badges[key] = ImageTexture.create_from_image(badge)
	return _badges[key]


func _portrait(kind: String) -> Texture2D:
	match kind:
		"cats": return CAT
		"jump": return Art.LEAP
	return F


func _show_draft_cards() -> void:
	var row := _row()
	var kind := _kind(_validate_source(source))
	var when_text := "Когда сработает?"
	var who := "Кто это делает?"
	var what := "Что делает?"
	var first: Texture2D
	var second: Texture2D
	var third: Texture2D
	match kind:
		"cats":
			when_text = "Каждую минуту"
			first = _icon("time")
			who = "Пончик" if host_id else "Ноутбук"
			second = D if host_id else BOOK
			what = "Создаёт кошку"
			third = CAT
		"jump":
			when_text = "При прыжке"
			first = Art.LEAP
			if _can_jump(target_id):
				who = _body(target_id).record.display_name
				second = F if _is_fox(target_id) else LUNA
			what = _property("gravity_scale") + " → 0"
			third = _icon("gravity_scale")
		_:
			if _is_donut(host_id):
				when_text = "Бросаешь пончик"
				first = D
			if _is_fox(target_id):
				who = "Лисичка"
				second = F
			if _action_chosen:
				what = _property("asleep") + (" → Да" if _sleep_value() else " → Нет")
				third = _icon("asleep")
	if not _action_chosen:
		third = null
		what = "Что делает?"
	if not _when_set and kind != "preset":
		first = null
		when_text = "Когда сработает?"
	_card("when","Когда",when_text,row,_begin_pick.bind("host_pick"),Color("#ffddea"),Color("#d89eb9"),first,mode == "host_pick")
	_card_arrow(row)
	_card("target","Кто",who,row,_begin_pick.bind("fox_pick"),Color("#d5f5e9"),Color("#91c4b0"),second,mode == "fox_pick")
	_card_arrow(row)
	_card("then","Что делает",what,row,_choose_action,Color("#ede1ff"),Color("#bca4d8"),third,mode == "action_choice")


func _popup(title: String, width: float, dismiss: Callable) -> VBoxContainer:
	_palette = PanelContainer.new()
	_palette.name = "YukiPalette"
	add_child(_palette)
	_palette.custom_minimum_size.x = width
	_palette.add_theme_stylebox_override(&"panel",_texture_skin(FRAME,24,19,17))
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation",7)
	_palette.add_child(list)
	var header := HBoxContainer.new()
	list.add_child(header)
	var label := _label(title,true)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(label)
	_art_button("return","Назад",header,CLOSE_ART,27,dismiss)
	return list


func _option(list: Control, id: String, title: String, icon: Texture2D, action: Callable) -> Button:
	var b := _button(id,title,list,action,false,icon)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override(&"icon_max_width",36)
	b.add_theme_constant_override(&"h_separation",12)
	b.custom_minimum_size.y = 50
	b.add_theme_stylebox_override(&"normal",_skin(Color("#fff2f8"),Color("#e9b5ce")))
	return b


func _options() -> void:
	var list := _popup("Что делает",340,_screen.bind("edit"))
	var kind := _kind(_validate_source(source))
	var blank := kind == "preset" and not _when_set and not _action_chosen and host_id.is_empty() and target_id.is_empty()
	if kind == "cats" or blank:
		_section(list,"Действия")
		_option(list,"spawn","Создаёт кошку",CAT,_switch.bind("cats"))
	if kind != "cats":
		_section(list,"Параметры")
		if kind == "preset":
			var row := HBoxContainer.new()
			list.add_child(row)
			var inset := MarginContainer.new()
			inset.add_theme_constant_override(&"margin_left",10)
			inset.add_theme_constant_override(&"margin_right",8)
			row.add_child(inset)
			_picture(inset,_icon("asleep"),36)
			var sleep := _label(_property("asleep"))
			sleep.size_flags_horizontal = SIZE_EXPAND_FILL
			sleep.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(sleep)
			for value in [true,false]:
				var b := _button("sleep" if value else "wake","Да" if value else "Нет",row,_set_sleep.bind(value),_action_chosen and _sleep_value() == value)
				b.custom_minimum_size = Vector2(63,40)
		if kind == "jump" or blank or (_is_fox(target_id) and not host_id):
			_option(list,"float",_property("gravity_scale") + "   →   0",_icon("gravity_scale"),_switch.bind("jump"))


func _condition_options() -> void:
	var list := _popup("Какое условие?",340,_screen.bind("edit"))
	_option(list,"guard_alive",_guard_name(),_icon("alive"),_set_guard.bind(true))
	if _has_guard():
		_option(list,"guard_clear","Без условия",BIN,_set_guard.bind(false))


func _pick_menu() -> void:
	var kind := _kind(_validate_source(source))
	var question := "Выбери на уровне"
	if mode == "host_pick":
		question = "Когда сработает?"
	elif kind == "cats":
		question = "Кто создаёт кошку?"
	elif kind == "jump":
		question = "Кто прыгнет?"
	elif _action_chosen:
		question = "Кто уснёт?" if _sleep_value() else "Кто проснётся?"
	var list := _popup(question,340,_finish_pick)
	if mode == "host_pick":
		_option(list,"minute","Каждую минуту",_icon("time"),_switch.bind("cats",false))
		_option(list,"jump_event","При прыжке",Art.LEAP,_switch.bind("jump",false))
		var tip := HBoxContainer.new()
		list.add_child(tip)
		_picture(tip,D,34)
		_section(tip,"Или укажи пончик на поляне")
	elif kind == "cats":
		if _draft_before_copy:
			_option(list,"keep_item","Пончик",D,_finish_pick)
			return
		_option(list,"book","Ноутбук",BOOK,_use_book)
		var tip := HBoxContainer.new()
		list.add_child(tip)
		_picture(tip,D,34)
		_section(tip,"Или укажи пончик на поляне")
	else:
		var both := kind == "jump" or (not _action_chosen and not host_id)
		_section(list,"Выбери Луну или лисичку" if both else "Укажи лисичку на поляне")


func _switch(kind: String, action: bool = true) -> void:
	var changed := _kind(_validate_source(source)) != kind
	var guarded := _has_guard()
	for entry in REFERENCES.INDEX:
		if entry.id == kind and _kind(_validate_source(source)) != kind:
			source = entry.source
			if kind == "cats" or (kind == "preset" and not _is_fox(target_id)):
				target_id = ""
	if changed:
		_action_chosen = false
		_when_set = false
		if guarded:
			_set_guard(true)
	if action:
		_action_chosen = true
	# Both actions have exactly one compatible trigger in this slice.
	_when_set = true
	_finish_pick()


func _add_name_field(parent: Control) -> void:
	_name_entry = LineEdit.new()
	_name_entry.text = _script_name
	_name_entry.placeholder_text = "Новый скрипт"
	_name_entry.max_length = 48
	_name_entry.size_flags_horizontal = SIZE_EXPAND_FILL
	_name_entry.add_theme_font_override(&"font", PIXEL)
	_name_entry.add_theme_font_size_override(&"font_size", 13)
	_name_entry.add_theme_color_override(&"font_color", INK)
	_name_entry.add_theme_color_override(&"font_placeholder_color", INK)
	_name_entry.add_theme_stylebox_override(&"normal", _skin(Color.TRANSPARENT,Color.TRANSPARENT,5))
	_name_entry.add_theme_stylebox_override(&"focus", _skin(Color("#fff0f7"),EDGE,5))
	_name_entry.text_changed.connect(_rename_draft)
	_name_entry.text_submitted.connect(func(_value: String): _name_entry.release_focus())
	parent.add_child(_name_entry)


func _rename_draft(value: String) -> void:
	_script_name = value
	_refresh_create()


func _display_name() -> String:
	var cleaned := _script_name.strip_edges()
	return cleaned if not cleaned.is_empty() else "Новый скрипт"


func _refresh_create() -> void:
	var create_button := _controls.get("install") as Button
	if not is_instance_valid(create_button):
		return
	var previous: Dictionary = installed.get(_editing_host,{})
	create_button.disabled = not previous.is_empty() and previous["name"] == _display_name() 		and previous.host == host_id and previous["target"] == target_id and previous["program"] == _validate_source(source)


func _template(parent: Control, entry: Dictionary, color: Color, edge: Color) -> void:
	var tile := _button(entry.id,"",parent,_open_reference.bind(entry))
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	tile.custom_minimum_size.y = 121
	tile.add_theme_stylebox_override(&"normal",_raised(color,edge))
	tile.add_theme_stylebox_override(&"hover",_raised(color.lightened(.3),edge.darkened(.16)))
	tile.add_theme_stylebox_override(&"pressed",_raised(color.darkened(.035),edge))
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	tile.add_child(box)
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation",1)
	var image := _picture(box,_portrait(entry.id),68)
	image.size_flags_horizontal = SIZE_SHRINK_CENTER
	var title := _label(entry.title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(title)


func _show_script_list() -> void:
	var copying := not _item_context.is_empty()
	var keys := installed.keys().filter(func(key): return not copying or installed[key].host != _item_context)
	var shared := {}
	if copying:
		# A pristine copy with no bound target is identical to its template.
		for key in keys.duplicate():
			var item: Dictionary = installed[key]
			for template in REFERENCES.INDEX:
				if item.name == template.title and item.target.is_empty() and item.program == _validate_source(template.source):
					shared[key] = template.id
					keys.erase(key)
					break
	if not keys.is_empty():
		_section(_content,"Мои скрипты")
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size.y = minf(60 * keys.size(),240)
		var bar := scroll.get_v_scroll_bar()
		for state in [&"scroll",&"grabber",&"grabber_highlight",&"grabber_pressed"]:
			var paint := Color("#fae6f0") if state == &"scroll" else Color("#d190b2")
			var style := _skin(paint,paint,4)
			style.content_margin_left = 4
			style.content_margin_right = 4
			bar.add_theme_stylebox_override(state,style)
		_content.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = SIZE_EXPAND_FILL
		scroll.add_child(list)
		for key: String in keys:
			var entry: Dictionary = installed[key]
			var row := HBoxContainer.new()
			row.add_theme_constant_override(&"separation",8)
			list.add_child(row)
			var open := _option(row,"open_" + key,entry.name,_portrait(_kind(entry.program)),_load_script.bind(key))
			open.custom_minimum_size.y = 56
			open.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			open.size_flags_horizontal = SIZE_EXPAND_FILL
			if copying:
				if _can_jump(entry.target):
					_picture(row,F if _is_fox(entry.target) else LUNA,36)
					_section(row,_body(entry.target).record.display_name)
				continue
			var badge := _picture(row,D if entry.host else BOOK,36)
			badge.mouse_filter = MOUSE_FILTER_PASS
			badge.tooltip_text = "Пончик" if entry.host else "Ноутбук"
			var active := bool(entry.enabled)
			var toggle := _button("toggle_" + key,"Вкл." if active else "Выкл.",row,_toggle.bind(key))
			toggle.custom_minimum_size.x = 78
			toggle.size_flags_vertical = SIZE_SHRINK_CENTER
			toggle.add_theme_stylebox_override(&"normal",_skin(Color("#cbf3e5") if active else Color("#f3edf6"),Color("#7bbcaa") if active else Color("#ccbad6"),16))
			toggle.tooltip_text = "Выключить скрипт" if active else "Включить скрипт"
			var trash := _art_button("delete_" + key,"Удалить",row,BIN,30,_delete.bind(key))
			trash.size_flags_vertical = SIZE_SHRINK_CENTER
	_section(_content,"Выбери скрипт" if copying and keys.is_empty() else "Шаблоны")
	var cards := _row()
	_template(cards,REFERENCES.INDEX[0],Color("#f0e5ff"),Color("#bea2df"))
	_template(cards,REFERENCES.INDEX[1],Color("#ffe9da"),Color("#e9ac95"))
	_template(cards,REFERENCES.INDEX[2],Color("#ddf4ff"),Color("#8fbcdb"))
	for key in shared:
		_controls["open_" + key] = _controls[shared[key]]


func _open_reference(entry: Dictionary) -> void:
	_editing_existing = false
	_editing_host = ""
	_script_name = entry.title
	host_id = _item_context
	target_id = ""
	_action_chosen = true
	source = entry.source
	_when_set = true
	_screen("edit")


func _use_book() -> void:
	host_id = ""
	_finish_pick()


func _cancel_copy() -> void:
	_item_context = _copy_origin
	var draft := _draft_before_copy
	if not draft.is_empty():
		_script_name = draft.name
		host_id = draft.host
		target_id = draft.target
		source = draft.source
		_when_set = draft.when
		_action_chosen = draft.action
		_editing_existing = draft.editing
		_editing_host = draft.key
		_draft_before_copy = {}
	_screen("edit")


func _copy_menu() -> void:
	if _draft_before_copy.is_empty():
		_copy_origin = _item_context
		_draft_before_copy = {"name":_script_name,"host":host_id,"target":target_id,
			"source":source,"when":_when_set,"action":_action_chosen,
			"editing":_editing_existing,"key":_editing_host}
	_item_context = host_id
	_screen("home")


func _go_home() -> void:
	if not _draft_before_copy.is_empty():
		_screen("home")
		return
	_item_context = ""
	if _paused_for_pick:
		view.pause_world.finish()
		_paused_for_pick = false
	_screen("home")


func _load_script(host: String) -> void:
	var entry: Dictionary = installed.get(host,{})
	if entry.is_empty():
		return
	host_id = entry.host if not _item_context else _item_context
	target_id = entry["target"]
	_when_set = true
	source = _language.format_program(entry["program"])
	_script_name = entry["name"]
	_action_chosen = true
	_editing_existing = _item_context.is_empty()
	_editing_host = host if _editing_existing else ""
	_screen("edit")


func _complete() -> void:
	var prefix := _code.get_line(_code.get_caret_line()).substr(0, _code.get_caret_column()).to_upper()
	if prefix.strip_edges().begins_with("IF ") and prefix.contains("."):
		_code.add_code_completion_option(CodeEdit.KIND_MEMBER,"IS_ALIVE","IS_ALIVE",Color("#6545a0"))
	elif prefix.contains("ACTOR."):
		if prefix.contains("WHEN") and not prefix.contains("THEN"):
			_code.add_code_completion_option(CodeEdit.KIND_MEMBER,"JUMPED","JUMPED",Color("#925a21"))
		else:
			_code.add_code_completion_option(CodeEdit.KIND_MEMBER,"GRAVITY_SCALE","GRAVITY_SCALE",Color("#6545a0"))
	elif prefix.contains("FOX."):
		_code.add_code_completion_option(CodeEdit.KIND_MEMBER, "IS_ASLEEP", "IS_ASLEEP", Color("#6545a0"))
		if prefix.strip_edges().begins_with("IF ") or (" IF " in prefix and not " THEN " in prefix):
			_code.add_code_completion_option(CodeEdit.KIND_MEMBER, "IS_ALIVE", "IS_ALIVE", Color("#6545a0"))
	elif prefix.contains("SELF.") and prefix.contains("WHEN"):
		_code.add_code_completion_option(CodeEdit.KIND_MEMBER, "DROPPED", "DROPPED", Color("#925a21"))
	elif prefix.strip_edges().ends_with("THEN"):
		for value in ["SPAWN CAT","SET FOX.IS_ASLEEP = ON","SET ACTOR.GRAVITY_SCALE = 0"]:
			_code.add_code_completion_option(CodeEdit.KIND_FUNCTION,value,value)
	_code.update_code_completion_options(true)


func _new_script() -> void:
	_editing_existing = false
	_when_set = false
	_editing_host = ""
	_script_name = ""
	host_id = _item_context
	target_id = ""
	_action_chosen = false
	source = PRESET
	_screen("edit")


func _open_item(host: String) -> void:
	for key in installed:
		if installed[key].host == host:
			_load_script(key)
			return
	_item_context = host
	_new_script()


func _sleep_value() -> bool:
	var result := _language.parse(source)
	return bool(result["program"]["action"]["value"]) if result.ok else true


func _choose_action() -> void:
	if _paused_for_pick:
		_finish_pick()
	_screen("action_choice")


func _set_sleep(value: bool) -> void:
	var program := _validate_source(source)
	program["action"]["value"] = value
	source = _language.format_program(program)
	_action_chosen = true
	_screen("edit")


func _has_guard() -> bool:
	var program := _validate_source(source)
	return not program.is_empty() and not program["condition"].is_empty()


func _guard_name() -> String:
	match _kind(_validate_source(source)):
		"cats": return "Луна жива"
		"jump": return "Участник жив"
	return "Лисичка жива"


func _set_guard(active: bool) -> void:
	var program := _validate_source(source)
	var alias: String = {"cats":"LUNA","jump":"ACTOR","preset":"FOX"}[_kind(program)]
	program["condition"] = {"target":alias,"field":"IS_ALIVE","value":true} if active else {}
	source = _language.format_program(program)
	_screen("edit")


func _open_code() -> void:
	if _paused_for_pick:
		_finish_pick()
	_screen("code")


func _accept_code() -> void:
	var parsed := _validate_source(_code.text)
	if parsed.is_empty():
		_error.text = "Проверь событие и действие"
		return
	if _kind(parsed) == "cats" or (_kind(parsed) == "preset" and not _is_fox(target_id)):
		target_id = ""
	source = _language.format_program(parsed)
	_when_set = true
	_action_chosen = true
	_screen("edit")


func _begin_pick(kind: String) -> void:
	if not _paused_for_pick:
		_paused_for_pick = view.pause_world.begin(Pause.EDITOR, view.layer, view.actor)
		if not _paused_for_pick:
			return
	_screen(kind)


func _finish_pick() -> void:
	if _paused_for_pick:
		view.pause_world.finish()
		_paused_for_pick = false
	_screen("edit")


func _close() -> void:
	_draft_before_copy = {}
	if _paused_for_pick:
		view.pause_world.finish()
		_paused_for_pick = false
	mode = ""
	_hover = ""
	hide()


func _body(id: String) -> Body:
	return view.entities.get_entity(id) as Body


func _is_donut(id: String) -> bool:
	var body := _body(id)
	return is_instance_valid(body) and view._inventory_bodies.get(id) == body and view.hud.item_art_key(id) == "donut"


func _is_fox(id: String) -> bool:
	var body := _body(id)
	return is_instance_valid(body) and body == view._fox and not body.stowed and body.visible


func _kind(program: Dictionary) -> String:
	if program.trigger.kind == "EVERY":
		return "cats"
	return "jump" if program.trigger.event == "JUMPED" else "preset"


func _binding_ok() -> bool:
	if not host_id.is_empty() and not _is_donut(host_id):
		return false
	match _kind(_validate_source(source)):
		"cats": return _when_set
		"jump": return _when_set and _can_jump(target_id)
	return _is_donut(host_id) and _is_fox(target_id)


func _can_jump(id: String) -> bool:
	var body := _body(id)
	return is_instance_valid(body) and (body == view.actor or _is_fox(id)) and body.get_parameter("alive")


func _validate_source(text: String) -> Dictionary:
	var parsed := _language.parse(text)
	if not parsed.ok:
		return {}
	var program: Dictionary = parsed.program
	var action: Dictionary = program.action
	var guard: Dictionary = program.condition
	var alias := "FOX"
	match _kind(program):
		"cats":
			if action.kind != "SPAWN" or program.trigger.minutes != 1:
				return {}
			alias = "LUNA"
		"jump":
			if program.trigger.source != "ACTOR" or action.kind != "SET" or action.target != "ACTOR" or action.field != "GRAVITY_SCALE" or action.value != 0:
				return {}
			alias = "ACTOR"
		_:
			if program.trigger != {"kind":"WHEN","source":"SELF","event":"DROPPED"} or action.kind != "SET" or action.target != "FOX" or action.field != "IS_ASLEEP":
				return {}
	if not guard.is_empty() and (guard.target != alias or guard.field != "IS_ALIVE"):
		return {}
	return program


func _install() -> void:
	if mode != "edit" or not _action_chosen or not _binding_ok():
		return
	var parsed := _validate_source(source)
	if parsed.is_empty():
		return
	var key := _editing_host
	if _editing_existing and not installed.has(key):
		return
	if not _editing_existing:
		if installed.size() >= MAX_INSTALLED:
			return
		key = host_id if not host_id.is_empty() else "BOOK"
		if installed.has(key):
			key += "_" + str(installs)
	var previous: Dictionary = installed.get(key,{})
	if not previous.is_empty():
		_detach(key,previous)
		if previous.program != parsed or previous.target != target_id or previous.host != host_id:
			_release(key)
	var item := _body(host_id)
	var recipient := _body(target_id)
	installed[key] = {"host":host_id,"item":item,"target":target_id,"recipient":recipient,
		"program":parsed,"enabled":previous.get("enabled",true),"name":_display_name(),"elapsed":0.0}
	# The item owns its copy. The notebook indexes that same instance once.
	if is_instance_valid(item):
		if not item.has_meta("yuki_scripts"):
			item.set_meta("yuki_scripts",{})
		item.get_meta("yuki_scripts")[key] = installed[key]
	if previous.get("program",{}) == parsed:
		installed[key].elapsed = previous.elapsed
	if _kind(parsed) == "jump":
		var callback := _jumped.bind(recipient)
		if not recipient.jumped.is_connected(callback):
			recipient.jumped.connect(callback)
	_draft_before_copy = {}
	_item_context = ""
	installs += 1
	_editing_existing = true
	_editing_host = key
	_refresh_create()


func _toggle(key: String) -> void:
	if mode == "home" and installed.has(key):
		installed[key].enabled = not installed[key].enabled
		if not installed[key].enabled:
			_release(key)
		_screen("home")


func _detach(key: String, entry: Dictionary) -> void:
	if is_instance_valid(entry.item) and entry.item.has_meta("yuki_scripts"):
		entry.item.get_meta("yuki_scripts").erase(key)


func _delete(key: String) -> void:
	if mode == "home" and installed.has(key):
		_detach(key,installed[key])
		_release(key)
		installed.erase(key)
		_screen("home")


func _live(entry: Dictionary) -> bool:
	return entry.host.is_empty() or (is_instance_valid(entry.item) and not entry.item.is_queued_for_deletion() and _is_donut(entry.host) and _body(entry.host) == entry.item)


func _passes(entry: Dictionary, subject: Body) -> bool:
	var guard: Dictionary = entry.program.condition
	return entry.enabled and _live(entry) and (guard.is_empty() or guard.value == subject.get_parameter("alive"))


func on_dropped(body: Body) -> void:
	if body.stowed:
		return
	for entry in installed.values():
		if _kind(entry.program) != "preset" or entry.item != body or not _is_fox(entry.target):
			continue
		var fox := _body(entry.target)
		if entry.recipient != fox or not _passes(entry,fox) or not fox.get_parameter("alive") or fox.is_attached() or fox._rider != null or fox.get_world_location_id() != body.get_world_location_id():
			continue
		if fox.set_parameter("asleep",entry.program.action.value):
			runs += 1


func _jumped(body: Body) -> void:
	for key in installed:
		var entry: Dictionary = installed[key]
		if _kind(entry.program) != "jump" or entry.recipient != body or not _passes(entry,body):
			continue
		var id := body.entity_id
		if not floating.has(id):
			var before := body.gravity_scale
			if not body.set_parameter("gravity_scale",entry.program.action.value):
				continue
			floating[id] = {"body":body,"before":before,"revision":body.gravity_revision,"owners":{}}
		floating[id].owners[key] = true
		runs += 1


func _release(key: String) -> void:
	for id in floating.keys():
		var effect: Dictionary = floating[id]
		effect.owners.erase(key)
		if not effect.owners.is_empty():
			continue
		var body: Body = effect.body if is_instance_valid(effect.body) else null
		if is_instance_valid(body) and effect.revision == body.gravity_revision:
			body.set_parameter("gravity_scale",effect.before)
		floating.erase(id)


func tick(dt: float) -> void:
	var room: String = view._location_id()
	if waves.room != room:
		waves.enter(room,_spawn_cat)
	for key in installed.keys():
		var entry: Dictionary = installed[key]
		if not _live(entry):
			_detach(key,entry)
			_release(key)
			installed.erase(key)
		elif _kind(entry.program) == "cats" and _passes(entry,view.actor):
			waves.advance(entry,view.world_clock.sim_delta(dt) * view.world_clock.MINUTES_PER_SIM_SECOND,room,view.route,doors,_spawn_cat)
	for id in floating.keys():
		var effect: Dictionary = floating[id]
		var body: Body = effect.body if is_instance_valid(effect.body) else null
		if not is_instance_valid(body) or effect.revision != body.gravity_revision:
			floating.erase(id)
			continue
		body.motion.vertical_speed = move_toward(body.motion.vertical_speed,0,body.GRAVITY * dt)
		if body == view.actor and not body.has_passenger() and not body.is_attached():
			view.moon.show_weightless(dt,body.motion.elevation)


func _spawn_cat(id: String) -> bool:
	for i in 24:
		var point: Vector2 = view.actor.position + Vector2.from_angle((i + waves.serial * 3) * TAU / 12) * (78 if i < 12 else 103)
		if absf(point.x - view.actor.position.x) < 67.0 and point.y < view.actor.position.y:
			continue
		if not view._can_drop_at(view.actor,point,0.0) or view._spawn_is_occupied(point,0.0):
			continue
		var cat: Body = view.spawn_entity({"id":id,"category":"cat","label":"Кошка","material":"FABRIC"},point,0.0)
		if cat == null:
			continue
		cat.reparent(view.layer,true)
		cat._marker.hide()
		cat.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		cat.self_modulate.a = 0
		var art := Sprite2D.new()
		art.texture = Art.SPAWN_CAT
		art.scale = Vector2.ONE * .31
		art.position.y = -28
		cat.add_child(art)
		var shadow := Sprite2D.new()
		shadow.texture = view._tree_contact_shadow()
		shadow.scale = Vector2(.65,.55)
		cat.add_child(shadow)
		shadow.show_behind_parent = true
		runs += 1
		return true
	return false


func _candidate(point: Vector2) -> String:
	if not point.is_finite() or not view.hud.hit(point).is_empty() or (_shell.visible and _shell.get_global_rect().has_point(point)) or (is_instance_valid(_palette) and _palette.get_global_rect().has_point(point)):
		return ""
	var id: String = view.world_hit(point)
	var kind := _kind(_validate_source(source))
	if mode == "host_pick" or kind == "cats":
		if _draft_before_copy and id != _item_context:
			return ""
		if _is_donut(id) and view._body_reachable(_body(id)):
			return id
	elif mode == "fox_pick":
		if id == "LUNA":
			id = view.actor.entity_id
		if _is_fox(id) or ((kind == "jump" or (not _action_chosen and not host_id)) and _can_jump(id)):
			return id
	return ""


func route(event: InputEvent) -> bool:
	var key: Key = KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = view._event_key(event)
	if has_focus_mode():
		if event is InputEventMouse:
			_refresh_card_pluses(event.position)
		if key == KEY_ESCAPE:
			if mode in ["action_choice","condition_choice"]:
				_screen("edit")
			elif _paused_for_pick:
				_finish_pick()
			elif not _draft_before_copy.is_empty():
				_cancel_copy()
			else:
				_close()
			get_viewport().set_input_as_handled()
		elif mode in ["action_choice","condition_choice"] and event is InputEventMouseButton and event.pressed and not _palette.get_global_rect().has_point(event.position):
			_screen("edit")
			get_viewport().set_input_as_handled()
		elif mode in ["host_pick","fox_pick"] and event is InputEventMouse:
			_hover = _candidate(event.position)
			queue_redraw()
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not _hover.is_empty():
				if mode == "host_pick":
					host_id = _hover
					if _kind(_validate_source(source)) != "preset":
						source = PRESET
						_action_chosen = false
						if not _is_fox(target_id):
							target_id = ""
				elif _kind(_validate_source(source)) == "cats":
					host_id = _hover
				else:
					target_id = _hover
					if target_id == view.actor.entity_id and _kind(_validate_source(source)) != "jump":
						source = REFERENCES.FLOATING
						_when_set = false
				_finish_pick()
				get_viewport().set_input_as_handled()
		return true
	if key not in [KEY_ENTER,KEY_KP_ENTER,KEY_E] or not view._can_use_scene_controls(key != KEY_E) 			or view.hud.catalog_open or view.hud.active_tool() != "laptop" or not view.tool_is_carried("laptop") 			or not view._drag_id.is_empty():
		return false
	view.fire.cancel_windup()
	_item_context = ""
	if key == KEY_E:
		var point: Vector2 = view._aim_pointer
		if not point.is_finite():
			point = get_viewport().get_mouse_position()
		var id: String = view.world_hit(point) if view.hud.hit(point).is_empty() else ""
		if _is_donut(id) and view._body_reachable(_body(id)):
			_open_item(id)
	else:
		host_id = ""
		target_id = ""
		_screen("home")
	get_viewport().set_input_as_handled()
	return true


func _draw() -> void:
	if _hover.is_empty():
		return
	var art: Sprite2D = view._visual_for_target("LUNA" if _hover == view.actor.entity_id else _hover)
	if not is_instance_valid(art):
		return
	var r := (art.get_global_transform_with_canvas() * art.get_rect()).grow(6)
	for edge in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var c: Vector2 = r.get_center() - r.size * edge * .5
		draw_line(c,c+Vector2(edge.x*12,0),Color("#8d4771"),4.0,true)
		draw_line(c,c+Vector2(0,edge.y*12),Color("#8d4771"),4.0,true)
		draw_line(c,c+Vector2(edge.x*11,0),Color("#ffdded"),2.0,true)
		draw_line(c,c+Vector2(0,edge.y*11),Color("#ffdded"),2.0,true)
