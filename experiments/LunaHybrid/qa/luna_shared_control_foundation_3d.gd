extends SceneTree
## Private native shared-body input proof. No actual active observer swap
## or profile write: those require the later atomic ownership transaction.
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Lake=preload("res://world/lake_stage.gd")
const Registry=preload("res://mechanics/luna_control_registry_3d.gd")
var w:Node;var g:Node;var host:Node;var hz:=60;var out:=""
var failures:Array[String]=[]
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func check(ok:bool,label:String):
 if not ok:failures.append(label)
func key(code:Key,down:bool):
 var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()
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
 for b in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.capture()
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
 for pair in [[a,Vector2(440,650)],[b,Vector2(610,650)]]:
  var p:=Lake.ground_point(pair[1]);check(w.stage.is_walkable(p) and not w.stage.in_water(p),"dry clone start")
  pair[0].global_position=p+Vector3.UP*.1;pair[0].velocity=Vector3.ZERO
 await ground(Lake.ground_point(Vector2(525,650)))
 var original:CharacterBody3D=w.player
 var state0:RefCounted=w.body_state_for(original);var state1:RefCounted=w.body_state_for(a);var state2:RefCounted=w.body_state_for(b)
 check(w.canonical_luna==original and state0==w.canonical_luna_state and state1==a.body_state and state2==b.body_state and state0!=state1 and state1!=state2,"canonical and independent real body runtime")
 check(state0.model_for(original)==w.girl and state1.model_for(a)==a.girl and state2.collider_for(b)==b.collider and state1.model_for(original)==null,"actual body-local rig/collider ownership")
 var old_hp:float=g.health;g.health=91.;state1.health=65.;state2.health=77.
 check(state0.health==91. and g.health==91. and state1.health==65. and state2.health==77.,"body-local life, shared API alias")
 g.health=old_hp;state1.health=100.;state2.health=100.
 var old_speed:float=g.luna_speed;g.luna_speed=1.1;a.speed=1.3
 check(is_equal_approx(state0.speed,1.1) and is_equal_approx(state1.speed,1.3) and is_equal_approx(state2.speed,1.25),"independent physical speed backing")
 g.luna_speed=old_speed;a.speed=1.25
 check(state0.window_slide!=state1.window_slide and state1.window_slide!=state2.window_slide,"distinct native motion leases")
 var rid0:=original.get_rid();var rid1:=a.get_rid();var rid2:=b.get_rid()
 var models:=[w.girl.get_instance_id(),a.girl.get_instance_id(),b.girl.get_instance_id()]
 var frozen:=a.global_position
 key(KEY_D,true);await frames(ceili(hz*.3));key(KEY_D,false);await frames(3)
 check(a.global_position.distance_to(frozen)<.04 and not a.accepts_player_input(),"default no shared input")
 await ground(Lake.ground_point(Vector2(525,650)))
 var registry:=Registry.new()
 check(registry.setup(w),"registry actual canonical original");w.lake.control_foundation=registry
 check(not registry.assign_clone(a.entity_id,true,"PLAYER") and not registry.assign_clone("unknown",false,"PLAYER"),"invalid assignment rejected")
 check(registry.assign_clone(a.entity_id,false,"PLAYER") and registry.assign_clone(b.entity_id,false,"PLAYER"),"actual independent memberships")
 var state:=registry.state()
 check(Registry.valid_state(JSON.parse_string(JSON.stringify(state)),["LUNA",a.entity_id,b.entity_id]),"immutable logical control contract")
 var forged:Dictionary=state.duplicate(true);forged.rows[a.entity_id].source="INVALID"
 check(not Registry.valid_state(forged,["LUNA",a.entity_id,b.entity_id]),"invalid source rejected")
 var plan:=registry.selection_plan(a.entity_id,true)
 check(not plan.is_empty() and plan.state.active==a.entity_id and plan.requires_wand_drop and w.player==original and registry.active_id=="LUNA","read-only selection plan and unchanged canonical original")
 var solo:=registry.selection_plan(a.entity_id,false)
 check(not solo.is_empty() and solo.state.rows.LUNA.source=="NONE" and solo.state.rows[b.entity_id].ai and solo.state.rows[b.entity_id].source=="NONE","solo plan revokes other memberships")
 await shot("01-three-real-bodies")
 var starts:=[original.global_position,a.global_position,b.global_position]
 key(KEY_D,true);await frames(ceili(hz*.65));key(KEY_D,false);await frames(3)
 var deltas:=[original.global_position.x-starts[0].x,a.global_position.x-starts[1].x,b.global_position.x-starts[2].x]
 check(deltas.all(func(d):return d>.45),"same real held key moves three bodies "+str(deltas))
 await shot("02-shared-walk")
 # One real Space edge for all three independently grounded colliders.
 var before:=[original.global_position.y,a.global_position.y,b.global_position.y]
 key(KEY_SPACE,true);await frames(1);key(KEY_SPACE,false)
 await frames(ceili(hz*.18))
 var ups:=[original.global_position.y-before[0],a.global_position.y-before[1],b.global_position.y-before[2]]
 check(ups.all(func(y):return y>.25),"same real jump edge "+str(ups))
 await shot("03-shared-jump")
 await frames(hz)
 check(original.is_on_floor() and a.is_on_floor() and b.is_on_floor(),"three native landings")
 # Clearing one clone's membership leaves it a real stationary body.
 check(registry.assign_clone(b.entity_id,false,"NONE"),"revoke one clone")
 var pos_b:=b.global_position;var pos_a:=a.global_position
 key(KEY_A,true);await frames(ceili(hz*.45));key(KEY_A,false);await frames(3)
 check(a.global_position.x<pos_a.x-.2 and b.global_position.distance_to(pos_b)<.05,"one revoked, one controlled")
 # Simulation STOP owns the real passive body even if the player key is held.
 check(g.world_clock.set_pace_scale(0.),"STOP accepted")
 pos_a=a.global_position
 key(KEY_D,true);await frames(hz/2);key(KEY_D,false);check(a.global_position.distance_to(pos_a)<.02,"STOP freezes controlled passive clone")
 g.world_clock.set_pace_scale(1.)
 check(w.player==original and rid0==original.get_rid() and rid1==a.get_rid() and rid2==b.get_rid(),"same three native RIDs")
 check(models==[w.girl.get_instance_id(),a.girl.get_instance_id(),b.girl.get_instance_id()],"same three native models")
 print("SHARED DELTAS ",deltas," JUMP ",ups," failures ",failures)
 if not failures.is_empty():quit(1);return
 print("PASS inactive native Luna control foundation ",hz," shell ",is_instance_valid(host))
 quit()
