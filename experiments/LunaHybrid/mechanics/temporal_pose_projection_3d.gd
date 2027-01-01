extends RefCounted
## A copied visual tree, never a body, controller, cloned creature or registry
## entry. The current native mesh, skin and bone poses are retained. The
## source does not share mutable echo material state with the projection.
const EchoShader=preload("res://rendering/temporal_echo_3d.gdshader")
static func _nodes(root:Node)->Array[Node]:
 var stack:Array[Node]=[root];var result:Array[Node]=[]
 while not stack.is_empty():
  var n:Node=stack.pop_back();result.append(n)
  for c:Node in n.get_children():stack.append(c)
 return result
static func make(source:Node3D,parent:Node3D,echo:=true)->Node3D:
 var copy:Node3D=source.duplicate(0)
 copy.name="TemporalVisual";parent.add_child(copy)
 copy.set_meta(&"temporal_projection_only",true)
 copy.global_transform=source.global_transform
 var material:=ShaderMaterial.new();material.shader=EchoShader
 var materials:Array[ShaderMaterial]=[material]
 for n:Node in _nodes(copy):
  # The source subtree is visual; explicitly reject any incidental physics.
  if n is CollisionObject3D or n is CollisionShape3D or n is CollisionPolygon3D:
   n.queue_free();continue
  if not n is MeshInstance3D:continue
  n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  if not echo:continue
  var src:MeshInstance3D=source.get_node_or_null(copy.get_path_to(n)) as MeshInstance3D
  var old:Material=src.material_override if is_instance_valid(src) else null
  if old is ShaderMaterial and old.shader.resource_path=="res://cat/sdf_cat.gdshader":
   # The optional sculpted cat has a live vertex deformation in this exact
   # approved shader. Keep its native uniforms/vertex code, replace only
   # paint with F6's translucent silhouette in a separate material.
   var variant:=old.duplicate() as ShaderMaterial;variant.next_pass=null
   var sh:=Shader.new();var code:String=old.shader.code
   code=code.replace("render_mode unshaded, cull_back, fog_disabled;","render_mode unshaded, cull_back, fog_disabled, shadows_disabled, blend_mix, depth_draw_always;\nuniform vec4 echo_tint : source_color=vec4(.70,.87,1.,1.);")
   code=code.insert(code.rfind("}"),"\n ALBEDO=echo_tint.rgb; ALPHA=echo_tint.a;\n")
   sh.code=code;variant.shader=sh
   for row:Dictionary in old.shader.get_shader_uniform_list():
    var value:Variant=old.get_shader_parameter(row.name)
    if value!=null:variant.set_shader_parameter(row.name,value)
   n.material_override=variant;materials.append(variant)
  else:n.material_override=material
 copy.set_meta(&"temporal_materials",materials)
 sync(source,copy)
 return copy
static func tint(copy:Node3D,color:Color):
 for m:ShaderMaterial in copy.get_meta(&"temporal_materials",[]):m.set_shader_parameter("echo_tint",color)
static func sync(source:Node3D,copy:Node3D):
 for n:Node in _nodes(source):
  if n==source:continue
  var other:Node=copy.get_node_or_null(source.get_path_to(n))
  if not is_instance_valid(other):continue
  if n is Node3D and other is Node3D:other.transform=n.transform;other.visible=n.visible
  if n is Skeleton3D and other is Skeleton3D:
   for i in n.get_bone_count():
    other.set_bone_pose_position(i,n.get_bone_pose_position(i))
    other.set_bone_pose_rotation(i,n.get_bone_pose_rotation(i))
    other.set_bone_pose_scale(i,n.get_bone_pose_scale(i))
  if n is MeshInstance3D and other is MeshInstance3D:
   if n.mesh!=other.mesh:other.mesh=n.mesh
   var m:Material=other.material_override
   if m is ShaderMaterial and m.shader!=EchoShader and n.material_override is ShaderMaterial and n.material_override.shader.resource_path=="res://cat/sdf_cat.gdshader":
    var old:ShaderMaterial=n.material_override
    for row:Dictionary in old.shader.get_shader_uniform_list():
     var value:Variant=old.get_shader_parameter(row.name)
     if value!=null:m.set_shader_parameter(row.name,value)
