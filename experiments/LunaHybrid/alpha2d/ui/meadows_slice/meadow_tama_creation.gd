extends Control
signal dismissed
signal creation_requested(appearance: Dictionary)

const Warm = preload("res://alpha2d/ui/meadows_slice/meadow_tamagotchi_theme.gd")
const Kit = preload("res://alpha2d/scripts/meadows/meadow_tama_kit.gd")
const BOX := Vector2(960,544)
const STAGE := Rect2(26,79,438,387)
const STAGE_POINT := Vector2(242,409)
const INK := Color("#694883")
const HONEY := Color("#ffd996")
const PALE := Color("#fff9e7")

var appearance := Kit.DEFAULT.duplicate()
var _art: TextureRect
var _tabs: Array[Button] = []
var _tiles: Array[Button] = []
var _tile_art: Array[TextureRect] = []
var _tile_text: Array[Label] = []
var _swatches: Array[Button] = []
var _color_controls: Control
var _hue: HSlider
var _saturation: HSlider
var _tone: HSlider
var _sample: ColorRect
var _pet_name: LineEdit
var _create: Button
var _close: Button
var _notice: Label
var _caption: Label
var _can_create := false
var _tab := 0
var _phase := 0.0
var _pending := -1.0
var _shape_key := ""
var _base_art: Image


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = BOX
	mouse_filter = Control.MOUSE_FILTER_STOP
	_label("Создание питомца",Rect2(27,14,630,46),23)
	_close = _button("×",Rect2(893,20,36,32))
	_close.pressed.connect(func(): dismissed.emit())
	_art = _thumbnail(null,Rect2(STAGE_POINT,Vector2(1,1)),self)

	for i in Kit.TABS.size():
		var tab := _button(Kit.TABS[i],Rect2(484+110*(i%4),80+38*(i/4),104,33))
		tab.toggle_mode = true
		tab.pressed.connect(_set_tab.bind(i))
		_tabs.append(tab)
	_caption = _label("",Rect2(484,157,420,28),12)
	for i in 7:
		var tile := _button("",Rect2(484+146*(i%3),188+78*(i/3),136,69))
		if i == 6: tile.position = Vector2(484,344)
		tile.toggle_mode = true
		_tile_art.append(_thumbnail(null,Rect2(7,6,47,56),tile))
		_tile_text.append(_label("",Rect2(58,3,77,63),8,tile))
		tile.pressed.connect(_pick.bind(i))
		_tiles.append(tile)
	_setup_color()

	_label("Имя",Rect2(26,475,48,36),12)
	_pet_name = LineEdit.new()
	_pet_name.max_length = 20
	_pet_name.placeholder_text = "Имя питомца"
	_pet_name.add_theme_font_override("font",Warm.PIXEL)
	_pet_name.add_theme_font_size_override("font_size",13)
	_pet_name.add_theme_color_override("font_color",Warm.INK)
	_pet_name.add_theme_color_override("caret_color",Warm.INK)
	var paper := Warm.plate(Color("#fffaf0"),Warm.LINE,7)
	paper.content_margin_left = 11
	paper.content_margin_right = 11
	_pet_name.add_theme_stylebox_override("normal",paper)
	_pet_name.add_theme_stylebox_override("focus",Warm.plate(Color.TRANSPARENT,INK,7,2))
	_place(self,_pet_name,Rect2(83,475,239,36))
	_pet_name.text_changed.connect(_name_changed)
	_pet_name.text_submitted.connect(func(_value: String): _confirm())
	var shuffle := _button("Случайно",Rect2(340,475,124,36))
	shuffle.pressed.connect(_shuffle)
	_notice = _label("",Rect2(484,473,258,41),10)
	_create = _button("Создать",Rect2(767,475,157,36),true)
	_create.pressed.connect(_confirm)
	get_viewport().size_changed.connect(_fit)
	hide()


func present(can_create := false) -> void:
	_can_create = can_create
	appearance = Kit.DEFAULT.duplicate()
	_pet_name.text = appearance.name
	_notice.text = ""
	_set_tab(0)
	_render_art()
	_name_changed(_pet_name.text)
	_fit()
	show()
	_close.grab_focus()


func set_notice(message: String) -> void:
	_notice.text = message


func _set_tab(index: int) -> void:
	_tab = index
	var painting := _tab == Kit.SLOTS.size()
	_caption.text = Kit.TABS[_tab]
	_color_controls.visible = painting
	for i in _tabs.size(): _tabs[i].set_pressed_no_signal(i == index)
	for tile in _tiles: tile.hide()
	if painting:
		_sync_color()
		return
	var slot: String = Kit.SLOTS[_tab]
	for i in Kit.PARTS[slot].size():
		var tile := _tiles[i]
		var name_label := _tile_text[i]
		tile.show()
		tile.tooltip_text = Kit.PARTS[slot][i]
		tile.set_pressed_no_signal(i == appearance[slot])
		_tile_art[i].texture = Kit.thumbnail(slot,i)
		name_label.text = Kit.PARTS[slot][i]
		name_label.position.x = 9 if _tile_art[i].texture == null else 58
		name_label.size.x = 118 if _tile_art[i].texture == null else 77


func _pick(index: int) -> void:
	if _tab >= Kit.SLOTS.size(): return
	var slot: String = Kit.SLOTS[_tab]
	if index >= Kit.PARTS[slot].size(): return
	appearance[slot] = index
	for i in _tiles.size(): _tiles[i].set_pressed_no_signal(i == index)
	_render_art()


func _setup_color() -> void:
	_color_controls = Control.new()
	_place(self,_color_controls,Rect2(484,192,437,249))
	for i in Kit.PRESET_COLORS.size():
		var paint := Color.html(Kit.PRESET_COLORS[i])
		var tile := _button("",Rect2())
		tile.reparent(_color_controls,false)
		tile.position = Vector2(i*47,4)
		tile.size = Vector2(39,35)
		tile.toggle_mode = true
		tile.tooltip_text = Kit.PRESET_NAMES[i]
		tile.add_theme_stylebox_override("normal",Warm.plate(paint,paint.darkened(.22),6))
		tile.add_theme_stylebox_override("hover",Warm.plate(paint.lightened(.18),INK,6))
		for state in ["pressed","hover_pressed"]:
			tile.add_theme_stylebox_override(state,Warm.plate(paint,INK,6,2))
		tile.pressed.connect(_preset.bind(i))
		_swatches.append(tile)
	_sample = ColorRect.new()
	_sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_color_controls,_sample,Rect2(389,4,36,35))
	_hue = _slider("Оттенок",59)
	_saturation = _slider("Насыщенность",115)
	_tone = _slider("Светлота",171)
	var rainbow := Gradient.new()
	rainbow.colors = PackedColorArray([Color.RED,Color.YELLOW,Color.GREEN,Color.CYAN,Color.BLUE,Color.MAGENTA,Color.RED])
	rainbow.offsets = PackedFloat32Array([0.0,1.0/6,2.0/6,3.0/6,4.0/6,5.0/6,1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = rainbow
	texture.width = 417
	texture.height = 9
	var fill := StyleBoxTexture.new()
	fill.texture = texture
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	_hue.add_theme_stylebox_override("slider",fill)
	_hue.add_theme_stylebox_override("grabber_area",StyleBoxEmpty.new())
	_hue.add_theme_stylebox_override("grabber_area_highlight",StyleBoxEmpty.new())
	_color_controls.hide()


func _slider(words: String,y: int) -> HSlider:
	_label(words,Rect2(0,y,420,19),11,_color_controls)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.005
	slider.custom_minimum_size = Vector2(1,19)
	_place(_color_controls,slider,Rect2(0,y+23,425,20))
	var track := Warm.plate(Color("#ead2ad"),Warm.LINE,4)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	slider.add_theme_stylebox_override("slider",track)
	slider.add_theme_stylebox_override("grabber_area",Warm.plate(HONEY,Warm.LINE,4))
	slider.add_theme_stylebox_override("grabber_area_highlight",Warm.plate(HONEY,INK,4))
	slider.value_changed.connect(_paint_changed)
	return slider


func _sync_color() -> void:
	var paint := Color.html(appearance.paint)
	_hue.set_value_no_signal(paint.h)
	_saturation.set_value_no_signal(paint.s)
	_tone.set_value_no_signal(paint.v)
	_show_paint(paint)


func _show_paint(paint: Color) -> void:
	_sample.color = paint
	for i in _swatches.size(): _swatches[i].set_pressed_no_signal(Kit.PRESET_COLORS[i] == appearance.paint)


func _preset(index: int) -> void:
	appearance.paint = Kit.PRESET_COLORS[index]
	_sync_color()
	_render_art()


func _paint_changed(_value: float) -> void:
	var paint := Color.from_hsv(_hue.value,_saturation.value,_tone.value)
	appearance.paint = paint.to_html(false)
	_show_paint(paint)
	if _pending < 0.0: _pending = .040


func _name_changed(value: String) -> void:
	appearance.name = value
	_notice.text = ""
	_create.disabled = not _can_create or Kit.clean(appearance).is_empty()


func _confirm() -> void:
	if not _create.disabled:
		creation_requested.emit(Kit.clean(appearance))


func _shuffle() -> void:
	var previous := appearance.duplicate()
	while appearance == previous:
		for slot in Kit.SLOTS:
			appearance[slot] = randi_range(0,Kit.PARTS[slot].size()-1)
		appearance.paint = Kit.PRESET_COLORS.pick_random()
	_set_tab(_tab)
	_render_art()


func _render_art() -> void:
	_pending = -1.0
	var key := ""
	for slot in Kit.SLOTS: key += str(appearance[slot])
	if key != _shape_key:
		_base_art = Kit.geometry(appearance)
		_shape_key = key
	var colored := _base_art.duplicate() as Image
	Kit.dye(colored,Color.html(appearance.paint))
	_art.texture = ImageTexture.create_from_image(colored)
	var extent := _art.texture.get_size() * .94
	_art.size = extent
	_art.position = STAGE_POINT-Vector2(extent.x*.5,extent.y)
	_art.pivot_offset = Vector2(extent.x*.5,extent.y)


func _process(dt: float) -> void:
	if not visible: return
	if _pending >= 0.0:
		_pending -= dt
		if _pending <= 0.0: _render_art()
	_phase = fmod(_phase+dt*2,TAU)
	_art.scale.y = 1.0+sin(_phase)*.010


func _fit() -> void:
	var viewport := get_viewport_rect().size
	scale = Vector2.ONE * minf(1.0,minf((viewport.x-20.0)/BOX.x,(viewport.y-20.0)/BOX.y))
	position = (viewport-BOX*scale)*.5


func _thumbnail(texture: Texture2D, area: Rect2, parent: Control) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent,rect,area)
	return rect


func _place(parent: Control, child: Control, area: Rect2) -> void:
	parent.add_child(child)
	child.position = area.position
	child.size = area.size


func _label(words: String, area: Rect2, pts: int, parent: Control = null) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font",Warm.PIXEL)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",Warm.INK)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(parent if parent != null else self,label,area)
	return label


func _button(words: String, area: Rect2, primary := false) -> Button:
	var button := Button.new()
	button.text = words
	Warm.button(button,primary)
	_place(self,button,area)
	return button


func _draw() -> void:
	Warm.frame(self,BOX)
	draw_style_box(Warm.plate(Color("#ffe3a2"),Warm.LINE,12),STAGE)
	var window := Warm.plate(Color("#fff2c5"),Color("#e9bf7e"),64)
	window.corner_radius_bottom_left = 12
	window.corner_radius_bottom_right = 12
	draw_style_box(window,Rect2(82,104,325,296))
	draw_set_transform(Vector2(243,425),0,Vector2(1,.17))
	draw_circle(Vector2.ZERO,159,Color("#dca465"),true,-1,true)
	draw_circle(Vector2(0,-16),159,Color("#fff0c8"),true,-1,true)
	draw_circle(Vector2(0,-34),103,Color("#c7955a43"),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(474,79),Vector2(474,466),Warm.LINE,1)
