extends RefCounted
## Ground contact sampled from the actual original meshes, including fox
## skeletal paws/tail. No per-pose arbitrary art-height normalization.
static var templates:Dictionary={}
var samples:Array[Dictionary]=[]
func setup(root:Node3D,key:String):
 if templates.has(key):
  for row:Dictionary in templates[key]:
   var mesh:Node=root.get_node_or_null(row.path)
   if not is_instance_valid(mesh):continue
   var rig:Node=mesh.get_node_or_null(mesh.skeleton) if row.skinned else null
   samples.append({"mesh":mesh,"rig":rig,"points":row.points,"skinned":row.skinned})
  return
 var rows:Array[Dictionary]=[]
 var meshes:=root.find_children("*","MeshInstance3D",true,false)
 for mesh:MeshInstance3D in meshes:
  if mesh.mesh==null:continue
  var rig:Skeleton3D=mesh.get_node_or_null(mesh.skeleton) if mesh.skin!=null else null
  var skinned:=is_instance_valid(rig)
  var points:Array=[]
  for i in mesh.mesh.get_surface_count():
   var a:Array=mesh.mesh.surface_get_arrays(i)
   var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   if verts.is_empty():continue
   var indices:Dictionary={}
   for j in range(0,verts.size(),maxi(1,ceili(float(verts.size())/96.))):indices[j]=true
   for axis:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]:
    var extreme:=-INF;var best:=0
    for j in verts.size():
     var score:=verts[j].dot(axis)
     if score>extreme:extreme=score;best=j
    indices[best]=true
   if not skinned:
    for j:int in indices:points.append(verts[j])
   else:
    var bones:PackedInt32Array=a[Mesh.ARRAY_BONES];var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
    var stride:=int(bones.size()/verts.size())
    if stride<=0:continue
    for j:int in indices:
     var row:Array[Dictionary]=[]
     for k in stride:
      var v:=j*stride+k
      if weights[v]<=.0001:continue
      var bind:int=bones[v]
      if bind<0 or bind>=mesh.skin.get_bind_count():continue
      var bone:int=mesh.skin.get_bind_bone(bind)
      if bone<0:bone=rig.find_bone(mesh.skin.get_bind_name(bind))
      if bone>=0:row.append({"bone":bone,"point":mesh.skin.get_bind_pose(bind)*verts[j],"weight":weights[v]})
     if not row.is_empty():points.append(row)
  if not points.is_empty():
   rows.append({"path":root.get_path_to(mesh),"points":points,"skinned":skinned})
   samples.append({"mesh":mesh,"rig":rig,"points":points,"skinned":skinned})
 templates[key]=rows
func minimum_y()->float:
 var result:=INF
 for row:Dictionary in samples:
  var mesh:MeshInstance3D=row.mesh
  if not is_instance_valid(mesh) or not mesh.is_visible_in_tree():continue
  if not row.skinned:
   var transform:=mesh.global_transform
   for v:Vector3 in row.points:result=minf(result,(transform*v).y)
  else:
   var rig:Skeleton3D=row.rig
   if not is_instance_valid(rig):continue
   rig.force_update_all_bone_transforms()
   var transforms:Array[Transform3D]=[]
   for bone in rig.get_bone_count():transforms.append(rig.get_bone_global_pose(bone))
   var root:=rig.global_transform
   for sample:Array in row.points:
    var at:=Vector3.ZERO
    for part in sample:at+=(transforms[part.bone]*Vector3(part.point))*float(part.weight)
    result=minf(result,(root*at).y)
 return result
