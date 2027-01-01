extends SceneTree
const Meadow=preload("res://meadow.tscn")
var w:Node
var out:=""
var frame:=0
func _initialize():call_deferred("_test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func tap(key:Key,shift:=false):
 var e:=InputEventKey.new();e.physical_keycode=key;e.keycode=key;e.shift_pressed=shift;e.pressed=true;root.push_input(e,true)
 e.pressed=false;root.push_input(e,true)
func capture(n:int):
 for i in n:
  await physics_frame;await process_frame
  if not out.is_empty() and DisplayServer.get_name()!="headless":
   await RenderingServer.frame_post_draw
   assert(root.get_texture().get_image().save_png(out.path_join("frame_%04d.png"%frame))==OK)
  frame+=1
func check_active():
 assert(w.stage.underlayer_visible and w.underlayer_data_stream.art.visible)
 assert(not w.stage.code_filter and not w.stage.underlayer_plate.material_override.get_shader_parameter("code_enabled"))
func _test():
 var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);out=OS.get_environment("LUNA_SELECTED_STREAM_PROOF")
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 w=Meadow.instantiate();w.meadow_cat_enabled=true;root.add_child(w);current_scene=w;await frames(hz)
 assert(not w.underlayer_data_stream.art.visible)
 tap(KEY_F8);await frames(5);check_active()
 var old:float=w.underlayer_data_stream.clock
 Input.action_press("walk_right");await capture(30);Input.action_release("walk_right");await capture(60)
 assert(w.underlayer_data_stream.clock>old)
 tap(KEY_F8,true);await frames(3);assert(not w.underlayer_data_stream.art.visible and w.stage.underlayer_visible)
 tap(KEY_F8,true);await frames(3);check_active()
 w.stage.set_projection_debug(true);await frames(3);assert(not w.underlayer_data_stream.art.visible)
 w.stage.set_projection_debug(false);await frames(3);check_active()
 tap(KEY_F8);await frames(3);assert(not w.underlayer_data_stream.art.visible)
 w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz/2);tap(KEY_E);await frames(hz/2);assert(w.lake.inside)
 tap(KEY_F8);await frames(5);check_active();await capture(90)
 assert(frame==180)
 print("PASS selected 04 independent data streams on both real regions, no legacy code overlay; toggle, normal, guide and travel checked")
 quit()
