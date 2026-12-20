extends Node2D
## An effect for any Sprite2D with a full texture: fall, print, pulse, reveal.
## Commit the actual change once, behind a completely inked silhouette.
signal painted
signal finished
const STENCIL = preload("res://assets/meadows_slice/fx/pink_rain_stencil.gdshader")
const SPRITE_INK = preload("res://assets/meadows_slice/fx/pink_rain_sprite.gdshader")
const INK_OWNER := &"meadow_rain_owner"
const START_PRINT := .59
const PAINT_AT := .94
const REVEAL_AT := 1.36
const LENGTH := 1.59
const EDITOR_PLAYBACK := 1.18
# Wand fauna: close the editor, drop strips, reprint, then reveal in place.
const REPRINT_FIRST_CONTACT := .46
const REPRINT_FULL_INK := .82
const REPRINT_FADE := 1.10
const REPRINT_END := 1.62
const REPRINT_LANES := [
	Vector3(.50,.45,.00), Vector3(.69,.31,.06), Vector3(.30,.59,.12),
	Vector3(.60,.62,.18), Vector3(.43,.32,.24), Vector3(.73,.55,.31),
]
const INKS := [Color("#ed78c4"), Color("#82d3f0"), Color("#fae6a1"),
	Color("#b49bef"), Color("#91e6ce"), Color("#f7a8c2")]
const RAIN := [
	Vector4(.46,.069,.48,.12), Vector4(.23,.155,.44,.10),
	Vector4(.67,.233,.47,.13), Vector4(.05,.293,.43,.075),
	Vector4(.84,.362,.42,.11), Vector4(.34,.422,.41,.09),
	Vector4(.58,.483,.40,.075), Vector4(.98,.578,.35,.065),
]
const SLOPES := [.53,-.42,-.57,.46,-.53,.39,.45,-.58]
var elapsed := 0.0
var playback_speed := 1.0
var committed := false
var selecting := false
var outline_only := false
## Optional single-sprite print material, exclusive to the Catalog.
var catalog_print: ShaderMaterial
var _hold_time := 0.0
var _editor_inks: Array[Color] = []
var _target: Sprite2D
var _stencil := Sprite2D.new()
var _mat := ShaderMaterial.new()
var _art_rect := Rect2()
var _art_rects := {}
var _reprint_contacts := {}
var _ink_material: ShaderMaterial
var _plain_material: ShaderMaterial

func bind_sprite(target: Sprite2D) -> void:
	_target = target


func _ready() -> void:
	if not is_instance_valid(_target):
		queue_free()
		return
	z_index = 8
	_mat.shader = STENCIL
	_stencil.material = _mat
	add_child(_stencil)
	_stencil.hide()
	visibility_changed.connect(_clear_hidden_ink)
	_sync_stencil()


func hold_editor(inks: Array[Color] = []) -> void:
	_editor_inks.assign(inks if inks.size() >= 2 else INKS.slice(0,4))
	playback_speed = EDITOR_PLAYBACK
	selecting = true
	process_mode = Node.PROCESS_MODE_ALWAYS


func release_editor() -> void:
	if not selecting:
		return
	selecting = false
	elapsed = 0.0 if outline_only else REVEAL_AT
	if outline_only:
		playback_speed = 1.0
	advance(0.0)


func _clear_hidden_ink() -> void:
	if not is_visible_in_tree():
		_clear_ink()


func _exit_tree() -> void:
	_clear_ink()


func _clear_ink() -> void:
	if is_instance_valid(_ink_material) and _ink_material.get_meta(INK_OWNER,0) == get_instance_id():
		_ink_material.set_shader_parameter(&"rain_inking",false)
		_ink_material.remove_meta(INK_OWNER)
		if _ink_material == _plain_material and is_instance_valid(_target) and _target.material == _plain_material:
			_target.material = null
	_ink_material = null


func _sprite_ink() -> ShaderMaterial:
	if catalog_print != null or _target.self_modulate.a <= .001:
		# Remote print proxies deliberately have no visible base sprite.
		_clear_ink()
		return null
	var existing := _target.material as ShaderMaterial
	if existing != _ink_material:
		_clear_ink()
	if _target.material == null:
		if _plain_material == null:
			_plain_material = ShaderMaterial.new()
			_plain_material.shader = SPRITE_INK
		_target.material = _plain_material
		existing = _plain_material
	if existing == null or existing.shader == null:
		return null
	if existing != _ink_material and not existing.shader.get_shader_uniform_list().any(
			func(item: Dictionary) -> bool: return item["name"] == "rain_inking"):
		return null
	_ink_material = existing
	_ink_material.set_meta(INK_OWNER,get_instance_id())
	return _ink_material


func _set_ink(rows: Vector2, color: Color) -> void:
	var layer := _sprite_ink()
	var active := elapsed >= REPRINT_FIRST_CONTACT and elapsed < REPRINT_END if outline_only \
		else elapsed >= START_PRINT and elapsed < LENGTH
	_stencil.visible = layer == null and catalog_print == null and _target.self_modulate.a <= .001 and active
	if layer != null:
		layer.set_shader_parameter(&"rain_inking",active)
		layer.set_shader_parameter(&"rain_rows",rows)
		layer.set_shader_parameter(&"rain_ink",color)
	elif _stencil.visible:
		_mat.set_shader_parameter(&"ink_rows",rows)
		_mat.set_shader_parameter(&"ink",color)



func _sync_stencil() -> void:
	if selecting and outline_only:
		return
	var tex := _target.texture
	if tex == null:
		return
	if _stencil.texture != tex:
		_stencil.texture = tex
		if not _art_rects.has(tex):
			var pixels := tex.get_image()
			_art_rects[tex] = Rect2(pixels.get_used_rect())
			if outline_only:
				_reprint_contacts[tex] = _locate_reprint_contacts(pixels, _art_rects[tex])
		_art_rect = _art_rects[tex]
	_stencil.flip_h = _target.flip_h
	_stencil.flip_v = _target.flip_v
	_stencil.offset = _target.offset
	_stencil.centered = _target.centered
	var dim := tex.get_size()
	var first := _art_rect.position.y / dim.y
	var last := _art_rect.end.y / dim.y
	if outline_only:
		if elapsed >= REPRINT_FIRST_CONTACT:
			_sync_reprint_ink(first, last)
		return
	var t := clampf((elapsed-START_PRINT)/(PAINT_AT-START_PRINT),0.0,1.0)
	# Full ink also covers the shifted tail/face edge while the pose is held.
	var top := lerpf(last+.04,first-.04,t)
	var bottom := 1.0
	if elapsed >= REVEAL_AT:
		bottom = lerpf(last+.04,first-.04,clampf((elapsed-REVEAL_AT)/(LENGTH-REVEAL_AT),0.0,1.0))
	var rows := Vector2(top,bottom)
	if selecting and elapsed >= PAINT_AT:
		_set_ink(rows, editor_ink(_hold_time, _editor_inks))
		return
	var c := 0 if elapsed < 1.06 else (1 if elapsed < 1.16 else (2 if elapsed < 1.26 else (3 if elapsed < REVEAL_AT else 0)))
	_set_ink(rows,INKS[c])
	if catalog_print != null:
		catalog_print.set_shader_parameter(&"ink",INKS[c])
		catalog_print.set_shader_parameter(&"print_y",lerpf(last+.015,first-.015,t))
		catalog_print.set_shader_parameter(&"reveal_y",lerpf(last+.018,first-.018,
			clampf((elapsed-REVEAL_AT)/(LENGTH-REVEAL_AT),0.0,1.0)))


func _sync_reprint_ink(first: float, last: float) -> void:
	var coverage := smoothstep(REPRINT_FIRST_CONTACT, REPRINT_FULL_INK, elapsed)
	var alpha := 1.0 - smoothstep(REPRINT_FADE, REPRINT_END, elapsed)
	# A brief shimmer in the existing palette, without blinking the body off.
	var hue := smoothstep(.60, .82, elapsed)
	var settle := smoothstep(.83, 1.09, elapsed)
	var color := INKS[0].lerp(INKS[1], hue).lerp(INKS[3], settle)
	color.a = alpha * (1.0 - .20 * pow(sin(smoothstep(.70,1.03,elapsed) * TAU), 2.0))
	_set_ink(Vector2(first-.04, lerpf(first-.02, last+.04, coverage)), color)


func _locate_reprint_contacts(image: Image, bounds: Rect2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for lane: Vector3 in REPRINT_LANES:
		var aim := Vector2i(bounds.position + bounds.size * Vector2(lane.x, lane.y))
		var nearest := aim
		var distance := INF
		# The nearest painted pixel keeps the strip off transparent gaps
		# between ears, legs or the tail in each real animation cel.
		for dx in range(-4, 5, 2):
			var x := clampi(aim.x + dx, 0, image.get_width()-1)
			for y in range(int(bounds.position.y), int(bounds.end.y)):
				var pixel := Vector2i(x, y)
				var gap := aim.distance_squared_to(pixel)
				if gap < distance and image.get_pixel(x, y).a >= .9:
					nearest = pixel
					distance = gap
		points.append(Vector2(nearest))
	return points


func _draw_reprint_bands() -> void:
	var tex := _target.texture
	if not _reprint_contacts.has(tex):
		return
	var anchors: PackedVector2Array = _reprint_contacts[tex]
	var sprite_rect := _target.get_rect()
	var view_scale := maxf(.001, _target.get_global_transform_with_canvas().y.length())
	var sky := clampf(_art_rect.size.y * 1.9 * view_scale, 118.0, 360.0) / view_scale
	for i in REPRINT_LANES.size():
		var entry: Vector3 = REPRINT_LANES[i]
		var age := elapsed - entry.z
		if age <= 0.0:
			continue
		var drop := clampf(age / REPRINT_FIRST_CONTACT, 0.0, 1.0)
		var opacity := smoothstep(0.0,.085,age) * (1.0 - smoothstep(.04,.37,age-REPRINT_FIRST_CONTACT))
		if opacity <= .001:
			continue
		var anchor := anchors[i]
		if _target.flip_h:
			anchor.x = tex.get_width() - anchor.x
		if _target.flip_v:
			anchor.y = tex.get_height() - anchor.y
		var tip := sprite_rect.position + anchor - Vector2(0, sky * (1.0 - pow(drop,1.64)))
		# Settle into a small stripe, then fade without changing position.
		var tail := minf(62.0 / view_scale, _art_rect.size.y * .51) * lerpf(1.0,.22,smoothstep(.74,1.0,drop))
		var half := clampf(_art_rect.size.x * (.036+.009*(i%3)) * view_scale, 3.2, 12.0) / view_scale
		var tilt := half * float(SLOPES[i])
		var color: Color = INKS[i]
		color.a = opacity * .92
		draw_colored_polygon(PackedVector2Array([
			tip + Vector2(-half,-tail-tilt), tip + Vector2(half,-tail+tilt),
			tip + Vector2(half,tilt), tip + Vector2(-half,-tilt),
		]), color)


static func editor_ink(time: float, inks: Array) -> Color:
	var cycle := fposmod(time, .8 * inks.size()) / .8
	var i := floori(cycle)
	return inks[i].lerp(inks[(i + 1) % inks.size()], smoothstep(0.0, 1.0, cycle-i))


func _process(dt: float) -> void:
	advance(dt*playback_speed)


func advance(dt: float) -> void:
	if not is_instance_valid(_target) or is_queued_for_deletion():
		return
	if selecting:
		var ink_dt := maxf(0.0, elapsed + dt * 1.25 - PAINT_AT) if elapsed < PAINT_AT else maxf(dt, 0.0)
		_hold_time += ink_dt / maxf(playback_speed, .001)
		elapsed = minf(PAINT_AT,elapsed+maxf(dt,0.0)*1.25)
		_sync_stencil()
		queue_redraw()
		return
	elapsed += maxf(dt,0.0)
	_sync_stencil()
	if elapsed >= (REPRINT_FULL_INK if outline_only else PAINT_AT) and not committed:
		committed = true
		painted.emit()
	if elapsed >= (REPRINT_END if outline_only else LENGTH):
		finished.emit()
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	if (selecting and outline_only) or not is_instance_valid(_target) or _target.texture == null:
		return
	if outline_only:
		_draw_reprint_bands()
		return
	var sprite_rect := _target.get_rect()
	var art_left := _art_rect.position.x
	if _target.flip_h:
		art_left = sprite_rect.size.x - _art_rect.end.x
	var w := _art_rect.size.x
	var ground := sprite_rect.position.y + _art_rect.end.y
	for i in RAIN.size():
		var entry: Vector4 = RAIN[i]
		var p := (elapsed-entry.y)/entry.z
		if p <= 0.0 or p >= 1.0:
			continue
		var x := sprite_rect.position.x + art_left + entry.x*w
		var y := ground - maxf(330.0,w*1.9)*(1.0-pow(p,1.43))
		var tail := w * (.37 + .042*(i%3)) * (1.0 - .88*smoothstep(.78,1.0,p))
		var half := entry.w*w*.5
		var cut: float = SLOPES[i]*half
		draw_colored_polygon(PackedVector2Array([
			Vector2(x-half,y-tail-cut), Vector2(x+half,y-tail+cut),
			Vector2(x+half,y+cut), Vector2(x-half,y-cut),
		]),INKS[i%INKS.size()])
