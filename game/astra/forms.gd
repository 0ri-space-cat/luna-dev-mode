extends RefCounted

var verts := PackedVector3Array()
var colors := PackedColorArray()
var idx := PackedInt32Array()
var neutral := StandardMaterial3D.new()

func _init():
 neutral.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
 neutral.vertex_color_use_as_albedo = true
 neutral.vertex_color_is_srgb = true
 neutral.cull_mode = BaseMaterial3D.CULL_DISABLED

func finish(parent: Node3D, label: String, origin := Vector3.ZERO) -> MeshInstance3D:
 var arrays = []
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX] = verts
 arrays[Mesh.ARRAY_COLOR] = colors
 arrays[Mesh.ARRAY_INDEX] = idx
 var obj := MeshInstance3D.new()
 obj.name = label
 obj.mesh = ArrayMesh.new()
 obj.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
 obj.material_override = neutral
 parent.add_child(obj)
 obj.position = origin
 verts = PackedVector3Array()
 colors = PackedColorArray()
 idx = PackedInt32Array()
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
    tri(k-n,k,m)
    tri(k-n,m,m-n)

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

func luna(parent):
 var result={}
 for line in FileAccess.get_file_as_string("res://astra/luna.meshdata").split("\n",false):
  var fields=line.split(" ")
  var buf=Marshalls.base64_to_raw(fields[2]).decompress(int(fields[1]),FileAccess.COMPRESSION_DEFLATE)
  var i=0
  while i<buf.size():
   var color=Color8(buf[i],buf[i+1],buf[i+2])
   var nv=buf.decode_u16(i+3)
   var ni=buf.decode_u16(i+5)
   i+=7
   var start=verts.size()
   for k in nv:
    verts.append(Vector3(buf.decode_s16(i),buf.decode_s16(i+2),buf.decode_s16(i+4))/7200.0)
    colors.append(color)
    i+=6
   for k in ni:
    idx.append(start+buf.decode_u16(i))
    i+=2
  result[fields[0]]=finish(parent,fields[0])
 return result
