extends "res://qa/physical_hook_drag_3d.gd"
# Authored meadow foreground shrub at source (770,530), beyond the
# actual painted-to-world support boundary. Test native click capture.
func set_dry_hero(at:Vector3):
 assert(w.stage.is_walkable(at) and not w.stage.in_water(at))
 w.player.global_position=at+Vector3.UP*.04;w.player.velocity=Vector3.ZERO
 await frames(hz/2)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_DROP_CLEARANCE_PROOF")
 if OS.get_environment("LUNA_HOOK_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://drop_clearance_%d.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;inv=g.inventory;ui=g.hud;pocket=g.pockets
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("ai_enabled",false);b.capture()
 var shrub:=Stage.ground_point(Vector2(770,530))
 await set_dry_hero(Stage.ground_point(Vector2(770,483)))
 assert(not w.stage.is_walkable(shrub) and shrub.distance_to(w.player.global_position)<1.6)
 var bush:Vector2=w.camera.unproject_position(shrub)
 assert(w.get_viewport().get_visible_rect().has_point(bush) and ui.hud.hit(bush).is_empty())
 await open_ring();var from:=wheel_point("remote")
 var r:Dictionary=inv.record("remote");var rid:RID=r.body.get_rid()
 motion(from);button(from,true);motion(bush,true);await frames(4)
 assert(inv._surface("remote",bush)==Vector3.INF)
 button(bush,false)
 assert(inv.carried("remote") and not r.body.visible and ui.hud.returning_drag_item=="TOOL_PREVIEW/remote" and puffs_for(rid).is_empty())
 await capture_drop(ceili(hz*.28),"bush-tool-return")
 assert(ui.hud.returning_drag_item.is_empty())
 tap(KEY_TAB);await frames(2);tap(KEY_I);await frames(3)
 assert(ui.hud.bag_open)
 var food:Dictionary=pocket.records.DONUT;var fid:RID=food.body.get_rid();var slot:int=food.slot
 from=ui.hud.slot_visual_rect(slot).get_center()
 motion(from);button(from,true);motion(bush,true);await frames(4)
 assert(pocket._surface(food,bush)==Vector3.INF)
 button(bush,false)
 assert(food.slot==slot and food.body.get_rid()==fid and not food.body.visible and ui.hud.returning_drag_item==food.id and puffs_for(fid).is_empty())
 await capture_drop(ceili(hz*.28),"bush-food-return")
 assert(ui.hud.returning_drag_item.is_empty())
 # Clear ground right next to that exact shrub really accepts the same
 # item, so rejection is not due to range, locked input or a missing tool.
 var to:=valid_food_drop(food)
 motion(from);button(from,true);motion(to,true);await frames(4);button(to,false)
 assert(food.slot<0 and food.body.visible and food.body.get_rid()==fid and puffs_for(fid).size()==1)
 var first_y:float=food.body.global_position.y
 await capture_drop(ceili(hz*.85),"dry-food-drop")
 assert(food.body.global_position.y<first_y-.015 and puffs_for(fid).is_empty())
 if is_instance_valid(host):
  # Another app under the virtual cursor is not a valid world surface.
  g.direct_hack.flags.WINDOW_LIMIT=false;await frames(3)
  assert(host.alpha.open_app());await frames(3)
  # Place the actual app window away from the inventory side. Its
  # content remains native; the test does not synthesize a replacement.
  host.alpha.window.position=Vector2(host.size.x-host.alpha.window.size.x-10.,70.)
  var target:Vector2=host.alpha.content_rect().get_center()-host.frame.position
  var source_slot:int=-1
  for i:int in pocket.capacity:
   if not pocket.slots[i].is_empty() and not host.alpha.window.get_global_rect().has_point(_outer(ui.hud.slot_visual_rect(i).get_center())):
    source_slot=i;break
  assert(source_slot>=0)
  var item:Dictionary=pocket.records[pocket.slots[source_slot]];var item_rid:RID=item.body.get_rid()
  from=ui.hud.slot_visual_rect(source_slot).get_center()
  motion(from);button(from,true);motion(from+Vector2(-12,10),true);await frames(4)
  assert(not pocket.drag.is_empty() and ui.physical_drag.flat_mode)
  motion(target,true);await frames(4)
  var overlay:RefCounted=host.flat_drag_overlay
  var exact_art:Texture2D=ui.hud.pocket_art(item.id)
  assert(overlay.layer.visible and overlay.texture==exact_art and overlay.source_id==item.id and ui.hud.shell_flat_overlay)
  # process_frame is emitted before node _process and native drawing.
  # At 60 Hz comparing here otherwise samples a previous render tilt:
  # measured 0.274 px before sync, exactly 0 afterwards. Compare the
  # actual post-draw instant (or its explicit presentation tick headless).
  if DisplayServer.get_name()=="headless":overlay.sync()
  else:await RenderingServer.frame_post_draw
  var expected:Vector2=target+Vector2(0.,ui.hud.drag_flat_edge*.34).rotated(ui.hud.drag_tilt)
  expected=host.frame.position+expected*host.frame.size/Vector2(host.game_viewport.size)
  assert(overlay.transform.origin.distance_to(expected)<.2,str([overlay.transform.origin,expected]))
  await shot("alpha-item-held-exact-icon")
  button(target,false)
  assert(pocket.drag.is_empty() and item.slot==source_slot and item.body.get_rid()==item_rid and not item.body.visible and ui.hud.returning_drag_item==item.id and puffs_for(item_rid).is_empty())
  await capture_drop(ceili(hz*.28),"alpha-item-return")
  assert(not overlay.layer.visible and not ui.hud.shell_flat_overlay and ui.hud.returning_drag_item.is_empty())
 print("PASS real bush rejects nearby UI items; dry ground accepts same actual body, shell=",is_instance_valid(host)," fps=",hz)
 quit()
