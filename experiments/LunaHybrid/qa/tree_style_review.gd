extends SceneTree
const Playground=preload("res://qa/tree_playground.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var demo:Node3D
var world:Node3D
var tree:CharacterBody3D
func _initialize():call_deferred("_review")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func shot(name:String):
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("/tmp/organic-tree-"+name+".png")
func click(p:Vector2):
 var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m,true)
 for down in [true,false]:
  var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
 await process_frame
func _review():
 root.size=Vector2i(1280,720)
 demo=Playground.instantiate();root.add_child(demo);current_scene=demo
 world=demo.world;tree=demo.tree
 await frames(30)
 await shot("native-world")
 var p:Vector2=world.camera.unproject_position(tree.global_position+Vector3.UP*1.1)
 assert(demo.pick_at(p))
 await click(p)
 var editor:Control=world.gameplay.hud.editor
 assert(editor.visible and editor.get_node_or_null("TargetPortrait")!=null)
 for child:Node in editor.get_children():
  if child is Button:assert(not child.tooltip_text.begins_with("Копир") and not child.tooltip_text.begins_with("Удал"))
 await frames(5)
 await shot("native-hack-window")
 var size_rect:Rect2=editor.controls["size"].get_global_rect()
 var color_rect:Rect2=editor.controls["color"].get_global_rect()
 await click(size_rect.position+Vector2(size_rect.size.x*.85,size_rect.size.y*.5))
 await click(color_rect.get_center())
 var expected_size:float=editor.pending.get("size",1.)
 var expected_hue:float=editor.pending.get("color",0.)
 assert(expected_size>1.05 and expected_hue>.1)
 for child:Node in editor.get_children():
  if child is Button and child.tooltip_text=="Сохранить":
   await click(child.get_global_rect().get_center());break
 await frames(60)
 assert(not editor.visible)
 assert(absf(tree.current_size-expected_size)<.015)
 assert(absf(tree.collider.shape.radius-.24*.82*expected_size)<.005)
 assert(is_equal_approx(tree.hue,expected_hue))
 await shot("native-hacked-world")
 world.set_process(false);world.set_physics_process(false);world.gameplay.hud.hide()
 world.camera.position=tree.position+Vector3.UP*1.4+world.camera.basis.z*Stage.DISTANCE
 world.camera.size=4.6
 tree.set_tree_size(1.0);tree.set_tree_hue(0.)
 await frames(30)
 await shot("native-close")
 tree.set_tree_size(1.22);tree.set_tree_hue(.49)
 await frames(60)
 await shot("native-hacked")
 tree.rotation.y=.72
 await frames(4)
 await shot("native-rotated")
 demo.set_variant(1);tree=demo.tree
 world.set_process(true);world.set_physics_process(true);world.gameplay.hud.show()
 await frames(24)
 await shot("native-tiered-world")
 assert(demo.pick_at(world.camera.unproject_position(tree.global_position+Vector3.UP*1.1)))
 assert(absf(tree.collider.shape.radius-.13*.82)<.003)
 world.set_process(false);world.set_physics_process(false);world.gameplay.hud.hide()
 world.camera.position=tree.position+Vector3.UP*1.4+world.camera.basis.z*Stage.DISTANCE
 world.camera.size=4.6
 await frames(6);await shot("native-tiered-close")
 tree.rotation.y=.72
 await frames(4);await shot("native-tiered-rotated")
 print("PASS both independent real tree models; optional real meadow scene: ray picking, original hacking window commit, size, hue and synchronized physical trunk")
 quit()
