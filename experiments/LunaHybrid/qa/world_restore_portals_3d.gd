extends "res://qa/portable_profile_clones_3d.gd"
const Restore=preload("res://mechanics/world_restore_3d.gd")
const PortalHistory=preload("res://mechanics/temporal_portals_3d.gd")
const PortalProfile=preload("res://mechanics/profile_portal_state_3d.gd")
var pair:Node
class FaultCore extends Restore:
 var fail_once:=true
 func _matches(plan:Dictionary)->bool:
  if fail_once:fail_once=false;return false
  return super._matches(plan)
func _history_quiet():
 var core:RefCounted=g.world_history.restore_core
 for i in hz*5:
  var raw:Dictionary=core.capture()
  if not raw.is_empty() and not core._validate(raw).is_empty():return
  await frames(1)
 assert(false,"temporal quiet state failed: "+str([core.last_rejection,PortalProfile.calm(pair),pair.player_transit.return_mouth,pair.player_transit.reentry_armed,pair.player_transit.active(),pair.locks,pair.reservations,w.portal_flight,w.player.position,w.player.is_on_floor(),g.camera_runtime.mode]))
func _checkpoint(mask:int)->Dictionary:
 await _history_quiet();await frames(hz)
 var chosen:Dictionary=g.world_history.checkpoint(.45)
 assert(not chosen.is_empty() and chosen.state.core_restore_ready,str(chosen))
 var mouths:Array=chosen.state.core.temporal_portals.state.mouths
 assert(int(not mouths[0].is_empty())+2*int(not mouths[1].is_empty())==mask)
 return chosen
func _portal_anchor(p:Vector3)->Vector3:
 p.y=w.stage.height_at(Vector2(p.x,p.z),-4.);return p
func _mouth(at:Vector3,slot:int):
 var pos:Vector2=w.camera.unproject_position(at)
 assert(not ui.is_pointer_over_ui(pos),str([pos,at]))
 var probe:Dictionary=pair.candidate(pos)
 assert(not probe.is_empty() and probe.valid,str([probe,pos,at]))
 motion(pos);button(pos,true,MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT);button(pos,false,MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT)
 assert(g.world_history.restore_core.capture().is_empty(),"airborne opening shot checkpoint allowed")
 await frames(hz*2);assert(pair.portal_ready(slot))
func _views(slot:int,label:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 var im:Image=pair.viewports[slot].get_texture().get_image();assert(im!=null and not im.is_empty())
 var distinct:Dictionary={}
 for y in range(0,im.get_height(),12):
  for x in range(0,im.get_width(),12):distinct[im.get_pixel(x,y).to_html()]=true
 assert(distinct.size()>30,"Must be an actual live other-region camera view")
 assert(im.save_png(proof.path_join(label+".png"))==OK)
func _open_camera_follow():
 if g.camera_runtime.mode=="FOLLOW":return
 # The same real Camera input restores the authored first-visit lock.
 for px:Vector2 in [Vector2(900.,680.),Vector2(330.,680.),Vector2(800.,620.),Vector2(430.,665.)]:
  var at:=_portal_anchor(Lake.ground_point(px))
  if at.distance_to(w.lake.gate_point())>1.5 and w.stage.is_walkable(at):
   await _ground(at);break
 g.select_tool("camera");await frames(3);tap(KEY_E);await frames(4)
 assert(g.camera_runtime.mode=="FOLLOW",str([g.active_tool,g.camera_runtime.mode,w.player.position]))
 g.select_tool("wand");await frames(3)
func _same_visual(old:Array):
 assert(pair.surfaces==old[0] and pair.materials==old[1] and pair.cameras==old[2] and pair.viewports==old[3])
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PORTAL_HISTORY_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();pair=g.portals
 # Preserve physical actor identities; move only through actual fixtures
 # to safe dry floor positions before exercising real portal-gun input.
 var i:=0
 for b:RigidBody3D in g.foxes.values():
  await move_fox(b,Stage.ground_point(Vector2(400.+i*62.,565.)));i+=1
 await _ground(_portal_anchor(Stage.ground_point(Vector2(620.,515.))))
 var h:Node=g.world_history;var empty:=await _checkpoint(0)
 var visuals:Array=[pair.surfaces.duplicate(),pair.materials.duplicate(),pair.cameras.duplicate(),pair.viewports.duplicate()]
 var player_rid:RID=w.player.get_rid()
 g.select_tool("portal-gun");await frames(3)
 var a:=_portal_anchor(Stage.ground_point(Vector2(638.,455.)));await _mouth(a,0)
 g.select_tool("wand");await frames(4)
 var single:=await _checkpoint(1);var blue_rid:RID=pair.mouths[0].surface
 await screenshot("01-real-single-meadow")
 # Actual gate switch keeps first mouth in Meadows. The second aperture
 # is seated through real aim/fire in the genuine Lake collision world.
 await _travel();assert(w.lake.inside and pair.pair_mask()==1)
 await _open_camera_follow();assert(g.camera_runtime.mode=="FOLLOW")
 g.select_tool("portal-gun");await frames(3)
 var r:Rect2=ui.hud.portal_size_rect();click(r.position+Vector2(r.size.x*.13,r.size.y*.5));await frames(3);assert(pair.aim_scale<1.)
 var lake_exit:=_portal_anchor(Lake.ground_point(Vector2(310.,585.)));await _mouth(lake_exit,1)
 assert(pair.pair_ready() and pair.mouths[0].stage==w.lake.meadow and pair.mouths[1].stage==w.lake.cave)
 g.select_tool("wand");await frames(4)
 var linked:=await _checkpoint(3);var orange_rid:RID=pair.mouths[1].surface
 var linked_state:Dictionary=linked.state.core.temporal_portals.duplicate(true)
 await screenshot("02-real-cross-region-pair");await _views(1,"02a-real-view-meadow-from-lake")
 # A forged mutable raw snapshot cannot change a real plane or shot.
 var forged:Dictionary=linked.state.core.duplicate(true);forged.temporal_portals.state.mouths[0].center=[999.,0.,999.]
 assert(not h.restore_core.restore(forged) and h.restore_core.last_rejection=="temporal_portal_topology")
 assert(pair.pair_ready() and pair.mouths[0].surface==blue_rid)
 # Actual X closes both optical surfaces, no fictitious portal remains.
 g.select_tool("portal-gun");await frames(3);tap(KEY_X);await frames(hz);assert(pair.pair_mask()==0)
 g.select_tool("wand");await frames(4);await _history_quiet()
 await screenshot("03-real-closed-pair")
 assert(not h.restore_core.restore(linked.state.core) and h.restore_core.last_rejection=="temporal_portal_topology")
 var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds
 var old_presentation:Dictionary=PortalHistory.presentation(pair)
 # Separate immutable witness verifies slot identity independent of encoded
 # state. A corrupt process witness must be refused without mutation.
 for row:Dictionary in h._records:
  if row.stamp!=linked.stamp:continue
  var witness:Variant=row.witnesses["PORTAL:0"];row.witnesses["PORTAL:0"]=["forged"]
  assert(not h.restore_checkpoint(linked) and h.last_restore_rejection=="portal_witness")
  row.witnesses["PORTAL:0"]=witness;break
 # Deliberately fail the real commit path, then require exact native
 # presentation and logical state rollback, including hidden slot poses.
 var original_core:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(linked) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001 and pair.pair_mask()==0)
 _same_visual(visuals);assert(PortalHistory.presentation(pair)==old_presentation)
 h.restore_core=original_core;await frames(4);await _history_quiet()
 linked.state.core.temporal_portals.state.mouths[0].center=[999.,0.,999.] # caller copy intentionally ignored
 assert(h.restore_checkpoint(linked),h.last_restore_rejection)
 assert(pair.pair_ready() and pair.mouths[0].surface==blue_rid and pair.mouths[1].surface==orange_rid and pair.shot_serial==int(linked_state.state.shot_serial))
 _same_visual(visuals);assert(w.player.get_rid()==player_rid and w.lake.inside)
 assert(PortalHistory._canon(PortalHistory.capture(pair))==PortalHistory._canon(linked_state))
 await frames(4);await screenshot("04-restored-native-linked-pair");await _views(1,"04a-restored-live-other-region-view")
 # Walk physically into the restored Lake floor aperture. Its real delay,
 # native crossing and original player identity remain unchanged.
 await _ground(lake_exit+Vector3.BACK*.95)
 var before:int=pair.traversal_count;var saw_transit:=false;Input.action_press("walk_forward")
 for j in hz*8:
  await physics_frame
  if pair.player_transit.active():
   saw_transit=true;assert(h.restore_core.capture().is_empty())
  if pair.traversal_count>before:break
 Input.action_release("walk_forward");await process_frame
 assert(saw_transit and pair.traversal_count==before+1 and not w.lake.inside and w.player.get_rid()==player_rid and w.player.global_position.distance_to(a)<.9,str([pair.last_rejection,pair.last_travel,w.player.global_position]))
 await screenshot("05-actual-restored-traversal")
 # Move away from the floor aperture; pending reentry/locks are strictly
 # not a quiet state. Then the earlier single and empty immutable states
 # remove later mouths without ever allocating a new visual/collision.
 Input.action_press("walk_back");await frames(hz*2);Input.action_release("walk_back");await frames(hz/2)
 # A genuine floor rebound can return through the still-open pair. If
 # its normal Lake opening shot locked the camera, release it normally.
 for wait_tick in hz*7:
  if PortalProfile.calm(pair) and w.player.is_on_floor() and w.portal_flight<=0.:break
  await frames(1)
 assert(PortalProfile.calm(pair) and w.player.is_on_floor())
 if w.lake.inside:await _open_camera_follow()
 await _history_quiet()
 single.branch=h.branch;assert(h.restore_checkpoint(single),h.last_restore_rejection)
 assert(pair.pair_mask()==1 and pair.mouths[0].surface==blue_rid and not pair.surfaces[1].visible);_same_visual(visuals)
 await frames(4);await screenshot("06-restored-single")
 await _history_quiet();empty.branch=h.branch;assert(h.restore_checkpoint(empty),h.last_restore_rejection)
 assert(pair.pair_mask()==0 and not pair.surfaces[0].visible and not pair.surfaces[1].visible);_same_visual(visuals)
 assert(w.player.get_rid()==player_rid)
 await screenshot("07-restored-no-apertures")
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable settled portal topology single/pair/empty, actual cross-region traversal, same static collider RID and persistent optics, raw/witness refusal, exact rollback, transit guard ",hz," shell=",shell)
 quit()
