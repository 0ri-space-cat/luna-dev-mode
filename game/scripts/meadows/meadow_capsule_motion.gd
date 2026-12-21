extends Node2D
## Presentation of a transaction controlled by MeadowLeiaCapsule. The
## projection is never a second creature and has no collision or input.
const LID = preload("res://scripts/meadows/meadow_capsule_lid.gdshader")
const GOLD := Color("#ffc563")
const AMBER := Color("#ef9251")
const IVORY := Color("#fff5d5")
const PLUM := Color("#6a3a63")

var ball := Sprite2D.new()
var lid := Sprite2D.new()
var cup := Sprite2D.new()
var echo: Sprite2D
var artist: Sprite2D
var _art_hidden := false
var _art_was_visible := true
var _scale := 1.0
var _start := Vector2.ZERO
var _finish := Vector2.ZERO
var _source := Vector2.ZERO
var _sink := Vector2.ZERO
var _t := 0.0
var _phase := ""
var _outgoing := false
var _mouth := Vector2.ZERO
var _openness := 0.0
var _shell := Vector2.ZERO
var _ground := Vector2.ZERO
var _ground_span := 1.0


func setup(texture: Texture2D) -> void:
	z_index = 12
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_scale = 38.0 / float(texture.get_width())
	for part in [ball, lid, cup]:
		part.texture = texture
		part.scale = Vector2.ONE * _scale
		add_child(part)
	lid.z_index = 4
	cup.z_index = 4
	for part in [lid, cup]:
		var shader := ShaderMaterial.new()
		shader.shader = LID
		shader.set_shader_parameter("lower", part == cup)
		part.material = shader
		part.hide()


## Position and angular velocity match at every section boundary. The
## authored spherical asset always turns through exactly one revolution.
static func _soft_progress(u: float) -> float:
	var t := clampf(u,0.0,1.0)
	return t * t * (3.0 - 2.0 * t)


func fly(start: Vector2, finish: Vector2, t: float, side: float) -> void:
	_phase = "flight"
	_t = t
	_start = start
	_finish = finish
	var travel := _soft_progress(t)
	position = _toss(start, finish, t)
	ball.rotation = side * TAU * travel
	var stretch := sin(travel * PI)
	ball.scale = Vector2(1.0 + .045 * stretch, 1.0 - .033 * stretch) * _scale
	ball.self_modulate.a = smoothstep(0.0, .13, t)
	queue_redraw()


func project(visual: Sprite2D, hide_original: bool) -> void:
	if not is_instance_valid(visual) or visual.texture == null:
		return
	artist = visual
	_art_was_visible = artist.visible
	echo = Sprite2D.new()
	echo.texture = visual.texture
	echo.material = visual.material
	echo.hframes = visual.hframes
	echo.vframes = visual.vframes
	echo.frame = visual.frame
	echo.region_enabled = visual.region_enabled
	echo.region_rect = visual.region_rect
	echo.region_filter_clip_enabled = visual.region_filter_clip_enabled
	echo.centered = visual.centered
	echo.offset = visual.offset
	echo.flip_h = visual.flip_h
	echo.flip_v = visual.flip_v
	echo.texture_filter = visual.texture_filter
	echo.self_modulate = visual.self_modulate
	add_child(echo)
	echo.top_level = true
	echo.z_index = z_index + 2
	echo.global_transform = visual.global_transform
	_art_hidden = hide_original
	if _art_hidden:
		artist.hide()
	else:
		echo.hide()


func restore_art() -> void:
	if _art_hidden and is_instance_valid(artist):
		artist.visible = _art_was_visible
	_art_hidden = false
	if is_instance_valid(echo):
		echo.hide()


func exchange(ball_center: Vector2, creature_frame: Transform2D, creature_center: Vector2,
		ground: Vector2, ground_span: float, releasing: bool, t: float) -> void:
	_phase = "exchange"
	_t = t
	_outgoing = releasing
	_ground = ground
	_ground_span = ground_span
	position = ball_center
	# Return to the flight endpoint before the handoff to recall. The shell
	# lift and cheek motion start/finish at rest instead of bouncing to a
	# second origin in the very next frame.
	var open := _soft_progress(t / .25) * (1.0 - _soft_progress((t - .76) / .24))
	var charge := _soft_progress((t - .065) / .31) * (1.0 - _soft_progress((t - .70) / .30))
	_shell = Vector2(0.0, -4.0 * pow(sin(t * PI), 2.0))
	_openness = open
	_mouth = _shell + Vector2(0, -1.0 - 4.0 * open)
	_draw_shell()
	_source = creature_center - position
	_sink = _mouth
	if is_instance_valid(echo):
		# A broad easing interval leaves time to recognize the pet. Use one
		# shared arc and uniform scaling: no stretching its head or paws.
		var travel := _soft_progress((t - .105) / .72)
		var inward := 1.0 - travel if releasing else travel
		var distance := _source.distance_to(_sink)
		var lift := minf(21.0, distance * .35)
		var center := _source.lerp(_sink, inward) + Vector2(0,-lift * sin(inward * PI))
		var size := lerpf(1.0, .15, inward)
		var base := creature_frame
		base.origin = Vector2.ZERO
		base = base.scaled(Vector2.ONE * size)
		base.origin = position + center - base.basis_xform(creature_frame.affine_inverse() * creature_center)
		echo.global_transform = base
		var shine := pow(inward, 1.6) * charge
		echo.modulate = Color.WHITE.lerp(Color("#ffd28d"), shine * .39)
		echo.modulate.a = 1.0 - _soft_progress((inward - .72) / .28)
		echo.visible = echo.modulate.a > .001
	queue_redraw()


func recall(start: Vector2, finish: Vector2, t: float, side: float) -> void:
	_phase = "recall"
	_t = t
	_start = start
	_finish = finish
	_openness = 0.0
	lid.hide()
	cup.hide()
	ball.show()
	var travel := _soft_progress(t)
	position = start.lerp(finish, travel) + Vector2(0, -16.0 * sin(travel * PI))
	ball.position = Vector2.ZERO
	ball.rotation = side * .56 * travel
	ball.self_modulate.a = 1.0 - _soft_progress((t - .65) / .35)
	ball.scale = Vector2.ONE * _scale * lerpf(1.0, .52, _soft_progress((t - .40) / .60))
	queue_redraw()


func _draw_shell() -> void:
	var open := _openness
	ball.visible = open < .013
	lid.visible = not ball.visible
	cup.visible = not ball.visible
	ball.position = _shell
	ball.rotation = 0.0
	ball.scale = Vector2.ONE * _scale
	ball.self_modulate.a = 1.0
	lid.position = _shell + Vector2(-4.0, -17.0) * open
	lid.rotation = -.31 * open
	cup.position = _shell + Vector2(1.0, 3.0) * open
	cup.rotation = .07 * open


func _toss(start: Vector2, finish: Vector2, t: float) -> Vector2:
	var rise := clampf(start.distance_to(finish) * .27, 21.0, 49.0)
	var travel := _soft_progress(t)
	return start.lerp(finish, travel) - Vector2(0, 4.0 * rise * travel * (1.0 - travel))


func _draw() -> void:
	match _phase:
		"flight": _draw_trail()
		"exchange": _draw_exchange()
		"recall": _draw_recall()


func _draw_trail() -> void:
	var ink := smoothstep(.01,.17,_t) * (1.0 - smoothstep(.74,1.0,_t))
	if ink <= 0.0:
		return
	# Two short ribbons evaporate along the actual path, not a rigid line.
	for i in range(10):
		var t := maxf(0.0, _t - float(i) * .025)
		var next := maxf(0.0, t - .025)
		var a := _toss(_start, _finish, t) - position
		var b := _toss(_start, _finish, next) - position
		var fade := ink * (1.0 - float(i) / 10.0)
		draw_line(a, b, Color(AMBER, fade * .4), 11.0 * fade + 1.0, true)
		draw_line(a, b, Color(IVORY, fade * .92), 3.0 * fade + .5, true)
		if i % 3 == 1 and t > .03:
			var across := a.direction_to(b).orthogonal()
			_star(a + across * sin(float(i) * 3.8) * (5.0 + i), 2.0 + fade * 2.0, Color(GOLD,fade))


func _draw_exchange() -> void:
	var t := _t
	var open := _openness
	_ellipse(_shell + Vector2(0, 2), 15.0, 5.0, Color(PLUM, .93 * open))
	_ellipse(_mouth, 12.5, 4.5, Color(GOLD, open * .94))
	_ellipse(_mouth, 8.5, 2.7, Color(IVORY, open))
	var energy := _soft_progress((t - .095) / .29) * (1.0 - _soft_progress((t - .68) / .30))
	if energy > .0:
		var from := _sink if _outgoing else _source
		var target := _source if _outgoing else _sink
		var side := from.direction_to(target).orthogonal()
		# A soft pair of curved threads, with particles following the same
		# flow. Their alpha tends to zero before they wrap around.
		for lane in range(2):
			var points := PackedVector2Array()
			for i in range(17):
				var u := float(i) / 16.0
				var wave := sin(PI*u)
				var bit := from.lerp(target,u) + side * wave * sin(u*5.7 + lane * PI + t*3.1) * (4.0 + lane * 2.2)
				points.append(bit + Vector2(0,-9.0 * wave))
			draw_polyline(points, Color(GOLD, energy * .19), 4.8, true)
			draw_polyline(points, Color(IVORY, energy * (.52 - .09 * lane)), 1.35, true)
		for i in range(10):
			var u := fposmod(t*1.03 + float(i) * .162, 1.0)
			var bit := from.lerp(target,u) + side * sin(u*PI) * sin(i*8.793) * (6.0 + (i % 3) * 4.0) + Vector2(0,-12.0*sin(u*PI))
			var ink := energy * pow(sin(u*PI),2.0)
			if i % 4 == 0:
				_star(bit, 2.4 + (i % 4) * .45, Color(IVORY, ink))
			else:
				draw_circle(bit, 1.25 + (i % 3) * .22, Color(GOLD, ink), true, -1.0, true)
	# A small landing/closing sparkle instead of a rigid expanding ring.
	var burst := clampf((t - .70) / .30,0.0,1.0)
	var bloom := pow(sin(burst * PI),2.0)
	if bloom > .001:
		var center := _ground - position if _outgoing else _mouth
		var radius := lerpf(4.0, clampf(_ground_span, 16.0, 34.0), _soft_progress(burst))
		for i in range(5):
			var ray := Vector2.from_angle(float(i) * TAU/5.0)
			_star(center + ray * Vector2(radius, radius*.48), lerpf(3.0,.8,burst), Color(IVORY, bloom*.84))


func _draw_recall() -> void:
	var direction := _finish.direction_to(_start)
	for i in range(4):
		var dist := float(i) * 7.0 + 14.0
		var ink := sin(_t * PI) * (1.0 - float(i) / 4.0)
		_star(direction * dist + Vector2(0,cos(i * 2.0) * 4.0), 3.0 + ink, Color(IVORY,ink))


func _ellipse(center: Vector2, width: float, height: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(32):
		points.append(center + Vector2.from_angle(float(i) * TAU/32.0) * Vector2(width, height))
	draw_colored_polygon(points,color)


func _star(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(8):
		var edge := radius if i % 2 == 0 else radius * .28
		points.append(at + Vector2.from_angle(float(i) * TAU/8.0) * edge)
	draw_colored_polygon(points, color)
