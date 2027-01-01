extends Node3D
## F6 thick pink liquid, projected onto real ground, with a small rounded meniscus.
const PINK:=Color("#ef63b1")
const LIFE:=8.5
var mesh_node:MeshInstance3D
var mesh:ImmediateMesh
var material:StandardMaterial3D
var drops:Array[MeshInstance3D]=[]
var prior_grow:float=-1.
var prior_fade:float=-1.
func _ready():
 mesh_node=MeshInstance3D.new();mesh_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(mesh_node)
 mesh=ImmediateMesh.new();mesh_node.mesh=mesh
 material=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.vertex_color_use_as_albedo=true;material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;material.cull_mode=BaseMaterial3D.CULL_DISABLED
 for i in 7:
  var n:=MeshInstance3D.new();var ball:=SphereMesh.new();ball.radius=.035;ball.height=.07;ball.radial_segments=12;ball.rings=6;n.mesh=ball
  var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.albedo_color=PINK.lightened(.18);n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(n);drops.append(n)
func _v(p:Vector2,y:float,color:Color):
 mesh.surface_set_color(color);mesh.surface_add_vertex(Vector3(p.x,y,p.y))
func _triangle(x:Vector2,y:Vector2,z:Vector2,hx:float,hy:float,hz:float,cx:Color,cy:Color,cz:Color):
 _v(x,hx,cx);_v(y,hy,cy);_v(z,hz,cz)
func _paint(c:Color,alpha:float)->Color:return Color(c.r,c.g,c.b,alpha)
func show_pool(p:Vector3,poly:PackedVector2Array,remaining:float):
 global_position=p
 var age:=LIFE-remaining;var grow:=maxf(.10,smoothstep(0.,.25,age));var fade:=smoothstep(0.,.90,remaining)
 mesh_node.show()
 if not is_equal_approx(grow,prior_grow) or not is_equal_approx(fade,prior_fade):
  prior_grow=grow;prior_fade=fade
  _draw_pool(poly,grow,fade)
 _splash(age)
func _draw_pool(poly:PackedVector2Array,grow:float,fade:float):
 mesh.clear_surfaces();mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)
 var center:=_paint(PINK.lightened(.20),.61*fade);var liquid:=_paint(PINK,.73*fade);var edge:=_paint(PINK.darkened(.23),.70*fade)
 for i in poly.size():
  var x:=poly[i]*grow;var y:=poly[(i+1)%poly.size()]*grow
  _triangle(Vector2.ZERO,x*.88,y*.88,.013,.012,.012,center,liquid,liquid)
  _triangle(x*.88,x,y,.012,.004,.004,liquid,edge,edge)
  _triangle(x*.88,y,y*.88,.012,.004,.012,liquid,edge,liquid)
 for i in range(31,45):
  var x:=poly[i]*grow;var y:=poly[i+1]*grow;var light:=_paint(Color("#ffe7f1"),.65*fade)
  _triangle(x*.84,x*.91,y*.90,.014,.014,.014,light,light,light)
  _triangle(x*.84,y*.90,y*.84,.014,.014,.014,light,light,light)
 mesh.surface_end()
func _splash(age:float):
 for i in drops.size():
  var n:=drops[i];n.visible=age<.52 and age>=0.
  if n.visible:
   var theta:=TAU*float(i)/7.;var phase:=age/.52;var dir:=Vector2(cos(theta),sin(theta));n.position=Vector3(dir.x*.4*phase,.03+.18*sin(PI*phase),dir.y*.4*phase)
   n.scale=Vector3.ONE*(.65+.35*sin(float(i)*2.));n.material_override.albedo_color=_paint(PINK.lightened(.25),(1.-phase)*.95)
func show_falling(p:Vector3,age:float):
 global_position=p;mesh_node.hide()
 for i in drops.size():
  var n:=drops[i];n.visible=i<5
  n.position=Vector3(sin(float(i)*4.+age*4.)*.035,float(i)*.055,cos(float(i)*3.)*.025)
  n.scale=Vector3(.58,1.3,.58);n.material_override.albedo_color=_paint(PINK,.85)
