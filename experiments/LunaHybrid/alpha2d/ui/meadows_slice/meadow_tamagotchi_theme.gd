extends RefCounted
## Shared vanilla / honey palette for the care panel and workshop.

const PIXEL = preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
const INK := Color("#54321e")
const MUTED := Color("#836849")
const EDGE := Color("#b37a46")
const LINE := Color("#e5be81")
const PAPER := Color("#fff4d8")
const VANILLA := Color("#fff9e8")
const BANANA := Color("#ffde8c")
const ORANGE := Color("#efad61")


static func plate(fill: Color, outline: Color, radius: int = 8, width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.corner_detail = 8
	return style


static func button(control: Button, primary := false, points := 11) -> void:
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.add_theme_font_override("font",PIXEL)
	control.add_theme_font_size_override("font_size",points)
	for key: String in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		control.add_theme_color_override(key,INK)
	control.add_theme_color_override("font_disabled_color",MUTED)
	var normal := ORANGE if primary else VANILLA
	var hover := Color("#ffc276") if primary else Color("#ffebba")
	for state: String in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var fill: Color = {"normal":normal,"hover":hover,"pressed":BANANA,
			"hover_pressed":BANANA,"disabled":Color("#f8ecd1"),"focus":Color.TRANSPARENT}[state]
		var stroke := EDGE if primary or state in ["pressed","hover_pressed","focus"] else LINE
		var frame := plate(fill,stroke,7,2 if state == "focus" else 1)
		frame.content_margin_left = 7
		frame.content_margin_right = 7
		control.add_theme_stylebox_override(state,frame)


static func frame(canvas: Control, dimensions: Vector2) -> void:
	canvas.draw_style_box(plate(Color("#633a242f"),Color.TRANSPARENT,13,0),Rect2(Vector2(0,5),dimensions))
	canvas.draw_style_box(plate(PAPER,EDGE,13,2),Rect2(Vector2.ZERO,dimensions))
	canvas.draw_style_box(plate(Color.TRANSPARENT,Color("#fffdf2"),10),
		Rect2(Vector2(4,4),dimensions-Vector2(8,8)))
