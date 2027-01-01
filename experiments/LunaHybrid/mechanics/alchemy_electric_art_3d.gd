extends Node3D
## Short, angular 3D discharges and a compact real body charge cue.
## Reuses the elemental mesh's closed-tube geometry, not flat sprites.
const Element=preload("res://mechanics/element_art_3d.gd")
const GOLD=Color("#ffe783")
const PALE=Color("#b8c7e2")
const WHITE=Color("#fff9da")
var mesh:ImmediateMesh
var part:MeshInstance3D
var mat:StandardMaterial3D
var tubing:Node3D
var last_frame:=-1
var last_spent:=false
var last_radius:=0.
var last_height:=0.
func _ready():
 mesh=ImmediateMesh.new();part=MeshInstance3D.new();part.mesh=mesh
 mat=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mat.vertex_color_use_as_albedo=true;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 part.material_override=mat;part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(part)
 tubing=Element.new();add_child(tubing);tubing.solid=mesh
func _hash(n:float)->float:return fposmod(sin(n*12.9898+78.233)*43758.5453,1.)*2.-1.
func _line(points:PackedVector3Array,radius:float,color:Color):
 if points.size()<2:return
 var widths:=PackedVector2Array();var colors:=PackedColorArray()
 for i in points.size():
  widths.append(Vector2.ONE*radius*(.68+.32*sin(PI*float(i)/float(points.size()-1))))
  colors.append(color.lerp(WHITE,.28+.36*sin(PI*float(i)/float(points.size()-1))))
 tubing._tube(mesh,points,widths,colors,8)
func _begin():
 mesh.clear_surfaces();mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES);tubing.drawn_axis=Vector3.RIGHT;tubing.solid_vertices=0
func _finish():
 if tubing.solid_vertices>0:mesh.surface_end();part.show()
 else:mesh.clear_surfaces();part.hide()
func flash(segments:Array,splashes:Array,age:float,life:float):
 mat.albedo_color=Color(1.,1.,1.,clampf(1.-age/life,0.,1.))
 var frame:=floori(age*18.)
 if frame==last_frame:return
 last_frame=frame;_begin()
 for k in segments.size():
  var a:Vector3=segments[k][0];var b:Vector3=segments[k][1]
  var axis:=a.direction_to(b)
  if axis.is_zero_approx():continue
  var side:=axis.cross(Vector3.UP).normalized()
  if side.is_zero_approx():side=Vector3.RIGHT
  var up:=side.cross(axis).normalized();var points:=PackedVector3Array([a])
  for j in range(1,6):
   var u:=float(j)/6.
   var kink:=side*_hash(float(j*27+k*93+frame*17))+up*_hash(float(j*31+k*49+frame*23))
   points.append(a.lerp(b,u)+kink*minf(.072,a.distance_to(b)*.14)*sin(PI*u))
  points.append(b);_line(points,.022,GOLD)
 for k in splashes.size():
  var center:Vector3=splashes[k]
  for i in 3:
   var theta:=TAU*float(i)/3.+frame*.31+float(k)*.2
   var across:=Vector3(cos(theta),0.,sin(theta))
   var pts:=PackedVector3Array([center+across*.065,center+across*.13+Vector3.UP*.075,center+across*.20+Vector3.UP*.035])
   _line(pts,.012,GOLD)
 _finish()
func charge(radius:float,height:float,spent:bool,age:float):
 var frame:=floori(age*15.)
 if frame==last_frame and spent==last_spent and absf(radius-last_radius)<.005 and absf(height-last_height)<.005:return
 last_frame=frame;last_spent=spent;last_radius=radius;last_height=height
 mat.albedo_color=Color(1.,1.,1.,.90);_begin()
 # Two short branching arcs curve around the actual body's side in
 # depth and redraw abruptly, rather than animated tendrils.
 for i in 2:
  var rotation:=PI*float(i)+1.15
  var points:=PackedVector3Array()
  for j in 6:
   var t:=float(j)/5.;var angle:=rotation+lerpf(-.85,.85,t)
   var rr:=radius*(1.16+.095*_hash(float(frame*37+i*29+j*71)))
   points.append(Vector3(cos(angle)*rr,height*(.44+.115*_hash(float(frame*31+i*81+j*53))),sin(angle)*rr))
  _line(points,clampf(radius*.045,.008,.019),PALE if spent else GOLD)
 _finish()
