extends Node2D
## Read-only, world-mounted original rune. It shares the optical aperture with
## the actual glass and never edits parameters or reveals the underlayer.
const Runes=preload("res://scripts/runtime2d/latin_runes_2d.gd")
const Mask=preload("res://assets/meadows_slice/fx/prism_rune_mask.gdshader")
const RiftWave=preload("res://assets/meadows_slice/fx/silhouette_glitch.gdshader")
const Pane=preload("res://assets/meadows_slice/fx/prism_lens_window.svg")
var encoded:=""
var glyph_scale:=.9
var age:=0.
var point:=Vector3.INF
var sight:=Vector3.INF
var surface:StaticBody3D
var parameter_id:=""
var rift_sprite:Sprite2D
var rift_active:=false
func setup(id:String,at:Vector3,accessible:Vector3,body:StaticBody3D,scale_value:float):
	parameter_id=id;encoded=Runes.encode(id);point=at;sight=accessible;surface=body;glyph_scale=scale_value
	var mask:=ShaderMaterial.new();mask.shader=Mask;mask.set_shader_parameter("pane_window",Pane);material=mask
	hide()
func _prepare_rift_art():
	# Exact F6 transparent rune capture and eight-cel silhouette wave.
	var size:=Vector2(ceilf(Runes.encoded_width(encoded,glyph_scale))+8.,ceilf(14.*glyph_scale)+8.)
	var capture:=SubViewport.new();capture.size=Vector2i(size*2.);capture.transparent_bg=true;capture.disable_3d=true;capture.world_2d=World2D.new();capture.render_target_update_mode=SubViewport.UPDATE_ONCE;add_child(capture)
	var glyphs:=Node2D.new();glyphs.scale=Vector2.ONE*2.;glyphs.position=Vector2(8.,8.);capture.add_child(glyphs)
	glyphs.draw.connect(func():Runes.draw_encoded(glyphs,encoded,Vector2.ZERO,Color.WHITE,glyph_scale))
	rift_sprite=Sprite2D.new();rift_sprite.centered=false;rift_sprite.position=Vector2(-Runes.encoded_width(encoded,glyph_scale)*.5-4.,-14.*glyph_scale-4.);rift_sprite.scale=Vector2.ONE*.5;rift_sprite.texture=capture.get_texture();rift_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var wave:=ShaderMaterial.new();wave.shader=RiftWave;wave.set_shader_parameter("sprite_tex",capture.get_texture());wave.set_shader_parameter("layout",float(absi(parameter_id.hash())%160)+1.);wave.set_shader_parameter("strength",.55);rift_sprite.material=wave;add_child(rift_sprite);rift_sprite.hide()
func present_rift(progress:float,screen:Vector2,ratio:float):
	if encoded.is_empty():return
	if not is_instance_valid(rift_sprite):_prepare_rift_art()
	position=screen;scale=Vector2.ONE*ratio
	if not rift_active:
		rift_active=true;age=0.;rift_sprite.show();queue_redraw()
	show();rift_sprite.material.set_shader_parameter("phase",(float(mini(7,floori(progress*8.)))+.5)/8.)
func present(shown:bool,dt:float,screen:Vector2,zoom:float,center:Vector2,lean:float,ratio:float):
	if rift_active:
		rift_active=false;rift_sprite.hide();queue_redraw()
	if not shown or encoded.is_empty():
		age=0.;hide();return
	position=screen;scale=Vector2.ONE*ratio
	material.set_shader_parameter("lens_zoom",zoom);material.set_shader_parameter("lens_center",center);material.set_shader_parameter("lens_tilt",lean)
	age+=dt;show();queue_redraw()
func _draw():
	if encoded.is_empty() or rift_active:return
	var alpha:=smoothstep(0.,.19,age)
	var wobble:=Vector2(sin(age*13.)*.36,cos(age*18.)*.28)
	var phase:=fposmod(age,1.71)
	var glitch:=smoothstep(.83,.87,phase)*(1.-smoothstep(.92,.99,phase))
	var start:=Vector2(-Runes.encoded_width(encoded,glyph_scale)*.5,-14.*glyph_scale)+wobble
	var glow:=alpha*(.12+.045*(.5+.5*sin(age*TAU/2.35)))
	for axis:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		Runes.draw_encoded(self,encoded,start+axis*.82,Color(1.,1.,1.,glow),glyph_scale)
	if glitch>0.:Runes.draw_encoded(self,encoded,start+Vector2(1.35,-.65),Color(1.,1.,1.,glitch*alpha*.20),glyph_scale)
	Runes.draw_encoded(self,encoded,start,Color(1.,1.,1.,alpha*(.94-glitch*.07)),glyph_scale)
