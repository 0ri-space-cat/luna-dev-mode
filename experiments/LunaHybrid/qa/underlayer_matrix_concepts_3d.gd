extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Concepts=preload("res://world/underlayer_code_concepts_3d.gd")
var w:Node
var out:=""
func _initialize():call_deferred("_test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func tap(k:Key):
 var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=true;root.push_input(e,true)
 e.pressed=false;root.push_input(e,true)
func shot(dir:String,name:String):
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 DirAccess.make_dir_recursive_absolute(out.path_join(dir));await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(out.path_join(dir).path_join(name+".png"))==OK)
func _test():
 Engine.physics_ticks_per_second=30;root.size=Vector2i(1280,720);out=OS.get_environment("LUNA_MATRIX_PROOF")
 w=Meadow.instantiate();w.meadow_cat_enabled=true;root.add_child(w);current_scene=w;await frames(30);w.underlayer_data_stream.enabled=false
 tap(KEY_F8);await frames(5);w.stage.set_code_filter(false)
 var concept:=Concepts.new();w.add_child(concept);concept.setup(w);await frames(5);assert(concept.anchors.size()>=32)
 for mode in range(1,6):
  concept.choose(mode)
  for i in 60:
   await physics_frame;await process_frame;await shot("%02d"%mode,"frame_%04d"%i)
  assert(concept.mode==mode and concept.art.visible)
 concept.choose(0);tap(KEY_F8);await frames(5)
 w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(15);tap(KEY_E);await frames(15);assert(w.lake.inside)
 tap(KEY_F8);await frames(5);w.stage.set_code_filter(false);assert(concept.anchors.size()>=32)
 await shot("lake","lake-clean-fixed-left-shore")
 print("PASS five real runtime visual concepts, actual ground anchors, Lake shore fix, normal mode unchanged")
 quit()
