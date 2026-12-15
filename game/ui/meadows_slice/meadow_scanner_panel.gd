extends CenterContainer
## Presentation only: the caller owns permissions, the bank and the actual transfer.
signal canceled
signal extract_requested(target_id: String, ability_id: String)
signal embed_requested(target_id: String, ability_id: String)

const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const INK := Color("#163f49")
const FADE := Color("#466c75")
const HAZE := Color("#f0fcff")
const EDGE := Color("#64cfd2")
const WASH := Color("#d6f1f5")
const AQUA := Color("#61e6db")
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
			_seconds = fposmod(_seconds + delta, 2.8)
			queue_redraw()

	func _draw() -> void:
		var tint := Color("#63e0dd9e") if active else Color("#4597a857")
		var m := 6.0
		for i: int in 4:
			var dir := Vector2(-1 if i % 2 else 1, -1 if i >= 2 else 1)
			var corner := Vector2(m if i % 2 == 0 else size.x - m, m if i < 2 else size.y - m)
			draw_polyline(PackedVector2Array([corner + Vector2(9 * dir.x, 0), corner, corner + Vector2(0, 9 * dir.y)]), tint, 1, true)
		if active:
			var scan_y := lerpf(10, size.y - 10, _seconds / 2.8)
			draw_rect(Rect2(10, scan_y - 3, size.x - 20, 6), Color("#67e6ec26"))
			draw_line(Vector2(10, scan_y), Vector2(size.x - 10, scan_y), tint, 1.0, true)


class SkillGlyph extends Control:
	func _ready() -> void:
		custom_minimum_size = Vector2(25, 25)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * .5
		var r := 7.0
		draw_polyline(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0,r),
			c + Vector2(-r,0), c + Vector2(0,-r)]), Color("#278793"), 1.5, true)
		draw_circle(c, 2.3, Color("#35aaab"), true, -1.0, true)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.custom_minimum_size = Vector2(526, 318)
	frame.add_theme_stylebox_override("panel", _box(Color("#eafafff6"), EDGE, 13, 2, 14, 11))
	add_child(frame)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 9)
	frame.add_child(stack)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 9)
	stack.add_child(top)
	top.add_child(SkillGlyph.new())
	var head := _label("Сканер", 15, INK)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(head)
	_close = _button("×", false)
	_close.custom_minimum_size = Vector2(34, 29)
	_close.tooltip_text = "Закрыть"
	_close.pressed.connect(close)
	top.add_child(_close)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 14)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(split)
	var specimen := _well()
	split.add_child(specimen)
	var specimen_content: VBoxContainer = specimen.get_child(0)
	var portrait_stack := HBoxContainer.new()
	portrait_stack.add_theme_constant_override("separation", 7)
	specimen_content.add_child(portrait_stack)
	var portrait_carrier := PanelContainer.new()
	portrait_carrier.custom_minimum_size = Vector2(66, 66)
	portrait_carrier.add_theme_stylebox_override("panel", _box(Color("#bde9ef"), EDGE, 7, 1, 0, 0))
	portrait_stack.add_child(portrait_carrier)
	_target_art = _thumbnail(Vector2(66, 66))
	portrait_carrier.add_child(_target_art)
	_scan = ScanGlass.new()
	portrait_carrier.add_child(_scan)
	_target_name = _label("Цель не выбрана", 10, INK)
	_target_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	portrait_stack.add_child(_target_name)
	specimen_content.add_child(_label("Способности цели", 8, FADE))
	_target_rows = _list(specimen_content)

	var archive := _well()
	split.add_child(archive)
	var archive_content: VBoxContainer = archive.get_child(0)
	archive_content.add_child(_label("Банк способностей", 10, STEEL))
	var band := ColorRect.new()
	band.color = EDGE
	band.custom_minimum_size = Vector2(0, 1)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	archive_content.add_child(band)
	_bank_rows = _list(archive_content)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	stack.add_child(footer)
	_take = _button("Извлечь  →", true)
	_take.pressed.connect(_emit_extract)
	footer.add_child(_take)
	_give = _button("←  Внедрить", true)
	_give.pressed.connect(_emit_embed)
	footer.add_child(_give)
	hide()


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
	for entry: Dictionary in _entries:
		var current: bool = entry.side == _selected_side and entry.id == _selected_id
		var row: Button = entry.button
		row.set_pressed_no_signal(current)
		if current and entry.available and not _target_id.is_empty():
			if entry.side == 0:
				_take.disabled = false
			else:
				_give.disabled = false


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
		var text := _label(str(item.get("label", "")), 9, INK)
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


func _well() -> PanelContainer:
	var well := PanelContainer.new()
	well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	well.size_flags_stretch_ratio = 1.0
	well.add_theme_stylebox_override("panel", _box(HAZE, Color("#92cbd3"), 8, 1, 10, 8))
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 6)
	well.add_child(inner)
	return well


func _list(parent: VBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	scroll.add_child(rows)
	return rows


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
