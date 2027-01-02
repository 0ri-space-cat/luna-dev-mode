extends SceneTree
## Private actual local active-body and retained-wand proof.
## Group gates, active profile/rewind and final authorization remain excluded.
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Lake=preload("res://world/lake_stage.gd")
const ControlProfile=preload("res://mechanics/luna_control_profile_3d.gd")
const Restore=preload("res://mechanics/world_restore_3d.gd")
class FaultCore extends Restore:
 var fail_once:=true
 func _matches(plan:Dictionary)->bool:
  if fail_once:fail_once=false;return false
  return super._matches(plan)
const Motion=preload("res://mechanics/temporal_luna_motion_3d.gd")
const Registry=preload("res://mechanics/luna_control_registry_3d.gd")
var w:Node;var g:Node;var host:Node;var hz:=60;var out:=""
var failures:Array[String]=[]
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func check(ok:bool,label:String):
 if not ok:failures.append(label)
func key(code:Key,down:bool,shift:=false):
 var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=down;e.shift_pressed=shift
 Input.parse_input_event(e);Input.flush_buffered_events()
func point(at:Vector3):
 var local:Vector2=w.camera.unproject_position(at)
 # The actual shell window is smaller/offset. Convert from the world
 # virtual viewport into outer root coordinates using its live frame,
 # exactly inverse to VirtualSession._creature_pointer_local.
 var outer:Vector2=local if not is_instance_valid(host) else host.game_rect().position+local*host.game_rect().size/Vector2(host.game_viewport.size)
 var e:=InputEventMouseMotion.new();e.position=outer;e.global_position=outer
 root.push_input(e,true)
func point_actor(b:CharacterBody3D):
 for offset:Vector3 in [Vector3.UP*.43,Vector3.UP*.28,Vector3.UP*.52,Vector3(.04,.34,0),Vector3(-.04,.34,0)]:
  var at:=b.position+offset;var screen:Vector2=w.camera.unproject_position(at)
  if g.cursor_ray(screen).get("collider")!=b:continue
  point(at)
  return
 check(false,"actual virtual pointer has no projected native target "+str(b.name))
func shot(id:String):
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(out.path_join(id+".png"))==OK)
func ground(p:Vector3):
 w.player.global_position=p+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz/2)
func run():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 out=OS.get_environment("LUNA_SHARED_PROOF");if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://shared_luna_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for b in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.record.set_parameter("behavior_mode","IDLE")
 check(w.lake.control_foundation==null,"shipping setup accidentally installs foundation")
 await ground(w.lake.gate_point());key(KEY_E,true);key(KEY_E,false);await frames(hz)
 if not w.lake.inside:print("FAIL actual E gate");quit(1);return
 var x:=610.
 w.player.position=Lake.ground_point(Vector2(x,Lake.shore_y(x)-35.))+Vector3.UP*.06;w.player.velocity=Vector3.ZERO
 # Real normal Lake births from the physical original water contact.
 for i in range(hz*9):
  await physics_frame
  if w.lake.clones.size()>=2:break
 if w.lake.clones.size()!=2:print("FAIL real two births ",w.lake.clones.keys());quit(1);return
 var a:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY"]
 var b:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY_2"]
 await ground(Lake.ground_point(Vector2(525,665)))
 for i in range(hz*14):
  if w.lake.births.is_empty() and a.action!="BIRTH" and b.action!="BIRTH" and a.is_on_floor() and b.is_on_floor():break
  await physics_frame
 if not w.lake.births.is_empty() or a.action=="BIRTH" or b.action=="BIRTH":print("FAIL real clone birth egress ",w.lake.births," ",a.action," ",b.action);quit(1);return
 # Only legal starting positions are fixture setup; no movement is
 # synthesized after the native control assignment.
 a.configure_control(false,"NONE");b.configure_control(false,"NONE")
 for pair in [[a,Vector2(440,650)],[b,Vector2(580,650)]]:
  var p:=Lake.ground_point(pair[1]);check(w.stage.is_walkable(p) and not w.stage.in_water(p),"dry clone start")
  pair[0].global_position=p+Vector3.UP*.1;pair[0].velocity=Vector3.ZERO;pair[0].region="DUPLICATION_LAKE"
 await ground(Lake.ground_point(Vector2(525,650)))
 if g.camera_runtime.mode!="FOLLOW":
  g.select_tool("camera");await frames(3);key(KEY_E,true);key(KEY_E,false);await frames(4);g.select_tool("wand");await frames(3)
 var original:CharacterBody3D=w.player
 var rid0:=original.get_rid();var rid1:=a.get_rid();var rid2:=b.get_rid()
 var models:=[w.girl.get_instance_id(),a.girl.get_instance_id(),b.girl.get_instance_id()]
 var frozen:=a.global_position
 key(KEY_D,true);await frames(ceili(hz*.3));key(KEY_D,false);await frames(3)
 check(a.global_position.distance_to(frozen)<.04 and not a.accepts_player_input(),"default no shared input")
 await ground(Lake.ground_point(Vector2(525,650)))
 var registry:=Registry.new()
 check(registry.setup(w),"registry actual canonical original");w.lake.control_foundation=registry
 check(registry.assign_clone(a.entity_id,false,"PLAYER") and registry.assign_clone(b.entity_id,false,"PLAYER"),"native test authorization of independent bodies")
 registry.selection_enabled=true
 var original_state:RefCounted=w.body_state_for(original);var a_state:RefCounted=w.body_state_for(a)
 original_state.health=91.;a_state.health=62.
 var physical_id:String=g.inventory.physical_id("wand");var wand:Dictionary=g.inventory.record(physical_id)
 var wand_rid:RID=wand.body.get_rid();var wand_model:int=wand.model.get_instance_id()
 var history:Node=g.world_history;history.reset()
 await frames(hz*3)
 var before:=last_ready(history,"LUNA");assert(not before.is_empty(),"no original immutable checkpoint")
 # The actual old hand must not lose ownership on an airborne attempt.
 check(g.inventory.carried("wand"),"starts with actual retained wand")
 key(KEY_SPACE,true);await frames(2);key(KEY_SPACE,false)
 check(not original.is_on_floor(),"old body airborne")
 point_actor(a)
 key(KEY_E,true);key(KEY_E,false);await frames(3)
 check(w.player==original and registry.active_id=="LUNA" and g.inventory.carried("wand"),"airborne switch rejected without mutation")
 await frames(hz)
 check(original.is_on_floor(),"old body landed")
 var original_at:Vector3=original.global_position
 var selected_at:Vector3=a.global_position
 point_actor(a)
 await frames(1)
 print("actual pointer ",g.mouse_pos," pick ",registry.candidate(g.mouse_pos)," want ",a.entity_id)
 check(g.cursor_ray(g.mouse_pos).get("collider")==a and registry.candidate(g.mouse_pos)==a.entity_id,"actual routed pointer selects intended native body rather than closer clone")
 key(KEY_E,true);key(KEY_E,false);await frames(3)
 check(w.player==a and w.canonical_luna==original and registry.active_id==a.entity_id and w.girl==a.girl and w.collider==a.collider,"actual E selected body/rig/capsule")
 check(w.active_luna_state()==a_state and g.health==62. and original_state.health==91.,"selected body's actual life backing")
 check(not g.inventory.carried("wand") and wand.body.get_rid()==wand_rid and wand.model.get_instance_id()==wand_model and wand.model.get_parent()==wand.body and wand.body.visible,"actual old retained wand physically dropped no duplicated model")
 check(wand.body.position.distance_to(original_at)<1.2 and a.position.distance_to(selected_at)<.08,"old hand leaves nearby support, no position swap")
 check(g.self_hack.envelopes.all(func(row):return row.mesh.get_parent()==a.girl.rig) and g.self_hack.bounds().size.length()>20.,"self-hack actual selected skin cache")

 await frames(hz*3)
 assert(failures.is_empty(),str(failures))
 var core:RefCounted=g.world_history.restore_core
 var raw:Dictionary=core.capture(true)
 assert(not raw.is_empty(),"actual calm portable core can be captured with active copy")
 assert(raw.player.instance==str(original.get_instance_id()) and raw.player.position!=raw.profile_clones.rows[a.entity_id].position)
 assert(raw.player.health==91. and raw.body_control.active==a.entity_id and raw.body_control.rows[a.entity_id].health==62.)
 assert(raw.body_control.rows.size()==3 and raw.profile_clones.rows.size()==2)
 var motion_a:=Motion.capture(w,a);var motion_o:=Motion.capture(w,original)
 assert(not motion_a.is_empty() and not motion_o.is_empty() and motion_a.identity!=motion_o.identity)
 assert(Motion.identity(w,a)==motion_a.identity and Motion.identity(w,original)==motion_o.identity)
 assert(w.player==a and w.canonical_luna==original and w.collider==a.collider)
 var control:Dictionary=raw.body_control;var instances:Dictionary={a.entity_id:str(a.get_instance_id()),b.entity_id:str(b.get_instance_id())}
 var receipt:=ControlProfile.witness(w)
 assert(ControlProfile.verifies(control,receipt,original,instances))
 var forged:Dictionary=control.duplicate(true);forged.active="foreign"
 assert(not ControlProfile.valid(forged,raw.player,raw.profile_clones,raw.region) and not ControlProfile.verifies(forged,receipt,original,instances))
 forged=control.duplicate(true);forged.rows[a.entity_id].health=0.
 assert(not ControlProfile.valid(forged,raw.player,raw.profile_clones,raw.region))
 assert(ControlProfile.legacy(raw.player,raw.profile_clones).active=="LUNA")
 assert(w.player==a and original.get_rid()==rid0 and a.get_rid()==rid1 and b.get_rid()==rid2)

 var after:=last_ready(history,a.entity_id)
 assert(not after.is_empty(),"no active-clone immutable checkpoint")
 assert(before.stamp<after.stamp)
 var chosen_id:String=a.entity_id
 var prior_rig:int=a.girl.rig.get_instance_id()
 var original_rid:=original.get_rid();var other_rid:=b.get_rid()
 var old_identity:Array=after.state.core.temporal_selected_motion.identity
 assert(old_identity==Motion.identity(w,a) and after.state.core.body_control.active==chosen_id)
 key(KEY_HOME,true);key(KEY_HOME,false);await frames(3)
 assert(w.player==original and a.ai_enabled and a.control_source=="NONE")
 # Place an actual physical blocker across every supported arrival probe.
 # The source copy stays alive in Lake despite genuine departure attempts.
 var blocker:=StaticBody3D.new();blocker.collision_layer=4
 var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(3.2,1.8,3.2);shape.shape=box;blocker.add_child(shape);w.add_child(blocker)
 var meadow_at:Vector3=preload("res://world/hybrid_stage.gd").ground_point(w.lake.MEADOW_RETURN)
 blocker.global_position=meadow_at+Vector3.UP*.9;await frames(2)
 var gate:Vector3=w.lake.gate_point()
 var start:=Vector3.INF
 for delta:Vector3 in [Vector3(.1,0.,0.),Vector3(-.1,0.,0.),Vector3(0.,0.,.1),Vector3(0.,0.,-.1)]:
  var test:=gate+delta
  if w.stage.is_walkable(test) and not w.stage.in_water(test):start=test;break
 assert(start.is_finite())
 a.global_position=start+Vector3.UP*.08;a.velocity=Vector3.ZERO
 await frames(hz)
 assert(w.lake.clones.get(chosen_id)==a and a.get_rid()==rid1 and a.region=="DUPLICATION_LAKE" and a.is_on_floor())
 assert(a.age>=a.linger,"actual clone must be in ordinary autonomous departure phase")
 await shot("01-blocked-autonomous-source-remains")
 blocker.queue_free();await frames(3)
 for j in hz*7:
  await frames(1)
  if not w.lake.clones.has(chosen_id):break
 assert(not w.lake.clones.has(chosen_id) and not is_instance_valid(a) and w.player==original and original.get_rid()==original_rid)
 assert(w.lake.clones.get(b.entity_id)==b and b.get_rid()==other_rid)
 await shot("02-unobserved-real-exit-retired-copy")
 # Native old pose receipt permits a fresh real body only through the
 # immutable historical reconstruction. A failed postcondition must
 # leave the source absent, original controlled and the same branch.
 var fault:=FaultCore.new();fault.setup(history);history.restore_core=fault
 var branch_before:int=history.branch
 assert(not history.restore_checkpoint(after) and history.last_restore_rejection=="postcondition_rollback",history.last_restore_rejection)
 assert(history.branch==branch_before and w.player==original and original.get_rid()==original_rid and not w.lake.clones.has(chosen_id) and b.get_rid()==other_rid)
 history.restore_core=core;await frames(3)
 assert(history.restore_checkpoint(after),history.last_restore_rejection)
 var revived:CharacterBody3D=w.lake.clones[chosen_id]
 assert(revived!=w.canonical_luna and w.player==revived and revived.get_rid()!=rid1 and revived.girl.rig.get_instance_id()!=prior_rig and w.collider==revived.collider)
 assert(Motion.identity(w,revived)!=old_identity and w.canonical_luna.get_rid()==original_rid and b.get_rid()==other_rid and g.health==62. and original_state.health==91.)
 var expected:Dictionary=after.state.core.temporal_selected_motion.duplicate(true);expected.identity=Motion.identity(w,revived)
 assert(Motion.matches(w,expected,revived))
 await frames(hz/2);assert(revived.is_on_floor())
 var move_at:Vector3=revived.global_position;key(KEY_A,true);await frames(ceili(hz*.65));key(KEY_A,false);await frames(3)
 assert(revived.global_position.distance_to(move_at)>.35)
 await shot("03-real-fresh-recreated-selected-rig")
 var revived_rid:=revived.get_rid();var revived_model:int=revived.girl.get_instance_id()
 # The same autonomous exit, when the observer already occupies the
 # destination screen, must preserve the native arriving copy instead.
 key(KEY_HOME,true);key(KEY_HOME,false);await frames(3)
 assert(w.player==original and revived.ai_enabled and revived.control_source=="NONE")
 await ground(w.lake.gate_point());key(KEY_E,true);key(KEY_E,false);await frames(hz)
 assert(not w.lake.inside and w.player==original and w.lake.clones.get(chosen_id)==revived)
 # Observer leaves the actual gate arrival capsule free before the copy approaches.
 await ground(preload("res://world/hybrid_stage.gd").ground_point(Vector2(970,410)))
 if revived.region=="DUPLICATION_LAKE":
  revived.global_position=start+Vector3.UP*.08;revived.velocity=Vector3.ZERO
  for j in hz*7:
   await frames(1)
   if revived.region=="MEADOWS":break
 assert(revived.region=="MEADOWS" and revived.global_position.x<20. and w.lake.clones.get(chosen_id)==revived and revived.get_rid()==revived_rid and revived.girl.get_instance_id()==revived_model)
 await frames(hz/2);await shot("04-observed-native-arrival-retains-copy")
 print("PASS private F6 actual blocked/clear autonomous exit retirement, fresh selected native rig/pose historical reconstruction, atomic fault rollback, restored movement and observed arrival retains same body")
 quit(0)
func last_ready(history:Node,id:String)->Dictionary:
 for i in range(history._records.size()-1,-1,-1):
  var row:Dictionary=history._records[i]
  var state:Variant=JSON.parse_string(row.encoded.get_string_from_utf8())
  if not state is Dictionary or not state.get("core_restore_ready",false) or state.core.get("body_control",{}).get("active","")!=id:continue
  return {"stamp":row.stamp,"branch":history.branch,"state":state}
 return {}
