extends "res://qa/direct_hack_3d.gd"
var fx:Node
var d:Node
var report_wait:=2.8
func capture_rgb(id:String):
 var before:Rect2=ui.hud.hack_contact_rect(id)
 assert(before.has_area())
 var point:=before.get_center()
 assert(ui.hud.hack_hit(point)==id,str([id,ui.hud.hack_hit(point)]))
 motion(point);button(point,true);await frames(ceili(hz*2.7))
 assert(not ui.editor.visible and ui.hud._hack_art_suppressed.is_empty() and not fx.hud_glitch.active())
 # At the actual opening event the real element is captured.
 for i in ceili(hz*.65):
  if ui.editor.visible:break
  await frames(1)
 assert(ui.editor.visible and ui.editor.id==(g.wands.hack_wand_token() if id=="WAND_SLOT" else id) and fx.hud_glitch.active(),str([id,ui.editor.id,fx.hud_glitch.id]))
 var found:=false
 for i in ceili(hz*.4):
  if not fx.hud_glitch.active():break
  if fx.hud_glitch.active_cel>=0 and ui.hud._hack_art_suppressed==id:
   assert(fx.hud_glitch.overlay.visible and fx.hud_glitch.id==id)
   assert(ui.hud.hack_contact_rect(id).is_equal_approx(before))
   assert(ui.hud.hack_hit(point)==id)
   if DisplayServer.get_name()!="headless":
    await RenderingServer.frame_post_draw
    var image:Image=fx.hud_glitch.capture.get_texture().get_image()
    var mask:Rect2i=image.get_used_rect()
    assert(mask.has_area() and mask.size.x<image.get_width() and mask.size.y<image.get_height(),str([id,mask,image.get_size()]))
    if not proof.is_empty():
     var index:int=fx.hud_glitch.active_cel
     assert(image.save_png(proof.path_join(id+"-mask-"+str(index)+".png"))==OK)
     assert(root.get_texture().get_image().save_png(proof.path_join(id+"-native-"+str(index)+".png"))==OK)
   found=true
  await frames(1)
 assert(found,str(id))
 # No leaked lease after the pulse, even with editor still open.
 await frames(ceili(hz*.4))
 assert(not fx.hud_glitch.active() and ui.hud._hack_art_suppressed.is_empty())
 if id=="BACKPACK":assert(fx.hud_glitch.outline_active() and fx.hud_glitch.mat.get_shader_parameter("outline_only"))
 # Exact saved state and rectangle, no real target movement.
 assert(ui.hud.hack_contact_rect(id).is_equal_approx(before) and ui.hud.hack_hit(point)==id)
 button(point,false);ui.close_hack();await frames(ceili(hz*report_wait))
 assert(not fx.hud_glitch.active() and ui.hud._hack_art_suppressed.is_empty())
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_HUD_TARGET_RGB_PROOF")
 if not proof.is_empty():DirAccess.make_dir_recursive_absolute(proof)
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets;d=g.direct_hack;fx=d.feedback
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 for b in g.foxes.values():b.capture()
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(d._screen_reach()*.7,0.));await frames(3);key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false)
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 await toggle_field("HACK_VIA_CURSOR");await save();assert(d.flags.HACK_VIA_CURSOR)
 await frames(ceili(hz*report_wait))
 var ids=["VITALS","PORTRAIT","MINIMAP","CLOCK","BACKPACK","WAND_SLOT"]
 var selected=OS.get_environment("LUNA_HUD_TARGET")
 if not selected.is_empty():ids=[] if selected=="ITEM_DONUT" else [selected]
 for id in ids:
  await capture_rgb(id)
 if selected.is_empty() or selected=="ITEM_DONUT":
  if not ui.hud.bag_open:tap(KEY_I);await frames(3)
  await capture_rgb("ITEM_DONUT")
 print("PASS actual isolated HUD target, no passive hint, fixed hit geometry and full RGB lease restore ",hz," ",selected)
 quit()
