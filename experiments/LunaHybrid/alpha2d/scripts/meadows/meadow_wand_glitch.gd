extends RefCounted
## One target-local capture lease for a local digital glitch. Call present()
## from an explicitly authorized wand or environmental anomaly trigger. A real Sprite2D is
## captured using its original material, live cel and world transform.
## No source material or sprite art is replaced, and no children are copied.
const Wave=preload("res://alpha2d/assets/meadows_slice/fx/silhouette_glitch.gdshader")
const WAIT_MIN:=2.0
const WAIT_MAX:=5.0
const BURST_MIN:=.36
const BURST_MAX:=.40
const GLITCH_CELS:=8
const MAX_SOURCE_EDGE:=2048
var rng:=RandomNumberGenerator.new()
var art:Sprite2D
var capture:SubViewport
var painted:Sprite2D
var overlay:Sprite2D
var material:ShaderMaterial
var phase:=0.0
var remaining_delay:=0.0
var duration:=0.0
var strength:=0.0
var bursts:=0
var _warm_frames:=0
var _source_hidden:=false
var _source_tint:=Color.WHITE
var _registration_px:=0.0
var _preserve_colors:=false

func _init()->void:
	rng.randomize()

func present(target:Sprite2D,dt:float)->void:
	if not is_instance_valid(target) or not target.is_visible_in_tree() or target.texture==null:
		clear()
		return
	if art!=target:
		clear()
		art=target
		remaining_delay=rng.randf_range(WAIT_MIN,WAIT_MAX)
	if duration<=0.0 and _warm_frames<=0:
		remaining_delay-=dt
		if remaining_delay>0.0:return
		_prepare()
		return
	if not is_instance_valid(capture) or not is_instance_valid(overlay):
		clear()
		return
	_sync_capture()
	if _warm_frames>0:
		_warm_frames-=1
		if _warm_frames>0:return
		# Two frame boundaries were allowed for the viewport to paint the
		# real sprite before replacing its presentation for this brief burst.
		_source_tint=art.self_modulate
		_source_hidden=true
		art.self_modulate.a=0.0
		overlay.show()
		phase=0.0
		bursts+=1
	else:
		phase+=dt
		if phase>=duration:
			_finish_burst()
			return
	var t:=clampf(phase/duration,0.,1.)
	var cel:=mini(GLITCH_CELS-1,floori(t*GLITCH_CELS))
	material.set_shader_parameter("phase",(float(cel)+.5)/GLITCH_CELS)
	# Registration jumps are rigid translations, not deformation of the body.
	# They affect only the temporary overlay; collision and true pose stay intact.
	var jitter:=Vector2(sin(cel*4.1),sin(cel*5.3))*Vector2(.019,.013)
	overlay.position=art.get_rect().position+art.get_rect().size*jitter
	# Environmental glitches can use a few extra screen pixels of the
	# same cel registration jitter. Only the captured overlay moves.
	if _registration_px>0.:
		var offsets:Array[Vector2]=[Vector2.ZERO,Vector2(-1.,.1),Vector2(.8,-.4),Vector2(-.65,.55),Vector2(.35,-.65),Vector2(.7,.25),Vector2(-.2,-.25),Vector2.ZERO]
		var local_jump:=art.get_global_transform_with_canvas().affine_inverse().basis_xform(offsets[cel]*_registration_px)
		overlay.position+=local_jump

# An authorized real anomaly can start the very same burst at contact.
func trigger(target:Sprite2D,registration_px:=0.0,preserve_colors:=false)->void:
	clear()
	if not is_instance_valid(target) or target.texture==null or not target.is_visible_in_tree():return
	art=target
	_registration_px=clampf(registration_px,0.,4.)
	_preserve_colors=preserve_colors
	_prepare()

func _prepare()->void:
	duration=rng.randf_range(BURST_MIN,BURST_MAX)
	strength=rng.randf_range(.42,.64)
	phase=0.
	_warm_frames=2
	_source_tint=art.self_modulate
	capture=SubViewport.new()
	capture.name="WandWaveSource"
	capture.transparent_bg=true
	capture.disable_3d=true
	capture.world_2d=World2D.new()
	capture.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
	capture.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	art.add_child(capture)
	painted=Sprite2D.new()
	painted.name="PaintedCel"
	capture.add_child(painted)
	overlay=Sprite2D.new()
	overlay.name="WandWave"
	overlay.centered=false
	overlay.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	overlay.texture=capture.get_texture()
	overlay.hide()
	art.add_child(overlay)
	material=ShaderMaterial.new()
	material.shader=Wave
	material.set_shader_parameter("sprite_tex",capture.get_texture())
	material.set_shader_parameter("layout",rng.randf_range(1.,170.))
	material.set_shader_parameter("strength",strength)
	material.set_shader_parameter("preserve_colors",_preserve_colors)
	material.set_shader_parameter("phase",-1.)
	overlay.material=material
	_sync_capture()

func _sync_capture()->void:
	if not is_instance_valid(art) or not is_instance_valid(painted):return
	var bounds:=art.get_rect()
	# Cel resolution (not screen-sized), bounded only for extraordinary source
	# textures. Never inflate or reduce normal palette/animation source art.
	var ratio:=minf(1.,float(MAX_SOURCE_EDGE)/maxf(1.,maxf(bounds.size.x,bounds.size.y)))
	var desired:=Vector2i(maxi(2,ceili(bounds.size.x*ratio)),maxi(2,ceili(bounds.size.y*ratio)))
	if capture.size!=desired:
		capture.size=desired
	var fit:=Vector2(desired)/bounds.size.max(Vector2.ONE)
	capture.canvas_transform=Transform2D(0.,fit,0.,-bounds.position*fit)*art.global_transform.affine_inverse()
	painted.global_transform=art.global_transform
	painted.texture=art.texture
	painted.hframes=art.hframes
	painted.vframes=art.vframes
	painted.frame=art.frame
	painted.centered=art.centered
	painted.offset=art.offset
	painted.flip_h=art.flip_h
	painted.flip_v=art.flip_v
	painted.region_enabled=art.region_enabled
	painted.region_rect=art.region_rect
	painted.region_filter_clip_enabled=art.region_filter_clip_enabled
	painted.texture_filter=art.texture_filter
	painted.texture_repeat=art.texture_repeat
	painted.material=art.material
	# Local self tint is part of the captured paint. Inherited modulate and
	# world light remain on the overlay, exactly once, in the real world.
	painted.self_modulate=_source_tint if _source_hidden else art.self_modulate
	overlay.position=bounds.position
	overlay.scale=Vector2.ONE/fit
	overlay.light_mask=art.light_mask
	if _source_hidden:
		# If another presentation layer changed our self tint during a burst,
		# keep that latest authored state, rather than overwriting on restore.
		if art.self_modulate.a>0.0:
			_source_tint=art.self_modulate
			painted.self_modulate=_source_tint
		art.self_modulate.a=0.0

func _finish_burst()->void:
	_release_capture()
	duration=0.
	phase=0.
	remaining_delay=rng.randf_range(WAIT_MIN,WAIT_MAX)

func _release_capture()->void:
	if is_instance_valid(art) and _source_hidden and is_zero_approx(art.self_modulate.a):
		art.self_modulate=_source_tint
	_source_hidden=false
	_warm_frames=0
	if is_instance_valid(overlay):
		overlay.hide()
		# Break the viewport texture dependencies before its render target
		# is destroyed (especially important on the Compatibility backend).
		overlay.material=null
		overlay.texture=null
		overlay.queue_free()
	if is_instance_valid(material):
		material.set_shader_parameter("sprite_tex",null)
	if is_instance_valid(painted):
		painted.material=null
		painted.texture=null
	if is_instance_valid(capture):
		capture.render_target_update_mode=SubViewport.UPDATE_DISABLED
		capture.queue_free()
	overlay=null
	capture=null
	painted=null
	material=null

func clear()->void:
	_release_capture()
	art=null
	phase=0.
	duration=0.
	remaining_delay=0.
	strength=0.
	_registration_px=0.
	_preserve_colors=false
