extends SceneTree
# Original F5 tree playground, actual static/awake/stride states and fixed
# comparable camera. Verify the precise authored coordinate per skinned vertex.
const Playground=preload("res://qa/tree_playground.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func snap(name:String):
 if DisplayServer.get_name()=="headless" or proof.is_empty():return
 await process_frame;await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute(proof)
 assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func check_rest(tree:CharacterBody3D):
 var mesh:ArrayMesh=tree.gait.mesh
 var source:ArrayMesh=tree.gait.source
 assert(mesh.get_surface_count()==source.get_surface_count())
 for i in mesh.get_surface_count():
  var rest:PackedVector3Array=source.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
  var arr:Array=mesh.surface_get_arrays(i)
  var custom:PackedFloat32Array=arr[Mesh.ARRAY_CUSTOM0]
  assert(custom.size()==rest.size()*4)
  for j in rest.size():
   assert(Vector3(custom[j*4],custom[j*4+1],custom[j*4+2]).distance_to(rest[j])<.00001)
   assert(is_equal_approx(custom[j*4+3],1.))
  assert(tree.model.get_surface_override_material(i).get_shader_parameter("frozen_rest_pattern"))
func _test():
 var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_REST_PROOF")
 var demo=Playground.instantiate();root.add_child(demo);current_scene=demo
 var world:Node3D=demo.world
 await frames(8)
 world.set_physics_process(false);world.set_process(false);world.gameplay.hud.hide()
 for b in world.gameplay.foxes.values():b.capture()
 for variant in [0,1]:
  if variant!=0:demo.set_variant(variant)
  var tree:CharacterBody3D=demo.tree
  tree.set_physics_process(false)
  world.camera.position=tree.position+Vector3.UP*1.46+world.camera.basis.z*Stage.DISTANCE
  world.camera.size=4.3
  await frames(2)
  var source:Mesh=tree.model.mesh
  for i in source.get_surface_count():
   assert(not tree.model.get_surface_override_material(i).get_shader_parameter("frozen_rest_pattern"))
  await snap("v%d-01-rooted"%variant)
  tree.set_alive(true);tree.gait.update_gait(1.,true,0.,Vector3.RIGHT)
  await frames(2)
  check_rest(tree)
  assert(tree.gait.lift>.12)
  await snap("v%d-02-awake"%variant)
  tree.gait.update_gait(.22,true,.87 if variant==0 else .44,Vector3.RIGHT)
  await frames(2)
  assert(tree.gait.walking and tree.gait.phase>.0)
  check_rest(tree)
  await snap("v%d-03-stride"%variant)
  tree.rotation.y=.72
  tree.gait.update_gait(.12,true,.87 if variant==0 else .44,Vector3.RIGHT)
  await frames(2)
  check_rest(tree)
  await snap("v%d-04-side"%variant)
  tree.rotation.y=0.;tree.set_alive(false)
  tree.set_physics_process(true)
  await frames(ceili(float(hz)*.60))
  assert(not tree.rig_active and tree.model.mesh==source)
  for i in source.get_surface_count():
   assert(not tree.model.get_surface_override_material(i).get_shader_parameter("frozen_rest_pattern"))
  await snap("v%d-05-rooted-again"%variant)
 print("PASS both trees: every unmoving authored vertex coordinate matches CUSTOM0 under actual bone deformation; exact original restored")
 quit()
