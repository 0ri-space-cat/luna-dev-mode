extends Node2D
## Cosmetic companion to the portal pair. It never writes to the entity registry,
## camera, HUD, collision layer or player. Points are projected world-space feet.
const Visual = preload("res://scripts/meadows/luna_stroll_visual.gd")
const Palette = preload("res://scripts/meadows/luna_palette.gd")
const POSES = preload("res://assets/meadows_slice/characters/luna/interactions/bag-vortex.webp")
const VOID = preload("res://assets/meadows_slice/fx/portal_fall.gdshader")
const FOOT := [Vector2(235,581),Vector2(189,593),Vector2(185,571)]
const TORSO := [Vector2(235,280),Vector2(192,285),Vector2(193,286)]
const GESTURE_SECONDS := .81

var _home: Node
var _source: Sprite2D
var _entry_clip := Control.new()
var _exit_clip := Control.new()
var _in_sprite := Sprite2D.new()
var _out_sprite := Sprite2D.new()
var _center_offset := Vector2.ZERO
var _sprite_size := Vector2.ZERO
var _split_frozen := false
var _remember_sign := 1.0
var _echo: Node2D
var _echo_visual: Node2D
var _echo_reaction: Sprite2D
var _echo_palette: Palette
var _echo_origin := Vector2.ZERO
var _echo_away := Vector2.RIGHT
var _echo_seconds := 0.0
var _echo_scale := 1.0
var _echo_run_distance := 0.0
var _fall_layer: CanvasLayer
var _fall_screen: ColorRect
var _fall_pose: Sprite2D
var _fall_palette: Palette
var _fall_note: Label

var _split_shimmer := 0.0

func setup(home: Node) -> void:
	assert(_home == null)
	_home = home
	if get_parent() == null:
		home.layer.add_child(self)
	_source = home.moon._sprite
	for pair: Array in [[_entry_clip,_in_sprite],[_exit_clip,_out_sprite]]:
		var clip: Control = pair[0]
		var art: Sprite2D = pair[1]
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.clip_contents = true
		clip.hide()
		add_child(clip)
		clip.add_child(art)


## progress is normalized travel. Pass Vector2.INF to suppress one side.
## For a distant transit use the same normalized 0..1 progression during
## each visible part, allowing a dwell with neither side shown.
func show_split(entry: Vector2, exit: Vector2, progress: float, entry_wall := false, exit_wall := false) -> void:
	if not is_instance_valid(_source) or _source.texture == null:
		return
	if not _split_frozen:
		_snapshot()
		_split_frozen = true
	if entry.is_finite() and exit.is_finite() and absf(exit.x-entry.x) > .01:
		_remember_sign = signf(exit.x-entry.x)
	var p := smoothstep(0.0,1.0,clampf(progress,0.0,1.0))
	var simultaneous := entry.is_finite() and exit.is_finite()
	_clip_half(_entry_clip,_in_sprite,entry,p,entry_wall or simultaneous,true)
	_clip_half(_exit_clip,_out_sprite,exit,p,exit_wall or simultaneous,false)
	_split_shimmer = sin(p*PI) if simultaneous else 0.0
	queue_redraw()


func clear_split() -> void:
	_entry_clip.hide()
	_exit_clip.hide()
	_split_frozen = false
	_remember_sign = 1.0
	_split_shimmer = 0.0
	queue_redraw()


func _snapshot() -> void:
	var local_rect := _source.get_rect()
	_sprite_size = local_rect.size * _source.scale.abs()
	# Drop elevation from the sample: the caller supplies each mouth's
	# projected foot. Preserve all remaining artist-authored registration.
	var lift := float(_home.actor.motion.elevation)
	_center_offset = _source.position + local_rect.position * _source.scale + Vector2.DOWN * lift
	var captured_material: Material = null
	if _source.material != null:
		captured_material = _source.material.duplicate() as Material
	for art: Sprite2D in [_in_sprite,_out_sprite]:
		art.texture = _source.texture
		art.centered = _source.centered
		art.offset = _source.offset
		art.flip_h = _source.flip_h
		art.flip_v = _source.flip_v
		art.hframes = _source.hframes
		art.vframes = _source.vframes
		art.frame = _source.frame
		art.scale = _source.scale
		art.texture_filter = _source.texture_filter
		art.material = captured_material
		art.modulate = _source.modulate * _home.moon.modulate


func _clip_half(clip: Control, art: Sprite2D, foot: Vector2, p: float, wall: bool, entering: bool) -> void:
	if not foot.is_finite():
		clip.hide()
		return
	var visible_fraction := (1.0-p) if entering else p
	if visible_fraction <= .002:
		clip.hide()
		return
	var shifted := foot + _center_offset
	var rectangle := Rect2(shifted,_sprite_size)
	if wall:
		var facing := _remember_sign
		var left := (entering and facing>0.0) or (not entering and facing<0.0)
		var visible_width := _sprite_size.x*visible_fraction
		var cut_at := visible_width if left else _sprite_size.x-visible_width
		# Meet the aperture at mid-transit, keeping the complete cels on
		# their physical anchors at the endpoints instead of snapping.
		var align := pow(sin(p*PI),.45)
		shifted.x = lerpf(shifted.x,foot.x-cut_at,align)
		rectangle.position.x = shifted.x if left else shifted.x+cut_at
		rectangle.size.x = visible_width
	else:
		# The drawing moves vertically through the floor, not toward the camera.
		shifted.y += _sprite_size.y * (1.0-visible_fraction)
		rectangle.position.y = shifted.y
		rectangle.size.y = _sprite_size.y * visible_fraction
	clip.position = to_local(rectangle.position)
	clip.size = rectangle.size
	art.position = shifted - rectangle.position - art.get_rect().position * art.scale
	clip.show()


func _draw() -> void:
	if _split_shimmer <= .02:
		return
	for side in 2:
		var clip := _entry_clip if side==0 else _exit_clip
		if not clip.visible:
			continue
		var left := (side==0 and _remember_sign>0.0) or (side==1 and _remember_sign<0.0)
		var x := clip.position.x + (clip.size.x if left else 0.0)
		var glow := Color("#89ddff") if side==0 else Color("#ffcd92")
		var top := clip.position.y+clip.size.y*.04
		var length := clip.size.y*.96
		for i in 12:
			var start := Vector2(x,top+length*i/12.0)
			var finish := Vector2(x,top+length*(i+1)/12.0)
			var a := pow(sin(PI*(i+.5)/12.),.60)*_split_shimmer
			draw_line(start,finish,Color(glow,.18*a),5.0,true)
			draw_line(start,finish,Color(glow,.82*a),1.25,true)


## The duplicate is the full-size approved Luna, without any entity/Inventory.
func spawn_echo(exit: Vector2, away: Vector2 = Vector2.RIGHT) -> void:
	if not exit.is_finite():
		return
	if is_instance_valid(_echo):
		_echo.queue_free()
	_echo = Node2D.new()
	_echo_origin = exit
	_echo_seconds = 0.0
	_echo_run_distance = 0.0
	_echo_away = away.normalized() if not away.is_zero_approx() else Vector2.RIGHT
	_echo_scale = _home.moon.body_visual_size
	add_child(_echo)
	_echo.global_position = exit
	_echo_visual = Visual.new()
	_echo_visual.body_visual_size = _echo_scale
	_echo.add_child(_echo_visual)
	_echo_visual.hide()
	_echo_palette = Palette.new()
	_echo_reaction = _pose_art(_echo_palette)
	_echo.add_child(_echo_reaction)
	_reaction_pose(0,0.0)


func _process(dt: float) -> void:
	if not is_instance_valid(_echo):
		return
	_echo_seconds += dt
	if _echo_seconds < GESTURE_SECONDS:
		# Authored surprise, then two existing arms-out cels as a brief wave.
		var cel := 0 if _echo_seconds < .27 else (1 if int((_echo_seconds-.27)*9.0)%2==0 else 2)
		_reaction_pose(cel,_echo_seconds)
		return
	_echo_reaction.hide()
	_echo_visual.show()
	var run_time := _echo_seconds - GESTURE_SECONDS
	var advance := 430.0 * dt * smoothstep(0.,.26,run_time)
	_echo_run_distance += advance
	_echo.global_position = _echo_origin + _echo_away*_echo_run_distance
	_echo_visual.show_pose(_echo_away,advance,true,0.0)
	var screen := get_viewport_rect()
	var point := get_viewport().get_canvas_transform()*_echo.global_position
	if (run_time > .25 and not screen.grow(125.0).has_point(point)) or run_time > 3.2:
		_echo.queue_free()
		_echo = null


func _reaction_pose(frame: int, elapsed: float) -> void:
	var scale_factor := Visual.IDLE_HEIGHT_WORLD * _echo_scale / 577.0
	_echo_reaction.frame = frame
	_echo_palette.select("interactions/bag-vortex", frame)
	_echo_reaction.scale = Vector2.ONE * scale_factor
	var hop := 7.0*sin(PI*clampf(elapsed/.24,0.,1.))
	_echo_reaction.position = -FOOT[frame]*scale_factor + Vector2(0.,-hop)


func _pose_art(palette: Palette) -> Sprite2D:
	var art := Sprite2D.new()
	art.centered = false
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.hframes = 3
	art.vframes = 2
	art.texture = POSES
	art.material = palette.pose_material
	palette.pose_material.set_shader_parameter(&"vortex_hair",true)
	return art


## Render a fall presentation without owning progress, recovery, or input.
## Set hint_time below the route's actual duration to reveal the established
## M01 glyphs; other UI remains under caller ownership.
func show_fall(elapsed: float, hint_time := 72.0) -> void:
	if not is_instance_valid(_fall_layer):
		_create_fall()
	var view_size := get_viewport_rect().size
	_fall_screen.size = view_size
	var film := _fall_screen.material as ShaderMaterial
	film.set_shader_parameter(&"elapsed",elapsed)
	var fraction := smoothstep(.16,1.2,elapsed)
	_fall_pose.modulate.a = fraction
	var beat := sin(elapsed*3.1)
	var frame := 0 if elapsed < .7 else (1 if beat>0.0 else 2)
	_fall_pose.frame = frame
	_fall_palette.select("interactions/bag-vortex",frame)
	var drawing_scale := clampf(view_size.y / 1630.0, .24, .62)
	_fall_pose.scale = Vector2.ONE*drawing_scale
	var torso := view_size*Vector2(.50,.52) + Vector2(sin(elapsed*1.25)*15.,sin(elapsed*2.35)*11.)
	_fall_pose.position = torso - TORSO[frame]*drawing_scale
	var alpha := smoothstep(maxf(0.0,hint_time-1.3),hint_time,elapsed)
	_fall_note.modulate.a = alpha
	_fall_note.position.y = view_size.y*.17
	_fall_note.size = Vector2(view_size.x,46.)


func _create_fall() -> void:
	_fall_layer = CanvasLayer.new()
	_fall_layer.layer = 12
	add_child(_fall_layer)
	_fall_screen = ColorRect.new()
	_fall_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = VOID
	_fall_screen.material = material
	_fall_layer.add_child(_fall_screen)
	_fall_palette = Palette.new()
	_fall_pose = _pose_art(_fall_palette)
	_fall_layer.add_child(_fall_pose)
	_fall_note = Label.new()
	_fall_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fall_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fall_note.add_theme_font_size_override(&"font_size",29)
	_fall_note.modulate = Color("#d3edff")
	_fall_note.text = "↑ ↑ ↓ ↓ ← → ← →"
	_fall_layer.add_child(_fall_note)


func clear_fall() -> void:
	if is_instance_valid(_fall_layer):
		_fall_layer.queue_free()
	_fall_layer = null
