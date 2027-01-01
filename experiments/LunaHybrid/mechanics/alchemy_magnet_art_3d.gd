extends Node3D
## F6 paired lilac/cyan field arcs, built as volume around the actual body.
var rings:MeshInstance3D
func _ready():
 name="AlchemyMagneticArcs";rings=MeshInstance3D.new();var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for side in 2:
  var color:=Color("#e9a2e1") if side==0 else Color("#a6cbf6")
  for i in 16:
   var a:=side*PI+lerpf(.2,2.9,float(i)/16.);var b:=side*PI+lerpf(.2,2.9,float(i+1)/16.)
   var pa:=Vector3(cos(a),0.,sin(a));var pb:=Vector3(cos(b),0.,sin(b))
   for j in 6:
    var p:=TAU*float(j)/6.;var q:=TAU*float(j+1)/6.
    var a0:=pa+pa*cos(p)*.052+Vector3.UP*sin(p)*.052;var a1:=pa+pa*cos(q)*.052+Vector3.UP*sin(q)*.052
    var b0:=pb+pb*cos(p)*.052+Vector3.UP*sin(p)*.052;var b1:=pb+pb*cos(q)*.052+Vector3.UP*sin(q)*.052
    for v in [a0,b0,b1,a0,b1,a1]:st.set_color(color);st.add_vertex(v)
 st.generate_normals();rings.mesh=st.commit()
 var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.vertex_color_use_as_albedo=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 rings.material_override=mat;rings.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(rings)
func present(radius:float,height:float,phase:float):
 rings.position=Vector3.UP*height*.43;rings.scale=Vector3.ONE*(radius*1.50+.06);rings.rotation.y=phase*.6
