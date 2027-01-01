extends SceneTree
const Cat=preload("res://cat/sdf_cat.gd")
const Probe=preload("res://cat/cat_probe_3d.gd")
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var proof:=""
var visual:=false
func _initialize():call_deferred("run")
func ticks(n:int):
 for i in n:await physics_frame
func shot(name:String):
 if not visual:return
 await process_frame;await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func run():
 Engine.physics_ticks_per_second=60
 root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_SDF_CAT_PROOF")
 visual=not proof.is_empty() and DisplayServer.get_name()!="headless"
 if visual:DirAccess.make_dir_recursive_absolute(proof)
 var w=Meadow.instantiate();root.add_child(w);current_scene=w
 await ticks(35)
 # The probe uses the instantiated level's real collision, not a mock floor.
 var probe:=Probe.new();w.add_child(probe)
 var at:Vector3=Stage.ground_point(Vector2(685,460));at.y=w.stage.height_at(Vector2(at.x,at.z),0.)+.08
 assert(w.stage.is_walkable(at));probe.global_position=at;await ticks(30)
 assert(probe.is_on_floor())
 var mesh:Mesh=probe.cat.model.mesh
 var arrays:=mesh.surface_get_arrays(0);assert(arrays[Mesh.ARRAY_VERTEX].size()>10000 and arrays[Mesh.ARRAY_INDEX].size()>30000)
 assert(probe.cat.material.shader==preload("res://cat/sdf_cat.gdshader"))
 await shot("01-gameplay-existing-meadow")
 var start:=probe.position
 probe.direction=Vector3.RIGHT
 await ticks(38)
 print("cat motion start=",start," end=",probe.position," floor=",probe.is_on_floor()," delta=",probe.position.distance_to(start))
 assert(probe.position.distance_to(start)>.12 and probe.is_on_floor())
 await shot("02-gameplay-walking")
 probe.direction=Vector3.ZERO;await ticks(15)
 w.queue_free();await process_frame;await process_frame
 # Standalone gallery of the exact actor model. Same mesh/material, no
 # regenerated texture or billboard; physical scale only is changed.
 var studio:=Node3D.new();root.add_child(studio);current_scene=studio
 var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=2.7;studio.add_child(cam);cam.current=true
 RenderingServer.set_default_clear_color(Color("#e8e4de"))
 var cat:=Cat.new();studio.add_child(cat)
 await process_frame
 var plane:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(100,100);plane.mesh=pm
 var matte:=StandardMaterial3D.new();matte.albedo_color=Color("#e0e0df");matte.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;plane.material_override=matte;plane.position.y=-.018;studio.add_child(plane)
 cam.position=Vector3(1.7,1.55,3.8);cam.look_at(Vector3(0,.52,0),Vector3.UP)
 var shadow:=MeshInstance3D.new();var shadow_mesh:=PlaneMesh.new();shadow_mesh.size=Vector2(.94,1.42);shadow.mesh=shadow_mesh;shadow.position.y=-.012;shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;var shadow_mat:=ShaderMaterial.new();shadow_mat.shader=preload("res://world/shadow.gdshader");shadow.material_override=shadow_mat;studio.add_child(shadow)
 for i in [0,1,2,3]:
  cat.rotation.y=[0.,PI*.5,PI,-PI*.5][i];shadow.rotation.y=cat.rotation.y
  await ticks(5);await shot("0%d-scale-1x-%s"%[i+3,["front","side","back","side2"][i]])
 for sc in [4.,10.]:
  cat.scale=Vector3.ONE*sc;shadow.scale=Vector3.ONE*sc;cam.size=(1.95 if sc==4. else 1.48)*sc
  cam.position=Vector3(1.55,1.3,3.5)*sc;cam.look_at(Vector3(0,.52,0)*sc,Vector3.UP)
  for i in [0,1,2]:
   cat.rotation.y=[0.,PI*.5,PI][i];shadow.rotation.y=cat.rotation.y
   await ticks(5);await shot("%02d-scale-%dx-%s"%[7+i+(3 if sc==10. else 0),int(sc),["front","side","back"][i]])
  assert(cat.model.mesh==mesh)
 # Independently instanced cats share the single native mesh; LOD and
 # profiling may be introduced separately before a large population ships.
 var siblings:Array[Node3D]=[]
 for i in 12:
  var c:=Cat.new();studio.add_child(c);siblings.append(c)
 await process_frame
 assert(siblings.all(func(c):return c.model.mesh==mesh))
 print("PASS SDF CAT: physical movement, native indexed surface, opaque material, shared mesh at 1x/4x/10x, 12 instances")
 quit()
