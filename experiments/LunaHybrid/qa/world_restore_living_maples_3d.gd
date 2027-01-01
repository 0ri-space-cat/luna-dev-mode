extends "res://qa/world_restore_maples_3d.gd"
var sampled:Dictionary={}
func near_tree(b:Node3D):
 var lead:float=b.heading*.45 if b.alive else 0.
 w.player.position=b.global_position+Vector3(lead,.10,.68);w.player.velocity=Vector3.ZERO;g.click_goal=Vector3.INF
 await frames(hz/4);face(b.global_position-w.player.global_position);await frames(2)
 assert(g.ordinary_hack_reachable(b))
func _real_record()->Dictionary:
 var h:Node=g.world_history
 for i in hz*4:
  await physics_frame
  var state:=TreeHistory.capture(w)
  if state.is_empty():continue
  var hash:=TreeHistory._canon(state).sha256_text()
  sampled[hash]=TreeHistory.presentation(w)
  var chosen:Dictionary=h.checkpoint(.1)
  if chosen.is_empty() or not chosen.state.core_restore_ready:continue
  var key:=TreeHistory._canon(chosen.state.core.temporal_maples).sha256_text()
  if sampled.has(key):return chosen
 assert(false,"No actual historical frame with independently sampled native pose")
 return {}
func _pose(chosen:Dictionary)->Dictionary:return sampled[TreeHistory._canon(chosen.state.core.temporal_maples).sha256_text()]
func _match_pose(expected:Dictionary,id:String):
 var a:Dictionary=TreeHistory.presentation(w)[id];var b:Dictionary=expected[id]
 assert(a.mesh==b.mesh and TreeHistory._canon(a.motion)==TreeHistory._canon(b.motion))
 assert(is_equal_approx(a.gait.phase,b.gait.phase) and is_equal_approx(a.gait.blend,b.gait.blend) and a.gait.direction==b.gait.direction and a.gait.walking==b.gait.walking and absf(a.gait.lift-b.gait.lift)<.00001,str([id,a.gait.phase,b.gait.phase,a.gait.blend,b.gait.blend,a.gait.direction,b.gait.direction,a.gait.walking,b.gait.walking,a.gait.lift,b.gait.lift]))
 assert(a.gait.face[0].is_equal_approx(b.gait.face[0]) and a.gait.face[5]==b.gait.face[5])
 for i in [1,2,3,4,6]:assert(is_equal_approx(float(a.gait.face[i]),float(b.gait.face[i])))
 for i in a.gait.bones.size():
  assert(a.gait.bones[i][0].distance_to(b.gait.bones[i][0])<.00001 and a.gait.bones[i][1].is_equal_approx(b.gait.bones[i][1]) and a.gait.bones[i][2].distance_to(b.gait.bones[i][2])<.00001)
 for i in a.gait.feet.size():
  assert(a.gait.feet[i].distance_to(b.gait.feet[i])<.00001 and a.gait.targets[i].distance_to(b.gait.targets[i])<.00001)
 for i in a.gait.nodes.size():
  assert(a.gait.nodes[i][0]==b.gait.nodes[i][0] and a.gait.nodes[i][1].is_equal_approx(b.gait.nodes[i][1]) and a.gait.nodes[i][2]==b.gait.nodes[i][2])
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_LIVING_MAPLE_HISTORY_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_living_maple_history_qa_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 for body:RigidBody3D in g.foxes.values():
  body.record.set_parameter("behavior_mode","IDLE");body.record.set_parameter("ai_enabled",false)
 var idx:=0
 for body:RigidBody3D in g.foxes.values():await move_fox(body,Stage.ground_point(Vector2(400.+idx*62.,565.)));idx+=1
 await _far();var h:Node=g.world_history;var a:Node3D=w.maples.MEADOWS_MAPLE_ROUND;var b:Node3D=w.maples.MEADOWS_MAPLE_TIERED
 var root_state:=await _checkpoint();var base:Dictionary=root_state.state.core.temporal_maples.instances
 # Real E editor causes native gait, size spring and hue. Keep player away
 # so target capsule preflight is independent of interaction proximity.
 await edit_tree(a);g.apply_hack(a.entity_id,{"size":1.12,"color":.18,"is_alive":true})
 await _far();await frames(hz*2);assert(a.alive and a.portable_motion() and a.gait.walking)
 await edit_tree(b);g.apply_hack(b.entity_id,{"size":.88,"color":.35,"is_alive":true})
 await _far();await frames(hz*2);assert(b.alive and b.portable_motion() and b.gait.walking)
 var walking:=await _real_record();var active:Dictionary=walking.state.core.temporal_maples.duplicate(true);var active_pose:=_pose(walking)
 assert(active.state[a.entity_id].motion.alive and active.state[b.entity_id].motion.alive and active.instances[a.entity_id].size()>base[a.entity_id].size())
 var active_ids:Dictionary=active.instances.duplicate(true)
 await screenshot("01-actual-both-walking")
 # Test real motion rather than an animation-only displacement.
 var pos:Vector3=a.global_position;var travel:=0.;var age:float=a.alive_time
 for i in hz:
  await physics_frame;travel+=pos.distance_to(a.global_position);pos=a.global_position
 assert(travel>.15 and a.alive_time>age+.5)
 # Actual airborne position with stale cached floor cannot be a history
 # checkpoint. Restore its native position before the next simulation tick.
 var ground:Vector3=a.global_position;a.global_position+=Vector3.UP*1.5
 assert(TreeHistory.capture(w).is_empty() and h.restore_core.capture().is_empty())
 a.global_position=ground;a.reset_physics_interpolation();await frames(2);await _quiet()
 var forged:Dictionary=h.restore_core.capture();forged.temporal_maples.state[a.entity_id].motion.phase=.1234
 assert(not h.restore_core.restore(forged,false,true) and h.restore_core.last_rejection=="temporal_maple_identity_or_state")
 forged=h.restore_core.capture();forged.temporal_maples.state[a.entity_id].motion.velocity=[80.,0.,0.]
 assert(not h.restore_core.restore(forged,false,true) and h.restore_core.last_rejection=="temporal_maple_identity_or_state")
 for row:Dictionary in h._records:
  if row.stamp!=walking.stamp:continue
  var id:String="MAPLE:"+a.entity_id;var witness:Variant=row.witnesses[id]
  var bad:Array=witness.duplicate(true);bad[0][-1]="invalid-native-face";row.witnesses[id]=bad
  assert(not h.restore_checkpoint(walking) and h.last_restore_rejection=="maple_witness")
  row.witnesses[id]=witness;break
 # Living->living rewind, including exact independently witnessed bones,
 # eyes, feet and velocity; same real native mesh/skin/skeleton IDs.
 assert(h.restore_checkpoint(walking),h.last_restore_rejection)
 assert(TreeHistory.matches(w,active))
 _match_pose(active_pose,a.entity_id);_match_pose(active_pose,b.entity_id)
 await frames(2);await screenshot("02-rewound-actual-both-walking")
 # Root one tree through actual ordinary E. During real retraction capture
 # is permitted only with permanent floor contact and genuine pose.
 await edit_tree(a);g.apply_hack(a.entity_id,{"is_alive":false});await frames(3)
 assert(a.rig_active and not a.alive and a.portable_motion())
 var settling:=TreeHistory.capture(w);assert(not settling.is_empty() and not settling.state[a.entity_id].motion.alive)
 await screenshot("03-actual-settling")
 await frames(hz);assert(a.quiet_root())
 await edit_tree(b);g.apply_hack(b.entity_id,{"is_alive":false});await frames(hz);assert(b.quiet_root())
 await _far();await _quiet();var rooted:=await _checkpoint()
 var root_pose:=TreeHistory.presentation(w)
 assert(TreeHistory._identity(a)==base[a.entity_id] and TreeHistory._identity(b)==base[b.entity_id])
 # Force postcondition failure while the old live state is dormant:
 # no lost hidden bone/face state or changed explicit/default uniforms.
 walking.branch=h.branch;var seconds:float=g.world_clock.world_seconds;var branch:int=h.branch
 var old_core:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(walking) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(TreeHistory.presentation(w)==root_pose and a.quiet_root() and b.quiet_root() and h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001)
 h.restore_core=old_core;await frames(2);await _quiet()
 assert(h.restore_checkpoint(walking),h.last_restore_rejection)
 assert(TreeHistory.matches(w,active) and TreeHistory._row_identity(a,true)==active_ids[a.entity_id] and TreeHistory._row_identity(b,true)==active_ids[b.entity_id])
 _match_pose(active_pose,a.entity_id);_match_pose(active_pose,b.entity_id)
 await frames(2);await screenshot("04-rewound-roots-to-real-gait")
 # The next actual native ticks resume motion and retain floor contact.
 pos=a.global_position;travel=0.;age=a.alive_time;var grounded_ticks:=0
 for i in hz:
  await physics_frame;travel+=pos.distance_to(a.global_position);pos=a.global_position
  if a.portable_motion():grounded_ticks+=1
 assert(travel>.10 and a.alive_time>age+.5 and grounded_ticks>=hz/2)
 await screenshot("05-resumed-motion")
 # Fault injection in the reverse direction preserves active presentation.
 await _quiet();var living_pose:=TreeHistory.presentation(w);var living:=TreeHistory.capture(w)
 root_state.branch=h.branch;seconds=g.world_clock.world_seconds;branch=h.branch
 fault=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(root_state) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(TreeHistory.matches(w,living) and TreeHistory.presentation(w)==living_pose and h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001)
 h.restore_core=old_core;await frames(2);await _quiet()
 assert(h.restore_checkpoint(root_state),h.last_restore_rejection)
 assert(a.quiet_root() and b.quiet_root() and a.unchanged_root() and b.unchanged_root() and not a.gait.living_face.face.visible and not b.gait.living_face.face.visible)
 _same_bodies(base);await frames(3);await _native_capsules();await screenshot("06-rewound-original-roots")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable grounded living maples, actual native phase/eyes/feet/velocity, same skin/skeleton/RID, wake/root transitions, airborne refusal, rollback both directions ",hz," shell=",shell_mode)
 quit()
