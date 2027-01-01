extends "res://qa/direct_hack_3d.gd"
# Actual held-and-open E editor, same real model and masks at native resolution.
# The selectable style is a QA-only artistic comparison, not a save/progression flag.
var reel:=""
var reel_index:=0
func shot_frame():
 if reel.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(reel.path_join("%04d.png"%reel_index))==OK)
 reel_index+=1
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_GLITCH_VARIANT_PROOF");reel=OS.get_environment("LUNA_GLITCH_VARIANT_REEL")
 if not reel.is_empty():DirAccess.make_dir_recursive_absolute(reel)
 var variant:=clampi(int(OS.get_environment("LUNA_GLITCH_VARIANT")),0,2)
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 var d:Node=g.direct_hack;var fx:Node=d.feedback;fx.style_variant=variant
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 var fox:RigidBody3D=g.foxes["MEADOWS_FOX"];var turtle:RigidBody3D
 for b in g.foxes.values():
  b.record.set_parameter("ai_enabled",false);b.capture()
  if b.species=="turtle":turtle=b
 await frames(hz/2)
 await move_fox(fox,w.player.global_position+Vector3.RIGHT*.85)
 await move_fox(turtle,w.player.global_position+Vector3.LEFT*.85)
 await frames(hz/3)
 face(Vector3.RIGHT);motion(target(fox));await frames(3)
 var mid:Node3D=fox.model
 var parent:Node=mid.get_parent()
 var target_rect:Rect2=fx.projected_body_bounds(fox)
 assert(target_rect.has_area())
 var original_rid:RID=fox.get_rid();var original_pos:Vector3=fox.global_position
 var original_hue:float=fox.remote_hue;var original_color:Color=fox.paint_color;var original_hp:int=fox.hp
 var body_shapes:Array=fox.find_children("*","CollisionShape3D",true,false)
 assert(parent==fox and not body_shapes.is_empty())
 var local_shape:Transform3D=(body_shapes[0] as CollisionShape3D).transform
 var sibling_parent:Node=turtle.model.get_parent()
 var cels:Dictionary={}
 tap(KEY_E);assert(d.pending.get("id","")==fox.entity_id)
 for i in ceili(hz*1.3):
  if ui.editor.visible:break
  await frames(1)
 assert(ui.editor.visible and ui.editor.id==fox.entity_id and d.pending.is_empty() and fx.active() and d.last_bonk.error<.12)
 # 1.5s, captured actual native rendered frame each iteration.
 for i in ceili(hz*1.5):
  await frames(1)
  if fx.active_cel>=0 and fx.target==fox:
   assert(is_instance_valid(fx.visual_registration) and fx.shifted_model==mid and mid.get_parent()==fx.visual_registration)
   assert(fx.visual_registration.get_parent()==fox)
   assert(not ui.editor.get_global_rect().intersects(fx.projected_body_bounds(fox).grow(6.)),str([ui.editor.get_global_rect(),fx.projected_body_bounds(fox)]))
   assert(fox.get_rid()==original_rid and fox.global_position.distance_to(original_pos)<.04 and fox.remote_hue==original_hue and fox.paint_color==original_color and fox.hp==original_hp)
   assert((body_shapes[0] as CollisionShape3D).transform.is_equal_approx(local_shape))
   assert(turtle.model.get_parent()==sibling_parent and not d.outline.active_for(turtle))
   var p0:Vector2=w.camera.unproject_position(fox.global_position)
   var p1:Vector2=w.camera.unproject_position(fx.visual_registration.global_position)
   var dx:float=(p1-p0).x
   var expected:float=fx.SHIFTS[variant][fx.active_cel]
   assert(absf(dx-expected)<.09,str([fx.active_cel,dx,expected]))
   cels[fx.active_cel]=dx
   for row:Dictionary in fx.ghost_rows:
    var mag:Vector2=row.mag.get_shader_parameter("registration_px");var cyan:Vector2=row.cyan.get_shader_parameter("registration_px")
    var peak:float=4.1 if variant==2 else 2.3
    assert(mag.length()<=peak and cyan.length()<=peak*.86,str([mag,cyan]))
  await shot_frame()
 assert(cels.size()>=7,str(cels))
 assert(ui.editor.visible and ui.editor.id==fox.entity_id and fx.active() and fx.active_cel==-1)
 assert(mid.get_parent()==parent and not is_instance_valid(fx.visual_registration))
 assert(fox.get_rid()==original_rid and fox.global_position.distance_to(original_pos)<.04 and fox.paint_color==original_color and fox.hp==original_hp)
 assert(cels.values().min()< -2. and cels.values().max()>2.)
 # Real close while periodic burst restarts must clear both material and model wrapper.
 for i in hz*5:
  if fx.active_cel>=0:break
  await frames(1)
 assert(fx.active_cel>=0 and mid.get_parent()==fx.visual_registration)
 ui.close_hack();await frames(2)
 assert(not fx.active() and mid.get_parent()==parent and not is_instance_valid(fx.visual_registration) and fx.ghost_rows.is_empty() and fx.paint_mats.is_empty())
 assert(fox.get_rid()==original_rid and fox.global_position.distance_to(original_pos)<.04 and fox.paint_color==original_color and fox.hp==original_hp)
 print("PASS whole actual model registration style ",variant," ",hz,"Hz, cels=",cels," unchanged physical body/RID/hitbox and restoration")
 quit()
