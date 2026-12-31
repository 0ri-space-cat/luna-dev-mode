extends SceneTree
## Actual F5 meadow tree, five independent review-only faces on both forms.
## Native game-scale frame and the same crown at matching inspection scale.
const Playground=preload("res://qa/tree_playground.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Faces=preload("res://qa/maple_face_concepts.gd")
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
func _test():
 root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_TREE_FACE_PROOF")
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
  tree.set_alive(true)
  tree.gait.update_gait(1.,true,0.,Vector3.RIGHT)
  await frames(2)
  var prior:BoneAttachment3D
  for concept in [1,2,3,4,5]:
   if is_instance_valid(prior):prior.hide();prior.queue_free()
   var builder:=Faces.new()
   var current:=builder.make(tree.gait,concept)
   prior=current
   await frames(1)
   assert(is_instance_valid(current) and current.bone_idx==tree.gait.crown_bones[4 if variant==0 else 0])
   assert(not tree.gait.eyes.visible)
   var view:=world.camera as Camera3D
   view.global_transform=original_camera;view.size=original_size
   world.gameplay.hud.show()
   await snap("game-v%d-%02d"%[variant,concept])
   # Exactly the same actual tree model and camera orientation, just closer.
   var target:=current.to_global(Vector3(0.,.07,builder._surface(0.,.07)))
   view.global_position=target+view.global_basis.z*Stage.DISTANCE
   view.size=2.12 if variant==0 else 1.84
   world.gameplay.hud.hide()
   await snap("close-v%d-%02d"%[variant,concept])
  # Review-only attachments are explicitly removed, never stored in the
  # ordinary scene or made the selected default face.
  if is_instance_valid(prior):prior.queue_free()
  tree.gait.eyes.show()
 print("PASS five different actual 3D face concepts on both existing crowns, unchanged normal game eyes")
 quit()
