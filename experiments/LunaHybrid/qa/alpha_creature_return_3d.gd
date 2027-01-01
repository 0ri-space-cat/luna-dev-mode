extends "res://qa/direct_hack_3d.gd"
## Real cursor routes, original native body and model across a live Alpha window.
const Session=preload("res://shell/session_3d.tscn")
var host:Control
var d:Node
var fox:RigidBody3D
var rid:RID
var original_rig:Node3D
var roster:Array
var alpha_roster:Array
var frame_index:=0
func outer(local:Vector2)->Vector2:
 if not is_instance_valid(host):return local
 return host.game_rect().position+local*host.game_rect().size/Vector2(host.game_viewport.size)
func local(outer_point:Vector2)->Vector2:
 if not is_instance_valid(host):return outer_point
 return (outer_point-host.game_rect().position)*Vector2(host.game_viewport.size)/host.game_rect().size
func move_local(point:Vector2,held:=false):motion(outer(point),held)
func button_local(point:Vector2,down:bool):button(outer(point),down)
func sample(point:Vector2,n:=2):
 move_local(point,true);await frames(n)
func captured_frame(folder:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 var location:=proof.path_join(folder);DirAccess.make_dir_recursive_absolute(location)
 await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(location.path_join("%04d.png"%frame_index))==OK);frame_index+=1
func open_alpha():
 var a:RefCounted=host.alpha
 click(a.trash.get_global_rect().get_center());await frames(3);assert(a.bin.visible)
 click(a.app.get_global_rect().get_center());await frames(6)
 assert(a.window.visible and a.scene.prepared and not a.scene.active and not host.frame_runtime.outside)
 alpha_roster=a.scene.entities.list_ids().duplicate()
func assert_identity():
 assert(g.foxes.MEADOWS_FOX==fox and fox.get_rid()==rid and fox.model==original_rig)
 assert(g.foxes.keys()==roster and not fox.stored and not fox.is_queued_for_deletion())
 if is_instance_valid(host):
  assert(not host.frame_runtime.outside and not host.alpha.scene.active and host.alpha.scene.entities.list_ids()==alpha_roster)
func pick()->Vector2:
 for dy:float in [.38,.24,.55,.12]:
  var point:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*dy)
  if ui.is_pointer_over_ui(point) or is_instance_valid(host) and host.creature_drag_alpha_blocks(point):continue
  if g.cursor_ray(point,1|2|4).get("collider")==fox:return point
 return Vector2.INF
func place_fox():
 var bounds:Rect2=w.get_viewport().get_visible_rect()
 var candidate:=Vector3.INF
 for x in range(int(bounds.size.x*.80),int(bounds.size.x*.38),-12):
  for y in range(int(bounds.size.y*.66),int(bounds.size.y*.40),-12):
   var point:=Vector2(x,y)
   if ui.is_pointer_over_ui(point) or is_instance_valid(host) and host.creature_drag_alpha_blocks(point):continue
   var ray:Dictionary=g.cursor_ray(point,1|2|4)
   if ray.is_empty() or not ray.collider is StaticBody3D:continue
   var at:Vector3=ray.position
   if fox.release_at(at):candidate=at;break
  if candidate.is_finite():break
 assert(candidate.is_finite(),"real unoccluded dry fox source")
 fox.relocate_local(candidate);await frames(hz/2)
 assert(pick().is_finite(),"source visible through actual pick ray")
func begin(from:Vector2,to:Vector2):
 move_local(from);button_local(from,true);move_local(to,true);await frames(2)
 assert(d.dragging_subject(fox) and fox.held and fox.freeze and d.drag.visual==original_rig,str([d.drag,from,to]))
 assert_identity()
 if is_instance_valid(host):
  var overlay:RefCounted=host.creature_drag_overlay
  assert(overlay.active() and overlay.visual==original_rig and original_rig.get_parent()==overlay.stage)
  var expected:=outer(w.camera.unproject_position(original_rig.global_position))
  var displayed:Vector2=overlay.camera.unproject_position(original_rig.global_position)
  assert(displayed.distance_to(expected)<2.5,str([displayed,expected]))
func valid_points(from:Vector2)->Array[Vector2]:
 var found:Array[Vector2]=[];var bounds:Rect2=w.get_viewport().get_visible_rect()
 for x in range(90,int(bounds.size.x)-70,20):
  for y in range(100,int(bounds.size.y)-90,20):
   var q:=Vector2(x,y)
   if q.distance_to(from)>24. and d._drag_destination(q).is_finite():found.append(q)
 assert(not found.is_empty(),"no legal motion point")
 found.sort_custom(func(a,b):return a.distance_to(from)<b.distance_to(from))
 return found
func first_motion(from:Vector2)->Vector2:
 # Actual capture may start at an invalid preview; only a true release commits.
 for offset in [Vector2(31,0),Vector2(-31,0),Vector2(0,31),Vector2(0,-31)]:
  var q:Vector2=from+offset
  if not is_instance_valid(host) or not host.creature_drag_alpha_blocks(q):return q
 return from+Vector2(40,0)
func normal_drop():
 var source:=fox.global_position;var from:=pick();assert(from.is_finite())
 await begin(from,first_motion(from))
 var points:=valid_points(from)
 var to:Vector2=points[mini(points.size()-1,4)];await sample(to)
 var expected:Vector3=d._drag_destination(to);assert(expected.is_finite())
 assert(fox.global_position.distance_to(source)<.03);button_local(to,false);await frames(ceili(hz*.25))
 assert(not d.dragging_subject(fox) and fox.global_position.distance_to(expected)<.10 and not fox.freeze and not fox.held)
 assert(original_rig.get_parent()==fox);assert_identity()
 if is_instance_valid(host):assert(not host.creature_drag_overlay.active())
 await screenshot("01-normal-real-drop")
func perform_return(expected:Vector3,source:Vector3,over:Vector2,folder:String):
 frame_index=0
 button_local(over,false)
 assert(d.creature_returning() and d.dragging_subject(fox) and fox.freeze and fox.held and fox.global_position.distance_to(source)<.03)
 assert((not expected.is_finite() and not Vector3(d.drag.return_dest).is_finite()) or Vector3(d.drag.return_dest).distance_to(expected)<.025,str([expected,d.drag.return_dest]))
 var target:Vector3=d.drag.return_to.origin
 var previous:=original_rig.global_position.distance_to(target)
 assert(previous>.025,"visibly travels instead of snap")
 var count:=0;var intermediate:=false
 await captured_frame(folder)
 for i in ceili(hz*.65):
  await physics_frame
  if d.creature_returning():
   assert(fox.global_position.distance_to(source)<.04 and original_rig.get_parent()==host.creature_drag_overlay.stage)
   var dist:=original_rig.global_position.distance_to(target)
   if dist<previous-.005 and dist>.015:intermediate=true
   if count>0:assert(dist<=previous+.06,str([dist,previous]))
   previous=dist;count+=1
  await captured_frame(folder)
  if not d.creature_returning():break
 await frames(ceili(hz*.25))
 assert(intermediate and count>=ceili(hz*.16),"visible multi-frame easing")
 assert(not d.dragging_subject(fox) and not host.creature_drag_overlay.active() and original_rig.get_parent()==fox)
 assert(not fox.freeze and not fox.held and fox.global_position.distance_to(expected if expected.is_finite() else source)<.11)
 assert_identity()
func alpha_rejected():
 var source:=fox.global_position;var from:=pick();assert(from.is_finite())
 await begin(from,first_motion(from))
 var points:=valid_points(from);var point:Vector2=points[mini(points.size()-1,4)]
 await sample(point);assert(not d.drag.last_legal.is_empty())
 var expected:Vector3=d.drag.last_legal[-1].world
 var over:=local(host.alpha.content_rect().get_center());assert(host.creature_drag_alpha_blocks(over))
 frame_index=0
 for i in ceili(hz*.28):
  move_local(point.lerp(over,float(i+1)/ceili(hz*.28)),true);await frames(1)
  await captured_frame("02-enter-window")
 assert(d.dragging_subject(fox) and host.creature_drag_overlay.active())
 expected=d._last_creature_point()
 assert(expected.is_finite())
 await screenshot("02-creature-above-alpha")
 await perform_return(expected,source,over,"03-return-from-alpha")
 await screenshot("03-returned")
func resized_window_rejected():
 var a:RefCounted=host.alpha;var pos:Vector2=a.window.position;var extent:Vector2=a.window.size
 var source:=fox.global_position;var from:=pick();assert(from.is_finite())
 await begin(from,first_motion(from))
 var points:=valid_points(from);var first:Vector2=points[0];var second:=Vector2.INF
 # Find two physically legal samples with enough separation to cover only
 # the later one using the real moved and resized window geometry.
 for q in points:
  if q.distance_to(first)>95.:
   second=q;break
 assert(second.is_finite(),"two distinct legal points")
 await sample(first);var old:Vector3=d.drag.last_legal[-1].world
 await sample(second);var newer:Vector3=d.drag.last_legal[-1].world
 assert(newer.distance_to(old)>.1)
 var second_outer:=outer(second);var foot_outer:=outer(d._drag_foot_screen(second))
 var spanning:=Rect2(second_outer,Vector2.ZERO).expand(foot_outer).grow(20.)
 a.window.position=spanning.position-Vector2(0.,30.);a.window.size=spanning.size+Vector2(0.,30.);a.content.size=spanning.size;a.window.queue_redraw()
 await frames(3)
 assert(host.creature_drag_alpha_blocks(second) and not host.creature_drag_alpha_blocks(first))
 assert(not d._is_historic_creature_point(newer))
 var expected:Vector3=d._last_creature_point()
 assert(expected.distance_to(old)<.025,str([expected,old,newer]))
 await screenshot("04-moved-resized-window")
 await perform_return(expected,source,second,"05-return-after-window-movement")
 a.window.position=pos;a.window.size=extent;a.content.size=extent-Vector2(0.,30.);a.window.queue_redraw();await frames(2)
func no_new_point():
 var source:=fox.global_position;var from:=pick();assert(from.is_finite())
 var over:=local(host.alpha.content_rect().get_center())
 await begin(from,over)
 assert(d.drag.last_legal.is_empty())
 await perform_return(Vector3.INF,source,over,"06-return-to-original")
func obstruction_rejected():
 var source:=fox.global_position;var from:=pick();assert(from.is_finite())
 await begin(from,first_motion(from))
 var points:=valid_points(from);var far:=Vector2.INF
 for idx in range(points.size()-1,-1,-1):
  var q:Vector2=points[idx];var at:Vector3=d._drag_destination(q)
  if at.is_finite() and at.distance_to(source)>.65:
   far=q;break
 assert(far.is_finite())
 await sample(far);var blocked:Vector3=d.drag.last_legal[-1].world
 var box:=StaticBody3D.new();box.collision_layer=8;w.add_child(box);var col:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(.34,1.2,.34);col.shape=shape;box.add_child(col);box.global_position=blocked+Vector3.UP*.60;await frames(3)
 assert(not d._is_historic_creature_point(blocked))
 var over:=local(host.alpha.content_rect().get_center());await sample(over)
 var expected:Vector3=d._last_creature_point();assert(not expected.is_finite() or expected.distance_to(blocked)>.1)
 await perform_return(expected,source,over,"07-occupied-point-refused")
 box.queue_free();await frames(2)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_ALPHA_CREATURE_PROOF")
 var shell:=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell:
  host=Session.instantiate();host.preferences_path="user://alpha_creature_return_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
  assert(host.set_display_mode("WINDOWED"))
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w
 g=w.gameplay;ui=g.hud;p=g.pockets;d=g.direct_hack
 d.flags.DRAG_ENTITIES=true;d.flags.DRAG_PLAYER=true;d.flags.HACK_VIA_CURSOR=true
 if shell:d.flags.WINDOW_LIMIT=false
 g.select_tool("wand")
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false);b.capture()
 fox=g.foxes.MEADOWS_FOX;rid=fox.get_rid();original_rig=fox.model;roster=g.foxes.keys()
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz)
 if shell:await open_alpha()
 await place_fox();await normal_drop()
 if shell:
  await alpha_rejected()
  await resized_window_rejected()
  await no_new_point()
  await obstruction_rejected()
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 else:
  var from:=pick();var source:=fox.global_position;await begin(from,first_motion(from))
  move_local(Vector2(200.,25.),true);button_local(Vector2(200.,25.),false);await frames(4)
  assert(not d.dragging_subject(fox) and fox.global_position.distance_to(source)<.10 and original_rig.get_parent()==fox);assert_identity()
 print("PASS original creature drag legal/invalid, exact RID and model, Alpha no entity/actor transfer, foreground projection, real eased rollback, moved/resized Alpha and newly occupied history; ",hz," shell=",shell)
 quit()
