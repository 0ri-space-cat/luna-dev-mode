extends Control

const SmallArt = preload("res://alpha2d/scripts/meadows/meadow_small_art.gd")
## Read-only collection. The caller owns encounter records and Emot discovery.
signal dismissed

const PIXEL = preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
const INK := Color("#403525")
const MUTED := Color("#6e5a3f")
const OLIVE := Color("#67714c")
const LIGHT := Color("#f6e8c9")
const GOLD := Color("#c79651")
const CREAM := Color("#fff6e3")

var _book := Control.new()
var _tabs := HBoxContainer.new()
var _entries := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _title := Label.new()
var _desc := RichTextLabel.new()
var _portrait := TextureRect.new()
var _close := Button.new()
var _records: Array[Dictionary] = []
var _emots_seen := false
var _emots_tab := false
var _selected_id := ""
var _art_rect := Rect2()
const RiftUI=preload("res://alpha2d/scripts/meadows/meadow_rift_ui.gd")
var _rift:=RiftUI.new()
var rift_visual:=false
var rift_page_id:=""
var _rift_text:=""



func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_book)
	_book.draw.connect(_draw_book)
	_book.add_child(_title)
	_book.add_child(_tabs)
	_book.add_child(_scroll)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(_entries)
	_entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entries.add_theme_constant_override("separation", 6)
	_book.add_child(_portrait)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.add_child(_desc)
	_desc.bbcode_enabled = false
	_desc.add_theme_font_override("normal_font", PIXEL)
	_desc.add_theme_font_size_override("normal_font_size", 18)
	_desc.add_theme_color_override("default_color", INK)
	_desc.add_theme_constant_override("line_separation", 7)
	_book.add_child(_close)
	_skin_button(_close, false)
	_close.text = ""
	_close.tooltip_text = "Закрыть"
	_close.draw.connect(func() -> void:
		var c := _close.size * 0.5
		_close.draw_line(c-Vector2(4,4),c+Vector2(4,4),INK,2,true)
		_close.draw_line(c+Vector2(-4,4),c+Vector2(4,-4),INK,2,true))
	_close.pressed.connect(_dismiss)
	resized.connect(_layout)
	hide()
	_layout()


## Each record: {id, label, encountered, emot?, icon?:Texture2D, portrait?:Texture2D,
## description?:String, traits?:Array[String]}. No UI action changes the encounter ledger.
func present(records: Array, emots_seen: bool = false) -> void:
	set_rift_visual(false,0.)
	_records.clear()
	_emots_seen = emots_seen
	var known := {}
	for supplied: Variant in records:
		if not supplied is Dictionary:
			continue
		var record: Dictionary = supplied
		var id := str(record.get("id","")).strip_edges()
		var label := str(record.get("label","")).strip_edges()
		if id.is_empty() or label.is_empty() or known.has(id) or not record.get("encountered",false):
			continue
		if record.get("emot",false) and not _emots_seen:
			continue
		known[id] = true
		_records.append(record)
	_emots_tab = false
	_selected_id = ""
	show()
	_layout()
	_refresh()
	_close.grab_focus()


func _layout() -> void:
	# Keep physical text sizes; narrow viewports compress the artwork before the text.
	var w := maxf(330.0,minf(840.0,size.x-28.0))
	var h := maxf(290.0,minf(520.0,size.y-28.0))
	_book.size = Vector2(w,h)
	_book.position = ((size-_book.size)*0.5).round()
	var spine := floorf(w*0.43)
	_title.position = Vector2(34,24)
	_title.text = "Бестиарий"
	_label_style(_title,28,INK)
	_tabs.position = Vector2(34,78)
	_scroll.position = Vector2(30,124)
	_scroll.size = Vector2(spine-57,h-156)
	_close.position = Vector2(w-53,25)
	_close.size = Vector2(29,29)
	var art_h := clampf(h*0.47,120,244)
	_art_rect = Rect2(spine+26,74,w-spine-52,art_h)
	_portrait.position = _art_rect.position + Vector2(16,12)
	_portrait.size = _art_rect.size - Vector2(32,24)
	_desc.position = Vector2(spine+30,91+art_h)
	_desc.size = Vector2(w-spine-60,h-art_h-121)
	_book.queue_redraw()


func _draw_book() -> void:
	var w := _book.size.x
	var h := _book.size.y
	var spine := floorf(w*0.43)
	_book.draw_style_box(_box(Color("#211d1a96"),Color.TRANSPARENT,13,0),Rect2(0,7,w,h))
	_book.draw_style_box(_box(Color("#59543c"),GOLD,12,2),Rect2(0,0,w,h))
	for edge: int in 3:
		_book.draw_style_box(_box(Color("#a98355").lerp(LIGHT,float(edge)/3),Color.TRANSPARENT,9,0),Rect2(7+edge*2,8-edge, w-14-edge*4,h-15-edge))
	_book.draw_style_box(_box(LIGHT,Color("#daba84"),8,1),Rect2(12,9,spine-9,h-24))
	_book.draw_style_box(_box(CREAM,Color("#e2ca9c"),8,1),Rect2(spine-3,9,w-spine-10,h-24))
	_book.draw_rect(Rect2(spine-6,13,12,h-32),Color("#8e6e4923"))
	_book.draw_rect(Rect2(spine-2,14,4,h-33),Color("#8e6e4940"))
	# Fixed flecks suggest cloth/paper without shimmer or a borrowed texture.
	var rng := RandomNumberGenerator.new()
	rng.seed = 93245
	for i: int in 128:
		var p := Vector2(rng.randf_range(19,w-20),rng.randf_range(17,h-21))
		_book.draw_circle(p,rng.randf_range(0.35,1.05),Color("#ab815118"),true,-1,true)
	_book.draw_line(Vector2(33,65),Vector2(spine-29,65),Color("#ad855c70"),1,true)
	_book.draw_style_box(_box(Color("#efdfb9"),Color("#cba673"),11,1),_art_rect)
	var center := _art_rect.get_center()
	for i: int in 3:
		_book.draw_arc(center,minf(_art_rect.size.x,_art_rect.size.y)*(0.26+0.07*i),0,TAU,54,Color("#a9804e25"),1,true)
	_book.draw_colored_polygon(PackedVector2Array([Vector2(spine+3,0),Vector2(spine+18,0),Vector2(spine+18,49),Vector2(spine+10.5,43),Vector2(spine+3,49)]),OLIVE)


func _refresh() -> void:
	_clear(_tabs)
	_clear(_entries)
	_add_tab("Существа",false)
	if _emots_seen:
		_add_tab("Эмоты",true)
	var first: Dictionary = {}
	var selected: Dictionary = {}
	for record: Dictionary in _records:
		if bool(record.get("emot",false)) != _emots_tab:
			continue
		if first.is_empty():
			first = record
		if str(record.get("id")) == _selected_id:
			selected = record
	if selected.is_empty():
		selected = first
	_selected_id = str(selected.get("id",""))
	for record: Dictionary in _records:
		if bool(record.get("emot",false)) != _emots_tab:
			continue
		var row := Button.new()
		var id := str(record.get("id"))
		row.text = str(record.get("label"))
		row.tooltip_text = row.text
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size.y = 42
		row.icon = SmallArt.sampling_texture(record.get("icon") as Texture2D)
		row.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		row.add_theme_constant_override("icon_max_width",28)
		_skin_button(row,id == _selected_id)
		_entries.add_child(row)
		row.pressed.connect(func() -> void:
			_selected_id = id
			_refresh())
	_portrait.texture = selected.get("portrait") as Texture2D
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if not _portrait.texture:
		_portrait.texture = selected.get("icon") as Texture2D
		_portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_desc.clear()
	if selected.is_empty():
		_desc.add_text("Здесь пока пусто.")
		return
	_desc.push_color(OLIVE)
	_desc.push_font_size(24)
	_desc.add_text(str(selected.get("label")))
	_desc.pop()
	_desc.pop()
	var description := str(selected.get("description","")).strip_edges()
	if not description.is_empty():
		_desc.add_text("\n"+description)
	var traits: Variant = selected.get("traits",[])
	if traits is Array or traits is PackedStringArray:
		for trait_text: Variant in traits:
			if trait_text is String and not trait_text.strip_edges().is_empty():
				_desc.add_text("\n· "+trait_text)


## Only an opened real book flickers. Keep the chosen page and the encounter
## ledger intact while the visible page, picture and text are temporarily bad.
func set_rift_visual(enabled:bool,dt:float)->void:
	enabled=enabled and visible and not _records.is_empty()
	if not enabled:
		if rift_visual:
			rift_visual=false
			rift_page_id=""
			_portrait.material=null
			_portrait.position=_art_rect.position+Vector2(16,12)
			_rift.reset()
			_refresh()
		return
	if not rift_visual:
		rift_visual=true
		_rift.reset()
		_portrait.material=_rift.material
	var known:Array[Dictionary]=[]
	for row in _records:
		if bool(row.get("emot",false))==_emots_tab:known.append(row)
	if known.is_empty():return
	var previous:=_rift.cel
	if _rift.tick(dt,known.size()):
		var record:Dictionary=known[_rift.index]
		rift_page_id=str(record.id)
		_portrait.texture=record.get("portrait") as Texture2D
		_portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if _portrait.texture==null:
			_portrait.texture=record.get("icon") as Texture2D
			_portrait.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
		_rift_text=str(record.get("label",""))+"\n"+str(record.get("description",""))
		for trait_text in record.get("traits",[]):
			_rift_text+="\n· "+str(trait_text)
		for button:Node in _entries.get_children():
			if button is Button:_skin_button(button,button.text==str(record.get("label","")))
		previous=-1
	if previous!=_rift.cel:
		_desc.clear()
		_desc.add_text(_rift.scrub(_rift_text))
		_portrait.material=_rift.material
	_portrait.position=_art_rect.position+Vector2(16,12)+_rift.jitter()


func _add_tab(caption: String, emots: bool) -> void:
	var tab := Button.new()
	tab.text = caption
	tab.custom_minimum_size.y = 33
	_skin_button(tab,emots == _emots_tab)
	_tabs.add_child(tab)
	tab.pressed.connect(func() -> void:
		_emots_tab = emots
		_selected_id = ""
		_refresh()
		_scroll.set_deferred("scroll_vertical",0))


func _dismiss() -> void:
	if visible:
		hide()
		dismissed.emit()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_dismiss()


func _clear(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _label_style(node: Label, font_size: int, color: Color) -> void:
	node.add_theme_font_override("font",PIXEL)
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",color)


func _skin_button(node: Button, active: bool) -> void:
	node.add_theme_font_override("font",PIXEL)
	node.add_theme_font_size_override("font_size",17)
	node.add_theme_constant_override("h_separation",9)
	for spec: Array in [["normal",OLIVE if active else Color("#f1e0bb")],["hover",Color("#7d865b") if active else Color("#ffefca")],["pressed",OLIVE]]:
		node.add_theme_stylebox_override(spec[0],_box(spec[1],Color("#b48d61"),6,1))
		node.add_theme_color_override("font_color" if spec[0] == "normal" else "font_"+str(spec[0])+"_color",CREAM if active or spec[0] == "pressed" else INK)
	node.add_theme_color_override("font_focus_color",CREAM if active else INK)
	node.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,Color("#9a6942"),6,2))


func _box(fill: Color, stroke: Color, radius: int, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = stroke
	box.set_corner_radius_all(radius)
	box.set_border_width_all(width)
	box.content_margin_left = 9
	box.content_margin_right = 9
	return box
