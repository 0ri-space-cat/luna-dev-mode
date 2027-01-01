extends "res://qa/artifact_custody.gd"
## Actual mouse routes, native mesh and exact cursor pivot in both direct
## and embedded shell viewports. No manufactured physical inventory items.
const Session=preload("res://shell/session_3d.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var host:Control
var pocket:Node
func _outer(point:Vector2)->Vector2:
 return point+host.frame.position if is_instance_valid(host) else point
func motion(point:Vector2,held:=false):super.motion(_outer(point),held)
func button(point:Vector2,down:bool,canceled:=false):super.button(_outer(point),down,canceled)
func wheel_point(id:String)->Vector2:
 var i:int=ui.hud.favorites.find(id);assert(i>=0)
 var hub:Vector2=ui.hud.wheel_center()
 return ui.hud.screen(hub)+(ui.hud.wheel_slot(hub,i)-hub)*ui.hud.vitals_scale(w.get_viewport().get_visible_rect().size)
func mesh_count(node:Node)->int:
 var n:=1 if node is MeshInstance3D else 0
 for c:Node in node.get_children():n+=mesh_count(c)
 return n
func same_meshes(a:Node,b:Node)->bool:
 if a is MeshInstance3D and (not b is MeshInstance3D or a.mesh!=b.mesh or a.material_override!=b.material_override):return false
 if a.get_child_count()!=b.get_child_count():return false
 for i in a.get_child_count():
  if not same_meshes(a.get_child(i),b.get_child(i)):return false
 return true
func verify_preview(key:String,src:Node3D,at:Vector2):
 var view:Control=ui.physical_drag
 assert(view.owner_key==key and view.visible and ui.hud.native_drag_model and is_instance_valid(view.model),str([view.owner_key,ui.hud.native_drag_model]))
 assert(view.source==src and view.model!=src and mesh_count(view.model)>0 and same_meshes(src,view.model))
 assert((view.position+view.size*.5).distance_to(at)<.1)
 assert(view.swing.angle.length()>.015,"actual angular sway")
func verify_flat(key:String,id:String,at:Vector2):
 var view:Control=ui.physical_drag
 assert(view.owner_key==key and view.flat_mode and not view.visible and not is_instance_valid(view.model) and ui.hud.native_flat_drag and not ui.hud.native_drag_model and ui.hud.dragged_item==id)
 assert(ui.hud.drag_screen.distance_to(at)<.1 and view.swing.angle.length()>.015)
 var art:Texture2D=ui.hud.showcase_tool_art(id.trim_prefix("TOOL_PREVIEW/")) if key=="tool" else ui.hud.pocket_art(id)
 assert(art!=null and ui.hud.drag_flat_edge>0.)
func puffs_for(rid:RID)->Array:
 var out:=[]
 for n:Node in w.get_children():
  if n.has_meta("drop_puff") and n.identity==rid:out.append(n)
 return out
func capture_drop(n:int,folder:String):
 var location:=proof.path_join(folder)
 var record:=not proof.is_empty() and DisplayServer.get_name()!="headless"
 if record:DirAccess.make_dir_recursive_absolute(location)
 for i in n:
  await physics_frame
  if record:
   await RenderingServer.frame_post_draw;assert(root.get_texture().get_image().save_png(location.path_join("%04d.png"%i))==OK)
 await process_frame
func valid_food_drop(r:Dictionary)->Vector2:
 var base:Vector3=w.player.global_position
 for radius:float in [.85,1.05,1.25,1.4]:
  for i in 12:
   var a:=TAU*float(i)/12.;var point:=base+Vector3(cos(a)*radius,0.,sin(a)*radius)
   point.y=w.stage.height_at(Vector2(point.x,point.z),-4.)
   var screen:Vector2=w.camera.unproject_position(point)
   var at:Vector3=pocket._surface(r,screen)
   if at.is_finite() and pocket._release_clear(r,at):return screen
 assert(false,"no actual legal food drop")
 return Vector2.INF
func capture(n:int,folder:String,from:Vector2,to:Vector2,subject:String):
 var location:=proof.path_join(folder)
 if not proof.is_empty() and DisplayServer.get_name()!="headless":DirAccess.make_dir_recursive_absolute(location)
 for i in n:
  var t:=float(i)/maxf(1.,float(n-1));var at:=from.lerp(to,smoothstep(0.,1.,t))+Vector2(0.,-23.*sin(PI*t))
  motion(at,true);await physics_frame
  if subject!="entity":
   if ui.physical_drag.flat_mode:assert(ui.hud.drag_screen.distance_to(at)<.1)
   else:assert((ui.physical_drag.position+ui.physical_drag.size*.5).distance_to(at)<.1)
  if not proof.is_empty() and DisplayServer.get_name()!="headless":
   await RenderingServer.frame_post_draw;assert(root.get_texture().get_image().save_png(location.path_join("%04d.png"%i))==OK)
 await process_frame
func capture_begin(folder:String,from:Vector2,to:Vector2):
 var location:=proof.path_join(folder)
 var record:=not proof.is_empty() and DisplayServer.get_name()!="headless"
 if record:DirAccess.make_dir_recursive_absolute(location)
 motion(from);button(from,true)
 var n:=ceili(hz*.40)
 for i in n:
  var at:=from.lerp(to,float(i)/float(n-1));motion(at,true);await physics_frame
  if record:
   await RenderingServer.frame_post_draw;assert(root.get_texture().get_image().save_png(location.path_join("%04d.png"%i))==OK)
 await process_frame
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_HOOK_PROOF")
 if OS.get_environment("LUNA_HOOK_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://hook_test_%d.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;inv=g.inventory;ui=g.hud;pocket=g.pockets
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("ai_enabled",false);b.capture()
 # Real ring: the held icon remains FLAT, same texture, no body displayed.
 await open_ring();var from:=wheel_point("remote");var to:=valid_drop("remote")
 var r:Dictionary=inv.record("remote");var rid:RID=r.body.get_rid();var src:Node3D=r.model
 await capture_begin("tool-start",from,to)
 motion(to+Vector2(12.,0.),true);await frames(3);to+=Vector2(12.,0.)
 verify_flat("tool","TOOL_PREVIEW/remote",to);assert(inv.carried("remote") and r.body.get_rid()==rid and not r.body.visible and puffs_for(rid).is_empty())
 await capture(hz if hz==30 else hz/2,"tool-flat",to,to+Vector2(88,0),"tool")
 var invalid:=Vector2(78,75);motion(invalid,true);button(invalid,false)
 assert(ui.hud.returning_drag_item=="TOOL_PREVIEW/remote" and ui.hud.wheel_open)
 await capture_drop(ceili(hz*.25),"tool-return")
 assert(inv.carried("remote") and not r.body.visible and ui.physical_drag.owner_key.is_empty() and not ui.hud.native_flat_drag and r.model==src and puffs_for(rid).is_empty())
 # A legal release commits the same real body and one white comic puff.
 assert(ui.hud.returning_drag_item.is_empty() and ui.hud.wheel_open)
 from=wheel_point("remote");to=valid_drop("remote")
 motion(from);button(from,true);motion(to,true);await frames(3)
 verify_flat("tool","TOOL_PREVIEW/remote",to)
 button(to,false);assert(not inv.carried("remote") and r.body.visible and r.body.get_rid()==rid and r.model==src and puffs_for(rid).size()==1)
 var initial_y:float=r.body.global_position.y
 await capture_drop(ceili(hz*.75),"tool-drop")
 assert(r.body.global_position.y<initial_y-.015 and inv._grounded(r) and puffs_for(rid).is_empty())
 # Genuine approved pocket art stays flat, then only world release turns
 # it into the exact existing native model under real gravity.
 tap(KEY_I);await frames(3);assert(ui.hud.bag_open)
 var food:Dictionary=pocket.records.DONUT;var slot:int=food.slot;var fid:RID=food.body.get_rid();var fm:Node3D=food.model
 from=ui.hud.slot_visual_rect(slot).get_center();to=Vector2(w.get_viewport().get_visible_rect().size)*Vector2(.44,.62)
 await capture_begin("food-start",from,to)
 motion(to+Vector2(12.,0.),true);await frames(3);to+=Vector2(12.,0.)
 verify_flat("pocket",food.id,to);assert(food.slot==slot and food.body.get_rid()==fid and not food.body.visible and puffs_for(fid).is_empty())
 await capture(hz if hz==30 else hz/2,"food-flat",to,to+Vector2(80,0),"food")
 motion(invalid,true);button(invalid,false)
 assert(ui.hud.returning_drag_item==food.id)
 await capture_drop(ceili(hz*.25),"food-return")
 assert(ui.hud.returning_drag_item.is_empty())
 assert(food.slot==slot and food.body.get_rid()==fid and food.model==fm and not ui.hud.native_flat_drag and puffs_for(fid).is_empty())
 # Drop back in a real slot also has no puff/rigid-body transition.
 from=ui.hud.slot_visual_rect(slot).get_center();var other:int=0 if slot!=0 else 2
 var other_point:Vector2=ui.hud.slot_visual_rect(other).get_center()
 motion(from);button(from,true);motion(other_point,true);button(other_point,false);await frames(3)
 assert(food.slot==other and not food.body.visible and puffs_for(fid).is_empty())
 from=other_point;to=valid_food_drop(food)
 motion(from);button(from,true);motion(to,true);await frames(3)
 verify_flat("pocket",food.id,to)
 button(to,false);assert(food.slot<0 and food.body.visible and food.body.get_rid()==fid and food.model==fm and puffs_for(fid).size()==1)
 initial_y=food.body.global_position.y;await capture_drop(ceili(hz*.85),"food-drop")
 assert(food.body.global_position.y<initial_y-.015 and puffs_for(fid).is_empty())
 # Once already spatial, the physical food stays a native mesh while
 # dragged; an invalid world drop restores the real body with no puff.
 from=Vector2.INF
 for dy:float in [0.,.04,.08,-.02]:
  var screen:Vector2=w.camera.unproject_position(food.body.global_position+Vector3.UP*dy)
  if pocket.pointed(screen)==food.id:from=screen;break
 assert(from.is_finite() and pocket._reachable(food))
 to=from+Vector2(65.,-12.);motion(from);button(from,true);motion(to,true);await frames(3)
 verify_preview("pocket",fm,to);assert(food.body.get_rid()==fid and not ui.hud.native_flat_drag)
 motion(invalid,true);button(invalid,false);await frames(3)
 assert(food.slot<0 and food.body.visible and food.model==fm and puffs_for(fid).is_empty())
 tap(KEY_I);await frames(3)
 # Existing cursor authority only; same living creature swings around
 # the picked point, but real body stays on original support until drop.
 var d:Node=g.direct_hack;d.flags.HACK_VIA_CURSOR=true;d.flags.DRAG_ENTITIES=true;d.flags.DRAG_PLAYER=true
 g.select_tool("wand");await frames(2)
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX
 var at:=Vector3.INF
 for radius:float in [.8,1.05,1.3]:
  for i in 12:
   var angle:=TAU*float(i)/12.;var q:Vector3=w.player.global_position+Vector3(cos(angle)*radius,0.,sin(angle)*radius)
   q.y=w.stage.height_at(Vector2(q.x,q.z),-4.)
   if fox.release_at(q):at=q;break
  if at.is_finite():break
 assert(at.is_finite());fox.relocate_local(at);await frames(hz/2)
 from=Vector2.INF
 for dy:float in [.38,.24,.55,.12]:
  var pt:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*dy)
  if g.cursor_ray(pt,1|2|4).get("collider")==fox:from=pt;break
 assert(from.is_finite());var origin:Vector3=fox.global_position;var original:Transform3D=fox.model.transform;var frid:RID=fox.get_rid()
 to=from+Vector2(65.,-15.);motion(from);button(from,true);motion(to,true);await frames(3)
 assert(d.dragging_subject(fox) and d.drag.visual==fox.model and d.drag.swing.angle.length()>.015 and fox.global_position.distance_to(origin)<.02)
 await capture(hz if hz==30 else hz/2,"fox",to,to+Vector2(75.,0.),"entity")
 motion(invalid,true);button(invalid,false);await frames(3)
 assert(d.drag.is_empty() and fox.get_rid()==frid and fox.global_position.distance_to(origin)<.10 and fox.model.transform.basis.is_equal_approx(original.basis) and not fox.freeze)
 print("PASS flat native UI icons, legal world puff and actual same-body physics, native world item/creature swing ",hz," shell=",is_instance_valid(host))
 quit()
