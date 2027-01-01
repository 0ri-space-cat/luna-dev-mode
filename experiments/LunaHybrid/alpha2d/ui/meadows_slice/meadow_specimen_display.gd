extends Control
## The Scanner and Catalog share the same specimen glass, platform and nameplate.

const FOOTPRINT := Vector2(362,232)
const ART_BOX := Rect2(94,13,174,163)
const PIXEL = preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
const INK := Color("#163d54")
const EDGE := Color("#8ec7e3")


func _ready() -> void:
	resized.connect(queue_redraw)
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


static func chamber() -> Panel:
	var frame := Panel.new()
	frame.custom_minimum_size = FOOTPRINT
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel",_finish(Color("#d0ecfa"),8))
	var glass := new()
	glass.position = Vector2.ONE
	glass.size = FOOTPRINT-Vector2(2,2)
	frame.add_child(glass)
	return frame


static func nameplate(frame: Control) -> Label:
	var pill := Panel.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel",_finish(Color("#f0fbff"),12))
	frame.add_child(pill)
	pill.position = Vector2(132,193)
	pill.size = Vector2(96,25)
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",PIXEL)
	label.add_theme_font_size_override("font_size",11)
	label.add_theme_color_override("font_color",INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pill.add_child(label)
	label.position = Vector2(3,0)
	label.size = Vector2(90,25)
	return label


static func _finish(fill: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style
