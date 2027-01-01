extends Node2D
## World-mounted, lens-only text. This node displays a parameter, it does not
## mutate it, register a console command, or reveal geometry.
const Runes = preload("res://alpha2d/scripts/runtime2d/latin_runes_2d.gd")
const RiftWave = preload("res://alpha2d/assets/meadows_slice/fx/silhouette_glitch.gdshader")
const Lens = preload("res://alpha2d/assets/meadows_slice/fx/prism_rune_mask.gdshader")
const PaneWindow = preload("res://alpha2d/assets/meadows_slice/fx/prism_lens_window.svg")
const INK := Color.WHITE
const LENS_OPEN_SECONDS := 0.19
const HALO_RADIUS := 0.82
@export var parameter_id := ""
## The accessible side of the supporting surface in the occlusion plane.
@export var sight_offset := Vector2.ZERO
@export_range(0.35, 2.0, 0.05) var glyph_scale := 1.0
var _encoded := ""
var _age := 0.0
var _rift_sprite:Sprite2D
var _rift_active:=false


func _ready() -> void:
	hide()
	set_process(false)
	var mask := ShaderMaterial.new()
	mask.shader = Lens
	mask.set_shader_parameter(&"pane_window", PaneWindow)
	material = mask
	_encoded = Runes.encode(parameter_id)
	if _encoded.is_empty():
		push_warning("Missing or unsupported Prism inscription at %s" % get_path())


func sight_point() -> Vector3:
	var planar := to_global(sight_offset)
	return Vector3(planar.x, planar.y, 8.0)


func present(lens_active: bool, unobstructed: bool, zoom: float, center: Vector2, tilt: float) -> void:
	if _rift_active:
		_rift_active=false
		_rift_sprite.hide()
		hide()
		queue_redraw()
	if lens_active and unobstructed:
		material.set_shader_parameter(&"lens_zoom", zoom)
		material.set_shader_parameter(&"lens_center", center)
		material.set_shader_parameter(&"lens_tilt", tilt)
	var shown := lens_active and unobstructed and not _encoded.is_empty()
	if shown == visible:
		return
	if shown:
		_age = 0.0
	visible = shown
	set_process(shown)
	queue_redraw()


# Same silhouette shader as the wand, using the identical authored rune
# strokes rendered once into a small transparent texture. Independent of
# the lens mask and deliberately not active on other hidden-layer nodes.
func _prepare_rift_art()->void:
	var size:=Vector2(ceilf(Runes.encoded_width(_encoded,glyph_scale))+8.,ceilf(14.*glyph_scale)+8.)
	var capture:=SubViewport.new()
	capture.size=Vector2i(size*2.)
	capture.transparent_bg=true
	capture.disable_3d=true
	capture.world_2d=World2D.new()
	capture.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(capture)
	var glyphs:=Node2D.new()
	glyphs.scale=Vector2.ONE*2.
	glyphs.position=Vector2(8.,8.)
	capture.add_child(glyphs)
	glyphs.draw.connect(func():Runes.draw_encoded(glyphs,_encoded,Vector2.ZERO,INK,glyph_scale))
	_rift_sprite=Sprite2D.new()
	_rift_sprite.centered=false
	_rift_sprite.position=Vector2(-Runes.encoded_width(_encoded,glyph_scale)*.5-4.,-14.*glyph_scale-4.)
	_rift_sprite.scale=Vector2.ONE*.5
	_rift_sprite.texture=capture.get_texture()
	_rift_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var wave:=ShaderMaterial.new()
	wave.shader=RiftWave
	wave.set_shader_parameter("sprite_tex",capture.get_texture())
	wave.set_shader_parameter("layout",float(absi(parameter_id.hash())%160)+1.)
	wave.set_shader_parameter("strength",.55)
	_rift_sprite.material=wave
	add_child(_rift_sprite)
	_rift_sprite.hide()

func present_rift(progress:float)->void:
	if _encoded.is_empty():return
	if not is_instance_valid(_rift_sprite):_prepare_rift_art()
	if not _rift_active:
		_rift_active=true
		set_process(false)
		show()
		_rift_sprite.show()
		queue_redraw()
	# The same eight sharp cels fill the world-time half-second pulse.
	_rift_sprite.material.set_shader_parameter("phase",(float(mini(7,floori(progress*8.)))+.5)/8.)

func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _draw() -> void:
	if _encoded.is_empty() or _rift_active:
		return
	var alpha := smoothstep(0.0, LENS_OPEN_SECONDS, _age)
	var wobble := Vector2(sin(_age * 13.0) * 0.36, cos(_age * 18.0) * 0.28)
	var phase := fposmod(_age, 1.71)
	var glitch := smoothstep(.83, .87, phase) * (1.0 - smoothstep(.92, .99, phase))
	var start := Vector2(-Runes.encoded_width(_encoded, glyph_scale) * .5, -14.0 * glyph_scale) + wobble
	var glow := alpha * (0.12 + 0.045 * (0.5 + 0.5 * sin(_age * TAU / 2.35)))
	for axis: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		Runes.draw_encoded(self, _encoded, start + axis * HALO_RADIUS, Color(INK, glow), glyph_scale)
	if glitch > 0.0:
		# A brief sub-pixel double projection, white only. Text remains legible.
		Runes.draw_encoded(self, _encoded, start + Vector2(1.35, -0.65), Color(INK, glitch * alpha * .20), glyph_scale)
	Runes.draw_encoded(self, _encoded, start, Color(INK, alpha * (0.94 - glitch * .07)), glyph_scale)
