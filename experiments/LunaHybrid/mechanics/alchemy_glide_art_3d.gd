extends Node3D
## F6 pale air crescent, a true short 3D tube below the model.
var arc:MeshInstance3D
func _ready():
 name="AlchemyGlideAir";arc=MeshInstance3D.new();var mesh:=ArrayMesh.new();var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var points:=PackedVector3Array()
 for i in 17:
  var theta:=lerpf(.42,2.72,float(i)/16.)
  points.append(Vector3(cos(theta),0.,sin(theta)))
 for i in range(points.size()-1):
  var a:=points[i];var b:=points[i+1]
  var ta:=a.normalized();var tb:=b.normalized()
  for j in 6:
   var p:=TAU*float(j)/6.;var q:=TAU*float(j+1)/6.
   var a0:=a+ta*cos(p)*.045+Vector3.UP*sin(p)*.045
   var a1:=a+ta*cos(q)*.045+Vector3.UP*sin(q)*.045
   var b0:=b+tb*cos(p)*.045+Vector3.UP*sin(p)*.045
   var b1:=b+tb*cos(q)*.045+Vector3.UP*sin(q)*.045
   for v in [a0,b0,b1,a0,b1,a1]:st.add_vertex(v)
 st.generate_normals();mesh=st.commit();arc.mesh=mesh
 var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("#bde4f5");mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 arc.material_override=mat;arc.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(arc)
func present(radius:float,height:float,airborne:bool,heading:float):
 visible=airborne
 var r:=radius*1.35+.095;arc.scale=Vector3.ONE*r;arc.position=Vector3.UP*minf(height*.13,.09);arc.rotation.y=heading
