extends RefCounted
## Scoped world-only material toggle. No global shader state leaking into the HUD,
## portrait renderer or another session. New actors and replaced models are picked
## up by the scene owner. Existing material and all rig/effect uniforms survive.
const ACTOR_SHADERS=["res://luna/cel.gdshader","res://luna/line.gdshader","res://fox/paint.gdshader","res://fox/line.gdshader","res://cat/sdf_cat.gdshader","res://cat/sdf_cat_line.gdshader","res://world/maple_organic.gdshader","res://world/maple_organic_ink.gdshader"]
static func apply(root:Node,enabled:bool):
 if not is_instance_valid(root):return
 var materials:Dictionary={}
 _collect(root,materials)
 for mat:ShaderMaterial in materials.values():
  if mat.get_shader_parameter("underlayer_enabled")!=enabled:mat.set_shader_parameter("underlayer_enabled",enabled)
static func _add(mat:Material,output:Dictionary):
 while is_instance_valid(mat):
  if mat is ShaderMaterial and is_instance_valid(mat.shader) and mat.shader.resource_path in ACTOR_SHADERS:output[mat.get_instance_id()]=mat
  mat=mat.next_pass
static func _collect(root:Node,output:Dictionary):
 if root is MeshInstance3D:
  _add(root.material_override,output)
  if root.mesh!=null:
   for i in root.mesh.get_surface_count():_add(root.get_active_material(i),output)
 for n in root.get_children():_collect(n,output)
