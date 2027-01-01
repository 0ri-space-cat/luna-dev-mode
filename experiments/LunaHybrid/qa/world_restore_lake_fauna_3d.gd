extends "res://qa/world_restore_cross_region_3d.gd"
const Fauna=preload("res://mechanics/temporal_lake_fauna_3d.gd")
func _checkpoint()->Dictionary:
 await _wait_quiet()
 var h:Node=g.world_history;var prior:float=h.now
 for i in hz*4:
  await frames(1)
  var c:Dictionary=h.checkpoint(.1)
  if not c.is_empty() and c.stamp>=prior and c.state.core_restore_ready:return c
 assert(false,"no actual completed subsequent checkpoint: "+h.restore_core.last_rejection);return {}
func _native(b:RigidBody3D)->Array:return Fauna.mark(g,b)
func _place(b:RigidBody3D,at:Vector3):
 b.capture();await frames(3);assert(b.release_at(at));await frames(3)
func _birth(source:RigidBody3D,x:float,number:int,shot_name:String)->RigidBody3D:
 for i in hz*8:
  if float(w.lake.cooldowns.get(source.entity_id,0.))<=0. and w.lake.global_cooldown<=0.:break
  await frames(1)
 assert(w.lake.fauna_count==number-1)
 # Actual existing original transported to verified deep water; the
 # independent Lake tick and real native factory are the ONLY birth path.
 await _place(source,Lake.ground_point(Vector2(x,Lake.shore_y(x)-42.)))
 for i in hz*3:
  if w.lake.fauna_count==number:break
  await frames(1)
 assert(w.lake.fauna_count==number and w.lake.clones.is_empty())
 var born:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  if b.get_meta(&"profile_lake_copy_index",0)==number:born=b;break
 assert(is_instance_valid(born) and w.lake.births.has(born.entity_id) and born.get_meta(&"profile_spawn_parent")==source.entity_id and born.hp==source.hp and born.paint_color==source.paint_color)
 var birth_at:Vector3=born.global_position;var id:String=born.entity_id;var ids:=_native(born)
 assert(not ids.is_empty() and ids[0]!=str(source.get_instance_id()) and ids[1]!=str(source.get_rid().get_id()))
 await screenshot(shot_name)
 assert(g.world_history.restore_core.capture().is_empty())
 await _place(source,Lake.ground_point(Vector2(1020.,665.)))
 for i in hz*12:
  if not w.lake.births.has(id):break
  await frames(1)
 assert(w.lake.births.is_empty() and not w.stage.in_water(born.position) and born.position.distance_to(birth_at)>.3 and not born.has_meta(&"lake_birth_active"),str([w.lake.births,born.position,birth_at]))
 assert(_native(born)==ids and w.lake.fauna_count==number)
 await frames(hz);return born
func _near_body(b:RigidBody3D):
 for dir:Vector3 in [Vector3.BACK,Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD]:
  var at:Vector3=g.floor_point(b.global_position+dir*.85)
  if not at.is_finite() or w.stage.in_water(at) or not w.stage.is_walkable(at):continue
  await _move(at)
  if g._near(b):return
 assert(false,"could not approach actual body")
func _capture_ball(b:RigidBody3D):
 await _near_body(b);g.select_tool("tamagotchi");await frames(3);click(target(b));await frames(ceili(hz*.65));assert(g.capsule==b and b.stored and b.freeze and not b.visible)
func _release_ball():
 assert(is_instance_valid(g.capsule));var b:RigidBody3D=g.capsule
 for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
  var at:Vector3=g.floor_point(w.player.global_position+dir*.85)
  if not at.is_finite() or w.stage.in_water(at) or not b.can_place(at,b.size_current):continue
  click(w.camera.unproject_position(at));await frames(ceili(hz*.65))
  if not is_instance_valid(g.capsule):break
 assert(not is_instance_valid(g.capsule) and not b.stored and b.visible)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_LAKE_FAUNA_HISTORY_PROOF")
 var shell_mode:bool=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_qa_lake_fauna_history_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 await _move(Stage.ground_point(Vector2(640.,455.)))
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 var source:RigidBody3D=g.foxes.MEADOWS_FOX;var source_rid:RID=source.get_rid();var source_model:Node3D=source.model
 source.damage(17);source.begin_recolor(Color("#74d8aa"),.43);await frames(hz*2)
 await _capture_ball(source);g.select_tool("time-button");await frames(hz)
 var h:Node=g.world_history;var meadow:=await _checkpoint();var meadow_serial:int=g.serial
 assert(meadow.state.core.capsule==source.entity_id and w.lake.fauna_count==0)
 await _travel(true);check_region("DUPLICATION_LAKE");await _move(Lake.ground_point(Vector2(520.,665.)))
 g.select_tool("tamagotchi");await frames(3);await _release_ball();await _place(source,Lake.ground_point(Vector2(1020.,665.)))
 g.select_tool("time-button");await frames(hz);var before:=await _checkpoint()
 var initial_order:Array=g.foxes.keys().duplicate();var initial_serial:int=g.serial;var initial_rng:String=str(w.lake.rng.state)
 var c1:=await _birth(source,900.,1,"01-actual-first-birth-water");var id1:String=c1.entity_id;var native1:=_native(c1)
 assert(c1.hp==83 and c1.paint_color==source.paint_color and w.lake.fauna_count==1 and g.serial>initial_serial)
 await _place(c1,Lake.ground_point(Vector2(350.,665.)));await _wait_quiet()
 var one:=await _checkpoint();var saved1:Dictionary=one.state.core.fauna[id1];var one_rng:String=str(w.lake.rng.state)
 await screenshot("02-first-real-fox-settled")
 c1.damage(9);assert(c1.apply_changes({"size":.85,"speed":.8}));await frames(hz*2);await _wait_quiet()
 assert(c1.hp==74 and _native(c1)==native1)
 await screenshot("03-changed-first-native-copy")
 assert(h.restore_checkpoint(one),h.last_restore_rejection)
 assert(_native(c1)==native1 and c1.hp==int(saved1.hp) and absf(c1.size_current-float(saved1.size))<.001 and w.lake.fauna_count==1 and str(w.lake.rng.state)==one_rng)
 await frames(3);await screenshot("04-restored-same-native-body")
 before.branch=h.branch;meadow.branch=h.branch
 # Native capsule custody of a future life makes its removal unsafe.
 await _capture_ball(c1);await _wait_quiet()
 assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="lake_fauna_identity" and g.capsule==c1 and _native(c1)==native1)
 await screenshot("05-captured-future-copy-refusal")
 await _release_ball();await _place(c1,Lake.ground_point(Vector2(350.,665.)));g.select_tool("time-button");await _move(Lake.ground_point(Vector2(520.,665.)));await _wait_quiet()
 var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds
 assert(not h.restore_core.restore(before.state.core,false,true) and h.restore_core.last_rejection=="lake_fauna_identity")
 for row:Dictionary in h._records:
  if row.stamp!=before.stamp:continue
  var mark:Variant=row.witnesses["LAKE_FAUNA"];row.witnesses["LAKE_FAUNA"]=["forged"]
  assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="lake_fauna_witness");row.witnesses["LAKE_FAUNA"]=mark;break
 var fault:=FaultCore.new();fault.setup(h);var normal:RefCounted=h.restore_core;h.restore_core=fault
 var current:Dictionary=h.restore_core.capture()
 assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001 and g.foxes.keys()==current.fauna_order and _native(c1)==native1 and w.lake.fauna_count==1 and c1.visible and not c1.freeze and c1.collision_layer==4)
 h.restore_core=normal;await frames(3);await _wait_quiet()
 before.state.core.lake_fauna_count=99
 assert(h.restore_checkpoint(before),h.last_restore_rejection)
 assert(g.foxes.keys()==initial_order and w.lake.fauna_count==0 and g.serial==initial_serial and str(w.lake.rng.state)==initial_rng and c1.is_queued_for_deletion())
 await frames(3);assert(not is_instance_valid(c1));await screenshot("06-pre-birth-world-restored")
 var repeat:=await _birth(source,900.,1,"07-actual-repeated-birth-water");var rid_repeat:=_native(repeat)
 assert(repeat.entity_id==id1 and rid_repeat!=native1 and source.get_rid()==source_rid and source.model==source_model and str(w.lake.rng.state)==one_rng)
 await _place(repeat,Lake.ground_point(Vector2(350.,665.)));await _wait_quiet();await screenshot("08-fresh-birth-after-rewind")
 meadow.branch=h.branch;await _wait_quiet();assert(h.restore_checkpoint(meadow),h.last_restore_rejection);check_region("MEADOWS")
 assert(g.capsule==source and source.stored and source.get_rid()==source_rid and source.model==source_model and g.serial==meadow_serial and w.lake.fauna_count==0 and repeat.is_queued_for_deletion())
 await frames(3);assert(not is_instance_valid(repeat));await screenshot("09-original-parent-custody-restored")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable ordinary Lake fauna birth, live native body/RID/model, true water egress, cooldown/RNG/serial, repeat branch, custody and rollback ",hz," shell=",shell_mode);quit()
