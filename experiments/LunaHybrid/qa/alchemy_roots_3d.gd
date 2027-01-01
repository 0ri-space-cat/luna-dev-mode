extends "res://qa/alchemy_thermal_tempo_3d.gd"
const Lake=preload("res://world/lake_stage.gd")
const Session=preload("res://shell/session_3d.tscn")
var host:Node
var shell_mode:=false
func _fresh():
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_roots_qa_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;a=g.alchemy;p=g.pockets
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz)
func _settle(b:RigidBody3D,at:Vector3):
 b.global_position=at+Vector3.UP*.1;b.linear_velocity=Vector3.ZERO;b.angular_velocity=Vector3.ZERO;b.sleeping=false
 await frames(ceili(hz*.65))
func _throw_at(id:String,at:Vector3):
 assert(p.active_id()==id);var screen:Vector2=w.camera.unproject_position(at);click(screen);await frames(3);assert(not p.owns(id) and a.flights.size()==1)
 for i in hz*2:
  if a.flights.is_empty():break
  await frames(1)
 assert(a.flights.is_empty())
func _flat(a0:Vector3,b0:Vector3)->float:return Vector2(a0.x-b0.x,a0.z-b0.z).length()
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_ROOTS_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R06")==[{"id":"ROOTS","value":8}])
 var ground:Vector3=Stage.ground_point(Vector2(650,420))
 w.player.position=ground+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2);assert(w.player.is_on_floor())
 ground=w.player.global_position
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX
 var turtle:RigidBody3D;var axo:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  if b.species=="turtle":turtle=b
  elif b.species=="axolotl":axo=b
 assert(is_instance_valid(turtle) and is_instance_valid(axo))
 await _settle(fox,ground+Vector3.RIGHT*.59)
 await _settle(turtle,ground+Vector3.LEFT*1.50)
 assert(axo.apply_changes({"mass":5.}))
 await _settle(axo,ground+Vector3.FORWARD*.61)
 assert(axo.mass>4. and axo.grounded and _flat(ground,axo.global_position)<a.roots.RADIUS)
 var item_point:Vector3=ground+Vector3.BACK*.59
 var dropped:Vector3=g.inventory.floor_anchor("remote",item_point,g.inventory.REACH)
 assert(dropped.is_finite(),str([ground,item_point,w.stage.in_water(item_point)]))
 g.inventory.commit_ground("remote",dropped);await frames(hz)
 var item:RigidBody3D=g.inventory.records.remote.body
 # Real pocket item created/placed via registered custody rather than
 # a mock physics object. Its position is inside the same finite area.
 var food_point:Vector3=ground+Vector3.LEFT*.51
 assert(p.create_consumable("ROOT_TEST_FOOD","food",[],-1,food_point))
 await frames(hz)
 var food:RigidBody3D=p.records.ROOT_TEST_FOOD.body
 assert(g.inventory._grounded(g.inventory.records.remote) and g.inventory._grounded(p.records.ROOT_TEST_FOOD))
 var hero_rid:RID=w.player.get_rid();var fox_rid:RID=fox.get_rid();var item_rid:RID=item.get_rid();var food_rid:RID=food.get_rid()
 var fox_mass:float=fox.mass;var item_mass:float=item.mass
 await shot("01-real-grounded-neighbors")
 var id:String=await brew(["Flora"])
 await drink(id);await frames(ceili(hz*.63))
 var roots:Node3D=a.roots
 assert(roots.rooted(w.player) and roots.rooted(fox) and roots.rooted(item) and roots.rooted(food) and not roots.rooted(turtle) and not roots.rooted(axo),str([roots.last_contacts,roots._info(w.player),roots._info(fox),roots._info(item),roots._info(food)]))
 assert(w.player.get_rid()==hero_rid and fox.get_rid()==fox_rid and item.get_rid()==item_rid and food.get_rid()==food_rid and item.mass==item_mass and fox.mass==fox_mass and not item.freeze and not food.freeze and not fox.freeze)
 assert(g.world_history.restore_core.capture().is_empty() and g.world_history.restore_core.capture(true).is_empty())
 await shot("02-real-roots-drink-4-bodies")
 # Movement, jump, rigid impulses and pickup are real controls/physics.
 var hero_at:Vector3=w.player.global_position;var fox_at:Vector3=fox.global_position;var item_at:Vector3=item.global_position;var food_at:Vector3=food.global_position
 Input.action_press("walk_left");tap(KEY_SPACE);fox.sim_impulse(Vector3.RIGHT*.65);item.apply_central_impulse(Vector3.BACK*.18);food.apply_central_impulse(Vector3.LEFT*.18);await frames(ceili(hz*.65));Input.action_release("walk_left")
 assert(w.player.is_on_floor() and _flat(hero_at,w.player.global_position)<.035 and _flat(fox_at,fox.global_position)<.14 and _flat(item_at,item.global_position)<.10 and _flat(food_at,food.global_position)<.10,str([hero_at,w.player.global_position,fox_at,fox.global_position,item_at,item.global_position,food_at,food.global_position]))
 assert(not p._reachable(p.records.ROOT_TEST_FOOD) and not g.hand_carry._eligible(fox))
 await shot("03-real-held-ground")
 # Re-dose refreshes, never creates a second vine system or body.
 var oldmesh:Node3D=roots.leases[fox.get_instance_id()].mesh;var oldleft:float=roots.leases[fox.get_instance_id()].remaining
 id=await brew(["Flora"]);await drink(id);await frames(2)
 assert(roots.leases[fox.get_instance_id()].mesh==oldmesh and roots.leases[fox.get_instance_id()].remaining>oldleft)
 id=await brew(["Limbo"]);await drink(id);assert(not roots.rooted(w.player) and roots.rooted(fox) and roots.rooted(item) and roots.rooted(food))
 await _settle(axo,ground+Vector3.FORWARD*1.65)
 Input.action_press("walk_forward");await frames(ceili(hz*.48));Input.action_release("walk_forward");await frames(3)
 assert(_flat(hero_at,w.player.global_position)>.18)
 await shot("04-real-luna-clear")
 # Wait actual local seconds rather than modifying the lease.
 for i in hz*9:
  if not roots.active():break
  await frames(1)
 assert(not roots.active() and not fox.has_meta("alchemy_rooted") and not item.has_meta("alchemy_rooted") and not food.has_meta("alchemy_rooted"));await shot("05-real-expiry")
 # Real flask hits a bare dry static surface next to fox and turtle.
 w.player.position=ground+Vector3.UP*.08;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 await _settle(fox,ground+Vector3.RIGHT*1.56)
 await _settle(turtle,ground+Vector3.RIGHT*1.60+Vector3.FORWARD*.35)
 await _settle(axo,ground+Vector3.LEFT*1.5)
 var target:Vector3=ground+Vector3.RIGHT*1.33+Vector3.BACK*.22
 target.y=w.stage.height_at(Vector2(target.x,target.z),-4.)
 id=await brew(["Flora"]);await _throw_at(id,target);await frames(ceili(hz*.70))
 assert(a.last_launch_hit.target=="terrain" and roots.rooted(fox) and roots.rooted(turtle) and not roots.rooted(w.player) and not roots.rooted(axo),str([a.last_launch_hit,roots.last_contacts,w.player.global_position,fox.global_position,turtle.global_position,target]))
 await shot("06-real-ground-impact")
 # Place the test player at a clear close firing angle; keep both rooted bodies fixed.
 w.player.position=fox.global_position+Vector3.LEFT*.90+Vector3.UP*.13;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 id=await brew(["Limbo"]);await throw_to(id,fox);await frames(2)
 assert(not roots.rooted(fox) and roots.rooted(turtle));await shot("07-real-selective-clear")
 # Being lifted loses the ground attachment and does not teleport back.
 turtle.linear_velocity=Vector3.UP*2.7;turtle.sleeping=false
 var highest:float=turtle.global_position.y
 for i in ceili(hz*.26):
  await frames(1);highest=maxf(highest,turtle.global_position.y)
 assert(not roots.rooted(turtle) and highest>ground.y+.05 and not roots.active(),str([highest,ground.y,roots.last_contacts,roots.leases.keys()]))
 await shot("08-real-lift-break")
 # Actual Lake duplicate, then the same independent CharacterBody on the bank.
 g.select_tool("wand");await frames(3);w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2);tap(KEY_E);await frames(hz/2);assert(w.lake.inside)
 var xp:=610.
 w.player.position=Lake.ground_point(Vector2(xp,Lake.shore_y(xp)-35.))+Vector3.UP*.06
 w.player.velocity=Vector3.ZERO
 await frames(hz);assert(w.lake.clones.size()==1)
 var clone:Node3D=w.lake.clones.LUNA_LAKE_COPY
 var clone_rid:RID=clone.get_rid()
 var bank:=Lake.ground_point(Vector2(650,600))
 w.player.position=bank+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 clone.position=bank+Vector3.RIGHT*.56+Vector3.UP*.10;clone.velocity=Vector3.ZERO;clone.ai_enabled=false;clone.action="ROAM"
 await frames(hz/2);assert(w.player.is_on_floor() and clone.is_on_floor() and not w.stage.in_water(clone.position))
 id=await brew(["Flora"]);await drink(id);await frames(ceili(hz*.65))
 assert(roots.rooted(w.player) and roots.rooted(clone) and clone.get_rid()==clone_rid and not roots.rooted(fox),str([roots.last_contacts,clone.position,bank]))
 await shot("09-real-lake-clone-roots")
 clone.ai_enabled=true;clone.roaming_goal=clone.position+Vector3.RIGHT*2.;clone.turn_time=5.;clone.age=8.
 var clone_at:Vector3=clone.global_position;await frames(ceili(hz*.75));assert(_flat(clone_at,clone.global_position)<.035 and clone.get_rid()==clone_rid)
 id=await brew(["Limbo"]);await drink(id);assert(not roots.rooted(w.player) and roots.rooted(clone))
 for i in hz*9:
  if not roots.active():break
  await frames(1)
 assert(not roots.active() and clone.get_rid()==clone_rid)
 await frames(ceili(hz*.5));assert(_flat(clone_at,clone.global_position)>.08)
 await shot("10-real-lake-clone-release")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R06 actual brew/drink/ground throw, area, actual creature/item roots on dry terrain, motion/clear/expiry/refresh, same RID ",hz," shell=",shell_mode);quit()
