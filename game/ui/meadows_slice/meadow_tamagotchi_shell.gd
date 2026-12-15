extends Control
## Interface only. The caller supplies the pet, meters and permitted actions.
signal care_requested(action: String)
signal toggle_requested
signal edit_requested
signal dismissed

const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const INK := Color("#433221")
const PAPER := Color("#fff9d1")
const LEAF := Color("#6a883d")
const FULL := Vector2(448, 336)
const ACTIONS := ["treat", "sleep", "wash"]
const TIPS := ["Вкусняшка", "Сон", "Мытьё"]
var _portrait: TextureRect
var _title: Label
var _toggle: Button
var _care: Dictionary = {}
var _mood := 0.0
var _satiety := 0.0
var _occupied := false


func _ready() -> void:
	custom_minimum_size = FULL
	size = FULL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_title = _label("Тамагочи", Rect2(45,28,345,29), 15)
	_portrait = TextureRect.new()
	add_child(_portrait)
	_portrait.position = Vector2(177,96)
	_portrait.size = Vector2(94,94)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i: int in ACTIONS.size():
		var action: String = ACTIONS[i]
		var care := _button("", Rect2(126 + i*67,239,60,37))
		care.tooltip_text = TIPS[i]
		care.pressed.connect(func(): care_requested.emit(action))
		_care[action] = care
		var glyph := CareGlyph.new()
		glyph.kind = i
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		care.add_child(glyph)
		glyph.position = Vector2(19,8)
		glyph.size = Vector2(22,22)
	_toggle = _button("Вызвать",Rect2(59,216,104,27))
	_toggle.pressed.connect(func(): toggle_requested.emit())
	var edit := _button("Редактор",Rect2(285,216,104,27))
	edit.pressed.connect(func(): edit_requested.emit())
	_button("×",Rect2(390,27,29,29),true).pressed.connect(func(): dismissed.emit())
	hide()


## satiety and mood are display fractions, not game time or gameplay state.
func present(pet_name: String, portrait: Texture2D = null, satiety := 0.0, mood := 0.0,
		active := false, available: Array[String] = ["treat","sleep","wash"], can_toggle := true) -> void:
	if not is_node_ready():
		return
	_occupied = not pet_name.is_empty()
	_title.text = pet_name if _occupied else "Тамагочи"
	_portrait.texture = portrait
	_mood = clampf(mood,0,1)
	_satiety = clampf(satiety,0,1)
	_toggle.text = "Отозвать" if active else "Вызвать"
	_toggle.disabled = not _occupied or not can_toggle
	for action: String in ACTIONS:
		_care[action].disabled = not _occupied or not available.has(action)
	var viewport := get_viewport_rect().size
	scale = Vector2.ONE * minf(1.0, minf((viewport.x-20.0)/FULL.x,(viewport.y-20.0)/FULL.y))
	position = (viewport-FULL*scale)*.5
	show()
	queue_redraw()


func _label(words: String, area: Rect2, pts: int) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font", PIXEL)
	label.add_theme_font_size_override("font_size", pts)
	label.add_theme_color_override("font_color", INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.position = area.position
	label.size = area.size
	return label


func _button(words: String, area: Rect2, round_button := false) -> Button:
	var button := Button.new()
	button.text = words
	button.add_theme_font_override("font",PIXEL)
	button.add_theme_font_size_override("font_size", 11 if not round_button else 16)
	button.add_theme_color_override("font_color",INK)
	button.add_theme_color_override("font_hover_color",INK)
	button.add_theme_color_override("font_pressed_color",INK)
	for state: String in ["normal","hover","pressed","disabled","focus"]:
		var panel := StyleBoxFlat.new()
		panel.bg_color = {"normal":Color("#f5dda1"),"hover":Color("#fff1c8"),"pressed":Color("#dca955"),"disabled":Color("#f3d880"),"focus":Color("#fff6af")}[state]
		panel.set_corner_radius_all(roundi(area.size.y*.5) if round_button else 10)
		panel.set_border_width_all(1)
		panel.border_color = Color("#a56d29") if state not in ["disabled","focus"] else Color("#bc963c")
		button.add_theme_stylebox_override(state,panel)
	add_child(button)
	button.position = area.position
	button.size = area.size
	return button


func _ellipse(center: Vector2, radii: Vector2, ink: Color) -> void:
	var points := PackedVector2Array()
	for i: int in 96:
		points.append(center + Vector2.from_angle(i*TAU/96.0)*radii)
	draw_colored_polygon(points,ink)


func _case(rect: Rect2, tone: Color, outline: Color, radius: int) -> void:
	var shape := StyleBoxFlat.new()
	shape.bg_color = tone
	shape.border_color = outline
	shape.set_border_width_all(2)
	shape.set_corner_radius_all(radius)
	shape.corner_radius_bottom_right = radius / 2
	draw_style_box(shape,rect)


func _draw() -> void:
	_case(Rect2(10,16,428,303),Color("#744f2477"),Color("#80512300"),27)
	_case(Rect2(7,7,430,300),Color("#d2a55c"),Color("#995d26"),27)
	_case(Rect2(8,7,428,288),Color("#f8edcc"),Color("#a76c2e"),24)
	_case(Rect2(20,19,403,260),Color("#fff5db"),Color("#f1e0b6"),18)
	draw_line(Vector2(42,64),Vector2(404,64),Color("#b77932"),1,true)
	draw_line(Vector2(117,231),Vector2(331,231),Color("#d8c398"),1,true)
	var screen := StyleBoxFlat.new()
	screen.bg_color = Color("#eef0d3")
	screen.border_color = Color("#a3a87a")
	screen.set_border_width_all(2)
	screen.set_corner_radius_all(23)
	draw_style_box(screen,Rect2(65,72,318,137))
	_ellipse(Vector2(225,183),Vector2(52,11),Color("#cdd29a"))
	for pos: Vector2 in [Vector2(45,164),Vector2(402,215)]:
		draw_line(pos+Vector2(-7,9),pos+Vector2(7,-7),LEAF,2,true)
		_ellipse(pos+Vector2(-4,-2),Vector2(6,3),Color("#a0a34d"))
		_ellipse(pos+Vector2(3,3),Vector2(6,3),Color("#84954a"))
	if _occupied:
		draw_string(PIXEL,Vector2(94,129),"Сытость",HORIZONTAL_ALIGNMENT_LEFT,-1,8,INK)
		draw_string(PIXEL,Vector2(282,129),"Настроение",HORIZONTAL_ALIGNMENT_LEFT,-1,8,INK)
		draw_rect(Rect2(95,135,68,6),Color("#9a7939"))
		draw_rect(Rect2(284,135,68,6),Color("#9a7939"))
		draw_rect(Rect2(96,136,66*_satiety,4),Color("#f6ac36"))
		draw_rect(Rect2(285,136,66*_mood,4),Color("#8da44c"))


class CareGlyph extends Control:
	var kind := 0
	func _draw() -> void:
		var c := Color("#7d5133")
		if kind == 0:
			draw_arc(Vector2(11,11),7,0,TAU,32,c,2,true)
			draw_circle(Vector2(8,7),1.2,c,true,-1,true)
			draw_circle(Vector2(15,9),1.2,c,true,-1,true)
			draw_circle(Vector2(9,15),1.2,c,true,-1,true)
		elif kind == 1:
			draw_arc(Vector2(11,10),7,.3,PI*1.53,26,c,2,true)
			draw_polyline(PackedVector2Array([Vector2(11,3),Vector2(9,8),Vector2(19,8),Vector2(18,12)]),c,2,true)
		else:
			draw_polyline(PackedVector2Array([Vector2(11,2),Vector2(5,11),Vector2(5,15),Vector2(8,19),Vector2(14,19),Vector2(17,15),Vector2(17,11),Vector2(11,2)]),c,2,true)
