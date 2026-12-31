extends SceneTree
# Actual meadow in tree playground; both deforming crown shapes, selected 07.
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
func step(tree:Node3D,alive:bool,n:int,hz:int,velocity:Vector3=Vector3.ZERO):
 for i in n:tree.gait.update_gait(1./float(hz),alive,velocity.length(),velocity.normalized())
func _test():
 var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_FACE07_PROOF")
 var demo=Playground.instantiate();root.add_child(demo);current_scene=demo
 var world:Node3D=demo.world
 await frames(8)
 var original_camera:Transform3D=world.camera.global_transform
 var original_size:float=world.camera.size
 world.set_physics_process(false);world.set_process(false)
 for b in world.gameplay.foxes.values():b.capture()
 for variant in [0,1]:
  if variant!=0:demo.set_variant(variant)
  var tree:CharacterBody3D=demo.tree
  tree.set_physics_process(false)
  var source:Mesh=tree.model.mesh
  assert(not tree.rig_active)
  tree.set_alive(true)
  var face:RefCounted=tree.gait.living_face
  assert(not face.face.visible)
  step(tree,true,ceili(float(hz)*1.1),hz)
  await frames(1)
  assert(face.face.visible and face.fronts.size()==2 and face.brow_nodes.size()==2)
  assert(face.attachment.bone_idx==tree.gait.crown_bones[4 if variant==0 else 0])
  world.camera.global_transform=original_camera;world.camera.size=original_size
  world.gameplay.hud.show()
  await snap("v%d-game"%variant)
  var view:=world.camera as Camera3D
  var target:Vector3=face.attachment.to_global(Vector3(0.,.07,face._surface(0.,.07)))
  view.global_position=target+view.global_basis.z*Stage.DISTANCE
  view.size=2.12 if variant==0 else 1.84
  world.gameplay.hud.hide()
  await snap("v%d-open"%variant)
  # First actual deterministic blink; lids compress, iris hides.
  while face.blink>.1:step(tree,true,1,hz)
  await frames(1)
  assert(not face.fronts[0].focus.visible and face.fronts[0].lid.scale.y<.14)
  await snap("v%d-blink"%variant)
  step(tree,true,ceili(float(hz)*.55),hz,Vector3.RIGHT*.8)
  await frames(1)
  assert(face.blink>.95 and face.gaze.x>.65)
  assert(face.fronts[0].focus.position.x>0.)
  tree.rotation.y=.62
  await frames(1)
  await snap("v%d-side"%variant)
  step(tree,true,ceili(float(hz)*.55),hz,Vector3.LEFT*.8)
  assert(face.gaze.x<-.65)
  tree.rotation.y=0.;tree.set_alive(false);tree.set_physics_process(true)
  await frames(ceili(float(hz)*.60))
  assert(not tree.rig_active and tree.model.mesh==source and not face.face.visible)
 print("PASS selected 07: both crown bones, visible sclera and iris, live blink, directional pupils, symbolic brows, original rooted body restored")
 quit()
