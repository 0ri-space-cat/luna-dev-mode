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
var _contact := Vector2.ZERO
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


func fly(start: Vector2, finish: Vector2, t: float) -> void:
	_phase = "flight"
	_t = t
	_start = start
	_finish = finish
	var reach := start.distance_to(finish)
	position = _toss(start, finish, t)
	ball.rotation = signf(finish.x - start.x) * (TAU + .18) * t
	ball.scale = Vector2(1.0 + .11 * sin(t * PI), 1.0 - .06 * sin(t * PI)) * _scale
	ball.self_modulate.a = smoothstep(0.0, .07, t)
	if reach < 14.0:
		ball.rotation *= .65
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
	_contact = creature_center
	_ground = ground
	_ground_span = ground_span
	position = ball_center
	var open := smoothstep(0.0, .19, t) * (1.0 - smoothstep(.72, .93, t))
	var charge := smoothstep(.11, .33, t) * (1.0 - smoothstep(.69, .93, t))
	_shell = Vector2(0.0, sin(t * PI) * -4.5)
	_openness = open
	_mouth = _shell + Vector2(0, -1.0 - 4.0 * open)
	_draw_shell()
	_source = creature_center - position
	_sink = _mouth
	if is_instance_valid(echo):
		var pulse := clampf((t - .19) / .59, 0.0, 1.0)
		var travel := smoothstep(0.0, 1.0, pulse)
		var inward := 1.0 - travel if releasing else travel
		var ray := _source.direction_to(_sink)
		var height := minf(26.0, _source.distance_to(_sink) * .44)
		var center := _source.lerp(_sink, inward) + Vector2(0,-height * sin(inward * PI))
		var size := lerpf(1.0, .075, pow(inward, .86))
		var base := creature_frame
		base.origin = Vector2.ZERO
		base = base.scaled(Vector2.ONE * size)
		# Taper across the stream, and keep the original silhouette as it
		# emerges. The whole figure follows the mouth of the open ball.
		var angle := ray.angle()
		var elongation := Transform2D(angle, Vector2(1.0 + .20 * sin(inward * PI),
			1.0 - .33 * sin(inward * PI)), 0.0, Vector2.ZERO)
		base = elongation * Transform2D(-angle, Vector2.ZERO) * base
		base.origin = position + center - base.basis_xform(creature_frame.affine_inverse() * creature_center)
		echo.global_transform = base
		var shine := pow(inward, 1.6) * charge
		echo.modulate = Color.WHITE.lerp(Color("#ffd28d"), shine * .74)
		echo.modulate.a = 1.0 - smoothstep(.82, 1.0, inward)
		echo.visible = echo.modulate.a > .001
	queue_redraw()


func recall(start: Vector2, finish: Vector2, t: float) -> void:
	_phase = "recall"
	_t = t
	_start = start
	_finish = finish
	_openness = 0.0
	lid.hide()
	cup.hide()
	ball.show()
	position = start.lerp(finish, t * t) + Vector2(0, -19.0 * sin(t * PI))
	ball.position = Vector2.ZERO
	ball.rotation = lerpf(0.0, .6 * signf(finish.x - start.x), t)
	ball.self_modulate.a = 1.0 - smoothstep(.69, 1.0, t)
	ball.scale = Vector2.ONE * _scale * lerpf(1.0, .46, smoothstep(.42, 1.0, t))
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
	return start.lerp(finish, t) - Vector2(0, 4.0 * rise * t * (1.0 - t))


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
	var energy := smoothstep(.09,.27,t) * (1.0 - smoothstep(.63,.91,t))
	if energy > .0:
		var from := _sink if _outgoing else _source
		var target := _source if _outgoing else _sink
		var side := from.direction_to(target).orthogonal()
		for lane in range(3):
			var points := PackedVector2Array()
			for i in range(13):
				var u := float(i) / 12.0
				var wave := sin(PI*u)
				var bit := from.lerp(target,u) + side * wave * sin(u*7.0 + lane * TAU / 3.0 + t*8.0) * (6.0 + lane * 3.2)
				points.append(bit + Vector2(0,-9.0 * wave))
			draw_polyline(points, Color(GOLD, energy * .28), 4.8, true)
			draw_polyline(points, Color(IVORY, energy * (.68 - .12 * lane)), 1.65, true)
		for i in range(12):
			var u := fposmod(t*1.52 + float(i) * .162, 1.0)
			var bit := from.lerp(target,u) + side * sin(u*TAU) * sin(i*8.793) * (9.0 + (i % 3) * 6.0) + Vector2(0,-12.0*sin(u*PI))
			var ink := energy * sin(u*PI)
			if i % 3 == 0:
				_star(bit, 2.6 + (i % 4) * .45, Color(IVORY, ink))
			else:
				draw_circle(bit, 1.5 + (i % 3) * .25, Color(GOLD, ink), true, -1.0, true)
	var burst := smoothstep(.61,.97,t)
	if burst > 0.0 and burst < 1.0:
		var center := _ground - position if _outgoing else _mouth
		var radius := lerpf(9.0, clampf(_ground_span*1.48, 25.0, 50.0), burst)
		_ring(center, radius, .34 if _outgoing else .64, Color(GOLD, (1.0 - burst) * .92))
		for i in range(7):
			var ray := Vector2.from_angle(float(i) * TAU/7.0)
			_star(center + ray * Vector2(radius, radius*.64), lerpf(4.0,1.0,burst), Color(IVORY, 1.0-burst))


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


func _ring(center: Vector2, radius: float, aspect: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(33):
		points.append(center + Vector2.from_angle(float(i) * TAU/32.0) * Vector2(radius,radius*aspect))
	draw_polyline(points, color, 2.0, true)


func _star(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(8):
		var edge := radius if i % 2 == 0 else radius * .28
		points.append(at + Vector2.from_angle(float(i) * TAU/8.0) * edge)
	draw_colored_polygon(points, color)
