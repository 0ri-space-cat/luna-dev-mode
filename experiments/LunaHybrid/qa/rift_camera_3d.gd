extends "res://qa/artifact_custody.gd"
const Stage=preload("res://world/hybrid_stage.gd")
const Session=preload("res://shell/session_3d.tscn")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
const RiftProfile=preload("res://mechanics/rift_camera_profile_3d.gd")
const Restore=preload("res://mechanics/world_restore_3d.gd")
class FaultCore extends Restore:
 var fail_once:=true
 func _matches(plan:Dictionary)->bool:
  if fail_once:fail_once=false;return false
  return super._matches(plan)
var host:Node
var rift:Node
var builder:Node
var staged:Dictionary={}
var path:=""
func outer(at:Vector2)->Vector2:return at+host.frame.position if is_instance_valid(host) else at
func motion(p:Vector2,held:=false):super.motion(outer(p),held)
func button(p:Vector2,down:bool,canceled:=false):super.button(outer(p),down,canceled)
func select_tool(id:String):
 await open_ring();click(ui.hud.screen(ui.hud.wheel_center()));await frames(2);assert(ui.hud.catalog_open)
 var i:int=ui.hud.catalog_tools().find(id);assert(i>=0)
 var size:Vector2=w.get_viewport().get_visible_rect().size
 click(size*.5+(ui.hud.catalog_tile(i).get_center()-Hud.DESIGN*.5)*ui.hud.vitals_scale(size));await frames(3)
 assert(g.active_tool==id)
func checkpoint()->Dictionary:
 for i in hz*4:
  var h:Node=g.world_history
  var c:Dictionary=h.restore_core.capture()
  if not c.is_empty() and not h.restore_core._validate(c).is_empty():
   await frames(hz+2)
   var selected:Dictionary=h.checkpoint(.1)
   if not selected.is_empty() and selected.state.core_restore_ready:return selected
  await frames(1)
 assert(false,g.world_history.restore_core.last_rejection);return {}
func dip_point()->Vector2:return w.camera.unproject_position(rift.origin+Vector3.UP*.68)
func camera_tile()->Vector2:
 if not ui.hud.catalog_open:
  if not ui.hud.wheel_open:await open_ring()
  click(ui.hud.screen(ui.hud.wheel_center()));await frames(2)
 assert(ui.hud.catalog_open)
 var idx:int=ui.hud.catalog_tools().find("camera");assert(idx>=0)
 var size:Vector2=w.get_viewport().get_visible_rect().size
 return size*.5+(ui.hud.catalog_tile(idx).get_center()-Hud.DESIGN*.5)*ui.hud.vitals_scale(size)
func close_menus():
 if ui.hud.catalog_open or ui.hud.wheel_open:tap(KEY_ESCAPE);await frames(8)
 if ui.hud.catalog_open or ui.hud.wheel_open:tap(KEY_ESCAPE);await frames(3)
 assert(not ui.hud.catalog_open and not ui.hud.wheel_open)
func begin_dip():
 var from:Vector2=await camera_tile()
 motion(from);button(from,true);motion(dip_point(),true);await frames(3)
func end_dip():
 button(dip_point(),false);await frames(3);assert(inv.dragging_id.is_empty() and rift.lease.is_empty());await close_menus()
func observe_stage():
 var sg:Node=builder.staging_game;var rr:Dictionary=sg.inventory.records.camera
 staged={"body":rr.body.get_rid(),"model":rr.model.get_instance_id(),"state":sg.rift_camera.snapshot(),"camera":sg.camera_runtime.mode,"isolated":sg.world.get_world_3d()!=w.get_world_3d(),"carried":rr.carried}
func wait_action(after:int,limit:=7.):
 for i in ceili(hz*limit):
  if rift.actions>after:return
  await frames(1)
 assert(false,"no actual camera rift pulse")
func gameplay_debug()->Array:return [g.modal(),g.eyes_open(),g.active_tool,ui.hud.wheel_open,ui.hud.catalog_open,inv.carried("camera"),w.player.is_on_floor()]
func native(r:Dictionary)->Array:return [r.body.get_rid(),r.model.get_instance_id()]
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CAMERA_RIFT_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://camera_rift_qa_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;inv=g.inventory;ui=g.hud;rift=g.rift_camera
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 assert(rift.ready_geometry and rift.origin.distance_to(Stage.ground_point(Vector2(530,440)))<.00001)
 await select_tool("camera")
 var r:Dictionary=inv.records.camera;var identity:=native(r);var body_pose:Transform3D=r.body.global_transform
 # Mere cursor contact, and a physical drag from outside reach, cannot infect.
 motion(dip_point());await frames(4);assert(rift.state.is_empty())
 assert(w.player.global_position.distance_to(rift.origin)>inv.REACH)
 await begin_dip();assert(rift.lease.is_empty() and rift.state.is_empty());tap(KEY_ESCAPE);button(dip_point(),false);await frames(3);await close_menus()
 tap(KEY_SPACE);await frames(3);assert(not w.player.is_on_floor())
 await begin_dip();assert(not w.player.is_on_floor() and rift.lease.is_empty() and rift.state.is_empty())
 tap(KEY_ESCAPE);button(dip_point(),false);await frames(3);await close_menus()
 for i in hz*4:
  if w.player.is_on_floor():break
  await frames(1)
 assert(w.player.is_on_floor())
 # Walk normally on the authored dry meadow to the original rift location.
 Input.action_press("walk_forward");Input.action_press("walk_left")
 for i in hz*5:
  if w.player.global_position.distance_to(rift.origin)<inv.REACH*.70:break
  await frames(1)
 Input.action_release("walk_forward");Input.action_release("walk_left");await frames(6)
 assert(w.player.global_position.distance_to(rift.origin)<inv.REACH and w.player.is_on_floor(),str([w.player.global_position,rift.origin,g.click_goal]))
 var before:=await checkpoint()
 await shot("01-real-authored-rift")
 await begin_dip()
 assert(not rift.lease.is_empty() and rift._contact() and not rift.state.is_empty(),"real native exposure "+str([inv.dragging_id,inv.candidate_id,ui.hud.dragged_item,ui.hud.drag_screen,dip_point(),rift._ray_to_plane(dip_point()),rift._reachable(rift._ray_to_plane(dip_point())),rift._near(rift._ray_to_plane(dip_point())),ui.hud.hit(dip_point()),rift.lease.is_empty(),rift._contact(),rift.state,w.player.global_position,gameplay_debug()]))
 assert(rift.lease.model==r.model and rift.lease.body==r.body and native(r)==identity and r.body.is_visible_in_tree() and r.model.is_visible_in_tree() and not ui.hud.native_flat_drag)
 assert(r.carried and r.body.freeze and r.body.collision_layer==0 and r.body.global_position.distance_to(body_pose.origin)>.1)
 assert(g.world_history.restore_core.capture(true).is_empty(),"transient physical dip cannot be saved")
 await shot("02-real-same-camera-inside-tear")
 await end_dip()
 assert(r.carried and native(r)==identity and not r.body.visible and r.body.global_transform.is_equal_approx(body_pose) and r.model.get_parent()==w.girl.rig)
 var initial_remaining:float=rift.state.remaining
 await begin_dip();assert(rift.infections==1 and float(rift.state.remaining)<initial_remaining);await end_dip()
 tap(KEY_SPACE);await frames(3);assert(not w.player.is_on_floor() and not rift._visible_source())
 for i in hz*4:
  if w.player.is_on_floor():break
  await frames(1)
 assert(w.player.is_on_floor())
 key(KEY_V,true);await frames(3);assert(not g.eyes_open())
 var initial_pulse:int=rift.state.pulse
 for i in hz*7:
  if int(rift.state.pulse)>initial_pulse:break
  await frames(1)
 assert(rift.actions==0 and not rift.state.has("sequence"))
 key(KEY_V,false);await frames(3);assert(g.eyes_open())
 await wait_action(0)
 assert(g.camera_runtime.mode=="LOCKED" and rift.state.sequence.step==1)
 assert(float(rift.state.delay)>=.82-1./hz and float(rift.state.delay)<=1.08+1./hz)
 await shot("03-original-corrupted-camera-lock")
 tap(KEY_SPACE);await frames(3);assert(not w.player.is_on_floor() and rift._visible_source())
 for i in hz*4:
  if w.player.is_on_floor():break
  await frames(1)
 assert(w.player.is_on_floor())
 # A real opened ring is a transient busy emitter, not a lost source. F6
 # consumes one pacing RNG draw and then retries .22s, preserving phase.
 await open_ring();assert(gameplay_debug()[0] and rift._scene_available() and not rift._visible_source())
 var retry_pulse:int=rift.state.pulse;var retry_step:int=rift.state.sequence.step;var retry_seed:int=rift.state.seed;var retry_actions:int=rift.actions
 for i in hz*2:
  if int(rift.state.pulse)>retry_pulse:break
  await frames(1)
 assert(int(rift.state.pulse)==retry_pulse+1 and rift.actions==retry_actions and int(rift.state.sequence.step)==retry_step and g.camera_runtime.mode=="LOCKED")
 assert(int(rift.state.seed)==(retry_seed*48271)%2147483647 and absf(float(rift.state.delay)-.22)<.055)
 await close_menus();await wait_action(retry_actions)
 assert(g.camera_runtime.mode=="FOLLOW" and int(rift.state.sequence.step)==retry_step+1)
 key(KEY_V,true);await frames(3);assert(not g.eyes_open() and rift._visible_source())
 await wait_action(rift.actions);assert(g.camera_runtime.mode=="LOCKED")
 key(KEY_V,false);await frames(3)
 tap(KEY_I);await frames(3);assert(ui.hud.bag_open)
 click(ui.hud.slot_visual_rect(1).get_center());await frames(3);assert(g.pockets.selected() and g.active_tool=="camera")
 assert(not rift._visible_source()) # actual open bag blocks held emitter
 tap(KEY_I);await frames(3);assert(not ui.hud.bag_open and not g.pockets.selected())
 # Native bag closes the selected slot by design; check the original closed-bag
 # selected pocket contract via its existing validated selection API.
 assert(g.pockets.select_slot(1) and g.pockets.selected() and rift._visible_source())
 await wait_action(rift.actions);assert(g.camera_runtime.mode=="FOLLOW")
 click(ui.hud.tool_center());await frames(3);assert(not g.pockets.selected())
 await wait_action(rift.actions);assert(g.camera_runtime.mode=="LOCKED")
 var locked:=await checkpoint()
 # A raw caller cannot fabricate a prior source or extend its lease.
 var forged:Dictionary=locked.state.core.duplicate(true);forged.rift_tools.states.camera.remaining=60.
 assert(not g.world_history.restore_core.restore(forged,false,true) and g.world_history.restore_core.last_rejection=="rift_camera_witness")
 var profile:=Profile.new();var payload:=profile.capture(g)
 assert(not payload.is_empty(),profile.last_rejection)
 assert(payload.core.rift_tools.states.camera.rift=="MEADOW_PLAYTEST_RIFT")
 path="user://luna_hybrid_profile_qa_camera_rift_%d_%s.json"%[hz,"shell" if is_instance_valid(host) else "direct"]
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=StageBuilder.new();root.add_child(builder);builder.staging_restored.connect(observe_stage)
 var store:=Store.new();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var disk:Dictionary=store.read(Profile.valid_payload,path);assert(not disk.is_empty() and Profile.valid_payload(disk))
 assert(staged.isolated and staged.carried and staged.body!=identity[0] and staged.model!=identity[1] and RiftProfile.same(staged.state,disk.core.rift_tools.states.camera))
 var reread:Dictionary=await builder.validate_disk(g,store,path);assert(not reread.is_empty() and RiftProfile.same(staged.state,disk.core.rift_tools.states.camera),builder.last_rejection)
 var bad:=disk.duplicate(true);bad.core.rift_tools.states.camera.rift="FAKE";assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.core.rift_tools.states.camera.remaining=61.;assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.core.artifacts.erase("camera");assert(not Profile.valid_payload(bad))
 var history:Node=g.world_history;var old:RefCounted=history.restore_core
 var fault:=FaultCore.new();fault.setup(history);history.restore_core=fault
 var current:Dictionary=rift.snapshot()
 assert(not history.restore_checkpoint(before) and history.last_restore_rejection=="postcondition_rollback",history.last_restore_rejection)
 assert(RiftProfile.same(current,rift.snapshot()) and native(r)==identity)
 history.restore_core=old;await frames(6);await checkpoint()
 assert(history.restore_checkpoint(before),history.last_restore_rejection)
 assert(rift.state.is_empty() and g.camera_runtime.mode=="FOLLOW" and native(r)==identity)
 await frames(4);await shot("04-rewind-before-real-dip")
 # Same real camera can be dipped again. Inactive inventory never pulses.
 tap(KEY_SPACE);await frames(3);assert(not w.player.is_on_floor())
 await begin_dip();assert(not w.player.is_on_floor() and rift._contact() and rift.lease.body==r.body and rift.lease.model==r.model and native(r)==identity)
 await shot("04a-real-airborne-reachable-camera-dip")
 await end_dip();assert(rift.infections==2)
 for i in hz*4:
  if w.player.is_on_floor():break
  await frames(1)
 assert(w.player.is_on_floor())
 var sequence_start:int=rift.actions;await wait_action(sequence_start)
 var active_history:=await checkpoint();assert(active_history.state.core.has("rift_tools"))
 var active_native:Dictionary=active_history.state.core.rift_tools.states.camera
 while rift.actions<sequence_start+4:
  var old_action:int=rift.actions;var predicted:float=rift.state.delay;var t:float=g.world_clock.world_seconds
  await wait_action(old_action)
  assert(absf(g.world_clock.world_seconds-t-predicted)<.13)
  assert(float(rift.state.delay)>=.82-1./hz and float(rift.state.delay)<=1.08+1./hz)
 assert(rift.actions>=sequence_start+4 and g.camera_runtime.mode=="FOLLOW")
 await shot("04b-complete-four-real-camera-toggles")
 await select_tool("remote")
 var actions_before:int=rift.actions;await frames(hz*3)
 assert(rift.actions==actions_before and not rift.state.is_empty())
 await select_tool("camera")
 # Throw the same camera physically on an actual dry visible floor.
 var drop:=Vector2.INF
 for radius:float in [.85,1.05,1.25,1.4]:
  for i in 12:
   var a:=TAU*float(i)/12.;var point:Vector3=w.player.global_position+Vector3(cos(a)*radius,0.,sin(a)*radius);point.y=w.stage.height_at(Vector2(point.x,point.z),-4.)
   var screen:Vector2=w.camera.unproject_position(point)
   if inv._surface("camera",screen).is_finite() and not rift._near(rift._ray_to_plane(screen)):drop=screen;break
  if drop.is_finite():break
 assert(drop.is_finite())
 await drag(await camera_tile(),drop);await frames(hz);await close_menus()
 assert(not r.carried and r.body.is_visible_in_tree() and native(r)==identity)
 await wait_action(actions_before);await shot("05-real-loose-camera-chaos")
 await select_tool("remote")
 # The loose camera continues to act independently of the selected slot.
 assert(not r.carried);var last_actions:int=rift.actions
 # Actual visible loose source is permitted independently of Luna airborne.
 tap(KEY_SPACE);await frames(3);assert(not w.player.is_on_floor())
 assert(rift._scene_available() and rift._visible_source())
 await wait_action(last_actions)
 await pickup("camera");assert(native(r)==identity and r.carried)
 await select_tool("remote");await frames(3)
 # Exact original sixty simulation seconds, using existing ordinary clock.
 var remain:float=rift.state.remaining;var started:float=g.world_clock.world_seconds
 assert(g.world_clock.set_pace_scale(0.));await frames(hz);assert(absf(float(rift.state.remaining)-remain)<.05)
 assert(g.world_clock.set_pace_scale(8.))
 for i in 20000:
  if rift.state.is_empty():break
  await physics_frame
 assert(rift.state.is_empty() and g.world_clock.world_seconds-started>=remain-.1 and g.world_clock.world_seconds-started<remain+.3 and g.camera_runtime.mode=="FOLLOW" and native(r)==identity)
 assert(g.world_clock.set_pace_scale(1.));await frames(hz/2)
 await select_tool("camera");tap(KEY_ENTER);await frames(3);assert(g.camera_runtime.mode=="LOCKED")
 tap(KEY_ENTER);await frames(3);assert(g.camera_runtime.mode=="FOLLOW");await shot("06-expired-original-camera")
 await checkpoint()
 assert(not history.restore_core.restore(active_history.state.core,false,true) and history.restore_core.last_rejection=="rift_camera_witness")
 for record:Dictionary in history._records:
  if record.stamp!=active_history.stamp:continue
  var witness:Dictionary=record.witnesses.RIFT_CAMERA;record.witnesses.RIFT_CAMERA={"state":"forged","identity":[]}
  assert(not history.restore_checkpoint(active_history) and history.last_restore_rejection=="rift_camera_witness")
  record.witnesses.RIFT_CAMERA=witness;break
 assert(history.restore_checkpoint(active_history),history.last_restore_rejection)
 assert(RiftProfile.same(active_native,rift.snapshot()) and native(r)==identity and g.camera_runtime.mode==active_native.camera.mode)
 await shot("07-real-rewind-restores-earlier-corruption")
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 print("PASS exact authored native rift camera, real drag contact, same body/model, physical ground and selected source, finite lease, no refresh, STOP, actual staging and immutable rewind, forged refusal and rollback ",hz," shell=",is_instance_valid(host));quit()
