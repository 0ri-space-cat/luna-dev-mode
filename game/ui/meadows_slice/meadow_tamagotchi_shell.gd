extends Control
## Interface only. The caller supplies the pet, meters and permitted actions.
signal care_requested(action: String)
signal toggle_requested
signal edit_requested
signal dismissed

const Warm = preload("res://ui/meadows_slice/meadow_tamagotchi_theme.gd")
const FULL := Vector2(548,372)
const ACTIONS := ["treat","sleep","wash"]
const NAMES := ["Вкусняшка","Сон","Мытьё"]
const INK := Warm.INK
const PET_BOX := Rect2(21,62,273,197)
var _portrait: TextureRect
var _title: Label
var _empty: Label
var _toggle: Button
var _edit: Button
var _close: Button
var _care: Dictionary = {}
var _mood := 0.0
var _satiety := 0.0
var _occupied := false
var _bounds_cache := {}
var _meters: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = FULL
	size = FULL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_label("Тамагочи",Rect2(23,14,435,36),21)
	_close = _button("×",Rect2(491,17,34,31))
	_close.tooltip_text = "Закрыть"
	_close.pressed.connect(func(): dismissed.emit())

	_portrait = TextureRect.new()
	_place(_portrait,Rect2(45,76,225,147))
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = _label("",Rect2(40,225,236,23),12,true)
	_empty = _label("Нет питомца",Rect2(32,136,250,27),12,true)
	_meters = Control.new()
	_meters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_meters,Rect2(308,62,219,197))
	_meter_title("Сытость",Vector2(14,32))
	_meter_title("Настроение",Vector2(14,114))

	for i in ACTIONS.size():
		var action: String = ACTIONS[i]
		var care := _button("",Rect2(21 + i*171,272,164,43))
		care.tooltip_text = NAMES[i]
		care.pressed.connect(func(): care_requested.emit(action))
		_care[action] = care
		var glyph := CareGlyph.new()
		glyph.kind = i
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		care.add_child(glyph)
		glyph.position = Vector2(14,10)
		glyph.size = Vector2(22,22)
		var caption := _label(NAMES[i],Rect2(38,0,120,43),10,true)
		caption.reparent(care,false)

	_toggle = _button("Вызвать",Rect2(21,328,141,31))
	_toggle.pressed.connect(func(): toggle_requested.emit())
	_edit = _button("Мастерская  ›",Rect2(348,325,179,35),true)
	_edit.pressed.connect(func(): edit_requested.emit())
	get_viewport().size_changed.connect(_fit)
	hide()


## satiety and mood are display fractions, not game time or gameplay state.
func present(pet_name: String, portrait: Texture2D = null, satiety := 0.0, mood := 0.0,
		active := false, available: Array[String] = ["treat","sleep","wash"], can_toggle := true) -> void:
	if not is_node_ready():
		return
	_occupied = not pet_name.is_empty()
	_title.text = pet_name
	_empty.visible = not _occupied
	_portrait.texture = _trim(portrait) if _occupied else null
	_mood = clampf(mood,0,1)
	_satiety = clampf(satiety,0,1)
	_meters.visible = _occupied
	_toggle.text = "Отозвать" if active else "Вызвать"
	_toggle.disabled = not _occupied or not can_toggle
	for action: String in ACTIONS:
		var control: Button = _care[action]
		control.disabled = not _occupied or not available.has(action)
		control.get_child(0).queue_redraw()
		control.get_child(1).add_theme_color_override("font_color",Warm.MUTED if control.disabled else INK)
	_fit()
	show()
	_edit.grab_focus()
	queue_redraw()


func _fit() -> void:
	var viewport := get_viewport_rect().size
	scale = Vector2.ONE * minf(1.0,minf((viewport.x-20.0)/FULL.x,(viewport.y-20.0)/FULL.y))
	position = (viewport-FULL*scale)*.5


func _trim(texture: Texture2D) -> Texture2D:
	if texture == null or texture is AtlasTexture:
		return texture
	if not _bounds_cache.has(texture):
		var pixels := texture.get_image()
		if pixels == null or not pixels.get_used_rect().has_area():
			return texture
		var cropped := AtlasTexture.new()
		cropped.atlas = texture
		cropped.region = Rect2(pixels.get_used_rect())
		cropped.filter_clip = true
		_bounds_cache[texture] = cropped
	return _bounds_cache[texture]


func _place(control: Control, area: Rect2) -> void:
	add_child(control)
	control.position = area.position
	control.size = area.size


func _meter_title(words: String, at: Vector2) -> void:
	var label := _label(words,Rect2(at,Vector2(189,24)),12)
	label.reparent(_meters,false)


func _label(words: String, area: Rect2, pts: int, centered := false) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font",Warm.PIXEL)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(label,area)
	return label


func _button(words: String, area: Rect2, primary := false) -> Button:
	var button := Button.new()
	button.text = words
	Warm.button(button,primary)
	_place(button,area)
	return button


func _meter(at: Vector2, value: float, tone: Color) -> void:
	var trough := Rect2(at,Vector2(189,13))
	draw_style_box(Warm.plate(Color("#f4e3bf"),Color("#e0c599"),5),trough)
	var fill := trough.grow(-2.0)
	fill.size.x *= value
	if fill.size.x > 0.0:
		draw_style_box(Warm.plate(tone,Color.TRANSPARENT,mini(4,floori(fill.size.x*.5)),0),fill)


func _draw() -> void:
	Warm.frame(self,FULL)
	draw_line(Vector2(22,55),Vector2(526,55),Warm.LINE,1)
	draw_style_box(Warm.plate(Color("#fff0c1"),Warm.LINE,8),PET_BOX)
	if _occupied:
		draw_set_transform(Vector2(158,220),0.0,Vector2(1,.17))
		draw_circle(Vector2.ZERO,57,Color("#d49c5452"),true,-1,true)
		draw_set_transform(Vector2.ZERO)
		draw_style_box(Warm.plate(Warm.VANILLA,Warm.LINE,8),Rect2(308,62,219,197))
		draw_line(Vector2(322,158),Vector2(511,158),Color("#efd6aa"),1)
		_meter(Vector2(322,125),_satiety,Warm.ORANGE)
		_meter(Vector2(322,207),_mood,Color("#efc263"))


class CareGlyph extends Control:
	var kind := 0

	func _draw() -> void:
		var c := Warm.MUTED if (get_parent() as Button).disabled else Warm.INK
		match kind:
			0:
				draw_circle(Vector2(11,11),8,Color("#f4ca89"),true,-1,true)
				draw_arc(Vector2(11,11),8,0,TAU,32,c,1.5,true)
				for at: Vector2 in [Vector2(8,7),Vector2(15,9),Vector2(10,15)]:
					draw_circle(at,1.3,c,true,-1,true)
			1:
				var outline := PackedVector2Array()
				for i in 26:
					outline.append(Vector2(11,11)+Vector2.from_angle(PI*.15+PI*1.52*i/25.0)*8)
				outline.append_array(PackedVector2Array([Vector2(9,8),Vector2(12,12),Vector2(16,14),outline[0]]))
				draw_polyline(outline,c,1.5,true)
			2:
				draw_polyline(PackedVector2Array([Vector2(11,2),Vector2(5,11),Vector2(5,15),Vector2(8,19),
					Vector2(14,19),Vector2(17,15),Vector2(17,11),Vector2(11,2)]),c,1.5,true)
				draw_line(Vector2(8,14),Vector2(10,16),c,1.3,true)
