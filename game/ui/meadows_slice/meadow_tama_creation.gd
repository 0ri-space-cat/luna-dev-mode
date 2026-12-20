extends Control
signal dismissed
signal creation_requested(appearance: Dictionary)

const Warm = preload("res://ui/meadows_slice/meadow_tamagotchi_theme.gd")
const Kit = preload("res://scripts/meadows/meadow_tama_kit.gd")
const BOX := Vector2(876,484)
const STAGE := Rect2(27,76,427,337)
const STAGE_ART := Rect2(72,105,334,259)
const PURPLE := Color("#735386")
var appearance := Kit.DEFAULT.duplicate()
var _art: TextureRect
var _ear_tiles: Array[Button] = []
var _tail_tiles: Array[Button] = []
var _coat_tiles: Array[Button] = []
var _pet_name: LineEdit
var _create: Button
var _close: Button
var _notice: Label
var _can_create := false
var _phase := 0.0
var _portraits := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = BOX
	mouse_filter = Control.MOUSE_FILTER_STOP
	_label("Создание питомца",Rect2(28,15,650,40),22)
	_close = _button("×",Rect2(814,20,36,32))
	_close.pressed.connect(func(): dismissed.emit())
	_art = _thumbnail(null,STAGE_ART,self)
	_art.pivot_offset = Vector2(STAGE_ART.size.x*.5,STAGE_ART.size.y*.91)

	_label("Уши",Rect2(480,76,330,21),13)
	_label("Хвост",Rect2(480,170,330,21),13)
	_make_parts(_ear_tiles,Kit.EAR_NAMES,99,true)
	_make_parts(_tail_tiles,Kit.TAIL_NAMES,193,false)
	_label("Окрас",Rect2(480,265,330,24),13)
	for i in Kit.COLORS.size():
		var tile := _button(Kit.COLOR_NAMES[i],Rect2(480+i*123,293,114,42))
		tile.toggle_mode = true
		tile.add_theme_stylebox_override("normal",Warm.plate(Kit.COLORS[i].lightened(.38),Warm.LINE,7))
		tile.add_theme_stylebox_override("hover",Warm.plate(Kit.COLORS[i].lightened(.54),PURPLE,7))
		for state in ["pressed","hover_pressed"]:
			tile.add_theme_stylebox_override(state,Warm.plate(Kit.COLORS[i].lightened(.27),PURPLE,7,2))
		tile.pressed.connect(_pick.bind("coat",i))
		_coat_tiles.append(tile)
	_label("Имя",Rect2(480,345,330,20),13)
	_pet_name = LineEdit.new()
	_pet_name.max_length = 20
	_pet_name.placeholder_text = "Имя питомца"
	_pet_name.add_theme_font_override("font",Warm.PIXEL)
	_pet_name.add_theme_font_size_override("font_size",13)
	_pet_name.add_theme_color_override("font_color",Warm.INK)
	_pet_name.add_theme_color_override("caret_color",Warm.INK)
	var paper := Warm.plate(Color("#fffaf0"),Warm.LINE,7,1)
	paper.content_margin_left = 11
	paper.content_margin_right = 11
	_pet_name.add_theme_stylebox_override("normal",paper)
	_pet_name.add_theme_stylebox_override("focus",Warm.plate(Color.TRANSPARENT,PURPLE,7,2))
	_place(self,_pet_name,Rect2(480,370,360,37))
	_pet_name.text_changed.connect(_name_changed)
	_pet_name.text_submitted.connect(func(_value: String): _confirm())
	var shuffle := _button("Случайно",Rect2(27,427,136,35))
	shuffle.pressed.connect(_shuffle)
	_notice = _label("",Rect2(180,427,483,35),11)
	_create = _button("Создать",Rect2(675,427,164,35),true)
	_create.pressed.connect(_confirm)
	get_viewport().size_changed.connect(_fit)
	hide()


func present(can_create := false) -> void:
	_can_create = can_create
	appearance = Kit.DEFAULT.duplicate()
	_pet_name.text = appearance.name
	_notice.text = ""
	_sync()
	_fit()
	show()
	_close.grab_focus()


func set_notice(message: String) -> void:
	_notice.text = message


func _name_changed(value: String) -> void:
	appearance.name = value
	_notice.text = ""
	_create.disabled = not _can_create or Kit.clean(appearance).is_empty()


func _confirm() -> void:
	if not _create.disabled:
		creation_requested.emit(Kit.clean(appearance))


func _make_parts(tiles: Array[Button], names: Array, y: float, ears: bool) -> void:
	for i in names.size():
		var tile := _button("",Rect2(480+184*i,y,174,64))
		tile.toggle_mode = true
		_thumbnail(Kit.thumbnail(ears,i),Rect2(7,6,56,52),tile)
		_label(names[i],Rect2(66,4,103,54),10,tile)
		tile.pressed.connect(_pick.bind("ears" if ears else "tail",i))
		tiles.append(tile)


func _pick(key: String, index: int) -> void:
	appearance[key] = index
	_sync()


func _shuffle() -> void:
	var current: int = int(appearance.ears) + 2 * int(appearance.tail) + 4 * int(appearance.coat)
	var candidate := (current + randi_range(1,11)) % 12
	appearance.ears = candidate % 2
	appearance.tail = (candidate >> 1) % 2
	appearance.coat = candidate >> 2
	_sync()


func _sync() -> void:
	var key := "%s%s%s" % [appearance.ears,appearance.tail,appearance.coat]
	if not _portraits.has(key):
		_portraits[key] = Kit.composite(appearance)
	_art.texture = _portraits[key]
	for i in _ear_tiles.size(): _ear_tiles[i].set_pressed_no_signal(i == appearance.ears)
	for i in _tail_tiles.size(): _tail_tiles[i].set_pressed_no_signal(i == appearance.tail)
	for i in _coat_tiles.size(): _coat_tiles[i].set_pressed_no_signal(i == appearance.coat)
	_name_changed(_pet_name.text)


func _process(dt: float) -> void:
	if not visible: return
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
	draw_style_box(window,Rect2(83,100,318,252))
	draw_set_transform(Vector2(241,366),0,Vector2(1,.17))
	draw_circle(Vector2.ZERO,152,Color("#dca465"),true,-1,true)
	draw_circle(Vector2(0,-16),152,Color("#fff0c8"),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(467,76),Vector2(467,409),Warm.LINE,1)
