extends Node2D
## Presentation of a transaction controlled by MeadowLeiaCapsule. The
## projection is never a second creature and has no collision or input.
const Body=preload("res://alpha2d/scripts/skeleton/elevation_body_2d.gd")
const LID = preload("res://alpha2d/scripts/meadows/meadow_capsule_lid.gdshader")
const GOLD := Color("#ffc563")
const AMBER := Color("#ef9251")
const IVORY := Color("#fff5d5")
const PLUM := Color("#6a3a63")

var ball := Sprite2D.new()
var shell_material := ShaderMaterial.new()
var _side := 1.0
var echo: Sprite2D
var target_echo:Sprite2D
var target_pose_frame:=Transform2D.IDENTITY
var target_head:=0.
var target_fold:=false
var shape_blend:=0.
var artist: Sprite2D
var shadow_echo: Sprite2D
var _real_shadow: Sprite2D
var _shadow_tint := Color.WHITE
var _shadow_scale := Vector2.ONE
var _shadow_offset := Vector2.ZERO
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
	ball.texture = texture
	ball.scale = Vector2.ONE * _scale
	ball.z_index = 4
	shell_material.shader = LID
	ball.material = shell_material
	add_child(ball)


## Position and angular velocity agree at every section boundary.
static func _soft_progress(u: float) -> float:
	var t := clampf(u,0.0,1.0)
	return t * t * (3.0 - 2.0 * t)


func fly(start: Vector2, finish: Vector2, t: float, side: float, ground_width:=0.) -> void:
	_phase = "flight"
	_t = t
	_start = start
	_finish = finish
	_side = side
	var travel := _soft_progress(t)
	position = _toss(start, finish, t)
	# A short, readable roll instead of a full turn in a third of a second.
	var lift := sin(travel * PI)
	ball.rotation = side * .51 * lift
	ball.scale = Vector2.ONE * _scale * lerpf(.58,1.0,_soft_progress(t/.46))
	ball.self_modulate.a = 1. if ground_width>0. else _soft_progress(t/.29)
	if ground_width>0.:ball.scale=Vector2.ONE*lerpf(ground_width/float(ball.texture.get_width()),_scale,_soft_progress(t/.46))
	shell_material.set_shader_parameter("handedness",side)
	queue_redraw()


func project(visual: Sprite2D, hide_original: bool, contact_shadow: Sprite2D = null,
		ground: Vector2 = Vector2.ZERO) -> void:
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
	if is_instance_valid(contact_shadow) and contact_shadow.visible and contact_shadow.texture != null:
		_real_shadow = contact_shadow
		_shadow_scale = contact_shadow.global_scale
		_shadow_tint = contact_shadow.self_modulate
		_shadow_offset = contact_shadow.global_position - ground
		shadow_echo = Sprite2D.new()
		shadow_echo.texture = contact_shadow.texture
		shadow_echo.texture_filter = contact_shadow.texture_filter
		shadow_echo.self_modulate = _shadow_tint
		add_child(shadow_echo)
		shadow_echo.top_level = true
		shadow_echo.z_index = 3
		shadow_echo.global_transform = contact_shadow.global_transform
		if _art_hidden:
			_real_shadow.set_meta(&"capsule_shadow_owner",get_instance_id())
			_real_shadow.self_modulate.a = 0.0
		else:
			shadow_echo.hide()
	if _art_hidden:
		artist.hide()
	else:
		echo.hide()


# Optional second pose for a shape-changing release. Both projections
# share the same actual body, ball, ground location, and render clock.
func project_destination(spec:Dictionary,head:float,source_foot:Vector2,old_head:float)->void:
	if not is_instance_valid(artist) or not is_instance_valid(echo):return
	target_echo=Sprite2D.new()
	target_echo.texture_filter=artist.texture_filter
	target_echo.centered=artist.centered
	target_echo.texture=spec.get("texture",artist.texture)
	target_echo.material=spec.get("material",artist.material)
	target_echo.offset=spec.get("offset",artist.offset)
	target_echo.region_enabled=spec.get("region_enabled",artist.region_enabled)
	target_echo.region_rect=spec.get("region_rect",artist.region_rect)
	target_echo.region_filter_clip_enabled=artist.region_filter_clip_enabled
	if spec.is_empty():
		target_echo.hframes=artist.hframes
		target_echo.vframes=artist.vframes
		target_echo.frame=artist.frame
	target_echo.flip_h=spec.get("flip_h",artist.flip_h)
	target_echo.flip_v=artist.flip_v
	target_echo.self_modulate=spec.get("tint",artist.self_modulate)
	add_child(target_echo)
	target_echo.top_level=true
	target_echo.z_index=echo.z_index
	target_echo.hide()
	target_head=head
	target_fold=head<old_head
	if not spec.is_empty():
		var parent_frame:Transform2D=artist.get_parent().global_transform
		parent_frame.origin=Vector2.ZERO
		target_pose_frame=parent_frame*Transform2D(0.,spec.scale,0.,spec.origin)
	else:
		# Generic species with no special cel still share the envelope.
		target_pose_frame=artist.global_transform
		var ratio:=head/maxf(.01,old_head)
		target_pose_frame.origin-=source_foot
		target_pose_frame.origin.y*=ratio
		target_pose_frame.y*=ratio


func _exit_tree() -> void:
	restore_art()


func restore_art() -> void:
	if _art_hidden and is_instance_valid(artist):
		artist.visible = _art_was_visible
	if _art_hidden and is_instance_valid(_real_shadow) and _real_shadow.get_meta(&"capsule_shadow_owner",0)==get_instance_id():
		_real_shadow.remove_meta(&"capsule_shadow_owner")
		_real_shadow.self_modulate = _shadow_tint
	_art_hidden = false
	if is_instance_valid(shadow_echo):
		shadow_echo.hide()
	if is_instance_valid(echo):
		echo.hide()
	if is_instance_valid(target_echo):target_echo.hide()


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
	var open := _soft_progress(t / .24) * (1.0 - _soft_progress((t - .79) / .21))
	var charge := _soft_progress((t - .065) / .31) * (1.0 - _soft_progress((t - .70) / .30))
	_shell = Vector2(0.0, -4.0 * pow(sin(t * PI), 2.0))
	_openness = open
	_mouth = _shell + Vector2(0, 2.0 - 6.5 * open)
	_draw_shell()
	_source = creature_center - position
	_sink = _mouth
	if is_instance_valid(echo):
		# A broad easing interval leaves time to recognize the pet. Use one
		# shared arc and uniform scaling: no stretching its head or paws.
		var travel := _soft_progress((t - .041) / .91)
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
		var opacity:=1.0-_soft_progress((inward-.72)/.28)
		shape_blend=_soft_progress((t-.36)/.30) if releasing and is_instance_valid(target_echo) else 0.
		echo.modulate.a=opacity*(1.-shape_blend)
		echo.visible=shape_blend<.999
		if releasing and is_instance_valid(target_echo):
			# Anticipate the very same recoil that the live creature
			# starts with, so the echo-to-body handoff is continuous.
			var anticipation:=_soft_progress((t-.75)/.25)
			var recoil:=Vector2.ONE.lerp(Body.loaf_rebound_sample("FOLD" if target_fold else "UNFOLD",0.),anticipation)
			var final_frame:=target_pose_frame.scaled(recoil)
			final_frame.origin+=ground
			var final_center:=ground-Vector2(0,target_head*.52)
			var local_center:=final_center-position
			var final_lift:=minf(21.,local_center.distance_to(_sink)*.35)
			var final_arc:=local_center.lerp(_sink,inward)+Vector2(0,-final_lift*sin(inward*PI))
			var final_base:=final_frame
			final_base.origin=Vector2.ZERO
			final_base=final_base.scaled(Vector2.ONE*size)
			final_base.origin=position+final_arc-final_base.basis_xform(final_frame.affine_inverse()*final_center)
			target_echo.global_transform=final_base
			target_echo.modulate=Color.WHITE.lerp(Color("#ffd28d"),shine*.39)
			target_echo.modulate.a=opacity*shape_blend
			target_echo.visible=shape_blend>0.
		if is_instance_valid(shadow_echo):
			# Move the soft ground contact with the pet, rather than leaving
			# the physical body's shadow behind until storage commits.
			shadow_echo.show()
			shadow_echo.global_position = Vector2(position.x + center.x,ground.y) + _shadow_offset
			shadow_echo.global_scale = _shadow_scale * lerpf(1.0,.36,inward)
			shadow_echo.self_modulate.a = _shadow_tint.a * (1.0 - _soft_progress(inward))
	queue_redraw()


func recall(start: Vector2, finish: Vector2, t: float, side: float, ground_width:=0.) -> void:
	_phase = "recall"
	_t = t
	_start = start
	_finish = finish
	_openness = 0.0
	shell_material.set_shader_parameter("openness",0.0)
	var travel := _soft_progress(t)
	position = start.lerp(finish, travel) + Vector2(0, -16.0 * sin(travel * PI))
	ball.position = Vector2.ZERO
	ball.rotation = side * .33 * sin(travel * PI)
	ball.self_modulate.a = 1.0 - _soft_progress((t - .47) / .53)
	ball.scale = Vector2.ONE * _scale * lerpf(1.0, .62, _soft_progress((t - .35) / .65))
	if ground_width>0.:
		ball.self_modulate.a=1.
		ball.scale=Vector2.ONE*lerpf(_scale,ground_width/float(ball.texture.get_width()),_soft_progress(t))
	queue_redraw()


func _draw_shell() -> void:
	shell_material.set_shader_parameter("openness",_openness)
	ball.position = _shell
	ball.rotation = _side * .16 * sin(_t * TAU) * sin(_t * PI)
	ball.scale = Vector2.ONE * _scale
	ball.self_modulate.a = 1.0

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
