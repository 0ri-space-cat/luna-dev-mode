extends "res://qa/wand_upgrade_3d.gd"
const Restore=preload("res://mechanics/world_restore_3d.gd")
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
 assert(false,core.last_rejection)
func _hold_upgrade(seconds:float):
 await _near_body("wand-copy")
 motion(aim_at("wand-copy"))
 var c:Dictionary=inv.records["wand-copy"]
 w.girl.rotation.y=atan2(c.body.global_position.x-w.player.global_position.x,c.body.global_position.z-w.player.global_position.z)
 key(KEY_E,true)
 for i in ceili((seconds+.35)*hz):
  if not ws.upgrade_witness.is_empty():break
  await frames(1)
 key(KEY_E,false)
 assert(not ws.upgrade_witness.is_empty(),str([g.direct_hack.last_bonk,g.direct_hack.last_bonk_failure,g.direct_hack.pending]))
 await frames(hz/2)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1";proof=OS.get_environment("LUNA_WAND_REWIND_PROOF")
 await _fresh();assert(not ws.hack_wand_developer())
 await _travel();assert(w.lake.inside)
 var shoreline:=Lake.shore_y(640.)
 w.player.position=Lake.ground_point(Vector2(640.,shoreline+12.))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
 await frames(hz/3)
 var wet:Vector2=w.camera.unproject_position(Lake.ground_point(Vector2(640.,shoreline-25.)))
 assert(ws._wet_point(wet).is_finite());await drag_wand(wet);await frames(hz)
 if g.camera_runtime.mode=="LOCKED":
  w.player.position=Lake.ground_point(Vector2(430.,665.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
  assert(not w.lake.near_gate())
  g.select_tool("camera");await frames(3);tap(KEY_E);await frames(4)
  assert(g.camera_runtime.mode=="FOLLOW");g.select_tool("wand");await frames(4)
 await _near_body("wand-copy")
 var h:Node=g.world_history
 await _history_quiet();await frames(hz*2)
 var past:Dictionary=h.checkpoint(.5)
 assert(past.state.core_restore_ready and past.state.core.wand_modes=={Pair.ORIGINAL:"PLAYFUL",Pair.DUPLICATE:"PLAYFUL"} and not past.state.core.has("wand_upgrade"))
 var orig:RID=inv.records.wand.body.get_rid();var copy:RID=inv.records["wand-copy"].body.get_rid()
 await _hold_upgrade(6.)
 assert(ws.modes[Pair.DUPLICATE]=="DEVELOPER" and g.direct_hack.discoveries.wand_upgrade)
 await _near_body("wand-copy");motion(aim_at("wand-copy"));tap(KEY_F);await frames(4)
 assert(ws.hack_wand_developer());await _history_quiet()
 var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds;var witness:Dictionary=ws.upgrade_witness.duplicate(true)
 assert(not h.restore_core.restore(past.state.core) and h.restore_core.last_rejection=="unsupported_module_or_mode_change")
 var normal:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(past) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(ws.hack_wand_developer() and ws.upgrade_witness==witness and h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001)
 h.restore_core=normal;await frames(4);await _history_quiet()
 assert(h.restore_checkpoint(past),h.last_restore_rejection)
 assert(inv.records.wand.body.get_rid()==orig and inv.records["wand-copy"].body.get_rid()==copy and ws.retained_body=="wand" and ws.hack_wand_basic() and not ws.hack_wand_developer() and ws.upgrade_witness.is_empty() and ws.modes[Pair.DUPLICATE]=="PLAYFUL" and g.direct_hack.discoveries.wand_upgrade)
 await frames(4);await shot("01-real-upgrade-rewound")
 # Player knowledge survives even though the second physical wand has
 # reverted. The same known secret now needs only the canonical 3 sec.
 await _hold_upgrade(3.)
 assert(ws.modes[Pair.DUPLICATE]=="DEVELOPER" and ws.hack_wand_basic() and not ws.hack_wand_developer() and inv.records["wand-copy"].body.get_rid()==copy)
 await shot("02-repeat-known-upgrade")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable same-pair access rewind, exact rollback, real retained identities and repeat 3s secret knowledge ",hz," shell=",shell_mode);quit()
