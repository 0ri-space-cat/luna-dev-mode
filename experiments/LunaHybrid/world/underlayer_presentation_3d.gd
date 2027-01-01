extends RefCounted
## Painted environment is the artistic layer; true code glyphs sit on
## actual physical meshes. Development guide is separate, never another world.
const CODE=preload("res://world/underlayer_code_3d.gdshader")
static func make_code_views(stage:Node3D,bodies:Array[StaticBody3D])->Array[MeshInstance3D]:
 var output:Array[MeshInstance3D]=[]
 var material:=ShaderMaterial.new();material.shader=CODE
 for body in bodies:
  var coll:=body.get_child(0) as CollisionShape3D
  if coll==null or not coll.shape is ConcavePolygonShape3D:continue
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for v:Vector3 in coll.shape.get_faces():st.add_vertex(v)
  st.generate_normals()
  var mesh:=MeshInstance3D.new();mesh.name=body.name+"CodeRainSurface";mesh.mesh=st.commit();mesh.material_override=material
  mesh.transform=body.transform*coll.transform;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;mesh.set_meta("source_body_rid",body.get_rid());stage.add_child(mesh);mesh.hide();output.append(mesh)
 return output
static func set_visible(views:Array[MeshInstance3D],enabled:bool):
 for view in views:view.visible=enabled
static func make_plate(stage:Node3D,texture:Texture2D,rect:Rect2,depth:float)->MeshInstance3D:
 var pts:=PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
 var verts:=PackedVector3Array();var uv:=PackedVector2Array()
 for p:Vector2 in pts:verts.append(stage.billboard_point(p,depth));uv.append((p-rect.position)/rect.size)
 var a:Array=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=verts;a[Mesh.ARRAY_TEX_UV]=uv;a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
 var geom:=ArrayMesh.new();geom.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
 var mat:=ShaderMaterial.new();mat.shader=preload("res://world/underlayer_painted_3d.gdshader");mat.set_shader_parameter("plate",texture);mat.set_shader_parameter("screen_rect",Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y));mat.set_shader_parameter("canvas",stage.VIEW)
 var m:=MeshInstance3D.new();m.name="PaintedUnderlayer";m.mesh=geom;m.material_override=mat;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;stage.add_child(m);m.hide();return m
