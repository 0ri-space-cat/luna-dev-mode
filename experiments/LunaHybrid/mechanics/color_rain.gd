extends Node
## Exact 2D PinkRain recolor timing and authored polygons on the live 3D
## projection. The original model is not replaced by a sprite. An isolated
## visual ink pass fills the real posed surfaces and original dark ink,
## then reveals the newly committed real pigment only under full coverage.
const Profile=preload("res://rendering/pink_rain_profile_3d.gd")
const INKS=Profile.INKS
const RAIN=Profile.RAIN
const SLOPES=Profile.SLOPES
const OWNER:=&"luna_rain_owner"
const MATERIALS:=["res://fox/paint.gdshader","res://fox/line.gdshader","res://cat/sdf_cat.gdshader","res://cat/sdf_cat_line.gdshader"]
class Strips extends Control:
 var bounds:=Rect2()
 var elapsed:=0.
 func _draw():
  if not bounds.has_area() or elapsed>=Profile.RECOLOR_FULL_INK:return
  var w:=bounds.size.x;var ground:=bounds.end.y
  for i:int in Profile.RAIN.size():
   var entry:Vector4=Profile.RAIN[i]
   var age:=elapsed-entry.y
   var p:=age/entry.z
   if p<=0.:continue
   var fade:=1.-smoothstep(0.,Profile.RECOLOR_SETTLE,age-entry.z)
   if fade<=0.:continue
   p=minf(p,1.)
   var tint:Color=Profile.INKS[i%Profile.INKS.size()];tint.a*=fade
   var x:=bounds.position.x+entry.x*w
   # At F6 sprite-art widths the w*1.9 term is authoritative; scale
   # its actual on-screen extent to the true posed 3D silhouette width.
   var y:=ground-w*1.9*(1.-pow(p,1.43))
   var tail:=w*(.37+.042*(i%3))*(1.-.88*smoothstep(.78,1.,p))
   var half:=entry.w*w*.5
   var cut:float=Profile.SLOPES[i]*half
   draw_colored_polygon(PackedVector2Array([Vector2(x-half,y-tail-cut),Vector2(x+half,y-tail+cut),Vector2(x+half,y+cut),Vector2(x-half,y-cut)]),tint)
var target:Node3D
var new_color:Color
var new_hue:float
var t:=0.
var committed:=false
var finished:=false
var strips:Strips
var rows:Array[ShaderMaterial]=[]
var bounds:=Rect2()
var ink_rows:=Vector2(1.1,1.1)
var ink_color:=INKS[0]
func _init(body:Node3D,tint:Color,hue:float):
 target=body;new_color=tint;new_hue=hue
func _ready():
 if not is_instance_valid(target):queue_free();return
 if is_instance_valid(target.rain_fx) and target.rain_fx!=self:target.rain_fx.finish()
 target.rain_fx=self;target.color_progress=0.
 var layer:=CanvasLayer.new();layer.layer=2;add_child(layer)
 strips=Strips.new();strips.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.add_child(strips);strips.size=get_viewport().get_visible_rect().size
 _present()
func _sync_materials():
 var seen:Dictionary={}
 for mesh:MeshInstance3D in target.model.find_children("*","MeshInstance3D",true,false):
  var source:Array[Material]=[]
  if mesh.material_override!=null:source.append(mesh.material_override)
  elif mesh.mesh!=null:
   for i in mesh.mesh.get_surface_count():source.append(mesh.get_active_material(i))
  for mat:Material in source:
   var m:=mat
   while is_instance_valid(m):
    if m is ShaderMaterial and is_instance_valid(m.shader) and m.shader.resource_path in MATERIALS and not seen.has(m.get_instance_id()):
     seen[m.get_instance_id()]=true
     if m not in rows:rows.append(m);m.set_meta(OWNER,get_instance_id())
    m=m.next_pass
 for m:ShaderMaterial in rows.duplicate():
  if not is_instance_valid(m):rows.erase(m)
  elif not seen.has(m.get_instance_id()):
   _clear_material(m);rows.erase(m)
func _clear_material(m:ShaderMaterial):
 if is_instance_valid(m) and m.get_meta(OWNER,0)==get_instance_id():
  m.set_shader_parameter("rain_inking",false);m.remove_meta(OWNER)
func _present():
 if not is_instance_valid(target):return
 var camera:Camera3D=get_parent().world.camera
 bounds=Profile.projected_bounds(target.model,camera)
 _sync_materials()
 if not bounds.has_area():return
 var h:float=get_viewport().get_visible_rect().size.y
 var first:=bounds.position.y/h;var last:=bounds.end.y/h;var height:=maxf(.0001,last-first)
 var time:=Profile.ink_time(t);var progress:=clampf((time-Profile.START_PRINT)/(Profile.PAINT_AT-Profile.START_PRINT),0.,1.)
 var top:=lerpf(last+.04*height,first-.04*height,progress)
 var bottom:=1.0
 if time>=Profile.REVEAL_AT:bottom=lerpf(last+.04*height,first-.04*height,clampf((time-Profile.REVEAL_AT)/(Profile.LENGTH-Profile.REVEAL_AT),0.,1.))
 ink_rows=Vector2(top,bottom);ink_color=Profile.print_color(time)
 var active:=t>=Profile.RECOLOR_FIRST_IMPACT and time<Profile.LENGTH
 for m:ShaderMaterial in rows:
  if not is_instance_valid(m) or m.get_meta(OWNER,0)!=get_instance_id():continue
  m.set_shader_parameter("rain_inking",active);m.set_shader_parameter("rain_rows",ink_rows);m.set_shader_parameter("rain_ink",ink_color);m.set_shader_parameter("rain_edge",.003*height)
 strips.bounds=bounds;strips.elapsed=t;strips.queue_redraw()
func _commit():
 if committed or not is_instance_valid(target):return
 committed=true
 target.paint_color=new_color;target.color_from=new_color;target.remote_hue=new_hue
 target.model.set_fur_color(new_color,1. if new_hue>=0. else 0.)
func _process(dt:float):
 if finished:return
 if not is_instance_valid(target) or target.is_queued_for_deletion():finish(false);return
 if target.stored or target.rain_fx!=self:finish(target.rain_fx==self);return
 t+=maxf(0.,dt)
 target.color_progress=clampf(t/Profile.RECOLOR_LENGTH,0.,.9999)
 _present()
 if t>=Profile.RECOLOR_FULL_INK:_commit()
 if t>=Profile.RECOLOR_LENGTH:finish()
func finish(apply:=true):
 if finished:return
 finished=true
 if apply:_commit()
 for m:ShaderMaterial in rows:_clear_material(m)
 rows.clear()
 if is_instance_valid(target) and target.rain_fx==self:
  target.rain_fx=null;target.color_progress=1.
 if is_instance_valid(strips):strips.hide()
 queue_free()
func _exit_tree():
 for m:ShaderMaterial in rows:_clear_material(m)
 if is_instance_valid(target) and target.rain_fx==self:
  target.rain_fx=null;target.color_progress=1.
