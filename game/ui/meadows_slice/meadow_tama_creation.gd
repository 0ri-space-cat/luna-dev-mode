extends Control
## Creation-only preview. All appearances share one body and the same attachment coordinates.
signal dismissed
signal creation_requested(appearance: Dictionary)

const Warm = preload("res://ui/meadows_slice/meadow_tamagotchi_theme.gd")
const BOX := Vector2(876,484)
const BODY = preload("res://assets/meadows_slice/ui/tamagotchi/body.webp")
const EARS := [preload("res://assets/meadows_slice/ui/tamagotchi/ears-pointed.webp"),
	preload("res://assets/meadows_slice/ui/tamagotchi/ears-round.webp")]
const TAILS := [preload("res://assets/meadows_slice/ui/tamagotchi/tail-plume.webp"),
	preload("res://assets/meadows_slice/ui/tamagotchi/tail-curl.webp")]
const EAR_GEOMETRY := [Rect2(302,24,212,139),Rect2(302,66,205,95)]
const TAIL_GEOMETRY := [Rect2(26,140,267,266),Rect2(93,220,207,176)]
const BODY_GEOMETRY := Rect2(200,111,327,396)
const PROJECTION := Vector2(54,91)
const PREVIEW_SCALE := .58

var _ear := 0
var _tail := 0
var _ear_art: TextureRect
var _tail_art: TextureRect
var _body_art: TextureRect
var _ear_tiles: Array[Button] = []
var _tail_tiles: Array[Button] = []
var _create: Button
var _close: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = BOX
	mouse_filter = Control.MOUSE_FILTER_STOP
	_label("Создание питомца",Rect2(28,16,650,40),22)
	_close = _button("×",Rect2(814,20,36,32))
	_close.pressed.connect(func(): dismissed.emit())
	_tail_art = _art(null)
	_ear_art = _art(null)
	_body_art = _art(BODY)
	_place_layer(_body_art,BODY_GEOMETRY)

	_label("Уши",Rect2(493,81,326,23),14)
	_label("Хвост",Rect2(493,235,326,23),14)
	_make_parts(_ear_tiles,EARS,["Острые","Круглые"],112,true)
	_make_parts(_tail_tiles,TAILS,["Пушистый","Калачиком"],266,false)
	_create = _button("Создать",Rect2(675,426,161,34),true)
	_create.pressed.connect(func():
		if not _create.disabled:
			creation_requested.emit({"body":"cream_quadruped","ears":_ear,"tail":_tail}))
	get_viewport().size_changed.connect(_fit)
	hide()


func present(can_create := false) -> void:
	_ear = 0
	_tail = 0
	_sync_appearance()
	_create.disabled = not can_create
	_fit()
	show()
	_close.grab_focus()


func _make_parts(tiles: Array[Button], textures: Array, names: Array, y: float, ear: bool) -> void:
	for i in names.size():
		var tile := _button("",Rect2(493+176*i,y,164,103))
		tile.toggle_mode = true
		tile.tooltip_text = names[i]
		var thumb := _art(textures[i])
		thumb.reparent(tile,false)
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.position = Vector2(24,7)
		thumb.size = Vector2(116,65)
		var title := _label(names[i],Rect2(2,74,160,20),10)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.reparent(tile,false)
		tile.pressed.connect(_pick.bind(ear,i))
		tiles.append(tile)


func _pick(ear: bool, index: int) -> void:
	if ear:
		_ear = index
	else:
		_tail = index
	_sync_appearance()


func _sync_appearance() -> void:
	_ear_art.texture = EARS[_ear]
	_tail_art.texture = TAILS[_tail]
	_place_layer(_ear_art,EAR_GEOMETRY[_ear])
	_place_layer(_tail_art,TAIL_GEOMETRY[_tail])
	for i in _ear_tiles.size():
		_ear_tiles[i].set_pressed_no_signal(i == _ear)
	for i in _tail_tiles.size():
		_tail_tiles[i].set_pressed_no_signal(i == _tail)


func _place_layer(layer: TextureRect, geometry: Rect2) -> void:
	layer.position = PROJECTION + geometry.position*PREVIEW_SCALE
	layer.size = geometry.size*PREVIEW_SCALE


func _fit() -> void:
	var viewport := get_viewport_rect().size
	scale = Vector2.ONE * minf(1.0,minf((viewport.x-20.0)/BOX.x,(viewport.y-20.0)/BOX.y))
	position = (viewport-BOX*scale)*.5


func _art(texture: Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


func _label(words: String, area: Rect2, pts: int) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font",Warm.PIXEL)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",Warm.INK)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.position = area.position
	label.size = area.size
	return label


func _button(words: String, area: Rect2, primary := false) -> Button:
	var button := Button.new()
	button.text = words
	Warm.button(button,primary)
	add_child(button)
	button.position = area.position
	button.size = area.size
	return button


func _draw() -> void:
	Warm.frame(self,BOX)
	draw_line(Vector2(27,63),Vector2(849,63),Warm.LINE,1)
	draw_style_box(Warm.plate(Color("#fff0c4"),Warm.LINE,9),Rect2(27,78,430,330))
	draw_style_box(Warm.plate(Warm.VANILLA,Warm.LINE,9),Rect2(477,78,372,330))
	draw_line(Vector2(494,227),Vector2(830,227),Warm.LINE,1)
	draw_set_transform(Vector2(267,383),0,Vector2(1,.14))
	draw_circle(Vector2.ZERO,111,Color("#d49c5445"),true,-1,true)
	draw_set_transform(Vector2.ZERO)
