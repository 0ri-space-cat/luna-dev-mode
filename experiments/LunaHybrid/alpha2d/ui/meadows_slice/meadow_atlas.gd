extends "res://alpha2d/scripts/skeleton/eternia_map_2d.gd"
## Illustrated public atlas for the F6 prototype only. The artwork is a
## replaceable rough geography; known regions/positions are live game data.
signal dismissed
const ART = preload("res://alpha2d/assets/meadows_slice/ui/minimap/atlas/eternia-concept.webp")
const FONT = preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
const PUBLIC_ATLAS := {
	ISLAND_ID:[Vector2(.105,.755),"Стартовый остров"],
	Meadows.LOCATION_ID:[Vector2(.322,.51),"Большие луга"],
	City.CITY_ID:[Vector2(.167,.30),"Люма"],
	ForestBank.LOCATION_ID:[Vector2(.617,.602),"Большой лес"],
	Valley.LOCATION_ID:[Vector2(.821,.39),"Долина водопадов"],
	Coast.LOCATION_ID:[Vector2(.79,.865),"Побережье"],
	Mountain.MOUNTAIN:[Vector2(.56,.29),"Горы"],
}
# Only the provisional meadow position is interpreted as real coordinates.
# Future screen-specific UV placement belongs to the geographic data layer.
const MEADOW_AREA := Rect2(.252,.596,.145,.145)
const MIN_ZOOM := 1.0
const MAX_ZOOM := 2.5
const PANEL_INK := Color("#452b63")
var zoom := 1.0
var center_uv := Vector2(.5,.5)
var player_uv := MEADOW_AREA.get_center()
var player_art: Texture2D
var dragged_foot:=Vector2.INF
var _panning := false
var _last_pointer := Vector2.ZERO
var _hover := ""

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)

func open_atlas() -> void:
	zoom = MIN_ZOOM
	center_uv = Vector2(.5,.5)
	_panning = false
	_hover = ""
	queue_redraw()

func close_atlas() -> void:
	dragged_foot=Vector2.INF
	_panning = false
	_hover = ""
	queue_redraw()

func set_player(normalized_meadow: Vector2, art: Texture2D) -> void:
	var next := MEADOW_AREA.position + normalized_meadow.clamp(Vector2.ZERO,Vector2.ONE)*MEADOW_AREA.size
	if player_uv.is_equal_approx(next) and player_art == art: return
	player_uv = next
	player_art = art
	if visible: queue_redraw()

func _chart() -> Rect2:
	return Rect2(16,44,maxf(1,size.x-32),maxf(1,size.y-64))

func _source_uv() -> Rect2:
	var span := Vector2.ONE/zoom
	return Rect2(center_uv-span*.5,span)

func _map_point(uv: Vector2) -> Vector2:
	var chart := _chart()
	var crop := _source_uv()
	return chart.position+(uv-crop.position)/crop.size*chart.size

func _uv_at(local: Vector2) -> Vector2:
	var chart := _chart()
	var crop := _source_uv()
	return crop.position+(local-chart.position)/chart.size*crop.size

func player_foot_screen()->Vector2:
	return get_global_transform_with_canvas()*_map_point(player_uv)

func _player_badge(point:Vector2)->Rect2:
	if player_art==null:return Rect2()
	var width:=clampf(size.x*.046,29,43)
	var extent:=Vector2(width,width*player_art.get_height()/player_art.get_width())
	return Rect2(point-extent*Vector2(.5,.92),extent)

func player_badge_screen()->Rect2:
	if not visible or current!=Meadows.LOCATION_ID or current not in discovered:return Rect2()
	var badge:=_player_badge(_map_point(player_uv))
	return get_global_transform_with_canvas()*badge if _chart().encloses(badge) else Rect2()

func pointer_uv(screen:Vector2)->Vector2:
	var point:=get_global_transform_with_canvas().affine_inverse()*screen
	if current!=Meadows.LOCATION_ID or current not in discovered or not _chart().has_point(point):return Vector2.INF
	var uv:=_uv_at(point)
	return (uv-MEADOW_AREA.position)/MEADOW_AREA.size if MEADOW_AREA.has_point(uv) else Vector2.INF

func _pin(_unused: Rect2,id: String) -> Vector2:
	return _map_point(PUBLIC_ATLAS.get(id,[Vector2.ZERO])[0])

func _clamp_center() -> void:
	var half := Vector2.ONE/(zoom*2.0)
	center_uv = center_uv.clamp(half,Vector2.ONE-half)

func _zoom_at(local: Vector2, step: float) -> void:
	var anchor := _uv_at(local)
	var cursor := (local-_chart().position)/_chart().size
	zoom = clampf(zoom*pow(1.2,step),MIN_ZOOM,MAX_ZOOM)
	center_uv = anchor-(cursor-Vector2(.5,.5))/zoom
	_clamp_center()
	queue_redraw()

func _button_rect(id: String) -> Rect2:
	var x := size.x-27.0
	match id:
		"close": return Rect2(x-8,8,27,27)
		"plus": return Rect2(x-43,8,27,27)
		"minus": return Rect2(x-78,8,27,27)
	return Rect2()

func route(event: InputEvent) -> void:
	if not visible or not (event is InputEventMouse or event is InputEventGesture): return
	var pointer: Vector2 = get_global_transform_with_canvas().affine_inverse()*event.position
	if event is InputEventMagnifyGesture and _chart().has_point(pointer):
		_zoom_at(pointer,log(clampf(event.factor,.4,2.5))/log(1.2))
	elif event is InputEventPanGesture and _chart().has_point(pointer):
		center_uv += event.delta*12.0/_chart().size/zoom
		_clamp_center()
		queue_redraw()
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed and _chart().has_point(pointer):
			_zoom_at(pointer,1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed:
				_panning = false
				return
			for id in ["close","plus","minus"]:
				if _button_rect(id).has_point(pointer):
					match id:
						"close": dismissed.emit()
						"plus": _zoom_at(_chart().get_center(),1.0)
						"minus": _zoom_at(_chart().get_center(),-1.0)
					return
			_panning = _chart().has_point(pointer)
			_last_pointer = pointer
	elif event is InputEventMouseMotion:
		var hover := ""
		for id in ["close","plus","minus"]:
			if _button_rect(id).has_point(pointer): hover=id
		if _panning and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			center_uv -= (pointer-_last_pointer)/_chart().size/zoom
			_clamp_center()
			_last_pointer = pointer
			queue_redraw()
		elif _panning:
			_panning = false
		if hover != _hover:
			_hover = hover
			queue_redraw()

func _style(bg: Color, edge: Color, radius: int, width: int) -> StyleBoxFlat:
	var sty := StyleBoxFlat.new()
	sty.bg_color = bg
	sty.border_color = edge
	sty.set_corner_radius_all(radius)
	sty.set_border_width_all(width)
	return sty

func _draw() -> void:
	# Quiet dim over the scene. The sheet itself remains colorful and crisp.
	draw_rect(Rect2(-global_position,get_viewport_rect().size),Color(.15,.08,.23,.32))
	var panel := Rect2(Vector2.ZERO,size)
	draw_style_box(_style(Color("#42235e"),Color("#42235e"),17,2),Rect2(panel.position+Vector2(0,5),panel.size))
	draw_style_box(_style(Color("#f4e3fc"),Color("#9a6ac0"),15,2),panel)
	var title_size := 21 if size.x >= 850 else 17
	draw_string(FONT,Vector2(22,29),"Карта Этернии",HORIZONTAL_ALIGNMENT_LEFT,-1,title_size,PANEL_INK)
	var chart := _chart()
	var source := _source_uv()
	var texture_rect := Rect2(source.position*ART.get_size(),source.size*ART.get_size())
	draw_texture_rect_region(ART,chart,texture_rect)
	draw_rect(chart,Color("#9871bc"),false,1.5)
	var font_size := _label_font_size()
	for region: String in PUBLIC_ATLAS:
		var info: Array = PUBLIC_ATLAS[region]
		var label: String = info[1]
		var plaque := _label_rect(region)
		if chart.encloses(plaque):
			# Public place names are labels, not visited points or teleport links.
			var fill := Color("#fbf2ff") if region in discovered else Color("#f4eafaeb")
			draw_style_box(_style(fill,Color("#9d76c4"),9,1),plaque)
			draw_string(FONT,plaque.position+Vector2(7,16),label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,PANEL_INK)
	if current == Meadows.LOCATION_ID and current in discovered and player_art != null:
		var point := _map_point(player_uv)
		if dragged_foot.is_finite():point=get_global_transform_with_canvas().affine_inverse()*dragged_foot
		var badge := _player_badge(point)
		if chart.encloses(badge):
			draw_ellipse_marker(point,badge.size.x*.37)
			draw_texture_rect(player_art,badge,false)
	for id in ["minus","plus","close"]:
		var bounds := _button_rect(id)
		var tone := Color("#dcb9f3") if _hover == id else Color("#fff5ff")
		draw_style_box(_style(tone,Color("#ad81cc"),6,1),bounds)
		var c := bounds.get_center()
		match id:
			"minus": draw_line(c-Vector2(5,0),c+Vector2(5,0),PANEL_INK,2.0,true)
			"plus":
				draw_line(c-Vector2(5,0),c+Vector2(5,0),PANEL_INK,2.0,true)
				draw_line(c-Vector2(0,5),c+Vector2(0,5),PANEL_INK,2.0,true)
			"close":
				draw_line(c-Vector2(4,4),c+Vector2(4,4),PANEL_INK,2.0,true)
				draw_line(c-Vector2(-4,4),c+Vector2(-4,4),PANEL_INK,2.0,true)

func draw_ellipse_marker(point: Vector2,radius: float) -> void:
	draw_circle(point,radius,Color("#fff4d8"),true,-1.0,true)
	draw_arc(point,radius,0,TAU,32,Color("#8953b5"),2.0,true)

func _label_font_size() -> int:
	return clampi(roundi(size.x/82.0),10,15)

func _label_rect(region: String) -> Rect2:
	var info: Array = PUBLIC_ATLAS[region]
	var point := _map_point(info[0])
	var width := FONT.get_string_size(info[1],HORIZONTAL_ALIGNMENT_LEFT,-1,_label_font_size()).x+14
	var plaque := Rect2(point-Vector2(width*.5,12),Vector2(width,24))
	# At overview every public label is readable, even the western island.
	if is_equal_approx(zoom,MIN_ZOOM):
		var chart := _chart().grow(-4.0)
		plaque.position = plaque.position.clamp(chart.position,chart.end-plaque.size)
	return plaque
