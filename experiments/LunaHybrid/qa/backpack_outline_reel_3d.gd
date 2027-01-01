extends "res://qa/direct_hack_3d.gd"
var out:=""
var ix:=0
var d:Node
var fx:Node
var pointer:=Vector2(1100,500)
var cursor_image:Image
func motion(point:Vector2,held:=false):
 pointer=point
 super.motion(point,held)
func cap(n:int):
 for i in n:
  if out.is_empty() or DisplayServer.get_name()=="headless":await frames(1);continue
  await RenderingServer.frame_post_draw
  var img:Image=root.get_texture().get_image()
  img.convert(Image.FORMAT_RGBA8)
  if cursor_image!=null and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:img.blend_rect(cursor_image,Rect2i(Vector2i.ZERO,cursor_image.get_size()),Vector2i(pointer.round())-Vector2i(4,4))
  assert(img.save_jpg(out.path_join("%04d.jpg"%ix),.94)==OK)
  ix+=1;await process_frame
func check_bag(id:String,first:bool):
 var at:Vector2=ui.hud.slot_visual_rect(2).get_center() if id=="INVENTORY_PANEL" else ui.hud.hack_contact_rect(id).get_center()
 assert(ui.hud.hack_hit(at)==id,str([id,ui.hud.hack_hit(at)]))
 motion(at);await cap(5);button(at,true);await frames(1)
 var duration:float=6. if first else 3.
 for i in ceili(hz*(duration-.15)):
  assert(ui._hud_contact_previews.is_empty() and not fx.hud_glitch.outline_active() and not fx.hud_glitch.active() and not ui.editor.visible)
  if i%2==0:await cap(1)
  else:await frames(1)
 await cap(ceili(hz*.9))
 assert(ui.editor.visible and ui.editor.id=="BACKPACK",str([id,ui.editor.id,d.pending]))
 assert(fx.hud_glitch.outline_active() and fx.hud_glitch.id==id and ui.hud._hack_art_suppressed.is_empty())
 var mask_color:Color=fx.hud_glitch.mat.get_shader_parameter("outline_color")
 await cap(ceili(hz*.7))
 assert(fx.hud_glitch.outline_active() and fx.hud_glitch.mat.get_shader_parameter("outline_color")!=mask_color)
 button(at,false);ui.close_hack();await frames(hz)
 assert(not fx.hud_glitch.outline_active())
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 out=OS.get_environment("CURSOR_POS_REEL")
 if not out.is_empty():
  DirAccess.make_dir_recursive_absolute(out)
  cursor_image=Image.load_from_file("res://assets/ui/cursor/prism.png");cursor_image.convert(Image.FORMAT_RGBA8)
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets;d=g.direct_hack;fx=d.feedback
 for b:RigidBody3D in g.foxes.values():b.capture()
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(d._screen_reach()*.7,0.));await frames(3);key(KEY_E,true);await frames(ceili(hz*6.15));key(KEY_E,false)
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 await toggle_field("HACK_VIA_CURSOR");await save();assert(d.flags.HACK_VIA_CURSOR)
 await frames(ceili(hz*3.0))
 await check_bag("BACKPACK",true)
 tap(KEY_I);await frames(3);assert(ui.hud.bag_open)
 await check_bag("INVENTORY_PANEL",false)
 print("PASS no prehighlight, transparent silhouette outline and cycle after both bag and panel hacks ",hz)
 quit()
