extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Lake=preload("res://world/lake_stage.gd")
const Style=preload("res://rendering/underlayer_actor_style_3d.gd")
var w:Node
var out:=""
var frame:=0
func _initialize():call_deferred("_test")
func wait_frames(n:int):
 for i in n:await physics_frame
 await process_frame
func tap(k:Key):
 var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=true;root.push_input(e,true)
 e.pressed=false;root.push_input(e,true)
func capture(n:int):
 for i in n:
  await physics_frame
  await process_frame
  if not out.is_empty() and DisplayServer.get_name()!="headless":
   await RenderingServer.frame_post_draw
   assert(root.get_texture().get_image().save_png(out.path_join("frame_%04d.png"%frame))==OK)
  frame+=1
func check_painted():
 assert(w.stage.underlayer_visible and w.stage.underlayer_plate.visible and not w.stage.projection_debug)
 assert(w.stage.underlayer_plate.material_override.get_shader_parameter("code_enabled")==true)
 assert(w.stage.underlayer_plate.material_override.get_shader_parameter("region_mask") is Texture2D)
 for view in w.stage.code_surfaces:assert(not view.visible)
func _test():
 Engine.physics_ticks_per_second=30;root.size=Vector2i(1280,720);out=OS.get_environment("LUNA_CODE_REEL_PROOF")
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 w=Meadow.instantiate();w.meadow_cat_enabled=true;root.add_child(w);current_scene=w
 await wait_frames(30);w.underlayer_data_stream.enabled=false;w.stage.set_code_filter(true);tap(KEY_F8);await wait_frames(5);check_painted()
 Input.action_press("walk_right");await capture(30);Input.action_release("walk_right");await capture(60)
 tap(KEY_F8);await wait_frames(3);assert(not w.stage.underlayer_visible)
 w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await wait_frames(15);assert(w.lake.near_gate());tap(KEY_E);await wait_frames(15);assert(w.lake.inside)
 w.stage.set_code_filter(true);tap(KEY_F8);await wait_frames(3);check_painted();await capture(45)
 Input.action_press("walk_forward");await capture(30);Input.action_release("walk_forward");await capture(15)
 check_painted()
 # Native lake law creates the second real Luna, not a visual duplicate.
 w.player.position=Lake.ground_point(Vector2(610.,Lake.shore_y(610.)-35.))+Vector3.UP*.1
 w.player.velocity=Vector3.ZERO
 await capture(60)
 assert(w.lake.clones.size()>=1)
 for copy in w.lake.clones.values():
  var mats:Dictionary={};Style._collect(copy.girl,mats)
  assert(not mats.is_empty())
  for mat:ShaderMaterial in mats.values():assert(mat.get_shader_parameter("underlayer_enabled"))
 check_painted();assert(frame==240)
 print("PASS rendered unified code, grass grid, and native neon Luna copy in Meadow and Lake, frames=",frame," fps=30")
 w.set_physics_process(false);w.queue_free();await process_frame;await process_frame
 quit()
