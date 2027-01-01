extends "res://qa/authored_maples_3d.gd"
const Restore=preload("res://mechanics/world_restore_3d.gd")
const TreeHistory=preload("res://mechanics/temporal_maples_3d.gd")
const TreeProfile=preload("res://mechanics/profile_maple_state_3d.gd")
class FaultCore extends Restore:
 var fail_once:=true
 func _matches(plan:Dictionary)->bool:
  if fail_once:fail_once=false;return false
  return super._matches(plan)
func _quiet():
 var core:RefCounted=g.world_history.restore_core
 for i in hz*5:
  var raw:Dictionary=core.capture()
  if not raw.is_empty() and not core._validate(raw).is_empty():return
  await frames(1)
 assert(false,"quiet history failed: "+core.last_rejection)
func _checkpoint()->Dictionary:
 await _quiet();await frames(hz)
 var h:Node=g.world_history;var selected:Dictionary=h.checkpoint(.45)
 assert(not selected.is_empty() and selected.state.core_restore_ready and selected.state.core.has("temporal_maples"))
 return selected
func _far():
 var at:=Stage.ground_point(Vector2(640.,455.));w.player.position=at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;g.click_goal=Vector3.INF;await frames(hz/2)
func _same_bodies(identities:Dictionary):
 for id:String in w.maples:
  assert(TreeHistory._identity(w.maples[id])==identities[id] and TreeHistory._body_ok(w.maples[id]))
func _native_capsules():
 for id:String in w.maples:
  var b:Node3D=w.maples[id];var factor:float=b.current_size*b.BASE_SCALE
  var center:Vector3=b.global_position+b.collider.position
  var query:=PhysicsRayQueryParameters3D.create(center-Vector3.FORWARD*(b.stem_radius*factor+.2),center+Vector3.FORWARD*(b.stem_radius*factor+.2),4)
  var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(query)
  assert(hit.get("collider")==b and hit.rid==b.get_rid(),str([id,hit]))
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_MAPLE_HISTORY_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_maple_history_qa_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 for body:RigidBody3D in g.foxes.values():
  body.record.set_parameter("behavior_mode","IDLE");body.record.set_parameter("ai_enabled",false)
 var idx:=0
 for body:RigidBody3D in g.foxes.values():await move_fox(body,Stage.ground_point(Vector2(400.+idx*62.,565.)));idx+=1
 await _far();var h:Node=g.world_history
 var original:=await _checkpoint();var initial:Dictionary=original.state.core.temporal_maples
 var identities:Dictionary=initial.instances;var a:Node3D=w.maples.MEADOWS_MAPLE_ROUND;var b:Node3D=w.maples.MEADOWS_MAPLE_TIERED
 await _native_capsules();await screenshot("01-original-rooted-maples")
 # Real ordinary E/bonk editor, actual native size spring and animated
 # grounded scurry. Neither awake nor settling tree is rewindable.
 await edit_tree(a);g.apply_hack(a.entity_id,{"size":1.1,"color":.19,"is_alive":true})
 assert(h.restore_core.capture().is_empty())
 await frames(ceili(hz*1.7));assert(a.alive and a.rig_active and h.restore_core.capture().is_empty() and a.global_position.distance_to(TreeProfile._pt(initial.state[a.entity_id].position))>.12)
 await screenshot("02-active-maple-not-a-checkpoint")
 await edit_tree(a);g.apply_hack(a.entity_id,{"is_alive":false});assert(h.restore_core.capture().is_empty())
 await frames(hz)
 await edit_tree(b);g.apply_hack(b.entity_id,{"size":.85,"color":.37,"is_alive":true})
 await frames(ceili(hz*1.8));assert(b.alive and h.restore_core.capture().is_empty() and b.global_position.distance_to(TreeProfile._pt(initial.state[b.entity_id].position))>.08)
 await edit_tree(b);g.apply_hack(b.entity_id,{"is_alive":false});await frames(hz)
 await _far();await _quiet()
 var changed:=await _checkpoint();var saved:Dictionary=changed.state.core.temporal_maples.duplicate(true)
 assert(saved.instances==identities and absf(float(saved.state[a.entity_id].size)-1.10)<.001 and absf(float(saved.state[b.entity_id].size)-.85)<.001 and a.hue==.19 and b.hue==.37)
 _same_bodies(identities);await _native_capsules();await screenshot("03-changed-roots-history")
 # Second real edit, no move fixture to modify a tree.
 await edit_tree(a);g.apply_hack(a.entity_id,{"size":.9,"color":.74});assert(h.restore_core.capture().is_empty())
 await edit_tree(b);g.apply_hack(b.entity_id,{"size":1.05,"color":.68});await _far();await _quiet()
 var newer:Dictionary=TreeHistory.capture(w);assert(newer.state!=saved.state)
 await screenshot("04-newer-color-size")
 # Mutable raw data cannot opt into altering physical tree state,
 # including a caller supplying the generic cross_address flag.
 var forged:Dictionary=h.restore_core.capture();forged.temporal_maples.state[a.entity_id].hue=.23
 assert(not h.restore_core.restore(forged) and h.restore_core.last_rejection=="temporal_maple_identity_or_state")
 assert(not h.restore_core.restore(forged,false,true) and h.restore_core.last_rejection=="temporal_maple_identity_or_state")
 forged=h.restore_core.capture();forged.temporal_maples.instances[a.entity_id][0]="123";assert(not h.restore_core.restore(forged,false,true))
 forged=h.restore_core.capture();forged.temporal_maples.state[a.entity_id].position=[0.,-50.,0.];assert(not h.restore_core.restore(forged,false,true))
 # Corrupt independent process witness and confirm selector refuses
 # before mutation. Caller-provided snapshot data is never authority.
 for row:Dictionary in h._records:
  if row.stamp!=changed.stamp:continue
  var key:String="MAPLE:"+a.entity_id;var witness:Variant=row.witnesses[key];row.witnesses[key]=[witness[0],"forged"]
  assert(not h.restore_checkpoint(changed) and h.last_restore_rejection=="maple_witness")
  row.witnesses[key]=witness;break
 # A genuine static collider at the older target root blocks restoration,
 # even with the authentic historical witness. It is not in the snapshot.
 var block:=StaticBody3D.new();block.collision_layer=1;block.collision_mask=0
 var blocker:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.32,.43,.32);blocker.shape=box;block.add_child(blocker);w.add_child(block)
 # Block the historical larger round capsule near its top, beyond the
 # current .9 tree capsule. Keep it out of the other planned bodies.
 block.global_position=TreeProfile._pt(saved.state[a.entity_id].position)+Vector3(.045,1.22,0.)
 await frames(2);var before_block:=TreeHistory.capture(w)
 assert(not h.restore_checkpoint(changed) and h.last_restore_rejection=="temporal_maple_geometry",h.last_restore_rejection)
 assert(TreeHistory.matches(w,before_block))
 block.queue_free();await frames(3);await _quiet();newer=TreeHistory.capture(w)
 var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds;var presentation:=TreeHistory.presentation(w)
 var original_core:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(changed) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001 and TreeHistory.matches(w,newer) and TreeHistory.presentation(w)==presentation)
 _same_bodies(identities);h.restore_core=original_core;await frames(4);await _quiet()
 changed.state.core.temporal_maples.state[a.entity_id].hue=.99
 assert(h.restore_checkpoint(changed),h.last_restore_rejection)
 assert(TreeHistory.matches(w,saved));_same_bodies(identities);await frames(3);await _native_capsules();await screenshot("05-rewound-changed-roots")
 await _quiet();original.branch=h.branch;assert(h.restore_checkpoint(original),h.last_restore_rejection)
 assert(TreeHistory.matches(w,initial) and a.unchanged_root() and b.unchanged_root());_same_bodies(identities);await frames(3);await _native_capsules();await screenshot("06-rewound-original-roots")
 # Same real model can still enter the normal gait after rewind.
 await edit_tree(a);g.apply_hack(a.entity_id,{"is_alive":true});await frames(ceili(hz*1.5))
 assert(a.rig_active and a.alive and str(a.get_rid().get_id())==identities[a.entity_id][1] and h.restore_core.capture().is_empty())
 await screenshot("07-actual-reawakened-after-rewind")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable rooted maple position/scale/hue, same native bodies/RIDs/models/capsules, real E wake/re-root, raw and witness refusal, rollback, renewed gait ",hz," shell=",shell_mode)
 quit()
