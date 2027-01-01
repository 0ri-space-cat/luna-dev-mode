extends Node
## Visible copy of the exact native cursor exists only during an intentional
## authorized hack. It replaces OS presentation temporarily, not input.
const ART=preload("res://assets/ui/cursor/prism.png")
const RGB=preload("res://rendering/hud_target_rgb_3d.gdshader")
const Profile=preload("res://rendering/pink_rain_profile_3d.gd")
const PAD:=12
var game:Node
var palette:Node
var overlay:TextureRect
var mat:ShaderMaterial
var previous_mode:=Input.MOUSE_MODE_VISIBLE
var owns_hidden:=false
var clock:=0.
var age:=-1.
var active_cel:=-1
func setup(g:Node,p:Node):game=g;palette=p
func active()->bool:return is_instance_valid(overlay)
func begin():
 if active():return
 var raw:=ART.get_image();raw.convert(Image.FORMAT_RGBA8)
 var padded:=Image.create(raw.get_width()+PAD*2,raw.get_height()+PAD*2,false,Image.FORMAT_RGBA8)
 padded.fill(Color.TRANSPARENT);padded.blit_rect(raw,Rect2i(Vector2i.ZERO,raw.get_size()),Vector2i(PAD,PAD))
 var tex:=ImageTexture.create_from_image(padded)
 overlay=TextureRect.new();overlay.name="AuthorizedPrismCursorRGB";overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
 overlay.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;overlay.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 overlay.texture=tex;overlay.size=Vector2(padded.get_size());overlay.z_index=24
 mat=ShaderMaterial.new();mat.shader=RGB;mat.set_shader_parameter("source_tex",tex);mat.set_shader_parameter("outline_width",2.5)
 overlay.material=mat;game.hud.add_child(overlay)
 previous_mode=Input.mouse_mode;owns_hidden=previous_mode==Input.MOUSE_MODE_VISIBLE
 if owns_hidden:Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
 clock=0.;age=-1.;active_cel=-1;step(0.)
func burst():
 if not active():begin()
 age=0.;active_cel=0;step(0.)
func step(dt:float):
 if not active():return
 overlay.position=game.mouse_pos-Vector2(PAD+4,PAD+4)
 clock+=dt;mat.set_shader_parameter("outline_color",Profile.editor_ink(clock))
 if age<0.:return
 age+=dt
 if age>=palette.BURST:
  age=-1.;active_cel=-1
  mat.set_shader_parameter("whole_shift_px",Vector2.ZERO);mat.set_shader_parameter("registration_px",Vector2.ZERO)
  mat.set_shader_parameter("ghost",0.);mat.set_shader_parameter("wash",0.)
  return
 var u:=clampf(age/palette.BURST,0.,1.);active_cel=mini(7,floori(u*8.))
 var variant:=clampi(palette.style_variant,0,2);var x:float=palette.SHIFTS[variant][active_cel]
 var reg:Array[Vector2]=[Vector2(-3.2,1.2),Vector2(-2.2,0.),Vector2(4.3,-1.),Vector2(-2.8,-1.),Vector2(2.2,0.),Vector2(-2.4,.4),Vector2(3.8,1.5),Vector2.ZERO]
 var ghost:=0. if active_cel==7 else .55 if active_cel in [1,4,5] else 1.
 var fade:=1.-smoothstep(.74,1.,u)
 mat.set_shader_parameter("registration_px",reg[active_cel]*palette.GHOST_WIDTHS[variant])
 mat.set_shader_parameter("whole_shift_px",Vector2(x,sin(float(active_cel)*4.1)*minf(1.3,absf(x)*.22)))
 mat.set_shader_parameter("ghost",ghost);mat.set_shader_parameter("fade",fade)
 mat.set_shader_parameter("wash",(.79 if active_cel in [0,6] else .93)*fade)
func stop():
 if is_instance_valid(overlay):overlay.hide();overlay.material=null;overlay.texture=null;overlay.queue_free()
 overlay=null;mat=null;age=-1.;active_cel=-1
 if owns_hidden and Input.mouse_mode==Input.MOUSE_MODE_HIDDEN:Input.mouse_mode=previous_mode
 owns_hidden=false
func _exit_tree():stop()
