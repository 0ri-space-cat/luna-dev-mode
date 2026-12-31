extends Node2D
## Read-only, world-mounted original rune. It shares the optical aperture with
## the actual glass and never edits parameters or reveals the underlayer.
const Runes=preload("res://scripts/runtime2d/latin_runes_2d.gd")
const Mask=preload("res://assets/meadows_slice/fx/prism_rune_mask.gdshader")
const Pane=preload("res://assets/meadows_slice/fx/prism_lens_window.svg")
var encoded:=""
var glyph_scale:=.9
var age:=0.
var point:=Vector3.INF
var sight:=Vector3.INF
var surface:StaticBody3D
var parameter_id:=""
func setup(id:String,at:Vector3,accessible:Vector3,body:StaticBody3D,scale_value:float):
	parameter_id=id;encoded=Runes.encode(id);point=at;sight=accessible;surface=body;glyph_scale=scale_value
	var mask:=ShaderMaterial.new();mask.shader=Mask;mask.set_shader_parameter("pane_window",Pane);material=mask
	hide()
func present(shown:bool,dt:float,screen:Vector2,zoom:float,center:Vector2,lean:float,ratio:float):
	if not shown or encoded.is_empty():
		age=0.;hide();return
	position=screen;scale=Vector2.ONE*ratio
	material.set_shader_parameter("lens_zoom",zoom);material.set_shader_parameter("lens_center",center);material.set_shader_parameter("lens_tilt",lean)
	age+=dt;show();queue_redraw()
func _draw():
	if encoded.is_empty():return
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
