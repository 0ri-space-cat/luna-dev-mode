extends SceneTree
## After sculpt_maple_relief.py and an editor import, bake the closed OBJ
## as a compact native resource suitable for the final prototype.
func _initialize():
 var source:=load("res://art/meadow-maple-relief.obj") as ArrayMesh
 assert(source!=null)
 var compact:=ArrayMesh.new()
 for i in source.get_surface_count():
  var arr:=source.surface_get_arrays(i)
  # The unshaded authored-pigment shader never uses tangent frames.
  arr[Mesh.ARRAY_TANGENT]=null
  compact.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
 var error:=ResourceSaver.save(compact,"res://art/meadow-maple-relief.res",ResourceSaver.FLAG_COMPRESS)
 assert(error==OK)
 print("Baked compressed tree relief ",compact.get_surface_count()," surfaces")
 quit()
