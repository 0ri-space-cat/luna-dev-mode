extends Control
## Presentation only: the caller owns permissions, the bank and the actual transfer.
signal canceled
signal extract_requested(target_id: String, ability_id: String)
signal embed_requested(target_id: String, ability_id: String)

const FOX_IDLE_SHADER = preload("res://assets/meadows_slice/characters/fox/scanner_idle.gdshader")
const FoxVisual = preload("res://scripts/meadows/meadow_fox_visual.gd")
const Properties = preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const FOOTPRINT := Vector2(840,532)
const SLOT := Vector2(84,84)
const INK := Color("#163d54")
const EDGE := Color("#8ec7e3")
const WELL := Color("#e3f2f9")
const HAZE := Color("#edf8fc")

var _frame: Control
var _target_id := ""
var _target_name: Label
var _target_art: TextureRect
var _target_fox: Sprite2D
var _fox_material: ShaderMaterial
var _fox_elapsed := 0.0
var _target_rows: GridContainer
var _bank_rows: GridContainer
var _bank_scroll: ScrollContainer
var _description_panel: Panel
var _description_badge: Panel
var _description_icon: TextureRect
var _description_title: Label
var _description: Label
var _revision := 0
var _selected_id := ""
var _selected_side := -1
var _entries: Array[Dictionary] = []
var _close: Button
var _origin: Control
var _trimmed := {}


class GlassFrame extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _stepped(rect: Rect2, step: float) -> PackedVector2Array:
		var q := PackedVector2Array([
			Vector2(0,20),Vector2(4,20),Vector2(4,13),Vector2(10,13),Vector2(10,7),Vector2(17,7),Vector2(17,0),
		])
		var scale_ := step / 20.0
		for i in q.size():
			q[i] *= scale_
		var w := rect.size.x
		var h := rect.size.y
		var all := PackedVector2Array()
		for p in q:
			all.append(rect.position+p)
		for i in range(q.size()-1,-1,-1):
			all.append(rect.position+Vector2(w-q[i].x,q[i].y))
		for p in q:
			all.append(rect.position+Vector2(w-p.x,h-p.y))
		for i in range(q.size()-1,-1,-1):
			all.append(rect.position+Vector2(q[i].x,h-q[i].y))
		return all

	func _edge(points: PackedVector2Array, tint: Color, width: float) -> void:
		var closed := points.duplicate()
		closed.append(points[0])
		draw_polyline(closed,tint,width)

	func _draw() -> void:
		var bounds := Rect2(Vector2(1,1),size-Vector2(2,2))
		var shadow := _stepped(Rect2(bounds.position+Vector2(1,6),bounds.size),20)
		draw_colored_polygon(shadow,Color("#174b6960"))
		var outer := _stepped(bounds,22)
		draw_colored_polygon(outer,Color("#eaf7fc"))
		_edge(outer,Color("#3c7c97"),2)
		_edge(_stepped(bounds.grow(-4),18),Color("#96c6df"),1)


class PlatformGlass extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ellipse(at: Vector2, radius: Vector2) -> PackedVector2Array:
		var points := PackedVector2Array()
		for i in 73:
			points.append(at+Vector2.from_angle(float(i)*TAU/72.0)*radius)
		return points

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var glass := PackedVector2Array([Vector2(8,0),Vector2(w-8,0),Vector2(w-2,2),Vector2(w,8),
			Vector2(w,h-8),Vector2(w-2,h-2),Vector2(w-8,h),Vector2(8,h),
			Vector2(2,h-2),Vector2(0,h-8),Vector2(0,8),Vector2(2,2)])
		var tones := PackedColorArray()
		for p in glass:
			tones.append(Color("#cbe9f8").lerp(Color("#edfaff"),p.y/h))
		draw_polygon(glass,tones)
		for x in range(13, int(size.x)-10, 12):
			for y in range(13,int(size.y)-9,12):
				draw_circle(Vector2(x,y),.6,Color("#77afcf46"))
		var c := Vector2(size.x*.5,163)
		var orbit := _ellipse(c-Vector2(0,64),Vector2(119,52))
		for i in range(0,72,3):
			draw_line(orbit[i],orbit[i+1],Color("#82b9db9c"),1,true)
		var radii := Vector2(125,22)
		var rim := _ellipse(c,radii)
		draw_colored_polygon(_ellipse(c+Vector2(0,7),radii),Color("#84c0d8"))
		draw_colored_polygon(rim,Color("#bde5f6"))
		draw_polyline(rim,Color("#6aacce"),1,true)
		for fraction in [.23,.43,.64,.82]:
			draw_polyline(_ellipse(c,radii*float(fraction)),Color("#f4fcffdc"),1,true)
		for i in 12:
			var ray := Vector2.from_angle(float(i)*TAU/12.0)
			draw_line(c+ray*radii*.14,c+ray*radii,Color("#eafaffce"),1,true)
		draw_colored_polygon(_ellipse(c+Vector2(0,2),Vector2(46,8)),Color("#6599b13f"))
		for corner in [Vector2(20,18),Vector2(size.x-20,18),Vector2(20,size.y-28),Vector2(size.x-20,size.y-28)]:
			var u := Vector2(1 if corner.x < size.x/2 else -1, 1 if corner.y < size.y/2 else -1)
			draw_polyline(PackedVector2Array([corner+Vector2(0,u.y*13),corner,corner+Vector2(u.x*15,0)]),Color("#72b3d3"),1,true)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame = GlassFrame.new()
	_frame.size = FOOTPRINT
	add_child(_frame)
	resized.connect(_fit)
	_fit()
	_place(_frame,_label("Сканер",22,INK),Rect2(34,24,280,35))
	_close = _button("×", false)
	_close.tooltip_text = "Закрыть"
	_close.pressed.connect(close)
	_place(_frame,_close,Rect2(771,26,34,32))
	var rule := ColorRect.new()
	rule.color = EDGE
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_frame,rule,Rect2(30,72,780,1))

	var target := _pane(_frame,Rect2(30,85,384,418),WELL,16)
	var chamber := _pane(target,Rect2(11,11,362,232),Color("#d0ecfa"),8)
	var platform := PlatformGlass.new()
	_place(chamber,platform,Rect2(1,1,360,230))
	_target_art = _thumbnail(Vector2(174,163))
	_place(chamber,_target_art,Rect2(94,13,174,163))
	_target_fox = Sprite2D.new()
	_target_fox.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_fox_material = ShaderMaterial.new()
	_fox_material.shader = FOX_IDLE_SHADER
	_fox_material.set_shader_parameter("lids_cel",FoxVisual.BLINK_CEL)
	_fox_material.set_shader_parameter("tail_amount",FoxVisual.IDLE_TAIL_AMOUNT)
	_target_fox.material = _fox_material
	chamber.add_child(_target_fox)
	_target_fox.hide()
	set_process(false)
	var pill := _pane(chamber,Rect2(132,193,96,25),Color("#f0fbff"),12)
	_target_name = _label("Цель не выбрана",11,INK)
	_target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(pill,_target_name,Rect2(3,0,90,25))
	_target_rows = _grid()
	_place(target,_target_rows,Rect2(11,254,362,84))
	_description_panel = _pane(target,Rect2(11,346,362,64),Color("#eff9fd"),11)
	var detail := HBoxContainer.new()
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_theme_constant_override("separation",12)
	_place(_description_panel,detail,Rect2(13,5,334,54))

	_description_badge = Panel.new()
	_description_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_description_badge.custom_minimum_size = Vector2(38,38)
	_description_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_description_badge.add_theme_stylebox_override("panel",_box(Color("#e1f2fa"),Color("#acd4e6"),9,1))
	detail.add_child(_description_badge)
	_description_icon = _thumbnail(Vector2(30,30))
	_place(_description_badge,_description_icon,Rect2(4,4,30,30))

	var copy := VBoxContainer.new()
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation",3)
	detail.add_child(copy)
	_description_title = _label("",11,INK)
	_description_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	copy.add_child(_description_title)
	_description = _label("",13,Color("#345569"))
	_description.remove_theme_font_override("font")
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.add_theme_constant_override("line_spacing",-3)
	copy.add_child(_description)
	_description_panel.hide()
	_drop_surface(target,0)
	_drop_surface(_target_rows,0)

	var bank := _pane(_frame,Rect2(427,85,383,418),WELL,16)
	_place(bank,_label("Банк свойств",13,INK),Rect2(13,12,354,25))
	_bank_scroll = ScrollContainer.new()
	_bank_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bank_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var track := _box(Color("cde7f2"),Color.TRANSPARENT,4,0)
	track.content_margin_left = 4
	track.content_margin_right = 4
	var thumb := _box(Color("82bdd6"),Color.TRANSPARENT,4,0)
	var scrollbar := _bank_scroll.get_v_scroll_bar()
	scrollbar.add_theme_stylebox_override("scroll",track)
	for role in ["grabber","grabber_highlight","grabber_pressed"]:
		scrollbar.add_theme_stylebox_override(role,thumb)
	_place(bank,_bank_scroll,Rect2(11,45,370,364))
	_bank_rows = _grid()
	_bank_scroll.add_child(_bank_rows)
	_drop_surface(bank,1)
	_drop_surface(_bank_scroll,1)
	_drop_surface(_bank_rows,1)
	hide()


func _fit() -> void:
	var ratio := minf(1.0, minf((size.x-26.0)/FOOTPRINT.x,(size.y-24.0)/FOOTPRINT.y))
	ratio = maxf(.1,ratio)
	_frame.scale = Vector2.ONE*ratio
	_frame.position = ((size-FOOTPRINT*ratio)*.5).round()


func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	return grid


func _pane(parent: Control, bounds: Rect2, tone: Color, radius: int) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",_box(tone,EDGE,radius,1))
	_place(parent,panel,bounds)
	return panel


func _place(parent: Control, child: Control, bounds: Rect2) -> void:
	parent.add_child(child)
	child.position = bounds.position
	child.size = bounds.size


## Present a snapshot. The caller supplies availability for each action.
func present(target_id: String, target_title: String, portrait: Texture2D,
		abilities: Array[Dictionary], bank: Array[Dictionary]) -> void:
	if not is_node_ready():
		return
	var old_scroll := _bank_scroll.scroll_vertical if visible else 0
	if not visible:
		_origin = get_viewport().gui_get_focus_owner()
	if not visible or target_id != _target_id:
		_fox_elapsed = 0.0
	_revision += 1
	_target_id = target_id
	_target_name.text = target_title if not target_title.is_empty() else "Нет цели"
	var fox_portrait := portrait == FoxVisual.IDLE_CEL
	_target_art.texture = null if fox_portrait else _portrait(portrait)
	_target_fox.visible = fox_portrait
	set_process(fox_portrait)
	if fox_portrait:
		_sync_fox_portrait()
	_selected_id = ""
	_selected_side = -1
	_entries.clear()
	_clear(_target_rows)
	_clear(_bank_rows)
	var visible_abilities: Array[Dictionary] = []
	if not target_id.is_empty():
		visible_abilities = abilities
	_fill(_target_rows,visible_abilities,0)
	_fill(_bank_rows,bank,1)
	_bank_scroll.set_deferred("scroll_vertical",old_scroll)
	_show_description()
	show()
	_close.grab_focus()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _target_fox.visible:
		return
	_fox_elapsed += delta
	_sync_fox_portrait()


func _sync_fox_portrait() -> void:
	_fox_material.set_shader_parameter("tail_phase",_fox_elapsed * FoxVisual.IDLE_TAIL_SPEED)
	var blink_time := fposmod(_fox_elapsed,FoxVisual.IDLE_BLINK_PERIOD) - (FoxVisual.IDLE_BLINK_PERIOD - .20)
	var eyelid := smoothstep(0.0,.055,blink_time) * (1.0-smoothstep(.115,.20,blink_time))
	_fox_material.set_shader_parameter("eyelid",eyelid)
	if _target_fox.texture != null:
		return
	# Keep the same full-size standing cel and foot pin through every blink.
	var cel: Texture2D = FoxVisual.IDLE_CEL
	var crop := (_portrait(cel) as AtlasTexture).region
	var box := Rect2(_target_art.position,_target_art.size)
	var fit := minf(box.size.x/crop.size.x,box.size.y/crop.size.y)
	var contact := FoxVisual.STANDING_CONTACT
	_target_fox.texture = cel
	_target_fox.offset = cel.get_size()*.5 - crop.position - contact*crop.size
	_target_fox.scale = Vector2.ONE*fit
	_target_fox.position = box.get_center() + (contact-Vector2(.5,.5))*crop.size*fit


func _portrait(texture: Texture2D) -> Texture2D:
	if texture == null or texture is AtlasTexture:
		return texture
	if not _trimmed.has(texture):
		var pixels := texture.get_image()
		if pixels == null:
			return texture
		var visible_rect := pixels.get_used_rect()
		if not visible_rect.has_area():
			return texture
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(visible_rect)
		atlas.filter_clip = true
		_trimmed[texture] = atlas
	return _trimmed[texture]


func close() -> void:
	if not visible:
		return
	_revision += 1
	set_process(false)
	hide()
	if is_instance_valid(_origin) and _origin.is_visible_in_tree():
		_origin.grab_focus()
	_origin = null
	canceled.emit()


func _select(side: int, ability_id: String) -> void:
	_selected_side = side
	_selected_id = ability_id
	_show_description()


func _show_description() -> void:
	_description_panel.hide()
	for entry: Dictionary in _entries:
		var current: bool = entry.side == _selected_side and entry.id == _selected_id
		var tile: Button = entry.button
		tile.set_pressed_no_signal(current)
		if current and not str(entry.description).is_empty():
			_description_icon.texture = Properties.icon(entry.id)
			_description_badge.visible = _description_icon.texture != null
			_description_title.text = entry.label
			_description.text = entry.description
			_description_panel.show()


func _drop_surface(control: Control, side: int) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_PASS
	control.set_drag_forwarding(Callable(),_can_drop_module.bind(side),_drop_module.bind(side))


func _drag_module(_at: Vector2, side: int, ability_id: String, tile: Button) -> Variant:
	if not is_visible_in_tree() or _target_id.is_empty():
		return null
	for entry: Dictionary in _entries:
		if entry.side != side or entry.id != ability_id or not entry.available:
			continue
		_select(side,ability_id)
		var preview := Button.new()
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.text = entry.label
		preview.add_theme_stylebox_override("normal",_box(Color("#e6f8fe"),Color("#4c9cbc"),10,2))
		preview.add_theme_color_override("font_color",INK)
		preview.add_theme_font_size_override("font_size",14)
		tile.set_drag_preview(preview)
		return {"scanner":get_instance_id(),"revision":_revision,"target":_target_id,"side":side,"id":ability_id}
	return null


func _can_drop_module(_at: Vector2, data: Variant, destination: int) -> bool:
	if not is_visible_in_tree() or not data is Dictionary or data.get("scanner") != get_instance_id() 			or data.get("revision") != _revision or data.get("target") != _target_id or _target_id.is_empty() 			or data.get("side") != 1-destination:
		return false
	for entry: Dictionary in _entries:
		if entry.side == data["side"] and entry.id == data.get("id"):
			return entry.available
	return false


func _drop_module(at: Vector2, data: Variant, destination: int) -> void:
	if not _can_drop_module(at,data,destination):
		return
	# Invalidate the previous drag before emitting. The session independently
	# revalidates the actual instance and owns the atomic transfer.
	_revision += 1
	if destination == 1:
		extract_requested.emit(_target_id,data["id"])
	else:
		embed_requested.emit(_target_id,data["id"])


func _fill(grid: GridContainer, data: Array[Dictionary], side: int) -> void:
	var seen := {}
	for item: Dictionary in data:
		var ability_id := str(item.get("id",""))
		if ability_id.is_empty() or seen.has(ability_id):
			continue
		seen[ability_id] = true
		var tile := _button("", false)
		tile.custom_minimum_size = SLOT
		tile.toggle_mode = true
		tile.pressed.connect(_select.bind(side,ability_id))
		tile.focus_entered.connect(_select.bind(side,ability_id))
		# A click only inspects; the actual move is a cross-panel drop.
		tile.set_drag_forwarding(_drag_module.bind(side,ability_id,tile),
			_can_drop_module.bind(side),_drop_module.bind(side))
		grid.add_child(tile)
		var title := str(item.get("label",""))
		var icon := Properties.icon(ability_id)
		var caption := _label(title,12 if icon != null else 14,INK)
		caption.remove_theme_font_override("font")
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD if icon != null else TextServer.AUTOWRAP_WORD_SMART
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.max_lines_visible = 2 if icon != null else 3
		if icon != null:
			var font := caption.get_theme_font("font")
			var font_size := 12
			for word: String in title.split(" ",false):
				while font_size > 8 and font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > SLOT.x-8:
					font_size -= 1
			caption.add_theme_font_size_override("font_size",font_size)
			caption.add_theme_constant_override("line_spacing",-4)
			var art := _thumbnail(Vector2(50,50))
			art.texture = icon
			_place(tile,art,Rect2(17,2,50,50))
		tile.tooltip_text = title
		_place(tile,caption,Rect2(4,46,SLOT.x-8,35) if icon != null else Rect2(5,2,SLOT.x-10,SLOT.y-4))
		_entries.append({"id":ability_id,"button":tile,"side":side,"available":bool(item.get("available",true)),
			"label":title,"description":str(item.get("description",""))})
	var minimum := 4 if side == 0 else maxi(16,ceili(float(seen.size())/4.0)*4)
	for i in range(seen.size(),minimum):
		var empty := _pane(grid,Rect2(Vector2.ZERO,SLOT),HAZE,11)
		empty.custom_minimum_size = SLOT
		_drop_surface(empty,side)
		var dot := ColorRect.new()
		dot.color = Color("#c2dfe9")
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(empty,dot,Rect2(41,41,2,2))


func _clear(grid: GridContainer) -> void:
	for child: Node in grid.get_children():
		grid.remove_child(child)
		child.queue_free()


func _thumbnail(dimensions: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.custom_minimum_size = dimensions
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return rect


func _label(words: String, px: int, tone: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",PIXEL)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",tone)
	return label


func _button(words: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = words
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font",PIXEL)
	button.add_theme_font_size_override("font_size",11)
	for key: String in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		button.add_theme_color_override(key,INK)
	button.add_theme_color_override("font_disabled_color",Color("#587383"))
	button.add_theme_stylebox_override("normal",_box(Color("#c5eaf7") if primary else Color("#f3fcff"),EDGE,10 if words != "×" else 4,1))
	button.add_theme_stylebox_override("hover",_box(Color("#e1f7fd"),Color("#65a9c8"),10,1))
	button.add_theme_stylebox_override("pressed",_box(Color("#d1ecfb"),Color("#4290b9"),10,2))
	button.add_theme_stylebox_override("hover_pressed",_box(Color("#d1ecfb"),Color("#4290b9"),10,2))
	button.add_theme_stylebox_override("disabled",_box(HAZE,EDGE,10,1))
	button.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,Color("#4c9cbc"),7,1))
	return button


func _box(fill: Color, outline: Color, radius: int, line: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(line)
	style.set_corner_radius_all(radius)
	return style
