extends CenterContainer
## Presentation only. The caller resolves the recipe and authorizes filling.
signal recipe_changed(elements: Array[String])
signal brew_requested(elements: Array[String])
signal dismissed

const FONT = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const ART = preload("res://assets/meadows_slice/ui/tools/showcase/mia-lab.webp")
const INK := Color("#163456")
const ICE := Color("#eef8ff")
const BLUE := Color("#3d75b6")
const RIM := Color("#7ba9d5")
var _picks: Array[String] = []
var _elements := {}
var _choices: GridContainer
var _slots: HBoxContainer
var _result: Label
var _flask: TextureRect
var _brew: Button
var _note: Label
var _mixing := false
var _glass: FlaskGlass
var _motifs := {}

class FlaskGlass extends Control:
	var brew := -1.0

	func _draw() -> void:
		var center := Vector2(size.x*.5,size.y*.69)
		for y: int in 20:
			var u := float(y)/20.0
			draw_rect(Rect2(4,4+u*(size.y-8),size.x-8,(size.y-8)/20.0+1),
				Color("#c7dbfa").lerp(Color("#eff9ff"),u))
		for width: float in [42.0,66.0]:
			var points := PackedVector2Array()
			for i: int in 49:
				points.append(center+Vector2.from_angle(i*TAU/48.0)*Vector2(width,width*.19))
			draw_polyline(points,Color("#82a8dcac"),1.1,true)
		if brew < 0: return
		var bloom := sin(brew*PI)
		for j: int in range(5,0,-1):
			draw_circle(center-Vector2(0,20),26.0+j*7.0,Color(.42,.64,1,.038*bloom),true,-1,true)
		for i: int in 12:
			var t := fposmod(brew*1.25+i*.163,1.0)
			var p := center + Vector2(cos(t*TAU+i)*lerpf(16.0,54.0,t),-t*80.0)
			var glow := Color("#457ce2" if i%2 else "#b67cda")
			glow.a = .83*sin(t*PI)*smoothstep(0,.14,brew)*(1.0-smoothstep(.86,1,brew))
			draw_circle(p,3.8+(i%3)*.9,Color(glow.r,glow.g,glow.b,glow.a*.23),true,-1,true)
			draw_circle(p,1.8+(i%3)*.8,glow,true,-1,true)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(640,0)
	var casing := _skin(ICE,RIM,14)
	casing.set_border_width_all(2)
	for side: int in 4: casing.set_content_margin(side,13)
	casing.shadow_color = Color("#1837616e")
	casing.shadow_size = 8
	casing.shadow_offset = Vector2(0,4)
	frame.add_theme_stylebox_override("panel",casing)
	add_child(frame)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",10)
	frame.add_child(stack)
	var bar := HBoxContainer.new()
	stack.add_child(bar)
	var crest := _art(ART,Vector2(42,36))
	bar.add_child(crest)
	var title := _label("Лаборатория Мии",17)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	var cross := _button("×")
	cross.custom_minimum_size.x = 34
	cross.pressed.connect(func(): dismissed.emit())
	bar.add_child(cross)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation",12)
	stack.add_child(split)
	var ingredients := VBoxContainer.new()
	ingredients.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(ingredients)
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel",_skin(Color("#dbeaff"),RIM,10))
	ingredients.add_child(tray)
	var mix := VBoxContainer.new()
	mix.add_theme_constant_override("separation",7)
	tray.add_child(mix)
	mix.add_child(_label("Состав",11))
	_slots = HBoxContainer.new()
	mix.add_child(_slots)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 169
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ingredients.add_child(scroll)
	_choices = GridContainer.new()
	_choices.columns = 2
	_choices.add_theme_constant_override("v_separation",6)
	_choices.add_theme_constant_override("h_separation",6)
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_choices)
	var plate := PanelContainer.new()
	plate.custom_minimum_size.x = 207
	plate.add_theme_stylebox_override("panel",_skin(Color("#d8eafd"),RIM,10))
	split.add_child(plate)
	var preview := VBoxContainer.new()
	plate.add_child(preview)
	var glass_case := PanelContainer.new()
	glass_case.add_theme_stylebox_override("panel",_skin(Color("#ecf5ff"),RIM,8))
	preview.add_child(glass_case)
	_glass = FlaskGlass.new()
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass_case.add_child(_glass)
	_flask = _art(null,Vector2(116,109))
	_flask.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	glass_case.add_child(_flask)
	_result = _label("",11)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.custom_minimum_size.y = 24
	preview.add_child(_result)
	_note = _label("",9)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.y = 34
	preview.add_child(_note)
	_brew = _button("Сварить",true)
	preview.add_child(_brew)
	_brew.pressed.connect(func():
		if not _brew.disabled: brew_requested.emit(_picks.duplicate()))
	hide()

## Entries: {id, label, icon?, available?}. No recipe knowledge lives in this panel.
func present(elements: Array[Dictionary], selected: Array[String] = []) -> void:
	_elements.clear()
	_picks.clear()
	for entry: Dictionary in elements:
		var id := str(entry.get("id",""))
		if not id.is_empty() and not _elements.has(id): _elements[id] = entry
	for id: String in selected:
		if _picks.size() < 3 and _elements.has(id) and not _picks.has(id): _picks.append(id)
	_rebuild()
	show()
	recipe_changed.emit(_picks.duplicate())

## Display only what the recipe resolver allows the player to know.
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
		_glass.brew = -1.0
		_glass.queue_redraw()
		_flask.modulate = Color.WHITE


func set_brew_progress(progress: float) -> void:
	_glass.brew = progress
	_glass.queue_redraw()
	_flask.modulate = Color.WHITE.lerp(Color("#ddc9ff"),.48*sin(progress*PI))
	if is_equal_approx(progress,1.0):
		_flask.modulate = Color.WHITE


func _change(id: String) -> void:
	if _mixing: return
	if _picks.has(id):
		_picks.erase(id)
	elif _picks.size() < 3 and _elements[id].get("available",true):
		_picks.append(id)
	else:
		return
	_rebuild()
	recipe_changed.emit(_picks.duplicate())

func _rebuild() -> void:
	for holder: Control in [_slots,_choices]:
		for child: Node in holder.get_children():
			holder.remove_child(child)
			child.queue_free()
	for i: int in 3:
		var id := _picks[i] if i < _picks.size() else ""
		var cell := _button("·" if id.is_empty() else str(_elements[id].get("label",id))+" ×")
		if not id.is_empty():
			cell.icon = _motif(_elements[id])
			cell.tooltip_text = str(_elements[id].get("label",id))
			cell.add_theme_constant_override("icon_max_width",21)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.disabled = id.is_empty()
		cell.pressed.connect(_change.bind(id))
		_slots.add_child(cell)
	for id: String in _elements:
		var entry: Dictionary = _elements[id]
		var choice := _button(str(entry.get("label",id)),_picks.has(id))
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.icon = _motif(entry)
		choice.custom_minimum_size = Vector2(103,46)
		choice.add_theme_constant_override("h_separation",5)
		choice.add_theme_constant_override("icon_max_width",25)
		choice.disabled = not _picks.has(id) and (not entry.get("available",true) or _picks.size() >= 3)
		choice.pressed.connect(_change.bind(id))
		_choices.add_child(choice)
	set_result("")

func _motif(entry: Dictionary) -> Texture2D:
	var id := str(entry.get("id",""))
	if _motifs.has(id): return _motifs[id]
	if entry.get("icon") is Texture2D: return entry["icon"]
	var ink := str(entry.get("ink","#6c8abf"))
	var shapes := {
		"heart":'<path d="M16 24S6 18 7 12c.5-4 5-6 9-2 4-4 8.5-2 9 2 1 6-9 12-9 12Z" fill="INK" stroke="white" stroke-width="1.25"/>',
		"leaf":'<path d="M8 21Q8 9 23 8c0 11-5 16-14 14m-1 3 12-12" fill="INK" stroke="white" stroke-width="1.35" stroke-linecap="round"/>',
		"spark":'<path d="M16 5q2 9 11 11-9 2-11 11-2-9-11-11 9-2 11-11Z" fill="INK" stroke="white" stroke-width="1.5"/>',
		"clock":'<circle cx="16" cy="16" r="8" fill="INK" stroke="white" stroke-width="1.5"/><path d="M16 11v5l4 2" fill="none" stroke="white" stroke-width="1.75" stroke-linecap="round"/>',
	}
	var shape: String = shapes.get(entry.get("motif",""),'<path d="M9 10 17 7 24 13 22 22 13 25 7 19Z" fill="INK" stroke="white" stroke-width="1.5"/>')
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><circle cx="16" cy="16" r="14" fill="INK" opacity=".19"/>'+shape+'</svg>'
	var art := Image.new()
	if art.load_svg_from_string(svg.replace("INK",ink),2.0) != OK: return null
	_motifs[id] = ImageTexture.create_from_image(art)
	return _motifs[id]


func _label(words: String, pts: int) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font",FONT)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",INK)
	return label

func _art(texture: Texture2D, edge: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.custom_minimum_size = edge
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

func _button(words: String, primary := false) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 31
	button.add_theme_font_override("font",FONT)
	button.add_theme_font_size_override("font_size",9)
	button.add_theme_color_override("font_color",Color.WHITE if primary else INK)
	button.add_theme_color_override("font_hover_color",Color.WHITE if primary else INK)
	button.add_theme_color_override("font_pressed_color",Color.WHITE if primary else INK)
	button.add_theme_color_override("font_disabled_color",Color("#587493"))
	button.add_theme_stylebox_override("pressed",_skin(Color("#315e9d") if primary else Color("#c1ddfa"),BLUE,6))
	button.add_theme_stylebox_override("normal",_skin(BLUE if primary else Color("#f7fcff"),RIM,6))
	button.add_theme_stylebox_override("hover",_skin(Color("#6799ca") if primary else Color("#c1ddfa"),BLUE,6))
	button.add_theme_stylebox_override("disabled",_skin(Color("#e1ebf5"),Color("#abc3dd"),6))
	return button

func _skin(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	for side: int in 4: box.set_content_margin(side,8)
	return box
