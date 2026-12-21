extends Control
## The case, hinge and screen share one perspective projection.
const COVER = preload("res://assets/meadows_slice/ui/notebook/restored/cover.webp")
const KEYS = preload("res://assets/meadows_slice/ui/notebook/restored/keys.webp")
const CASE := Color("#fff4fb")
const EDGE := Color("#8b5078")
const PINK := Color("#ed83be")
const DURATION := 0.88
var _time := 0.0
var _anchor := Vector2.ZERO
var _destination := Rect2()
var _paper: Texture2D


func present(time: float, anchor: Vector2, dest: Rect2, wallpaper: Texture2D) -> void:
	_time = time
	_anchor = anchor
	_destination = dest
	_paper = wallpaper
	queue_redraw()


func _draw() -> void:
	var rise := smoothstep(0.0, 0.17, _time)
	var turn := smoothstep(0.12, 0.54, _time)
	var zoom := smoothstep(0.56, DURATION, _time)
	var center := _anchor.lerp(size * Vector2(0.5, 0.59), rise)
	var scale_px := lerpf(28.0, 111.0, rise) * minf(size.x / 1100.0, 1.0)
	var pitch := lerpf(0.61, 0.38, turn)
	var yaw := lerpf(-0.15, -0.07, turn)
	var angle := turn * 1.84
	var deck := _quad(center, scale_px, pitch, yaw, 0.0, false)
	var bottom := deck.duplicate()
	for i in bottom.size():
		bottom[i] += Vector2(0.0, 3.5 * rise)
	_poly(bottom, PINK.lightened(0.28), 1.0 - zoom)
	_poly(deck, CASE, 1.0 - zoom, KEYS if _time > 0.12 else null)
	var lid := _quad(center, scale_px, pitch, yaw, angle, true)
	var screen_on := angle > pitch + 0.04
	if screen_on:
		# As the screen faces us its corners approach the actual UI bounds.
		var rect := _destination
		var goal := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)])
		for i in lid.size():
			lid[i] = lid[i].lerp(goal[i], zoom)
		_poly(lid, CASE, 1.0)
		var bezel := _inset(lid, 0.93)
		_poly(bezel, Color("#f8d7eb"), 1.0)
		var awake := smoothstep(0.47, 0.62, _time)
		if _paper != null:
			_poly(bezel, Color.WHITE, zoom, _paper, false, false)
		_boot(bezel, awake * (1.0 - zoom))
	else:
		_poly(lid, CASE, 1.0, COVER, true)


func _quad(center: Vector2, scale_px: float, pitch: float, yaw: float, angle: float, lid: bool) -> PackedVector2Array:
	var rect := PackedVector2Array([Vector2(-1.43, 1.53), Vector2(1.43, 1.53),
		Vector2(1.43, 0.0), Vector2(-1.43, 0.0)])
	var result := PackedVector2Array()
	for p in rect:
		var y := p.y * cos(angle)
		var z := p.y * sin(angle) + (0.055 if lid else 0.0)
		var ground := -sin(yaw) * p.x + cos(yaw) * y
		var perspective := 1.0 / (1.0 - (ground * cos(pitch) + z * sin(pitch)) * 0.092)
		result.append(center + Vector2(cos(yaw) * p.x + sin(yaw) * y,
			ground * sin(pitch) - z * cos(pitch)) * scale_px * perspective)
	return result


func _poly(points: PackedVector2Array, tint: Color, opacity: float, tex: Texture2D = null,
		reverse_y := false, outline := true) -> void:
	if opacity < 0.005:
		return
	var color := Color(tint, opacity)
	if tex == null:
		draw_colored_polygon(points, color)
	else:
		var uv := PackedVector2Array([Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,1)])
		if reverse_y:
			for i in uv.size():
				uv[i].y = 1.0 - uv[i].y
		draw_polygon(points, PackedColorArray([Color(Color.WHITE, opacity)]), uv, tex)
	if outline:
		var rim := points.duplicate()
		rim.append(points[0])
		draw_polyline(rim, Color(EDGE, opacity), 1.6, true)


func _inset(points: PackedVector2Array, ratio: float) -> PackedVector2Array:
	var center := (points[0] + points[1] + points[2] + points[3]) * 0.25
	var result := PackedVector2Array()
	for p in points:
		result.append(center.lerp(p, ratio))
	return result


func _boot(points: PackedVector2Array, alpha: float) -> void:
	var mid := (points[0] + points[1] + points[2] + points[3]) * 0.25
	var s := points[0].distance_to(points[1]) * 0.074
	var star := PackedVector2Array([Vector2(0,-s),Vector2(s*.22,-s*.22),Vector2(s*.76,0),
		Vector2(s*.22,s*.22),Vector2(0,s),Vector2(-s*.22,s*.22),
		Vector2(-s*.76,0),Vector2(-s*.22,-s*.22)])
	for i in star.size():
		star[i] += mid - Vector2(0,s*.32)
	draw_colored_polygon(star, Color("#b25c99", alpha))
	var colors := [Color("#ee84b4"),Color("#bd95e3"),Color("#92bce8"),Color("#8cdacb"),Color("#f4bd94")]
	var left := mid + Vector2(-s*1.35,s*1.07)
	for i in colors.size():
		var ink: Color = colors[i]
		draw_line(left + Vector2(i*s*.54,0),left + Vector2((i+1)*s*.54,0),Color(ink,alpha),2.8,true)
