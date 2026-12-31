extends RefCounted
## Closed, shaded physical versions of original inventory donut/potion art.
const Tools=preload("res://tools3d/held_tools.gd")
const VialShader=preload("res://mechanics/consumable_vial_3d.gdshader")

static func donut()->Node3D:
 var root:=Node3D.new();root.name="Donut"
 Tools._ring(root,Vector3.ZERO,.125,.051,Basis.IDENTITY,"dda263",.0022)
 # Icing follows the upper toroid, drips irregularly down the intrinsic
 # outer surface. It is not a flattened decal or a solid disk over the hole.
 var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var indices:=PackedInt32Array()
 const N:=72
 const B:=24
 for i in N+1:
  var a:=TAU*float(i)/N
  var drip:=.05+.26*pow(.5+.5*cos(a*5.+.75),5.)
  for j in B+1:
   var phi:=lerpf(-drip,PI+.10,float(j)/B)
   var r:=.054
   var normal:=Vector3(cos(a)*cos(phi),sin(phi),sin(a)*cos(phi))
   vertices.append(Vector3(cos(a)*(.125+r*cos(phi)),r*sin(phi)+.001,sin(a)*(.125+r*cos(phi))))
   normals.append(normal)
 for i in N:
  for j in B:
   var k:=i*(B+1)+j
   indices.append_array([k,k+B+1,k+1,k+1,k+B+1,k+B+2])
 # Sew the lip into the pastry, with no floating pink strips.
 for j in [0,B]:
  for i in N:
   var k:int=i*(B+1)+j;var n:int=k+B+1
   var a:=vertices[k]-normals[k]*.006;var b:=vertices[n]-normals[n]*.006
   var at:=vertices.size();vertices.append_array([vertices[k],vertices[n],a,b]);normals.append_array([normals[k],normals[n],normals[k],normals[n]])
   indices.append_array([at,at+2,at+1,at+2,at+3,at+1] if j==0 else [at,at+1,at+2,at+2,at+1,at+3])
 var icing:=Tools._mesh_shell(vertices,normals,indices)
 Tools._add(root,icing,Vector3.ZERO,Basis.IDENTITY,"f27ca9",.0018)
 var colors:=["ffe47c","a77be3","ffdd74","ffe77c","b77ee0","fff0ac"]
 for i in 6:
  var a:=TAU*(float(i)+.13)/6.
  var p:=Vector3(cos(a)*.126,.056,sin(a)*.126)
  Tools._box(root,p,Vector3(.037,.013,.013),.006,colors[i],.001,Basis(Vector3.UP,a*1.6+.5))
 return root

static func vial(tint:=Color("#e83667"))->Node3D:
 var root:=Node3D.new();root.name="PotionVial"
 var shape:Array[Vector2]=[Vector2(.001,-.125),Vector2(.060,-.120),Vector2(.110,-.090),Vector2(.120,-.050),Vector2(.117,-.005),Vector2(.087,.043),Vector2(.046,.089),Vector2(.043,.124),Vector2(.047,.132),Vector2(.001,.133)]
 var glass:=Tools._add(root,Tools._lathe_profile(shape,.92),Vector3.ZERO,Basis.IDENTITY,"e9ccec",.0023)
 var m:ShaderMaterial=glass.material_override;m.shader=VialShader;m.set_shader_parameter("liquid_color",tint)
 Tools._ring(root,Vector3(0,.122,0),.044,.009,Basis.IDENTITY,"eac8e9",.0018)
 var cork:Array[Vector2]=[Vector2(.001,.128),Vector2(.043,.130),Vector2(.049,.170),Vector2(.043,.181),Vector2(.001,.182)]
 Tools._add(root,Tools._lathe_profile(cork),Vector3.ZERO,Basis.IDENTITY,"dba16b",.0017)
 return root
