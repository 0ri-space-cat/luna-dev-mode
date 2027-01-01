extends RefCounted
## Independent material-only experiment. Apply to one actual actor's visual
## tree; every authored material/mesh, colour, mask and rig stays in place.
const PATHS:=["res://luna/line.gdshader","res://fox/line.gdshader","res://cat/sdf_cat_line.gdshader"]
static func outline_materials(actor:Node)->Array[ShaderMaterial]:
 var found:Array[ShaderMaterial]=[]
 var seen:Dictionary={}
 _visit(actor,found,seen)
 return found
static func _visit(node:Node,found:Array[ShaderMaterial],seen:Dictionary):
 if node is MeshInstance3D:
  var mat:Material=node.material_override
  var depth:=0
  while is_instance_valid(mat) and depth<16:
   if mat is ShaderMaterial and mat.shader.resource_path in PATHS and not seen.has(mat):
    seen[mat]=true;found.append(mat)
   mat=mat.next_pass;depth+=1
 for child in node.get_children():_visit(child,found,seen)
static func set_scale(actor:Node,scale:float)->int:
 var mats:=outline_materials(actor)
 var factor:=clampf(scale,.5,1.)
 for mat in mats:mat.set_shader_parameter("outline_scale",factor)
 return mats.size()
static func get_scale(actor:Node)->float:
 var mats:=outline_materials(actor)
 if mats.is_empty():return -1.
 var scale:=float(mats[0].get_shader_parameter("outline_scale"))
 for mat in mats:
  if not is_equal_approx(float(mat.get_shader_parameter("outline_scale")),scale):return -1.
 return scale
