extends RefCounted

var verts := PackedVector3Array()
var colors := PackedColorArray()
var idx := PackedInt32Array()
var paint := ShaderMaterial.new()

func _init():
 paint.shader = preload("res://fox/paint.gdshader")
 var outline := ShaderMaterial.new()
 outline.shader = preload("res://fox/line.gdshader")
 outline.set_shader_parameter("outline_scale",.75)
 paint.next_pass = outline

func tail_joint_offsets()->Array[Vector3]:
 return [Vector3.ZERO,Vector3(.192,.406,-.703),Vector3(.058,.574,-.243)]

func tail_weights(v:Vector3)->Vector2:
 return Vector2(smoothstep(.22,.85,-v.z),smoothstep(.76,1.30,-v.z))

func finish(parent:Node3D,label:String,origin:=Vector3.ZERO,localize:=false,stroke:=true) -> MeshInstance3D:
 var obj := MeshInstance3D.new()
 obj.name=label
 var arrays=[]
 arrays.resize(Mesh.ARRAY_MAX)
 var normal:=PackedVector3Array()
 normal.resize(verts.size())
 for i in range(0,idx.size(),3):
  var a:=idx[i]; var b:=idx[i+1]; var c:=idx[i+2]
  var n:Vector3=(verts[c]-verts[a]).cross(verts[b]-verts[a])
  normal[a]+=n;normal[b]+=n;normal[c]+=n
 # Merge duplicate vertices for smooth seams, retaining original gradient colors.
 var groups:Dictionary={}
 for i in verts.size():
  var key:Vector3=verts[i].snapped(Vector3.ONE*.0001)
  groups[key]=groups.get(key,Vector3.ZERO)+normal[i]
 for i in verts.size():
  normal[i]=(groups[verts[i].snapped(Vector3.ONE*.0001)] as Vector3).normalized()
  if normal[i].length_squared()<.01:normal[i]=Vector3.UP
 var u:=PackedVector2Array()
 var fur:=Color("ffdba8")
 for i in verts.size():
  var c:=colors[i]
  var mask:float=1. if c.is_equal_approx(fur) else 0.
  if label=="Tail" and not c.is_equal_approx(Color("fff0dc")):mask=1.
  if c.a<.99:mask=1.
  colors[i].a=1.
  u.append(Vector2(1. if stroke else 0.,mask))
  if localize:verts[i]-=origin
 arrays[Mesh.ARRAY_VERTEX]=verts
 arrays[Mesh.ARRAY_NORMAL]=normal
 arrays[Mesh.ARRAY_COLOR]=colors
 arrays[Mesh.ARRAY_TEX_UV]=u
 arrays[Mesh.ARRAY_INDEX]=idx
 var rig:Skeleton3D
 if localize or label=="Tail":
  rig=Skeleton3D.new()
  rig.name="LegRig" if localize else "TailRig"
  for i in 3:
   rig.add_bone(["Hip","Knee","Ankle"][i] if localize else ["Root","Brush","Curl"][i])
   if i>0:rig.set_bone_parent(i,i-1)
   var joint:=Vector3(0.,-.20 if i==1 else (-.17 if i==2 else 0.),0.)
   if not localize:joint=tail_joint_offsets()[i]
   rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,joint))
   rig.set_bone_pose_position(i,joint)
  var bones:=PackedInt32Array()
  var weights:=PackedFloat32Array()
  for v in verts:
   var lower:=smoothstep(.12,.29,-v.y)
   var foot:=smoothstep(.28,.43,-v.y)
   if not localize:
    var tail_weight:=tail_weights(v)
    lower=tail_weight.x;foot=tail_weight.y
   bones.append_array(PackedInt32Array([0,1,2,0]))
   weights.append_array(PackedFloat32Array([1.-lower,maxf(0.,lower-foot),foot,0.]))
  arrays[Mesh.ARRAY_BONES]=bones
  arrays[Mesh.ARRAY_WEIGHTS]=weights
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 obj.mesh=mesh
 obj.material_override=paint
 parent.add_child(obj)
 obj.position=origin
 if rig!=null:
  obj.add_child(rig)
  obj.skin=rig.create_skin_from_rest_transforms()
  obj.skeleton=NodePath(rig.name)
 verts=PackedVector3Array()
 colors=PackedColorArray()
 idx=PackedInt32Array()
 return obj

func tri(a,b,c):
 idx.append(a)
 idx.append(b)
 idx.append(c)

func quad(a,b,c,d,col):
 var i = verts.size()
 for v in [a,b,c,d]:
  verts.append(v)
  colors.append(Color(col))
 tri(i,i+1,i+2)
 tri(i,i+2,i+3)

func box(pos, size, col, basis := Basis.IDENTITY):
 var v = []
 for i in 8:
  v.append(pos + basis * (Vector3(1 if i&1 else -1,1 if i&2 else -1,1 if i&4 else -1)*size*.5))
 for face in [[0,1,3,2],[4,5,7,6],[0,2,6,4],[1,3,7,5],[2,3,7,6],[0,1,5,4]]:
  quad(v[face[0]],v[face[1]],v[face[2]],v[face[3]],col)

func rings(pos, profile, col, n=14, basis=Basis.IDENTITY):
 var first = verts.size()
 var color = Color(col)
 for j in profile.size():
  var row=profile[j]
  for i in n:
   var a=TAU*i/n
   verts.append(pos+basis*Vector3(row.x*cos(a),row.y,row.z*sin(a)))
   colors.append(color)
   if j:
    var k=first+j*n+i
    var m=first+j*n+(i+1)%n
    tri(k-n,m,k)
    tri(k-n,m-n,m)

func ball(pos, size, col, n=14, basis=Basis.IDENTITY):
 var profile=[]
 var steps=maxi(4,n/2)
 for j in steps+1:
  var h=PI*(float(j)/steps-.5)
  profile.append(size*Vector3(cos(h),sin(h),cos(h)))
 rings(pos,profile,col,n,basis)

func rod(p,q,r,col,end=-1.0,n=10):
 var d=q-p
 var e=r if end<0 else end
 var up=d.normalized()
 var side=up.cross(Vector3.FORWARD if abs(up.z)<.95 else Vector3.UP).normalized()
 var h=d.length()
 rings(p,[Vector3.ZERO,Vector3(r,0,r),Vector3(e,h,e),Vector3(0,h,0)],col,n,Basis(side,up,side.cross(up)))

func star(pos,r,col):
 for i in 10:
  var a=TAU*i/10
  var b=TAU*(i+1)/10
  var u=pos+Vector3(sin(a),cos(a),0)*r*(.46 if i%2 else 1.0)
  var v=pos+Vector3(sin(b),cos(b),0)*r*(1.0 if i%2 else .46)
  quad(pos+Vector3(0,0,r*.17),u,v,pos-Vector3(0,0,r*.17),col)
