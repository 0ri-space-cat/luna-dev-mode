extends "res://qa/portable_profile_clones_3d.gd"
const Motion=preload("res://mechanics/temporal_luna_motion_3d.gd")
const Restore=preload("res://mechanics/world_restore_3d.gd")
class FaultCore extends Restore:
 var fail_once:=true
 func _matches(plan:Dictionary)->bool:
  if fail_once:fail_once=false;return false
  return super._matches(plan)
func _settle():
 for i in hz*4:
  if w.player.is_on_floor() and w.history_contact_pending<0 and not g.world_history.restore_core.capture().is_empty():return
  await frames(1)
 assert(false,"No actual native floor contact")
func _record()->Dictionary:
 await _settle();await frames(hz);var h:Node=g.world_history
 var row:Dictionary=h.checkpoint(.1);assert(not row.is_empty() and row.state.core_restore_ready and row.state.core.temporal_luna_motion.grounded)
 return row
func _choice(row:Dictionary)->Dictionary:
 var h:Node=g.world_history;var decoded:Dictionary=JSON.parse_string(row.encoded.get_string_from_utf8())
 return {"stamp":row.stamp,"branch":h.branch,"state":decoded}
func _jump_capture(rising:bool)->Dictionary:
 await _settle()
 var h:Node=g.world_history;var lead:=.13 if rising else .33
 for i in hz*3:
  var remain:float=h._next-h.now
  if remain>lead-.017 and remain<=lead+.025:break
  await frames(1)
 assert(absf(h._next-h.now-lead)<.04,str([h._next,h.now,lead]))
 var before:float=h.now;tap(KEY_SPACE);var chosen:Dictionary={}
 for i in hz:
  await frames(1)
  for row:Dictionary in h._records:
   if row.stamp<=before:continue
   var c:=_choice(row)
   if not c.state.core_restore_ready or not c.state.core.has("temporal_luna_motion"):continue
   var m:Dictionary=c.state.core.temporal_luna_motion
   if not m.grounded and (float(m.fields.velocity[1])>0.15 if rising else float(m.fields.velocity[1])<-.15):chosen=c;break
  if not chosen.is_empty():break
 assert(not chosen.is_empty(),str([rising,w.player.global_position,w.player.velocity,h.restore_core.last_rejection]))
 return chosen
func _natural_landing(ground_y:float,need_rise:bool,label:String):
 var y:float=w.player.global_position.y;var before:float=w.player.velocity.y
 await frames(1)
 assert(not w.player.is_on_floor() and w.history_contact_pending<0 and w.player.velocity.y<before)
 if need_rise:assert(w.player.global_position.y>y)
 else:assert(w.player.global_position.y<y)
 await screenshot(label)
 for i in hz*2:
  if w.player.is_on_floor():break
  await frames(1)
 assert(w.player.is_on_floor() and absf(w.player.global_position.y-ground_y)<.08 and absf(w.player.velocity.y)<.1,str([w.player.global_position,w.player.velocity,ground_y]))
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_AIRBORNE_HISTORY_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 var j:=0
 for b:RigidBody3D in g.foxes.values():await move_fox(b,Stage.ground_point(Vector2(400.+j*62.,565.)));j+=1
 await _ground(Stage.ground_point(Vector2(640.,455.)))
 var h:Node=g.world_history;var ids:=Motion.identity(w);var ground_y:float=w.player.global_position.y
 var ground:=await _record();await screenshot("01-actual-ordinary-floor")
 var rise:=await _jump_capture(true);var rising_pose:Dictionary=rise.state.core.temporal_luna_motion.duplicate(true)
 assert(w.magic_jump_kind<0 and w.portal_flight==0.)
 await screenshot("02-actual-space-ascent")
 # A raw unchanged airborne rollback endpoint is valid; changed position,
 # impulse or native pose (even cross-address opt-in) is denied.
 var raw:Dictionary=h.restore_core.capture();assert(not raw.is_empty() and not raw.temporal_luna_motion.grounded)
 var forged:Dictionary=raw.duplicate(true);forged.player.velocity[1]=80.
 assert(not h.restore_core.restore(forged,false,true) and h.restore_core.last_rejection=="temporal_luna_motion")
 forged=raw.duplicate(true);forged.temporal_luna_motion.bones[0][0]=[5.,5.,5.]
 assert(not h.restore_core.restore(forged,false,true) and h.restore_core.last_rejection=="temporal_luna_motion")
 # Actual magic-jump/transit guard remains in effect (no magic content changed).
 w.magic_jump_kind=0;assert(h.restore_core.capture().is_empty());w.magic_jump_kind=-1
 await _settle()
 var fall:=await _jump_capture(false);var falling_pose:Dictionary=fall.state.core.temporal_luna_motion.duplicate(true)
 await screenshot("03-actual-space-descent")
 await _settle();await screenshot("04-actual-landed")
 # Forged independent process witness cannot alter the chosen frame.
 for row:Dictionary in h._records:
  if row.stamp!=fall.stamp:continue
  var mark:Variant=row.witnesses["LUNA_MOTION"];row.witnesses["LUNA_MOTION"]=[mark[0],"forged"]
  assert(not h.restore_checkpoint(fall) and h.last_restore_rejection=="luna_motion_witness")
  row.witnesses["LUNA_MOTION"]=mark;break
 # A real wall collider in the historical capsule volume blocks restore.
 var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0
 var box:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(.20,.20,.20);box.shape=shape;wall.add_child(box);w.add_child(wall)
 var at:=Motion._pt(falling_pose.fields.position);wall.global_position=at+Vector3.UP*.84
 await frames(2);assert(not h.restore_checkpoint(fall) and h.last_restore_rejection=="player_geometry",h.last_restore_rejection)
 wall.queue_free();await frames(3);await _settle()
 var before_pose:=Motion.presentation(w);var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds
 var old_core:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(fall) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(Motion.matches(w,before_pose) and h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001)
 h.restore_core=old_core;await frames(2);await _settle()
 fall.state.core.player.velocity[1]=999.
 assert(h.restore_checkpoint(fall),h.last_restore_rejection);assert(Motion.matches(w,falling_pose) and Motion.identity(w)==ids)
 await _natural_landing(ground_y,false,"05-rewound-descent")
 # Earlier actual jump remains in immutable history. Restore ascent from
 # ground and verify first sweep does not use stale grounded cache.
 rise.branch=h.branch;assert(h.restore_checkpoint(rise),h.last_restore_rejection);assert(Motion.matches(w,rising_pose) and Motion.identity(w)==ids)
 await _natural_landing(ground_y,true,"06-rewound-ascent")
 # Start a new actual Jump, then restore original native ground contact
 # from midair; solver confirms support rather than manufacturing a floor.
 tap(KEY_SPACE);await frames(3);assert(not w.player.is_on_floor())
 var current:=Motion.presentation(w);branch=h.branch;seconds=g.world_clock.world_seconds;ground.branch=h.branch
 fault=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(ground) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(Motion.matches(w,current) and h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001 and Motion.identity(w)==ids)
 h.restore_core=old_core;await frames(2);assert(not w.player.is_on_floor())
 assert(h.restore_checkpoint(ground),h.last_restore_rejection)
 await frames(2);assert(w.player.is_on_floor() and w.history_contact_pending<0 and Motion.identity(w)==ids)
 await screenshot("07-rewound-to-real-floor")
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable ordinary airborne Luna, real Space ascent/descent, same body/rig/capsule, verified exact pose, native first sweep and landing, forged/obstructed/unsupported refusal, rollback both directions ",hz," shell=",shell)
 quit()
