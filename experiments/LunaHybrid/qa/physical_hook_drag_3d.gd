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
func capture(n:int,folder:String,from:Vector2,to:Vector2,subject:String):
 var location:=proof.path_join(folder)
 if not proof.is_empty() and DisplayServer.get_name()!="headless":DirAccess.make_dir_recursive_absolute(location)
 for i in n:
  var t:=float(i)/maxf(1.,float(n-1));var at:=from.lerp(to,smoothstep(0.,1.,t))+Vector2(0.,-23.*sin(PI*t))
  motion(at,true);await physics_frame
  if subject!="entity":assert((ui.physical_drag.position+ui.physical_drag.size*.5).distance_to(at)<.1)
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
 # Real ring selection / invalid drop, authored physical tool remains.
 await open_ring();var from:=wheel_point("remote");var to:=valid_drop("remote")
 var r:Dictionary=inv.record("remote");var rid:RID=r.body.get_rid();var src:Node3D=r.model
 await capture_begin("tool-start",from,to)
 motion(to+Vector2(12.,0.),true);await frames(3);to+=Vector2(12.,0.)
 verify_preview("tool",src,to);assert(inv.carried("remote") and r.body.get_rid()==rid and not r.body.visible)
 await capture(hz if hz==30 else hz/2,"tool",to,to+Vector2(88,0),"tool")
 var invalid:=Vector2(78,75);motion(invalid,true);button(invalid,false);await frames(2)
 assert(inv.carried("remote") and not r.body.visible and ui.physical_drag.owner_key.is_empty() and not ui.hud.native_drag_model and r.model==src)
 # A genuine approved consumable mesh, one existing body, same slot/RID.
 tap(KEY_I);await frames(3);assert(ui.hud.bag_open)
 var food:Dictionary=pocket.records.DONUT;var slot:int=food.slot;var fid:RID=food.body.get_rid();var fm:Node3D=food.model
 from=ui.hud.slot_visual_rect(slot).get_center();to=Vector2(w.get_viewport().get_visible_rect().size)*Vector2(.44,.62)
 await capture_begin("food-start",from,to)
 motion(to+Vector2(12.,0.),true);await frames(3);to+=Vector2(12.,0.)
 verify_preview("pocket",fm,to);assert(food.slot==slot and food.body.get_rid()==fid and not food.body.visible)
 await capture(hz if hz==30 else hz/2,"food",to,to+Vector2(80,0),"food")
 motion(invalid,true);button(invalid,false);await frames(3)
 assert(food.slot==slot and food.body.get_rid()==fid and food.model==fm and not ui.hud.native_drag_model and ui.physical_drag.owner_key.is_empty())
 tap(KEY_I);await frames(3)
 # Existing cursor authority only; same living creature swings around
 # the picked point, but real body stays on original support until drop.
 var d:Node=g.direct_hack;d.flags.HACK_VIA_CURSOR=true;d.flags.DRAG_ENTITIES=true;d.flags.DRAG_PLAYER=true
 g.select_tool("wand");await frames(2)
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX
 var at:Vector3=w.player.global_position+Vector3.RIGHT*.8;at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
 assert(fox.release_at(at));fox.relocate_local(at);await frames(hz/2)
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
 print("PASS original 3D tool/item mesh and actual held creature swing ",hz," shell=",is_instance_valid(host))
 quit()
