extends Control
## One actual template slot and the shared bank. No independent stock.
signal template_requested(token_id: String)
signal return_requested
signal dismissed
const Scanner = preload("res://ui/meadows_slice/meadow_scanner_panel.gd")
const Properties = preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
const ART = preload("res://assets/meadows_slice/ui/tools/showcase/stamp.webp")
const SIZE := Vector2(560,350)
var preview_art:Texture2D
var _frame: Control
var _grid: GridContainer
var _slot: Button
var _entries: Array[Dictionary] = []
var _current: Dictionary = {}
var _can_return := false
var _revision := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = Theme.new()
	var tooltip := _box(Color("#f4fcff"),Scanner.EDGE)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: tooltip.set_content_margin(side,8)
	theme.set_stylebox("panel","TooltipPanel",tooltip)
	theme.set_color("font_color","TooltipLabel",Scanner.INK)
	theme.set_font_size("font_size","TooltipLabel",14)
	_frame = Scanner.GlassFrame.new()
	_frame.size = SIZE
	add_child(_frame)
	resized.connect(_fit)
	_fit()
	_place(_label("Штамп реальности",19),Rect2(27,16,420,40))
	var x := _button("×")
	_place(x,Rect2(501,21,34,32))
	x.pressed.connect(func(): dismissed.emit())
	_place(_label("Штамп",13),Rect2(29,70,170,24))
	_place(_label("Банк свойств",13),Rect2(230,70,295,24))
	var art := TextureRect.new()
	art.texture = preview_art if preview_art!=null else ART
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(art,Rect2(62,99,110,110))
	_slot = _button("")
	_place(_slot,Rect2(79,222,76,76))
	_slot.expand_icon = true
	_slot.set_drag_forwarding(_get_drag.bind("slot",""),_accept.bind("slot"),_drop.bind("slot"))
	var bank := Panel.new()
	bank.add_theme_stylebox_override("panel",_box(Color("#e3f2f9"),Color("#acd4e6")))
	_place(bank,Rect2(222,99,310,226))
	bank.set_drag_forwarding(Callable(),_accept.bind("bank"),_drop.bind("bank"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(scroll,Rect2(235,111,284,207))
	scroll.set_drag_forwarding(Callable(),_accept.bind("bank"),_drop.bind("bank"))
	var bar := scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll",_box(Color("#e1f1f8"),Color("#e1f1f8")))
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		bar.add_theme_stylebox_override(state,_box(Color("#92bed5"),Scanner.EDGE))
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation",7)
	_grid.add_theme_constant_override("v_separation",7)
	scroll.add_child(_grid)
	hide()

func present(tokens: Array[Dictionary], current: Dictionary = {}, removable := false) -> void:
	_revision += 1
	_entries = tokens.duplicate(true)
	_current = current.duplicate(true)
	_can_return = removable
	_slot.icon = Properties.icon(str(current.get("ability_id","")))
	_slot.tooltip_text = _tooltip(current) if not current.is_empty() else "Перетащите свойство"
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for entry in _entries:
		var tile := _button("")
		tile.custom_minimum_size = Vector2(62,62)
		tile.expand_icon = true
		tile.icon = Properties.icon(entry.ability_id)
		tile.tooltip_text = _tooltip(entry)
		var token: String = entry.id
		tile.modulate = Color.WHITE if entry.available else Color(1,1,1,.48)
		tile.set_drag_forwarding(_get_drag.bind("bank",token),_accept.bind("bank"),_drop.bind("bank"))
		_grid.add_child(tile)
	for i in range(maxi(0,12-_entries.size())):
		var empty := _button("")
		empty.custom_minimum_size = Vector2(62,62)
		empty.mouse_default_cursor_shape = Control.CURSOR_ARROW
		empty.set_drag_forwarding(Callable(),_accept.bind("bank"),_drop.bind("bank"))
		_grid.add_child(empty)
	show()

func _tooltip(entry: Dictionary) -> String:
	var info: Array = Properties.ROWS.get(entry.get("ability_id",""),["",""])
	return "%s\n%s" % [info[0],info[1]]

func _get_drag(_p: Vector2, side: String, token: String) -> Variant:
	var row := _current if side == "slot" and _can_return else {}
	if side == "bank":
		for entry in _entries:
			if entry.id == token and entry.available: row = entry
	if row.is_empty(): return null
	var ghost := TextureRect.new()
	ghost.texture = Properties.icon(row.ability_id)
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.size = Vector2(54,54)
	set_drag_preview(ghost)
	return {"stamp_revision":_revision,"side":side,"token":row.id}

func _accept(_p: Vector2, data: Variant, side: String) -> bool:
	if not data is Dictionary or data.get("stamp_revision",-1) != _revision: return false
	if side == "slot": return data.get("side") == "bank" and _current.is_empty()
	return data.get("side") == "slot" and _can_return and not _current.is_empty()

func _drop(p: Vector2, data: Variant, side: String) -> void:
	if not _accept(p,data,side): return
	if side == "slot": template_requested.emit(data.token)
	else: return_requested.emit()

func _fit() -> void:
	var ratio := maxf(.1,minf(1.0,minf((size.x-26)/SIZE.x,(size.y-24)/SIZE.y)))
	_frame.scale = Vector2.ONE*ratio
	_frame.position = ((size-SIZE*ratio)*.5).round()

func _place(c: Control, rect: Rect2) -> void:
	_frame.add_child(c)
	c.position = rect.position
	c.size = rect.size

func _label(words: String, px: int) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_override("font",Scanner.PIXEL)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",Scanner.INK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _box(fill: Color, edge: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = edge
	b.set_corner_radius_all(8)
	b.set_border_width_all(1)
	return b

func _button(words: String) -> Button:
	var b := Button.new()
	b.text = words
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",Scanner.PIXEL)
	b.add_theme_color_override("font_color",Scanner.INK)
	b.add_theme_stylebox_override("normal",_box(Color("#f4fcff"),Scanner.EDGE))
	b.add_theme_stylebox_override("hover",_box(Color("#d1ecfb"),Color("#65a9c8")))
	b.add_theme_stylebox_override("pressed",_box(Color("#b8e3f1"),Scanner.EDGE))
	return b
