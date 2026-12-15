extends CenterContainer
## Presentation only: the caller owns permissions, the bank and the actual transfer.
signal canceled
signal extract_requested(target_id: String, ability_id: String)
signal embed_requested(target_id: String, ability_id: String)

const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const INK := Color("#143744")
const FADE := Color("#4a7481")
const HAZE := Color("#f2feff")
const EDGE := Color("#89dce4")
const WASH := Color("#d6edf0")
const AQUA := Color("#6df2e5")
const STEEL := Color("#176b77")

var _target_id := ""
var _target_name: Label
var _target_art: TextureRect
var _scan: ScanGlass
var _target_rows: VBoxContainer
var _bank_rows: VBoxContainer
var _take: Button
var _give: Button
var _selected_id := ""
var _selected_side := -1
var _entries: Array[Dictionary] = []
var _close: Button
var _origin: Control


class ScanGlass extends Control:
	var active := false
	var _seconds := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if active and is_visible_in_tree():
			_seconds = fposmod(_seconds + delta, 3.2)
			queue_redraw()

	func _draw() -> void:
		var c := size * .5
		var r := size.x * .5 - 9.0
		draw_arc(c,r,0.0,TAU,90,Color("#4de6ee46"),8,true)
		draw_arc(c,r,0.0,TAU,90,Color("#ddffff"),1,true)
		draw_arc(c,r-6.0,.2,1.35,22,Color("#64e8e94d"),2,true)
		draw_arc(c,r-5.0,3.8,5.75,22,Color("#b9fff5af"),2,true)
		for i: int in 24:
			var u := Vector2.from_angle(i * TAU / 24.0)
			draw_line(c + u * (r-3.0),c + u * (r-8.0 if i % 6 == 0 else r-5.0),
				Color("#c2fff5" if i % 6 == 0 else "#93d9e369"),1.0,true)
		if not active:
			return
		var vertical := lerpf(-r+10.0,r-10.0,_seconds/3.2)
		for i: int in 9:
			var y := vertical - i
			var reach := sqrt(maxf(0.0,pow(r-8.0,2)-y*y))
			if reach > 0.0:
				draw_line(c + Vector2(-reach,y),c + Vector2(reach,y),
					Color(.58,1.0,.96,.8 if i == 0 else (9-i)*.024),1.0,true)


class SkillGlyph extends Control:
	func _ready() -> void:
		custom_minimum_size = Vector2(26,26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * .5
		var s := 6.0
		draw_polyline(PackedVector2Array([c + Vector2(-s,0),c + Vector2(-s/2,-s),
			c + Vector2(s/2,-s),c + Vector2(s,0),c + Vector2(s/2,s),c + Vector2(-s/2,s),c + Vector2(-s,0)]),
			Color("#268a91"),1.25,true)
		draw_circle(c,1.7,Color("#38bfb8"),true,-1,true)


class LensBed extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * .5
		var r := size.x * .5 - 5.0
		draw_circle(c,r+5.0,Color("#b1dbe2"),true,-1,true)
		draw_circle(c,r,Color("#faffff"),true,-1,true)
		draw_circle(c,r-3.5,Color("#7fa8b4"),true,-1,true)
		draw_circle(c,r-7.5,Color("#143c4b"),true,-1,true)
		draw_circle(c+Vector2(0,3),r-13.0,Color("#174c5c"),true,-1,true)
		draw_circle(c+Vector2(0,7),r-21.0,Color("#1c5766"),true,-1,true)
		draw_arc(c,r-14.0,3.65,5.14,25,Color("#507c8c"),4.0,true)
		for i: int in range(-4,5):
			var y := i*15.0
			var reach := sqrt(maxf(0.0,pow(r-11.0,2)-y*y))
			draw_line(c + Vector2(-reach,y),c + Vector2(reach,y),Color("#8ee7f419"),1,true)


class Trace extends Control:
	var direction := 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * .5
		var tint := Color("#159ca7") if direction != 0 else Color("#81b4c0")
		draw_line(Vector2(0,c.y),Vector2(size.x,c.y),tint,1.0,true)
		draw_circle(Vector2(2,c.y),2.0,tint,true,-1,true)
		draw_circle(Vector2(size.x-2,c.y),2.0,tint,true,-1,true)
		draw_circle(c,13.0,Color("#dcfaf7"),true,-1,true)
		draw_circle(c,13.0,tint,false,1.0,true)
		if direction != 0:
			var d := float(direction)
			draw_line(c+Vector2(-6*d,0),c+Vector2(6*d,0),tint,1.6,true)
			draw_polyline(PackedVector2Array([c+Vector2(1*d,-4),c+Vector2(6*d,0),c+Vector2(1*d,4)]),tint,1.6,true)
		else:
			draw_circle(c,2.0,tint,true,-1,true)


var _trace: Trace


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var frame := Panel.new()
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.custom_minimum_size = Vector2(600,384)
	frame.add_theme_stylebox_override("panel",_box(Color("#f7fcff"),Color("#779fab"),15,2,0,0))
	add_child(frame)
	var chrome := Panel.new()
	chrome.add_theme_stylebox_override("panel",_box(Color("#effafe"),Color("#b0e5e9"),13,1,0,0))
	chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(frame,chrome,Rect2(5,5,590,374))
	_place(frame,_label("Сканер",16,INK),Rect2(25,15,160,29))
	var status := Panel.new()
	status.add_theme_stylebox_override("panel",_box(Color("#7cf4e4"),Color("#36aeaf"),3,1,0,0))
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(frame,status,Rect2(504,29,25,5))
	_close = _button("×",false)
	_close.tooltip_text = "Закрыть"
	_close.pressed.connect(close)
	_place(frame,_close,Rect2(546,15,34,32))
	var rule := ColorRect.new()
	rule.color = Color("#a5cdd7")
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(frame,rule,Rect2(23,54,554,1))

	var lens := LensBed.new()
	_place(frame,lens,Rect2(37,60,208,208))
	_target_art = _thumbnail(Vector2(132,132))
	_target_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_place(lens,_target_art,Rect2(38,38,132,132))
	_scan = ScanGlass.new()
	_place(lens,_scan,Rect2(0,0,208,208))
	_target_name = _label("Цель не выбрана",10,INK)
	_target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(frame,_target_name,Rect2(22,270,238,16))
	_target_rows = _compact_list(frame,Rect2(23,289,236,36))

	_trace = Trace.new()
	_place(frame,_trace,Rect2(241,147,58,40))
	var rack := Panel.new()
	rack.add_theme_stylebox_override("panel",_box(Color("#e1f3f6"),Color("#abd4dd"),12,1,0,0))
	_place(frame,rack,Rect2(301,70,276,255))
	_place(rack,_label("Банк способностей",10,STEEL),Rect2(12,13,255,16))
	_bank_rows = _compact_list(rack,Rect2(11,44,254,199))

	_take = _button("Извлечь  →",true)
	_take.pressed.connect(_emit_extract)
	_place(frame,_take,Rect2(23,336,236,32))
	_give = _button("←  Внедрить",true)
	_give.pressed.connect(_emit_embed)
	_place(frame,_give,Rect2(301,336,276,32))
	hide()


func _place(parent: Control, child: Control, bounds: Rect2) -> void:
	parent.add_child(child)
	child.position = bounds.position
	child.size = bounds.size


func _compact_list(parent: Control, bounds: Rect2) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(parent,scroll,bounds)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",4)
	scroll.add_child(rows)
	return rows


## Present a snapshot. For rows use dictionaries: {id, label, icon?, available?}.
## 'available' is calculated by the caller for the action on that side. Bank
## entries can always be browsed with no target; trying to apply then stays disabled.
func present(target_id: String, target_title: String, portrait: Texture2D,
		abilities: Array[Dictionary], bank: Array[Dictionary]) -> void:
	if not is_node_ready():
		return
	if not visible:
		_origin = get_viewport().gui_get_focus_owner()
	_target_id = target_id
	_target_name.text = target_title if not target_title.is_empty() else "Цель не выбрана"
	_target_art.texture = portrait
	_scan.active = not _target_id.is_empty() and portrait != null
	_scan.queue_redraw()
	_selected_id = ""
	_selected_side = -1
	_entries.clear()
	_clear(_target_rows)
	_clear(_bank_rows)
	var visible_abilities: Array[Dictionary] = []
	if not target_id.is_empty():
		visible_abilities = abilities
	_fill(_target_rows, visible_abilities, 0)
	_fill(_bank_rows, bank, 1)
	_update_actions()
	show()
	_close.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	if is_instance_valid(_origin) and _origin.is_visible_in_tree():
		_origin.grab_focus()
	_origin = null
	canceled.emit()


func _emit_extract() -> void:
	if visible and not _take.disabled:
		extract_requested.emit(_target_id, _selected_id)


func _emit_embed() -> void:
	if visible and not _give.disabled:
		embed_requested.emit(_target_id, _selected_id)


func _select(side: int, ability_id: String) -> void:
	_selected_side = side
	_selected_id = ability_id
	_update_actions()


func _update_actions() -> void:
	_take.disabled = true
	_give.disabled = true
	_trace.direction = 0
	for entry: Dictionary in _entries:
		var current: bool = entry.side == _selected_side and entry.id == _selected_id
		var row: Button = entry.button
		row.set_pressed_no_signal(current)
		if current and entry.available and not _target_id.is_empty():
			if entry.side == 0:
				_take.disabled = false
				_trace.direction = 1
			else:
				_give.disabled = false
				_trace.direction = -1

	_trace.queue_redraw()


func _fill(rows: VBoxContainer, data: Array[Dictionary], side: int) -> void:
	var seen := {}
	for item: Dictionary in data:
		var ability_id := str(item.get("id", ""))
		if ability_id.is_empty() or seen.has(ability_id):
			continue
		seen[ability_id] = true
		var row := _button("", false)
		row.custom_minimum_size = Vector2(0, 34)
		row.toggle_mode = true
		row.pressed.connect(_select.bind(side, ability_id))
		rows.add_child(row)
		var bar := HBoxContainer.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bar.offset_left = 6
		bar.offset_right = -7
		bar.add_theme_constant_override("separation", 6)
		row.add_child(bar)
		var icon := item.get("icon") as Texture2D
		if icon != null:
			var art := _thumbnail(Vector2(26, 26))
			art.texture = icon
			bar.add_child(art)
		else:
			bar.add_child(SkillGlyph.new())
		var text := _label(str(item.get("label", "")), 10, INK)
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(text)
		_entries.append({"id":ability_id, "button":row, "side":side, "available":bool(item.get("available", true))})
	if seen.is_empty():
		var empty := _label("Нет способностей" if side == 0 and not _target_id.is_empty() else ("Банк пуст" if side == 1 else "—"), 8, FADE)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.custom_minimum_size.y = 34.0
		rows.add_child(empty)


func _clear(rows: VBoxContainer) -> void:
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()


func _thumbnail(dimensions: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.custom_minimum_size = dimensions
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return rect


func _label(words: String, px: int, tone: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", PIXEL)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", tone)
	return label


func _button(words: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size = Vector2(0, 31)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if primary else Control.SIZE_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", PIXEL)
	button.add_theme_font_size_override("font_size", 9)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, INK)
	button.add_theme_color_override("font_disabled_color", FADE)
	button.add_theme_stylebox_override("normal", _box(AQUA if primary else HAZE, EDGE, 7, 1, 7, 4))
	button.add_theme_stylebox_override("hover", _box(Color("#a2f5ee"), STEEL, 7, 1, 7, 4))
	button.add_theme_stylebox_override("pressed", _box(Color("#8fe6e2"), STEEL, 7, 2, 7, 4))
	button.add_theme_stylebox_override("hover_pressed", _box(Color("#8fe6e2"), STEEL, 7, 2, 7, 4))
	button.add_theme_stylebox_override("disabled", _box(WASH, Color("#96c2c7"), 7, 1, 7, 4))
	button.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, STEEL, 7, 1, 0, 0))
	return button


func _box(fill: Color, outline: Color, radius: int, line: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(line)
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style
