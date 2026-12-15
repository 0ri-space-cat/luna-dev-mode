extends CenterContainer
## A small alchemical instrument: three physical rune seats and a flask chamber.
signal recipe_changed(elements: Array[String])
signal brew_requested(elements: Array[String])
signal dismissed

const FONT = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const INK := Color("#23416d")
const LIGHT := Color("#f1f8ff")
const BLUE := Color("#3d66af")
const LINE := Color("#86aade")
const RUNE_COLOR := {"heart":"#f48bc1","leaf":"#64dfb5","spark":"#ffc673","clock":"#9d9aff"}

var _picks: Array[String] = []
var _seats: Array[String] = ["","",""]
var _elements := {}
var _choices: HBoxContainer
var _altar: Altar
var _result: Label
var _note: Label
var _flask: TextureRect
var _brew: Button
var _mixing := false
var _chamber: FlaskLight
var _slots: Array[RuneButton] = []
var _runes: Array[RuneButton] = []

# All stone paths are original instrument glyphs, not letters or ordinary UI symbols.
static func paths(motif: String) -> Array:
	match motif:
		"heart":
			return [[Vector2(0,-15),Vector2(-10,-5),Vector2(0,6),Vector2(10,-5),Vector2(0,-15)],
				[Vector2(0,6),Vector2(0,16)],[Vector2(-7,9),Vector2(0,2),Vector2(7,9)]]
		"leaf":
			return [[Vector2(-10,14),Vector2(3,2),Vector2(7,-14)],[Vector2(3,2),Vector2(-8,-9),Vector2(-13,-5),Vector2(-6,3),Vector2(3,2),Vector2(13,1),Vector2(15,-7)]]
		"spark":
			return [[Vector2(-12,10),Vector2(0,-14),Vector2(12,10),Vector2(-12,10)],
				[Vector2(-7,0),Vector2(0,5),Vector2(7,0)], [Vector2(0,10),Vector2(0,16)]]
		"clock":
			return [[Vector2(-11,-11),Vector2(11,-11),Vector2(0,0),Vector2(-11,11),Vector2(11,11),Vector2(0,0),Vector2(-11,-11)],
				[Vector2(-14,0),Vector2(-8,0)],[Vector2(8,0),Vector2(14,0)]]
	return [[Vector2(-10,10),Vector2(-11,-4),Vector2(0,-14),Vector2(11,-4),Vector2(10,10),Vector2(-10,10)],
		[Vector2(-6,3),Vector2(0,-4),Vector2(6,3)]]

static func ink(entry: Dictionary) -> Color:
	return Color(RUNE_COLOR.get(entry.get("motif",""),"#91bbff"))


class RuneButton extends Button:
	var owner_panel: Control
	var seat := -1
	var rune_id := ""
	var entry := {}
	var hover := false
	var lit := false

	func _ready() -> void:
		flat = true
		mouse_entered.connect(func(): hover = true; queue_redraw())
		mouse_exited.connect(func(): hover = false; queue_redraw())

	func _draw() -> void:
		var c := size*.5
		var tint := Color(entry.get("glow","#91bbff"))
		if seat >= 0:
			var r := size.x*.5 - 2
			draw_arc(c,r+1.0,0,TAU,64,Color("#dcecffb2"),1.2,true)
			draw_circle(c,r-2,Color("#214171"),true,-1,true)
			draw_circle(c,r-7,Color("#142d55"),true,-1,true)
			draw_arc(c,r-8,0,TAU,64,Color("#90b7e5a5"),1.1,true)
			draw_arc(c,r-3,-2.62,-.52,32,Color("#f0f7ffbf"),1.5,true)
			for i: int in 8:
				var v := Vector2.from_angle(i*TAU/8)
				draw_line(c+v*(r-5.0),c+v*(r-2.0),Color("#c1ddfcaf"),1.2,true)
			if not rune_id.is_empty() or hover or has_focus():
				draw_arc(c,r-1,0,TAU,64,tint.lerp(Color.WHITE,.24),2.0,true)
			if rune_id.is_empty():
				draw_arc(c,17,-2.72,-.41,24,Color("#759ccaab"),1.0,true)
				draw_arc(c,17,.41,2.72,24,Color("#759ccaab"),1.0,true)
				for v in [Vector2(-5,0),Vector2(5,0),Vector2(0,-5),Vector2(0,5)]:
					draw_line(c,c+v,Color("#a8c9f3cb"),1.4,true)
				return
		elif hover or has_focus():
			draw_circle(c,27,Color(.42,.60,.85,.23),true,-1,true)
		if rune_id.is_empty(): return
		var k := 1.12 if seat >= 0 else .84
		if lit and seat < 0: modulate.a = .53
		else: modulate.a = 1.0
		_stone(c,k,tint)

	func _stone(c: Vector2,k: float,tint: Color) -> void:
		var polygon := PackedVector2Array([Vector2(-19,-20),Vector2(-5,-28),Vector2(15,-24),
			Vector2(24,-11),Vector2(22,14),Vector2(10,26),Vector2(-11,23),Vector2(-24,10),Vector2(-25,-8)])
		var face := PackedVector2Array()
		var base := PackedVector2Array()
		for p in polygon:
			face.append(c+p*k)
			base.append(c+(p+Vector2(0,4))*k)
		draw_circle(c,29*k,Color(tint.r,tint.g,tint.b,.18 if seat >= 0 else .10),true,-1,true)
		draw_colored_polygon(base,Color("#192b51"))
		draw_colored_polygon(face,Color("#304963").lerp(tint,.21))
		draw_colored_polygon(PackedVector2Array([face[0],face[1],face[2],c+Vector2(11,-17)*k,c+Vector2(-12,-14)*k]),Color("#94aac7").lerp(tint,.32))
		draw_colored_polygon(PackedVector2Array([face[3],face[4],face[5],c+Vector2(14,12)*k,c+Vector2(15,-13)*k]),Color("#273654").lerp(tint,.14))
		var outline := face.duplicate()
		outline.append(face[0])
		draw_polyline(outline,Color("#b9d1f6").lerp(tint,.40),1.2*k,true)
		for path: Array in entry.get("paths",[]):
			var line := PackedVector2Array()
			for p: Vector2 in path: line.append(c+p*k)
			draw_polyline(line,Color(tint.r,tint.g,tint.b,.28),5.4*k,true)
			draw_polyline(line,tint.lerp(Color.WHITE,.28),1.75*k,true)

	func _get_drag_data(_where: Vector2) -> Variant:
		if rune_id.is_empty() or owner_panel._mixing:
			return null
		var preview := RuneButton.new()
		preview.custom_minimum_size = Vector2(59,59)
		preview.size = Vector2(59,59)
		preview.rune_id = rune_id
		preview.entry = entry
		preview.position = Vector2(-29,-29)
		var cursor := Control.new()
		cursor.add_child(preview)
		set_drag_preview(cursor)
		return {"lab_rune":rune_id,"seat":seat,"owner":owner_panel}

	func _can_drop_data(_where: Vector2,data: Variant) -> bool:
		return seat >= 0 and not owner_panel._mixing and data is Dictionary \
			and data.get("owner") == owner_panel and owner_panel._elements.has(data.get("lab_rune",""))

	func _drop_data(_where: Vector2,data: Variant) -> void:
		owner_panel._place(data["lab_rune"],seat)


class Altar extends Control:
	const ANCHORS := [Vector2(.50,.26),Vector2(.258,.71),Vector2(.742,.71)]
	var charge := 0.0
	var brew := -1.0

	func _draw() -> void:
		var center := size*Vector2(.50,.49)
		for j: int in 27:
			var q := float(j)/27.0
			draw_rect(Rect2(10,10+q*(size.y-20),size.x-20,(size.y-20)/27+1),
				Color("#284980").lerp(Color("#192f58"),q))
		var inner := Rect2(Vector2(15,15),size-Vector2(30,30))
		draw_rect(inner,Color("#83aee080"),false,1,true)
		for x: int in range(24,int(size.x)-15,15):
			for y: int in range(24,int(size.y)-15,15):
				draw_circle(Vector2(x,y),.7,Color("#b2ccf147"),true,-1,true)
		for radius: float in [40,54,102,115]:
			draw_arc(center,radius,0,TAU,96,Color("#85b6ed51"),1.0,true)
		for i: int in 48:
			var v := Vector2.from_angle(i*TAU/48)
			draw_line(center+v*110,center+v*(116 if i%4 == 0 else 113),Color("#a9ccf278"),1,true)
		var points := PackedVector2Array()
		for u: Vector2 in ANCHORS: points.append(size*u)
		points.append(points[0])
		var wire := Color("#78acd890").lerp(Color("#8fe5fa"),charge*.71)
		if brew >= 0: wire = wire.lerp(Color("#e0c3ff"),sin(brew*PI))
		draw_polyline(points,Color(wire.r,wire.g,wire.b,.16),7.0,true)
		draw_polyline(points,wire,1.5,true)
		for i: int in 3:
			draw_line(center,points[i],Color("#89b9e46b"),1.0,true)
		var core := PackedVector2Array()
		for i: int in 6: core.append(center+Vector2.from_angle(i*TAU/6-PI/2)*15)
		draw_colored_polygon(core,Color("#b6dbff").lerp(Color("#b1f1f7"),charge))
		draw_circle(center,7,Color("#315588"),true,-1,true)
		for side: int in [-1,1]:
			var x := center.x+side*(size.x*.5-29.0)
			for row: float in [30.0,size.y-28.0]:
				draw_line(Vector2(x,row),Vector2(x-side*18,row),Color("#bfdafaab"),1.4,true)


class FlaskLight extends Control:
	var progress := -1.0

	func _draw() -> void:
		var p := size*Vector2(.5,.75)
		for r: float in [37.0,54.0]:
			var line := PackedVector2Array()
			for i: int in 49: line.append(p+Vector2.from_angle(i*TAU/48)*Vector2(r,r*.21))
			draw_polyline(line,Color("#85a9dfba"),1.0,true)
		if progress < 0: return
		var strength := sin(progress*PI)
		for j: int in range(5,0,-1):
			draw_circle(p-Vector2(0,24),23.0+float(j)*7.0,Color(.46,.51,1.0,.07*strength),true,-1,true)
		for i: int in 12:
			var t := fposmod(progress*1.25+i*.163,1.0)
			var pos := p+Vector2(cos(t*TAU+i)*lerpf(16.0,61.0,t),-t*104.0)
			var hue := Color("#5386e0" if i%2 else "#ad71db")
			hue.a = .80*sin(t*PI)*strength
			draw_circle(pos,2.0+float(i%3)*.65,hue,true,-1,true)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(739,0)
	var casing := _skin(Color("#e7f2ff"),Color("#7fa8de"),16,15,2)
	casing.shadow_color = Color("#132d6177")
	casing.shadow_size = 12
	casing.shadow_offset = Vector2(0,5)
	frame.add_theme_stylebox_override("panel",casing)
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(frame)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",12)
	frame.add_child(stack)
	var bar := HBoxContainer.new()
	stack.add_child(bar)
	var title := _label("Лаборатория",18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	var cross := _button("×")
	cross.custom_minimum_size = Vector2(35,31)
	cross.tooltip_text = "Закрыть"
	cross.pressed.connect(func(): dismissed.emit())
	bar.add_child(cross)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	stack.add_child(row)
	var well := PanelContainer.new()
	well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	well.add_theme_stylebox_override("panel",_skin(Color("#182e54"),LINE,12,0,2))
	row.add_child(well)
	_altar = Altar.new()
	_altar.custom_minimum_size = Vector2(430,300)
	_altar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(_altar)
	for i: int in 3:
		var socket := RuneButton.new()
		socket.owner_panel = self
		socket.seat = i
		socket.size = Vector2(88,88)
		socket.pressed.connect(_remove.bind(i))
		_altar.add_child(socket)
		_slots.append(socket)
	_altar.resized.connect(_move_sockets)
	var right := PanelContainer.new()
	right.custom_minimum_size.x = 202
	right.add_theme_stylebox_override("panel",_skin(Color("#dbeaff"),LINE,12,10,1))
	row.add_child(right)
	var stage := VBoxContainer.new()
	stage.add_theme_constant_override("separation",7)
	right.add_child(stage)
	var glass := PanelContainer.new()
	glass.size_flags_vertical = Control.SIZE_EXPAND_FILL
	glass.custom_minimum_size = Vector2(180,144)
	glass.add_theme_stylebox_override("panel",_skin(Color("#f2f7ff"),Color("#a0bce5"),10,3,1))
	stage.add_child(glass)
	_chamber = FlaskLight.new()
	_chamber.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.add_child(_chamber)
	_flask = TextureRect.new()
	_flask.custom_minimum_size = Vector2(134,126)
	_flask.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_flask.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_flask.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flask.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_flask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.add_child(_flask)
	_result = _label("",11)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.custom_minimum_size.y = 20
	stage.add_child(_result)
	_note = _label("",9)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.y = 37
	stage.add_child(_note)
	_brew = _button("Сварить",true)
	stage.add_child(_brew)
	_brew.pressed.connect(func():
		if not _brew.disabled: brew_requested.emit(_picks.duplicate()))
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel",_skin(Color("#d7e8fc"),LINE,10,5,1))
	stack.add_child(tray)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tray.add_child(scroll)
	_choices = HBoxContainer.new()
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices.add_theme_constant_override("separation",6)
	scroll.add_child(_choices)
	hide()


func present(elements: Array[Dictionary], selected: Array[String] = []) -> void:
	_elements.clear()
	_seats = ["","",""]
	for supplied in elements:
		var id := str(supplied.get("id",""))
		if id.is_empty() or _elements.has(id): continue
		var entry: Dictionary = supplied.duplicate()
		entry["glow"] = ink(entry)
		entry["paths"] = paths(entry.get("motif",""))
		_elements[id] = entry
	var index := 0
	for id in selected:
		if index < 3 and _elements.has(id) and id not in _seats:
			_seats[index] = id
			index += 1
	_rebuild_shelf()
	_sync()
	show()
	_move_sockets()


func _rebuild_shelf() -> void:
	_runes.clear()
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	for id: String in _elements:
		var entry: Dictionary = _elements[id]
		var cell := PanelContainer.new()
		cell.custom_minimum_size.x = 73
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_stylebox_override("panel",_skin(Color("#edf5ff"),Color("#a7c2e9"),8,4,1))
		_choices.add_child(cell)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation",0)
		cell.add_child(column)
		var rune := RuneButton.new()
		rune.owner_panel = self
		rune.rune_id = id
		rune.entry = entry
		rune.tooltip_text = str(entry.get("label",id))
		rune.custom_minimum_size.y = 52
		rune.pressed.connect(_change.bind(id))
		column.add_child(rune)
		_runes.append(rune)
		var name := _label(rune.tooltip_text,9)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(name)


func _move_sockets() -> void:
	for i: int in _slots.size():
		_slots[i].position = _altar.size*Altar.ANCHORS[i]-_slots[i].size*.5
	_altar.queue_redraw()


func _change(id: String) -> void:
	if _mixing or not _elements.has(id): return
	var old := _seats.find(id)
	if old >= 0:
		_remove(old)
	else:
		var free_index := _seats.find("")
		if free_index >= 0: _place(id,free_index)


func _place(id: String,seat: int) -> void:
	if _mixing or seat < 0 or seat >= 3 or not _elements.has(id) or _seats[seat] == id: return
	var from := _seats.find(id)
	if from >= 0:
		_seats[from] = _seats[seat]
	_seats[seat] = id
	_sync()


func _remove(i: int) -> void:
	if _mixing or _seats[i].is_empty(): return
	_seats[i] = ""
	_sync()


func _sync() -> void:
	_picks.assign(_seats.filter(func(id): return not id.is_empty()))
	for i: int in _slots.size():
		var socket := _slots[i]
		socket.rune_id = _seats[i]
		socket.entry = _elements.get(_seats[i],{})
		socket.tooltip_text = str(socket.entry.get("label",""))
		socket.queue_redraw()
	for rune in _runes:
		rune.lit = rune.rune_id in _picks
		rune.queue_redraw()
	_altar.charge = float(_picks.size())/3.0
	_altar.queue_redraw()
	set_result("")
	recipe_changed.emit(_picks.duplicate())


func set_result(label: String, portrait: Texture2D = null, can_brew := false) -> void:
	_result.text = label
	_note.text = ""
	_flask.texture = portrait
	_brew.disabled = not can_brew or _picks.is_empty()


func set_note(words: String) -> void:
	_note.text = words


func set_mixing(on: bool) -> void:
	_mixing = on
	_brew.disabled = on or _flask.texture == null
	if not on:
		_chamber.progress = -1.0
		_altar.brew = -1.0
		_chamber.queue_redraw()
		_altar.queue_redraw()
		_flask.modulate = Color.WHITE


func set_brew_progress(progress: float) -> void:
	_chamber.progress = progress
	_altar.brew = progress
	_chamber.queue_redraw()
	_altar.queue_redraw()
	_flask.modulate = Color.WHITE.lerp(Color("#ddd0ff"),.49*sin(progress*PI))


func _label(words: String,pts: int) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font",FONT)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",INK)
	return label


func _button(words: String,primary := false) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 34
	button.add_theme_font_override("font",FONT)
	button.add_theme_font_size_override("font_size",11)
	for state: String in ["normal","hover","pressed"]:
		button.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color",Color.WHITE if primary else INK)
	button.add_theme_stylebox_override("normal",_skin(BLUE if primary else LIGHT,LINE,7,7,1))
	button.add_theme_stylebox_override("hover",_skin(Color("#567fc7") if primary else Color("#cbe2f9"),BLUE,7,7,1))
	button.add_theme_stylebox_override("pressed",_skin(Color("#30548e") if primary else Color("#b6d5f3"),BLUE,7,7,1))
	button.add_theme_stylebox_override("disabled",_skin(Color("#deebfa"),LINE,7,7,1))
	button.add_theme_color_override("font_disabled_color",Color("#587493"))
	return button


func _skin(fill: Color,edge: Color,radius: int,padding: int,border: int) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = fill
	skin.border_color = edge
	skin.set_border_width_all(border)
	skin.set_corner_radius_all(radius)
	for side: int in 4: skin.set_content_margin(side,padding)
	return skin
