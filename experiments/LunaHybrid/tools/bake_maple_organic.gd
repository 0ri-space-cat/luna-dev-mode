extends SceneTree
## Import the generated manifold OBJs, then save them as compact native
## meshes. Each actual leaf crown and connected woody trunk is a surface.
func _initialize():
 _bake("organic",5)
 _bake("tiered",4)
 quit()
func _bake(prefix:String,crowns:int):
 var compact:=ArrayMesh.new()
 var names:Array[String]=[prefix+"-maple-trunk"]
 for i in crowns:names.append(prefix+"-maple-canopy-"+str(i))
 for name:String in names:
  var source:=load("res://art/"+name+".obj") as ArrayMesh
  assert(source!=null)
  for i in source.get_surface_count():
   var arr:=source.surface_get_arrays(i)
   arr[Mesh.ARRAY_TANGENT]=null;arr[Mesh.ARRAY_TEX_UV]=null
   compact.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
 assert(compact.get_surface_count()==crowns+1)
 assert(ResourceSaver.save(compact,"res://art/"+prefix+"-maple.res",ResourceSaver.FLAG_COMPRESS)==OK)
 print("Baked ",compact.get_surface_count()," real ",prefix," maple surfaces")
