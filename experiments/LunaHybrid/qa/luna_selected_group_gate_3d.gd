extends "res://qa/luna_selected_local_3d.gd"
const Stage=preload("res://world/hybrid_stage.gd")
func tap(k:Key):key(k,true);key(k,false)
func place_hero(body:CharacterBody3D,at:Vector3):
 body.global_position=at+Vector3.UP*.1;body.velocity=Vector3.ZERO
func await_births(want:int):
 for i in range(hz*20):
  await physics_frame
  if w.lake.clones.size()>=want:break
 assert(w.lake.clones.size()==want)
func settle_births():
 for i in range(hz*16):
  if w.lake.births.is_empty() and w.lake.clones.values().all(func(b):return b.action!="BIRTH" and b.is_on_floor()):break
  await physics_frame
 assert(w.lake.births.is_empty() and w.lake.clones.values().all(func(b):return b.action!="BIRTH"))
func actual_floor_near(center:Vector3,body:RigidBody3D)->Vector3:
 for radius:float in [.42,.55,.68,.78]:
  for i in 12:
   var angle:=TAU*float(i)/12.
   var p:=center+Vector3(cos(angle),0,sin(angle))*radius
   p.y=w.stage.height_at(Vector2(p.x,p.z),-99.)
   if p.y> -4. and w.stage.is_walkable(p) and not w.stage.in_water(p) and body.can_place(p,body.size_current):return p
 return Vector3.INF
func point_fauna(body:RigidBody3D):
 for f:float in [.58,.45,.72,.30]:
  var at:Vector3=body.global_position+Vector3.UP*body.collider.shape.height*f
  if g.cursor_ray(w.camera.unproject_position(at)).get("collider")==body:point(at);return
 point(body.global_position+Vector3.UP*body.collider.shape.height*.5)
func run():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 out=OS.get_environment("LUNA_SHARED_PROOF");if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://group_luna_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for body:RigidBody3D in g.foxes.values():body.record.set_parameter("behavior_mode","IDLE");body.record.set_parameter("ai_enabled",false);body.capture()
 await ground(w.lake.gate_point());tap(KEY_E);await frames(hz);assert(w.lake.inside)
 var x:=610.
 w.player.position=Lake.ground_point(Vector2(x,Lake.shore_y(x)-35.))+Vector3.UP*.06;w.player.velocity=Vector3.ZERO
 await await_births(3)
 var original:CharacterBody3D=w.canonical_luna
 var a:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY"]
 var b:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY_2"]
 var c:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY_3"]
 await ground(Lake.ground_point(Vector2(525,665)));await settle_births()
 for hero:CharacterBody3D in [a,b,c]:assert(hero.configure_control(false,"NONE"))
 place_hero(a,Lake.ground_point(Vector2(440,650)))
 place_hero(b,Lake.ground_point(Vector2(600,650)))
 place_hero(c,Lake.ground_point(Vector2(800,650)))
 await ground(Lake.ground_point(Vector2(525,650)))
 var registry:=Registry.new();assert(registry.setup(w));w.lake.control_foundation=registry
 assert(registry.assign_clone(a.entity_id,false,"PLAYER") and registry.assign_clone(c.entity_id,false,"PLAYER"));registry.selection_enabled=true
 point_actor(a);await frames(1);assert(registry.candidate(g.mouse_pos)==a.entity_id)
 key(KEY_SHIFT,true,true);key(KEY_E,true,true);key(KEY_E,false,true);key(KEY_SHIFT,false);await frames(3);assert(w.player==a and w.canonical_luna==original and registry.original_source=="PLAYER")
 var player_rid:=a.get_rid();var original_rid:=original.get_rid();var b_rid:=b.get_rid();var c_rid:=c.get_rid()
 # Three heroes near the actual threshold, one deliberately distant.
 place_hero(original,Lake.ground_point(Vector2(255,680)))
 place_hero(b,Lake.ground_point(Vector2(280,690)))
 place_hero(c,Lake.ground_point(Vector2(800,650)))
 await ground(w.lake.gate_point());assert(w.lake.near_gate())
 var blocker:RigidBody3D=g.foxes["MEADOWS_FOX"];var blocker_rid:=blocker.get_rid()
 var meadow_entry:=Stage.ground_point(w.lake.MEADOW_RETURN)
 assert(blocker.release_at(meadow_entry));await frames(hz/2)
 var starts:=[a.position,original.position,b.position,c.position]
 assert(w.lake.private_group_gate().plan().is_empty(),"real blocked destination preflight")
 tap(KEY_E);await frames(3)
 assert(w.lake.inside and w.player==a,"no blocked active transfer")
 for i in [0,1,2,3]:
  var hero:CharacterBody3D=[a,original,b,c][i]
  assert(Vector2(hero.position.x-starts[i].x,hero.position.z-starts[i].z).length()<.04,"no partial companion transfer")
 blocker.capture();await frames(3)
 b.configure_control(true,"NONE") # nearby autonomous F6 hero must stay
 var gate_plan:Dictionary=w.lake.private_group_gate().plan()
 assert(not gate_plan.is_empty() and gate_plan.groups.size()>=2,str(gate_plan))
 var moved:Array=[]
 for group:Dictionary in gate_plan.groups:moved.append(group.hero)
 assert(a in moved and original in moved and b not in moved and c not in moved)
 print("actual planned group heroes ",moved.map(func(h):return h.name)," autonomous B ",b.ai_enabled," included ",b in moved)
 tap(KEY_E);await frames(hz/2)
 assert(not w.lake.inside and w.player==a and a.get_rid()==player_rid and original.get_rid()==original_rid and b.get_rid()==b_rid and c.get_rid()==c_rid)
 for hero:CharacterBody3D in [a,original,b,c]:assert((hero.position.x<20.)==(hero in moved),"companion exact planned region "+str(hero.name))
 await shot("01-actual-group-gate")
 # Keep the verified companion identities but clear this subsequent
 # hand-carry physical fixture lane; actual existing fox is not pickable
 # by default, so configure its real parameter record as in F6 QA.
 var lane:=0
 for hero:CharacterBody3D in [original,b,c]:
  if hero.position.x<20.:
   place_hero(hero,Stage.ground_point(Vector2(890+lane*60,480)));lane+=1
   if hero!=original:hero.configure_control(false,"NONE")
 await frames(hz/2)
 var cargo:=blocker;var at:=actual_floor_near(a.position,cargo)
 assert(at.is_finite() and cargo.release_at(at));await frames(hz/2)
 assert(cargo.apply_changes({"pickable":true,"mass":.7,"size":.75}));await frames(hz)
 var heading:=cargo.position-a.position;w.girl.rotation.y=atan2(heading.x,heading.z)
 point_fauna(cargo);await frames(1)
 print("CARRY PRE ",cargo.grounded," pick ",cargo.get_parameter("pickable")," size ",cargo.size_current," allowed ",g.hand_carry._allowed()," eligible ",g.hand_carry._eligible(cargo)," target ",g.hand_carry._target(cargo)," ray ",g.cursor_ray(g.mouse_pos).get("collider"))
 tap(KEY_F);await frames(hz)
 assert(g.hand_carry.busy() and g.hand_carry.body==cargo and cargo.hand_carried and w.lake.near_gate(),str([cargo.position,a.position,g.hand_carry.busy()]))
 gate_plan=w.lake.private_group_gate().plan();assert(not gate_plan.is_empty() and gate_plan.groups[0].rows.size()==2,str(w.lake.private_group_gate().last_rejection))
 tap(KEY_E);await frames(hz/2)
 assert(w.lake.inside and w.player==a and cargo.get_rid()==blocker_rid and cargo.position.x>20. and g.hand_carry.body==cargo and cargo.hand_carried and cargo.position.distance_to(a.position)<1.5)
 await shot("02-actual-hand-carry-group")
 # Existing real R boarding law, no new model or invented ride.
 # Return to near the gate with cargo, then let that same fox off safely.
 tap(KEY_F);await frames(hz)
 if g.hand_carry.busy():
  tap(KEY_F);await frames(hz)
 assert(not g.hand_carry.busy(),"real release before mount test")
 await ground(w.lake.gate_point());tap(KEY_E);await frames(hz/2);assert(not w.lake.inside)
 # Previous real cargo remains in Lake. Move it and any remaining heroes
 # away from the destination lane before testing the mounted group.
 assert(not cargo.hand_carried);cargo.relocate_local(Lake.ground_point(Vector2(650,665)))
 var far_index:=0
 for hero:CharacterBody3D in [original,b,c]:
  if hero.position.x>20.:
   place_hero(hero,Lake.ground_point(Vector2(720+far_index*65,665)));far_index+=1
   if hero!=original:hero.configure_control(false,"NONE")
 await frames(hz/2)
 var mount_at:Vector3=a.position+Vector3.BACK*.58
 mount_at.y=w.stage.height_at(Vector2(mount_at.x,mount_at.z),-4.)
 var mount:RigidBody3D=g.spawn_fox(mount_at,{"size":1.35,"mass":1.6,"behavior_mode":"IDLE","ai_enabled":false})
 assert(is_instance_valid(mount));await frames(hz/2);assert(mount.apply_changes({"rideable":true}))
 var mount_rid:=mount.get_rid()
 point_fauna(mount);tap(KEY_R);await frames(ceili(hz*.65))
 assert(g.ride.busy() and g.ride.mount==mount and mount.mounted and w.lake.near_gate(),str([mount.position,a.position,g.ride.busy(),w.lake.near_gate()]))
 gate_plan=w.lake.private_group_gate().plan();assert(not gate_plan.is_empty() and gate_plan.groups[0].rows.size()==2,str(w.lake.private_group_gate().last_rejection))
 tap(KEY_E);await frames(hz/2)
 assert(w.lake.inside and w.player==a and a.get_rid()==player_rid and mount.get_rid()==mount_rid and mount.position.x>20. and g.ride.mount==mount and mount.mounted)
 assert(a.position.distance_to(g.ride._pose_origin(g.ride._seat(mount,g.ride.saddle_local)))<.15)
 await shot("03-actual-mounted-group")
 print("PASS private actual active clone E group gate, controlled-near hero plan, autonomous stays, blocked destination atomic, same native hand cargo and mounted root ",hz," shell ",is_instance_valid(host))
 quit()
