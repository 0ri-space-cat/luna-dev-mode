extends Node
## Short transparent capture of exactly the real HUD target's draw routines.
## The source's hit rect, input, and underlying state never move.
const HUD_RGB=preload("res://rendering/hud_target_rgb_3d.gdshader")
const PAD:=32.
var hud:Control
var capture:SubViewport
var painter:Node2D
var overlay:TextureRect
var mat:ShaderMaterial
var id:=""
var bounds:=Rect2()
var age:=-1.
var warm:=0
var active_cel:=-1
var keep_outline:=false
var outline_clock:=0.
var palette:Node
var child_copies:Array[Dictionary]=[]
func setup(h:Control,profile:Node):
 hud=h;palette=profile
func begin(target:String)->bool:
 stop()
 if not is_instance_valid(hud) or not hud.supports_hack_art(target):return false
 var r:Rect2=hud.hack_contact_rect(target)
 if not r.has_area():return false
 id=target;keep_outline=target in ["BACKPACK","INVENTORY_PANEL"];outline_clock=0.;bounds=Rect2(r.position.floor()-Vector2.ONE*PAD,r.size.ceil()+Vector2.ONE*PAD*2.)
 capture=SubViewport.new();capture.name="ActualHudTargetCapture";capture.transparent_bg=true;capture.disable_3d=true;capture.world_2d=World2D.new()
 capture.size=Vector2i(bounds.size);capture.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS;capture.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 add_child(capture)
 painter=Node2D.new();capture.add_child(painter);painter.position=-bounds.position
 painter.draw.connect(_draw_target)
 for source:TextureRect in hud.hack_art_children(id):
  var copy:=TextureRect.new();copy.mouse_filter=Control.MOUSE_FILTER_IGNORE;copy.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  copy.texture_filter=source.texture_filter;copy.material=source.material;copy.self_modulate=source.self_modulate
  painter.add_child(copy);child_copies.append({"source":source,"copy":copy})
 _sync_children()
 overlay=TextureRect.new();overlay.name="ActualHudTargetRGB";overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE;overlay.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 overlay.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;overlay.texture=capture.get_texture();overlay.position=bounds.position;overlay.size=bounds.size
 mat=ShaderMaterial.new();mat.shader=HUD_RGB;mat.set_shader_parameter("source_tex",capture.get_texture());mat.set_shader_parameter("outline_width",3.0);overlay.material=mat;overlay.z_index=1
 hud.add_child(overlay);overlay.hide()
 age=0.;warm=2;painter.queue_redraw()
 return true
func _sync_children():
 for row:Dictionary in child_copies:
  var source:TextureRect=row.source
  var copy:TextureRect=row.copy
  if not is_instance_valid(source) or not is_instance_valid(copy):continue
  copy.texture=source.texture;copy.position=source.get_global_rect().position;copy.size=source.size
func _draw_target():
 if is_instance_valid(hud) and is_instance_valid(painter):hud.paint_hack_target(painter,id)
func active()->bool:return not id.is_empty() and age>=0.
func outline_active()->bool:return not id.is_empty() and keep_outline and age<0. and is_instance_valid(overlay) and overlay.visible
func step(dt:float):
 if id.is_empty():return
 if not is_instance_valid(hud) or not hud.supports_hack_art(id) or not hud.hack_contact_rect(id).has_area():stop();return
 var r:Rect2=hud.hack_contact_rect(id)
 # A layout or resize is a new presentation, not a stale capture.
 if r.position.distance_to(bounds.position+Vector2.ONE*PAD)>3. or (r.size-bounds.size+Vector2.ONE*PAD*2.).length()>3.:
  var old_id:=id
  var preserve:=keep_outline
  stop()
  if preserve:begin(old_id)
  return
 _sync_children();painter.queue_redraw()
 outline_clock+=dt
 if outline_active():
  mat.set_shader_parameter("outline_color",preload("res://rendering/pink_rain_profile_3d.gd").editor_ink(outline_clock))
  return
 if warm>0:
  warm-=1
  if warm>0:return
  hud.set_hack_art_suppressed(id);overlay.show()
 else:age+=dt
 if age>=palette.BURST:
  if keep_outline:
   hud.set_hack_art_suppressed("")
   age=-1.;active_cel=-1
   mat.set_shader_parameter("outline_only",true)
   mat.set_shader_parameter("whole_shift_px",Vector2.ZERO)
   mat.set_shader_parameter("registration_px",Vector2.ZERO)
   mat.set_shader_parameter("ghost",0.);mat.set_shader_parameter("wash",0.)
   mat.set_shader_parameter("outline_color",preload("res://rendering/pink_rain_profile_3d.gd").editor_ink(outline_clock))
   overlay.show()
  else:stop()
  return
 var u:=clampf(age/palette.BURST,0.,1.)
 active_cel=mini(7,floori(u*8.))
 var variant:=clampi(palette.style_variant,0,2)
 var x:float=palette.SHIFTS[variant][active_cel]
 var y:float=sin(float(active_cel)*4.1)*minf(1.3,absf(x)*.22) if active_cel!=7 else 0.
 var reg:Array[Vector2]=[Vector2(-3.2,1.2),Vector2(-2.2,0.),Vector2(4.3,-1.),Vector2(-2.8,-1.),Vector2(2.2,0.),Vector2(-2.4,.4),Vector2(3.8,1.5),Vector2.ZERO]
 var ghost:=0. if active_cel==7 else .55 if active_cel in [1,4,5] else 1.
 var fade:=1.-smoothstep(.74,1.,u)
 mat.set_shader_parameter("registration_px",reg[active_cel]*palette.GHOST_WIDTHS[variant])
 mat.set_shader_parameter("whole_shift_px",Vector2(x,y))
 mat.set_shader_parameter("ghost",ghost)
 mat.set_shader_parameter("fade",fade)
 mat.set_shader_parameter("wash",(.79 if active_cel in [0,6] else .93)*fade)
 mat.set_shader_parameter("outline_color",preload("res://rendering/pink_rain_profile_3d.gd").editor_ink(age))
func stop():
 if is_instance_valid(hud):hud.set_hack_art_suppressed("")
 if is_instance_valid(overlay):
  overlay.hide();overlay.material=null;overlay.texture=null;overlay.queue_free()
 if is_instance_valid(capture):capture.queue_free()
 child_copies.clear();overlay=null;capture=null;painter=null;mat=null;id="";age=-1.;warm=0;active_cel=-1;keep_outline=false;outline_clock=0.
func _exit_tree():stop()
