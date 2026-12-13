extends Control
## Thin alpha adapter: one real notebook script, attached to one physical donut.
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const Language = preload("res://scripts/runtime2d/yuki_script_language_v1.gd")
const Pause = preload("res://scripts/runtime2d/system_pause_2d.gd")
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const PRESET := "WHEN SELF.DROPPED\n   THEN SET FOX.IS_ASLEEP = ON"
const INK := Color("#48283c")
const ROSE := Color("#f3a5c5")
const WHITE := Color("#fffafd")
const EDGE := Color("#d28ba9")
const F = preload("res://assets/meadows_slice/ui/hack/fox-portrait.png")
const D = preload("res://assets/meadows_slice/ui/inventory/items/donut.webp")
const SLEEP_ICON = preload("res://assets/meadows_slice/ui/notebook/sleep.svg")
const WAKE_ICON = preload("res://assets/meadows_slice/ui/notebook/wake.svg")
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
var _reference: Dictionary = {}


func setup(world: Node, hud_layer: CanvasLayer) -> void:
	view = world
	hud_layer.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 32
	_shell.name = "NotebookWindow"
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


func _card(id: String, caption: String, value: String, parent: HBoxContainer, action: Callable,
		fill: Color, edge: Color, art: Texture2D, picking: bool) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 3)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(column)
	_hover_cards[id] = column
	var button := _button(id,"",column,action)
	button.custom_minimum_size = Vector2(0,62)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.add_theme_stylebox_override(&"normal", _skin(fill,edge.darkened(.15) if picking else edge))
	button.add_theme_stylebox_override(&"disabled", _skin(fill,edge))
	button.add_theme_stylebox_override(&"hover", _skin(fill.darkened(.035),edge.darkened(.14)))
	button.add_theme_stylebox_override(&"pressed", _skin(fill.darkened(.065),edge))
	var inner := HBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 12
	inner.offset_right = -12
	inner.offset_top = 7
	inner.offset_bottom = -7
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_theme_constant_override(&"separation", 9)
	inner.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(inner)
	if art != null:
		var icon := TextureRect.new()
		icon.name = "ValueIcon"
		icon.texture = art
		icon.custom_minimum_size = Vector2(33,33)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		inner.add_child(icon)
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = SIZE_EXPAND_FILL
	labels.add_theme_constant_override(&"separation", 1)
	labels.mouse_filter = MOUSE_FILTER_IGNORE
	inner.add_child(labels)
	var top := _label(caption)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.add_theme_font_size_override(&"font_size", 13)
	top.add_theme_color_override(&"font_color",edge.darkened(.42))
	labels.add_child(top)
	var bottom := _label(value)
	bottom.mouse_filter = MOUSE_FILTER_IGNORE
	bottom.add_theme_font_size_override(&"font_size", 15 if id == "when" else 17)
	bottom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	labels.add_child(bottom)
	var more := _label("⌄")
	more.mouse_filter = MOUSE_FILTER_IGNORE
	more.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(more)

	if mode != "edit":
		return
	var lane := CenterContainer.new()
	lane.custom_minimum_size.y = 29
	lane.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(lane)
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
	var arrow := _label("→")
	arrow.custom_minimum_size.y = 62
	arrow.size_flags_vertical = SIZE_SHRINK_BEGIN
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(arrow)


func _layout_window() -> void:
	var w := minf(812.0 if mode in ["edit","host_pick","fox_pick","code","action_choice","condition_choice","reference"] else 684.0, size.x - 24.0)
	_shell.custom_minimum_size.x = maxf(290.0,w)
	_shell.reset_size()
	var y := 138.0 if mode == "home" else maxf(12.0, size.y - _shell.size.y - (52.0 if mode in ["host_pick","fox_pick"] else 72.0))
	_shell.position = Vector2(roundf((size.x - _shell.size.x) * .5), y)
	queue_redraw()


func _screen(next: String) -> void:
	mode = next
	_hover = ""
	_controls.clear()
	_hover_cards.clear()
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	show()
	var title := _title_bar()
	if mode in ["home","reference"]:
		if mode == "reference":
			_button("back","‹",title,_go_home).tooltip_text = "Мои скрипты"
		var heading := _label(_reference.get("title","Ноутбук") if mode == "reference" else "Ноутбук",true)
		heading.size_flags_horizontal = SIZE_EXPAND_FILL
		title.add_child(heading)
	else:
		_button("back","‹",title,_go_home).tooltip_text = "Мои скрипты"
		_add_name_field(title)
	if mode in ["edit","host_pick","fox_pick"]:
		_art_button("code","Код",title,CODE_ART,30,_open_code)
	_art_button("close","Закрыть",title,CLOSE_ART,30,_close)
	match mode:
		"home":
			_show_script_list()
		"reference":
			_show_reference()
		"edit","host_pick","fox_pick","action_choice","condition_choice":
			_show_draft_cards()
			var footer := _row()
			match mode:
				"host_pick","fox_pick":
					var question := "Какой предмет бросить?" if mode == "host_pick" else ("Выбери на уровне" if not _action_chosen else ("Кто уснёт?" if _sleep_value() else "Кто проснётся?"))
					var hint := _label(question)
					hint.size_flags_horizontal = SIZE_EXPAND_FILL
					footer.add_child(hint)
					_button("cancel_pick","Отмена",footer,_finish_pick)
				"action_choice":
					_button("sleep","Засыпает",footer,_set_sleep.bind(true))
					_button("wake","Просыпается",footer,_set_sleep.bind(false))
					_button("return","Назад",footer,_screen.bind("edit"))
				"condition_choice":
					footer.add_child(_label("Какое условие?"))
					_button("guard_alive","Лисичка жива",footer,_set_guard.bind(true))
					if _has_guard():
						_button("guard_clear","Без условия",footer,_set_guard.bind(false))
					_button("return","Назад",footer,_screen.bind("edit"))
				_:
					_condition_button(footer,_screen.bind("condition_choice"),_has_guard())
					var spacer := Control.new()
					spacer.size_flags_horizontal = SIZE_EXPAND_FILL
					footer.add_child(spacer)
					if _action_chosen and _binding_ok():
						_script_primary(footer)
		"code":
			_code = CodeEdit.new()
			_code.text = source
			_code.custom_minimum_size.y = 115
			_code.gutters_draw_line_numbers = true
			_code.indent_automatic = true
			_code.indent_use_spaces = true
			_code.indent_size = 3
			_code.add_theme_color_override(&"font_color", INK)
			_code.add_theme_stylebox_override(&"normal", _skin(Color("#fcf6fa"), EDGE))
			var colors := CodeHighlighter.new()
			for word in ["WHEN","IF","THEN","EVERY","MIN"]:
				colors.add_keyword_color(word,Color("#a23176"))
			for word in ["SELF","FOX"]:
				colors.add_keyword_color(word,Color("#226385"))
			colors.add_keyword_color("DROPPED",Color("#925a21"))
			colors.add_keyword_color("SET",Color("#157568"))
			colors.add_member_keyword_color("IS_ASLEEP",Color("#6545a0"))
			colors.add_member_keyword_color("IS_ALIVE",Color("#6545a0"))
			colors.add_keyword_color("ON",Color("#187657"))
			colors.add_keyword_color("OFF",Color("#187657"))
			_code.syntax_highlighter = colors
			_code.code_completion_enabled = true
			_code.code_completion_prefixes = ["."]
			_code.code_completion_requested.connect(_complete)
			_content.add_child(_code)
			var footer := _row()
			_error = _label("")
			_error.size_flags_horizontal = SIZE_EXPAND_FILL
			footer.add_child(_error)
			_button("done","Готово",footer,_accept_code,true)
	_layout_window.call_deferred()


func _condition_button(parent: Control, action: Callable, enabled: bool) -> void:
	var caption := "Если лисичка жива" if enabled else "Новое условие"
	var button := _button("condition",caption,parent,action)
	button.add_theme_stylebox_override(&"normal", _skin(Color("#edf5ff"),Color("#b6cee3")))
	button.add_theme_stylebox_override(&"hover", _skin(Color("#e3efff"),Color("#97bad6")))


func _show_draft_cards() -> void:
	var row := _row()
	var source_chosen := _is_donut(host_id)
	var recipient_chosen := _is_fox(target_id)
	var when_text := "Бросаешь пончик" if source_chosen else ("—" if mode == "host_pick" else "Когда сработает?")
	var action_value := "Засыпает" if _sleep_value() else "Просыпается"
	var then_text := action_value if _action_chosen else "Что делает?"
	var target_value := "Лисичка" if recipient_chosen else ("—" if mode == "fox_pick" else "Кто это делает?")
	var action_icon: Texture2D = (SLEEP_ICON if _sleep_value() else WAKE_ICON) if _action_chosen else null
	_card("when","Когда",when_text,row,_begin_pick.bind("host_pick"),Color("#fff0f5"),Color("#d89eb9"),D if source_chosen else null,mode == "host_pick")
	_card_arrow(row)
	_card("target","Кто",target_value,row,_begin_pick.bind("fox_pick"),Color("#eaf7ef"),Color("#91c4b0"),F if recipient_chosen else null,mode == "fox_pick")
	_card_arrow(row)
	_card("then","Действие",then_text,row,_choose_action,Color("#f4eefc"),Color("#bca4d8"),action_icon,mode == "action_choice")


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
	var previous: Dictionary = installed.get(host_id,{})
	create_button.disabled = not previous.is_empty() and previous["name"] == _display_name() 		and previous["target"] == target_id and previous["program"] == _validate_source(source)


func _show_script_list() -> void:
	var header := _row()
	var title := _label("Мои скрипты")
	title.add_theme_font_size_override(&"font_size",20)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)
	_art_button("new","Новый скрипт",header,PLUS_ART,45,_new_script)
	_divide()
	if not installed.is_empty():
		var scroller := ScrollContainer.new()
		scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroller.custom_minimum_size.y = minf(49.0 * installed.size(), 196.0)
		_content.add_child(scroller)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = SIZE_EXPAND_FILL
		scroller.add_child(list)
		for host: String in installed:
			var entry: Dictionary = installed[host]
			var row := HBoxContainer.new()
			row.add_theme_constant_override(&"separation",7)
			list.add_child(row)
			var open := _script_tile("open_" + host,entry["name"],row,_load_script.bind(host))
			open.size_flags_horizontal = SIZE_EXPAND_FILL
			var active := bool(entry["enabled"])
			var toggle := _button("toggle_" + host,"Вкл." if active else "Выкл.",row,_toggle.bind(host),true)
			toggle.tooltip_text = "Выключить скрипт" if active else "Включить скрипт"
			_button("delete_" + host,"Удалить",row,_delete.bind(host))
		_divide()
	var shelf := ScrollContainer.new()
	shelf.name = "YukiScripts"
	shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shelf.custom_minimum_size.y = 198.0 if not installed.is_empty() else 300.0
	var bar := shelf.get_v_scroll_bar()
	var track := _skin(Color("#fae6f0"),Color("#fae6f0"),4)
	track.content_margin_left = 3
	track.content_margin_right = 3
	bar.add_theme_stylebox_override(&"scroll",track)
	var thumb := _skin(Color("#dda6c0"),Color("#cd92af"),4)
	thumb.content_margin_left = 3
	thumb.content_margin_right = 3
	for grip in [&"grabber",&"grabber_highlight",&"grabber_pressed"]:
		bar.add_theme_stylebox_override(grip,thumb)
	_content.add_child(shelf)
	var cards := VBoxContainer.new()
	cards.size_flags_horizontal = SIZE_EXPAND_FILL
	shelf.add_child(cards)
	_script_tile("preset","Сонная лисичка",cards,_new_from_preset)
	for entry: Dictionary in REFERENCES.INDEX:
		_script_tile("reference_" + entry["id"],entry["title"],cards,_open_reference.bind(entry),entry["icon"])



func _divide() -> void:
	var line := ColorRect.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.color = Color("#dfafc5")
	line.custom_minimum_size.y = 1
	_content.add_child(line)


func _script_tile(id: String, label: String, parent: Control, action: Callable, art: Texture2D = F) -> Button:
	var tile := _button(id,label,parent,action,false,art)
	tile.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tile.custom_minimum_size.y = 44
	tile.add_theme_constant_override(&"icon_max_width",34)
	tile.add_theme_constant_override(&"h_separation",11)
	tile.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var normal := _skin(Color("#fff1f7"),Color("#dcabc2"),8)
	normal.content_margin_right = 38
	var hover := _skin(Color("#fce0ed"),Color("#cf92b0"),8)
	hover.content_margin_right = 38
	tile.add_theme_stylebox_override(&"normal",normal)
	tile.add_theme_stylebox_override(&"hover",hover)
	var arrow := _label("→")
	arrow.mouse_filter = MOUSE_FILTER_IGNORE
	arrow.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	arrow.offset_left = -29
	arrow.offset_right = -7
	arrow.offset_top = -10
	arrow.offset_bottom = 10
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tile.add_child(arrow)
	return tile


func _open_reference(entry: Dictionary) -> void:
	_reference = entry
	_screen("reference")


func _show_reference() -> void:
	var row := _row()
	_reference_card(row,"Когда",_reference["when"],Color("#fff0f5"),Color("#d89eb9"))
	_card_arrow(row)
	_reference_card(row,"Кто",_reference["who"],Color("#eaf7ef"),Color("#91c4b0"))
	_card_arrow(row)
	_reference_card(row,"Действие",_reference["action"],Color("#f4eefc"),Color("#bca4d8"))
	var description := _label(_reference["description"])
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(description)
	var status := _label("На Лугах пока только просмотр")
	status.add_theme_color_override(&"font_color",Color("#795869"))
	status.add_theme_font_size_override(&"font_size",13)
	_content.add_child(status)


func _reference_card(row: HBoxContainer, caption: String, text: String, fill: Color, edge: Color) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", _skin(fill,edge,8))
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	card.custom_minimum_size = Vector2(138,70)
	row.add_child(card)
	var labels := VBoxContainer.new()
	card.add_child(labels)
	var top := _label(caption)
	top.add_theme_font_size_override(&"font_size",13)
	top.add_theme_color_override(&"font_color",edge.darkened(.42))
	labels.add_child(top)
	var value := _label(text)
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	labels.add_child(value)


func _go_home() -> void:
	if _paused_for_pick:
		view.pause_world.finish()
		_paused_for_pick = false
	_screen("home")


func _load_script(host: String) -> void:
	var entry: Dictionary = installed.get(host,{})
	if entry.is_empty():
		return
	host_id = host
	target_id = entry["target"]
	source = _language.format_program(entry["program"])
	_script_name = entry["name"]
	_action_chosen = true
	_editing_existing = true
	_editing_host = host
	_screen("edit")


func _complete() -> void:
	var prefix := _code.get_line(_code.get_caret_line()).substr(0, _code.get_caret_column()).to_upper()
	if prefix.contains("FOX."):
		_code.add_code_completion_option(CodeEdit.KIND_MEMBER, "IS_ASLEEP", "IS_ASLEEP", Color("#6545a0"))
		if prefix.strip_edges().begins_with("IF ") or (" IF " in prefix and not " THEN " in prefix):
			_code.add_code_completion_option(CodeEdit.KIND_MEMBER, "IS_ALIVE", "IS_ALIVE", Color("#6545a0"))
	elif prefix.contains("SELF.") and prefix.contains("WHEN"):
		_code.add_code_completion_option(CodeEdit.KIND_MEMBER, "DROPPED", "DROPPED", Color("#925a21"))
	_code.update_code_completion_options(true)


func _new_script() -> void:
	_editing_existing = false
	_editing_host = ""
	_script_name = ""
	host_id = ""
	target_id = ""
	_action_chosen = false
	source = PRESET
	_screen("edit")


func _new_from_preset() -> void:
	_editing_existing = false
	_editing_host = ""
	_script_name = "Сонная лисичка"
	host_id = ""
	target_id = ""
	_action_chosen = true
	source = PRESET
	_screen("edit")


func _open_item(host: String) -> void:
	if installed.has(host):
		_load_script(host)
	else:
		_editing_existing = false
		_editing_host = ""
		_script_name = ""
		host_id = host
		target_id = ""
		source = PRESET
		_action_chosen = false
		_screen("edit")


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


func _set_guard(active: bool) -> void:
	var program := _validate_source(source)
	program["condition"] = {"target":"FOX","field":"IS_ALIVE","value":true} if active else {}
	source = _language.format_program(program)
	_screen("edit")


func _open_code() -> void:
	if _paused_for_pick:
		_finish_pick()
	_screen("code")


func _accept_code() -> void:
	var parsed := _validate_source(_code.text)
	if parsed.is_empty():
		_error.text = "Здесь доступны бросок пончика и сон лисички"
		return
	source = _language.format_program(parsed)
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


func _binding_ok() -> bool:
	return _is_donut(host_id) and _is_fox(target_id)


func _validate_source(text: String) -> Dictionary:
	var parsed := _language.parse(text)
	if not parsed.ok:
		return {}
	var program: Dictionary = parsed.program
	var guard: Dictionary = program.condition
	var action: Dictionary = program.action
	if program.trigger != {"kind":"WHEN","source":"SELF","event":"DROPPED"} 			or action.get("kind") != "SET" or action.get("target") != "FOX" or action.get("field") != "IS_ASLEEP":
		return {}
	if not guard.is_empty() and (guard.target != "FOX" or guard.field != "IS_ALIVE"):
		return {}
	return program


func _install() -> void:
	if mode != "edit" or not _action_chosen or not _binding_ok() or (not installed.has(host_id) and installed.size() >= MAX_INSTALLED):
		return
	var parsed := _validate_source(source)
	if parsed.is_empty():
		return
	var previous: Dictionary = installed.get(host_id,{})
	var active := bool(previous.get("enabled",true)) if _editing_existing else true
	installed[host_id] = {"target":target_id,"program":parsed,"enabled":active,"name":_display_name()}
	installs += 1
	_editing_existing = true
	_editing_host = host_id
	_refresh_create()


func _toggle(host: String) -> void:
	if mode == "home" and _is_donut(host) and installed.has(host):
		installed[host]["enabled"] = not installed[host]["enabled"]
		_screen("home")


func _delete(host: String) -> void:
	if mode == "home":
		installed.erase(host)
		_screen("home")


func on_dropped(body: Body) -> void:
	var id := body.entity_id
	var entry: Dictionary = installed.get(id,{})
	if entry.is_empty() or not entry["enabled"] or not _is_donut(id) or body.stowed:
		return
	var target: String = entry["target"]
	if not _is_fox(target):
		return
	var fox := _body(target)
	if not fox.get_parameter("alive") or fox.is_attached() or fox._rider != null 			or fox.get_world_location_id() != body.get_world_location_id():
		return
	var guard: Dictionary = entry["program"]["condition"]
	if not guard.is_empty() and guard["value"] != fox.get_parameter("alive"):
		return
	var action: Dictionary = entry["program"]["action"]
	if fox.set_parameter("asleep",action["value"]):
		runs += 1


func _candidate(point: Vector2) -> String:
	if not point.is_finite() or not view.hud.hit(point).is_empty() or _shell.get_global_rect().has_point(point):
		return ""
	var id: String = view.world_hit(point)
	if mode == "host_pick" and _is_donut(id) and view._body_reachable(_body(id)) \
			and (not _editing_existing or id == _editing_host):
		return id
	if mode == "fox_pick" and _is_fox(id):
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
			if _paused_for_pick:
				_finish_pick()
			else:
				_close()
			get_viewport().set_input_as_handled()
		elif mode in ["host_pick","fox_pick"] and event is InputEventMouse:
			_hover = _candidate(event.position)
			queue_redraw()
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not _hover.is_empty():
				if mode == "host_pick":
					host_id = _hover
				else:
					target_id = _hover
				_finish_pick()
				get_viewport().set_input_as_handled()
		return true
	if key not in [KEY_ENTER,KEY_KP_ENTER,KEY_E] or not view._can_use_scene_controls() 			or view.hud.catalog_open or view.hud.active_tool() != "laptop" or not view.tool_is_carried("laptop") 			or not view._drag_id.is_empty():
		return false
	view.fire.cancel_windup()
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
	var art: Sprite2D = view._visual_for_target(_hover)
	if not is_instance_valid(art):
		return
	var r := (art.get_global_transform_with_canvas() * art.get_rect()).grow(6)
	for edge in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var c: Vector2 = r.get_center() - r.size * edge * .5
		draw_line(c,c+Vector2(edge.x*12,0),Color("#8d4771"),4.0,true)
		draw_line(c,c+Vector2(0,edge.y*12),Color("#8d4771"),4.0,true)
		draw_line(c,c+Vector2(edge.x*11,0),Color("#ffdded"),2.0,true)
		draw_line(c,c+Vector2(0,edge.y*11),Color("#ffdded"),2.0,true)
