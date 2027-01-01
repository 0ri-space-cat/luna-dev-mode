extends Node2D
## Cosmetic companion to the portal pair. It never writes to the entity registry,
## camera, HUD, collision layer or player. Points are projected world-space feet.
const Visual = preload("res://alpha2d/scripts/meadows/luna_stroll_visual.gd")
const Optics = preload("res://alpha2d/scripts/meadows/meadow_portal_optics.gd")
const Palette = preload("res://alpha2d/scripts/meadows/luna_palette.gd")
const POSES = preload("res://alpha2d/assets/meadows_slice/characters/luna/interactions/bag-vortex.webp")
const VOID = preload("res://alpha2d/assets/meadows_slice/fx/portal_fall.gdshader")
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
var _source_scale := Vector2.ONE
var _trim_offset := Vector2.ZERO
var _cel_bounds: Dictionary = {}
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
var _split_surfaces: Array[bool] = [false,false]
var _vault_mask: Control
var _vault_art: Sprite2D
var _vault_palette: Palette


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
func show_split(entry: Vector2, exit: Vector2, progress: float, entry_wall := false, exit_wall := false, entry_size := 1.0, exit_size := 1.0) -> void:
	if not is_instance_valid(_source) or _source.texture == null:
		return
	if not _split_frozen:
		_snapshot()
		_split_frozen = true
	if entry.is_finite() and exit.is_finite() and absf(exit.x-entry.x) > .01:
		_remember_sign = signf(exit.x-entry.x)
	var p := smoothstep(0.0,1.0,clampf(progress,0.0,1.0))
	var simultaneous := entry.is_finite() and exit.is_finite()
	_split_surfaces = [entry_wall,exit_wall]
	_clip_half(_entry_clip,_in_sprite,entry,p,entry_wall,true,simultaneous,entry_size)
	_clip_half(_exit_clip,_out_sprite,exit,p,exit_wall,false,simultaneous,exit_size,exit_size/entry_size)
	_split_shimmer = sin(p*PI) if simultaneous else 0.0
	queue_redraw()


## For adjacent floor mouths exactly the material that passed below the
## entry must be above the exit in this frame. Both masks share one progress.
func show_linked_floor(entry: Vector2,exit: Vector2,progress: float,entry_size := 1.0,exit_size := 1.0) -> void:
	if not is_instance_valid(_source) or _source.texture == null:
		return
	if not _split_frozen:
		_snapshot()
		_split_frozen = true
	var t := smoothstep(0.,1.,clampf(progress,0.,1.))
	_clip_half(_entry_clip,_in_sprite,entry,t,false,true,false,entry_size)
	var ratio := exit_size/entry_size
	var dimensions := _sprite_size*ratio
	var h := dimensions.y*t
	if h < .05:
		_exit_clip.hide()
	else:
		_exit_clip.position = to_local(exit-Vector2(dimensions.x*.5,h)+Vector2.DOWN)
		_exit_clip.size = Vector2(dimensions.x,h)
		# A half turn puts the original soles at the leading edge. Below the
		# oval the remaining body is masked, not held as a drawn-off half.
		_floor_rim(_exit_clip,_out_sprite,exit,exit_size)
		_out_sprite.rotation = PI
		_out_sprite.scale = _source_scale*ratio
		_out_sprite.position = _out_sprite.get_rect().position*_out_sprite.scale + _trim_offset*ratio + dimensions + Vector2.DOWN * Optics.FLOOR_INNER_RADII.y * exit_size * (1.0-t)
		_exit_clip.show()
	_split_surfaces = [false,false]
	_split_shimmer = sin(PI*t)
	queue_redraw()


func clear_split() -> void:
	_entry_clip.hide()
	_exit_clip.hide()
	_split_frozen = false
	_remember_sign = 1.0
	_split_shimmer = 0.0
	queue_redraw()


## Move the full authored cel through the horizontal mouth. The fixed mask
## represents the floor hiding whatever is still below the aperture.
func show_floor_vault(foot: Vector2, height: float, progress: float, size := 1.0, ratio := 1.0) -> void:
	if not is_instance_valid(_vault_mask):
		_vault_mask = Control.new()
		_vault_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vault_mask.clip_contents = true
		add_child(_vault_mask)
		_vault_palette = Palette.new()
		_vault_art = _pose_art(_vault_palette)
		_vault_mask.add_child(_vault_art)
	var body_height: float = Visual.IDLE_HEIGHT_WORLD * _home.moon.body_visual_size * ratio
	var p := clampf(progress,0.0,1.0)
	var spin := smoothstep(.375,.83,p)
	var emerge := smoothstep(0.0,.38,p)
	var frame := 0 if p < .33 else (1 if p < .62 else 2)
	_vault_art.frame = frame
	_vault_palette.select("interactions/bag-vortex", frame)
	_vault_art.scale = Vector2.ONE * (body_height / 545.0)
	_vault_art.offset = -TORSO[frame]
	_vault_art.rotation = PI * (1.0-spin)
	_floor_rim(_vault_mask,_vault_art,foot,size)
	var rim := to_local(foot)
	var extent := Vector2(body_height*2.7,body_height*3.1)
	_vault_mask.position = rim - Vector2(extent.x*.5,extent.y)
	_vault_mask.size = extent
	_vault_art.position = rim - _vault_mask.position + Vector2(0.,lerpf(body_height*.46,-body_height*.50,emerge)-height + Optics.FLOOR_INNER_RADII.y*size*(1.0-emerge))
	_vault_mask.show()


func show_floor_touchdown(foot: Vector2, recovery: float) -> void:
	if not is_instance_valid(_vault_art):
		return
	var body_height: float = Visual.IDLE_HEIGHT_WORLD * _home.moon.body_visual_size
	var frame := 3 if recovery < .58 else 4
	_vault_art.frame = frame
	_vault_palette.select("interactions/bag-vortex", frame)
	_vault_palette.pose_material.set_shader_parameter(&"portal_floor_clip",false)
	_vault_art.rotation = 0.
	_vault_art.scale = Vector2.ONE * (body_height/580.0)
	_vault_art.offset = -Vector2(196.,580.)
	_vault_art.position = to_local(foot) - _vault_mask.position


func clear_floor_vault() -> void:
	if is_instance_valid(_vault_mask):
		_vault_mask.hide()


func _snapshot() -> void:
	var local_rect := _source.get_rect()
	_source_scale = _source.scale
	_sprite_size = local_rect.size * _source.scale.abs()
	# Drop elevation from the sample: the caller supplies each mouth's
	# projected foot. Preserve all remaining artist-authored registration.
	var lift := float(_home.actor.motion.elevation)
	_center_offset = _source.position + local_rect.position * _source.scale + Vector2.DOWN * lift
	# Locomotion atlases have transparent padding below the author's feet.
	# Use the painted cel bounds, not the AtlasTexture rectangle, to line up
	# the soles with the horizontal portal seam.
	var occupied := _occupied_cel()
	var frame_pixels := local_rect.size
	if occupied.has_area() and frame_pixels.x>0.0 and frame_pixels.y>0.0:
		var area := Rect2(occupied)
		if _source.flip_h:
			area.position.x = frame_pixels.x - area.end.x
		if _source.flip_v:
			area.position.y = frame_pixels.y - area.end.y
		_trim_offset = area.position * _source.scale.abs()
		_sprite_size = area.size * _source.scale.abs()
	else:
		_trim_offset = Vector2.ZERO
	_center_offset += _trim_offset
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
		art.rotation = 0.0
		art.texture_filter = _source.texture_filter
		art.material = captured_material.duplicate() if captured_material != null else null
		art.modulate = _source.modulate * _home.moon.modulate


func _occupied_cel() -> Rect2i:
	var texture := _source.texture
	var key := [texture.get_instance_id(),_source.frame,_source.hframes,_source.vframes,_source.region_enabled,_source.region_rect]
	if _cel_bounds.has(key):
		return _cel_bounds[key]
	var pixels := texture.get_image()
	if pixels == null or pixels.is_empty():
		return Rect2i()
	if _source.region_enabled:
		pixels = pixels.get_region(Rect2i(_source.region_rect))
	if _source.hframes > 1 or _source.vframes > 1:
		var size := Vector2i(_source.get_rect().size)
		pixels = pixels.get_region(Rect2i(_source.frame_coords*size,size))
	var occupied := pixels.get_used_rect()
	_cel_bounds[key] = occupied
	return occupied


func _clip_half(clip: Control, art: Sprite2D, foot: Vector2, p: float, wall: bool, entering: bool, simultaneous: bool, size: float, ratio := 1.0) -> void:
	if not foot.is_finite():
		clip.hide()
		return
	var visible_fraction := (1.0-p) if entering else p
	if visible_fraction <= .002:
		clip.hide()
		return
	art.scale = _source_scale*ratio
	var dimensions := _sprite_size*ratio
	var shifted := foot + _center_offset*ratio
	var rectangle := Rect2(shifted,dimensions)
	if wall:
		clip.clip_contents = true
		if art.material is ShaderMaterial:
			art.material.set_shader_parameter(&"portal_floor_clip",false)
		var facing := _remember_sign
		var left := (entering and facing>0.0) or (not entering and facing<0.0)
		var visible_width := dimensions.x*visible_fraction
		var cut_at := visible_width if left else dimensions.x-visible_width
		# Meet the aperture at mid-transit, keeping the complete cels on
		# their physical anchors at the endpoints instead of snapping.
		var align := pow(sin(p*PI),.45)
		shifted.x = lerpf(shifted.x,foot.x-cut_at,align)
		rectangle.position.x = shifted.x if left else shifted.x+cut_at
		rectangle.size.x = visible_width
	else:
		# The aperture plane is fixed under the feet, no matter which way the
		# mouths face one another in screen space. A synchronous floor pair
		# exposes the top at entry and the complementary bottom at exit.
		var floor_y := foot.y + 1.0
		shifted.y = floor_y - dimensions.y
		var retained := dimensions.y * visible_fraction
		rectangle.position.y = floor_y - retained
		rectangle.size.y = retained
		if entering or not simultaneous:
			shifted.y = rectangle.position.y
		var immersion := p if entering else 1.0-p
		_floor_rim(clip,art,foot,size)
		shifted.y += Optics.FLOOR_INNER_RADII.y * size * immersion
	clip.position = to_local(rectangle.position)
	clip.size = rectangle.size
	art.position = shifted - rectangle.position - art.get_rect().position * art.scale - _trim_offset*ratio
	clip.show()


func _floor_rim(clip: Control, art: Sprite2D, foot: Vector2, size: float) -> void:
	clip.clip_contents = false
	if art.material is ShaderMaterial:
		art.material.set_shader_parameter(&"portal_floor_clip",true)
		art.material.set_shader_parameter(&"portal_center",foot)
		art.material.set_shader_parameter(&"portal_radii",Optics.FLOOR_INNER_RADII*size)


func _draw() -> void:
	if _split_shimmer <= .02:
		return
	for side in 2:
		var clip := _entry_clip if side==0 else _exit_clip
		if not clip.visible:
			continue
		var glow := Color("#89ddff") if side==0 else Color("#ffcd92")
		if _split_surfaces[side]:
			var left := (side==0 and _remember_sign>0.0) or (side==1 and _remember_sign<0.0)
			var x := clip.position.x + (clip.size.x if left else 0.0)
			_seam(Vector2(x,clip.position.y+clip.size.y*.04),Vector2(x,clip.position.y+clip.size.y),glow)


func _seam(a: Vector2,b: Vector2,glow: Color) -> void:
	for i in 12:
		var start := a.lerp(b,float(i)/12.)
		var finish := a.lerp(b,float(i+1)/12.)
		var opacity := pow(sin(PI*(i+.5)/12.),.60)*_split_shimmer
		draw_line(start,finish,Color(glow,.17*opacity),4.0,true)
		draw_line(start,finish,Color(glow,.78*opacity),1.25,true)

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
