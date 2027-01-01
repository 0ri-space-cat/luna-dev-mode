extends "res://qa/world_restore_lake_fauna_3d.gd"
const Egress=preload("res://mechanics/lake_fauna_egress_3d.gd")
var case_name:="west"
var steps:=0
var max_step:=0.
func _start_birth(source:RigidBody3D,x:float,number:int)->RigidBody3D:
 for i in hz*8:
  if float(w.lake.cooldowns.get(source.entity_id,0.))<=0. and w.lake.global_cooldown<=0.:break
  await frames(1)
 assert(w.lake.fauna_count==number-1)
 await _place(source,Lake.ground_point(Vector2(x,Lake.shore_y(x)-42.)))
 for i in hz*5:
  if w.lake.fauna_count==number:break
  await frames(1)
 assert(w.lake.fauna_count==number and w.lake.clones.is_empty(),str([source.position,w.lake.fauna_count]))
 var born:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  if b.get_meta(&"profile_lake_copy_index",0)==number:born=b;break
 assert(is_instance_valid(born) and w.lake.births.has(born.entity_id) and born.get_meta(&"profile_spawn_parent")==source.entity_id and born.hp==source.hp and born.paint_color==source.paint_color)
 var birth:Dictionary=w.lake.births[born.entity_id];var path:Array=birth.route
 assert(path.size()>3 and Egress.wet_support(w.lake.cave,path.front()) and not Egress.wet_support(w.lake.cave,path.back()))
 # Actual supported sampled route; each consecutive physical floor node
 # is within the bounded sampling stride, not a fictional jump to shore.
 var exclude:Array[RID]=[born.get_rid()]
 for i in range(path.size()):
  assert(not Egress.probe(w.lake.cave,path[i],born.collider.shape,exclude).is_empty())
  if i>0:assert((path[i] as Vector3).distance_to(path[i-1])<.27)
 return born
func _settle(b:RigidBody3D,shot_name:String):
 var ids:=_native(b);var prior:Vector3=b.global_position;var id:String=b.entity_id
 var birth_at:Vector3=prior
 for i in hz*15:
  if not w.lake.births.has(id):break
  await frames(1);steps+=1
  var dist:float=b.global_position.distance_to(prior);max_step=maxf(max_step,dist);prior=b.global_position
  assert(dist<.25,"detected nonphysical jump: "+str(dist))
 assert(not w.lake.births.has(id) and not Egress.wet_support(w.lake.cave,b.global_position) and not b.has_meta(&"lake_birth_active") and _native(b)==ids and b.global_position.distance_to(birth_at)>.30,str([case_name,id,b.global_position,w.lake.births]))
 await frames(hz/2);await screenshot(shot_name)
func _find(kind:String)->RigidBody3D:
 for b:RigidBody3D in g.foxes.values():
  if b.species==kind and not b.has_meta(&"profile_spawn_origin"):return b
 return null
func _fox_case(x:float):
 var source:RigidBody3D=g.foxes.MEADOWS_FOX
 source.damage(17);source.begin_recolor(Color("#74d8aa"),.43);await frames(hz*2)
 await _place(source,Lake.ground_point(Vector2(1020.,665.)))
 var first:=await _start_birth(source,900.,1);await screenshot("01-first-real-water-birth")
 await _place(source,Lake.ground_point(Vector2(1020.,665.)));await _settle(first,"02-first-natural-egress")
 await _place(first,Lake.ground_point(Vector2(660. if x==420. else 350.,665.)))
 first.damage(9);assert(first.apply_changes({"size":.85,"speed":.8}));await frames(hz*2)
 var second:=await _start_birth(source,x,2);await screenshot("03-second-real-water-birth")
 await _place(source,Lake.ground_point(Vector2(1020.,665.)));await _settle(second,"04-second-natural-egress")
 assert(first.hp==74 and second.hp==83 and w.lake.fauna_count==2 and not first.stored and not second.stored)
func _species_case():
 var turtle:=_find("turtle");var axo:=_find("axolotl")
 assert(is_instance_valid(turtle) and is_instance_valid(axo))
 await _place(turtle,Lake.ground_point(Vector2(1020.,665.)));assert(turtle.apply_changes({"size":1.24}));await frames(hz*2)
 var large:=await _start_birth(turtle,900.,1);assert(absf(large.size_current-float(turtle.record.get_parameter("size")))<.001 and large.size_current>1.20 and large.species=="turtle")
 await screenshot("01-large-turtle-born")
 await _place(turtle,Lake.ground_point(Vector2(1020.,665.)));await _settle(large,"02-large-turtle-egress")
 # Separate the existing large bodies on actual dry Lake support.
 await _place(large,Lake.ground_point(Vector2(350.,665.)));await _place(turtle,Lake.ground_point(Vector2(780.,665.)))
 await _place(axo,Lake.ground_point(Vector2(1020.,665.)));assert(axo.apply_changes({"size":.78}));await frames(hz*2)
 var small:=await _start_birth(axo,420.,2);assert(absf(small.size_current-float(axo.record.get_parameter("size")))<.001 and small.size_current<.85 and small.species=="axolotl")
 await screenshot("03-small-axolotl-born")
 await _place(axo,Lake.ground_point(Vector2(1020.,665.)));await _settle(small,"04-small-axolotl-egress")
func _approach_wet(b:RigidBody3D):
 var px:Vector2=Lake.source_point(b.global_position)
 await _move(Lake.ground_point(Vector2(px.x,Lake.shore_y(px.x)+22.)))
 assert(g._near(b),str([b.global_position,w.player.global_position]))
func _custody_case():
 var source:RigidBody3D=g.foxes.MEADOWS_FOX
 await _place(source,Lake.ground_point(Vector2(1020.,665.)))
 var first:=await _start_birth(source,900.,1);var id:String=first.entity_id;var ids:=_native(first)
 await _place(source,Lake.ground_point(Vector2(1020.,665.)));await _approach_wet(first)
 g.select_tool("gravity-gun");await frames(2);var screen:=target(first);motion(screen);button(screen,true)
 assert(g.pull_held and g.pull_target==first and first.held)
 await frames(ceili(hz*.16));assert(w.lake.births.has(id) and w.lake.births[id].route.is_empty() and first.has_meta(&"lake_birth_active") and _native(first)==ids)
 await screenshot("01-real-gravity-intercept-pauses-route")
 button(screen,false);await frames(2);assert(not first.held and not g.pull_held)
 await _settle(first,"02-release-natural-egress")
 await _place(first,Lake.ground_point(Vector2(350.,665.)))
 await _move(Lake.ground_point(Vector2(520.,665.)))
 var second:=await _start_birth(source,420.,2);var id2:String=second.entity_id;var native2:=_native(second)
 await _place(source,Lake.ground_point(Vector2(1020.,665.)));await _approach_wet(second)
 g.select_tool("tamagotchi");await frames(2);click(target(second));await frames(ceili(hz*.65))
 assert(g.capsule==second and second.stored and second.freeze and not second.visible and not w.lake.births.has(id2) and not second.has_meta(&"lake_birth_active") and _native(second)==native2)
 await screenshot("03-actual-pokeball-stow-finishes-egress")
 await _release_ball();assert(not second.stored and second.visible and not second.has_meta(&"lake_birth_active") and _native(second)==native2)
 await screenshot("04-actual-pokeball-release-no-stale-route")
func _blocker_case():
 var source:RigidBody3D=g.foxes.MEADOWS_FOX
 await _place(source,Lake.ground_point(Vector2(1020.,665.)))
 var born:=await _start_birth(source,900.,1);var id:String=born.entity_id;var ids:=_native(born)
 var initial_path:Array=w.lake.births[id].route.duplicate();var point:Vector3=initial_path[initial_path.size()/2]
 # Temporary QA-only real solid wall. Insert after birth to exercise
 # revalidation, not the initial candidate filter. No authored geometry
 # is edited and the same native collider must remain on either side.
 var wall:=StaticBody3D.new();wall.collision_layer=8;wall.collision_mask=0
 var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(1.2,1.6,.38);c.shape=sh;wall.add_child(c)
 var mesh:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=sh.size;mesh.mesh=box;wall.add_child(mesh)
 w.add_child(wall);wall.global_position=point+Vector3.UP*.8
 await _place(source,Lake.ground_point(Vector2(1020.,665.)))
 await screenshot("01-real-temporary-collision-blocker")
 var changed:=false;var prior:Vector3=born.global_position
 for i in hz*4:
  if not w.lake.births.has(id):break
  await frames(1);steps+=1;var dist:float=born.global_position.distance_to(prior);max_step=maxf(max_step,dist);prior=born.global_position
  assert(dist<.25 and _native(born)==ids)
  if w.lake.births.has(id) and w.lake.births[id].route!=initial_path:changed=true
 assert(changed,"actual next segment obstruction must trigger route replacement or waiting")
 # A real solver collision may touch the wall, never pass through it.
 var delta:Vector3=born.global_position-wall.global_position
 assert(absf(delta.x)>.55 or absf(delta.z)>.17 or not Egress.wet_support(w.lake.cave,born.global_position))
 await screenshot("02-detour-or-safe-wait")
 wall.queue_free();await frames(3)
 if w.lake.births.has(id):await _settle(born,"03-clear-route-natural-egress")
 else:await screenshot("03-clear-route-natural-egress")
 assert(_native(born)==ids and not Egress.wet_support(w.lake.cave,born.global_position));await screenshot("04-existing-native-body-on-shore")
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_LAKE_EGRESS_PROOF");case_name=OS.get_environment("LUNA_EGRESS_CASE") if not OS.get_environment("LUNA_EGRESS_CASE").is_empty() else "west"
 var shell_mode:bool=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_qa_lake_egress_%s_%s.cfg"%[case_name,hz];DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 await _move(Stage.ground_point(Vector2(640.,455.)))
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 g.select_tool("time-button");await frames(hz);await _travel(true);await _move(Lake.ground_point(Vector2(520.,665.)))
 if case_name=="west":await _fox_case(420.)
 elif case_name=="east":await _fox_case(900.)
 elif case_name=="species":await _species_case()
 elif case_name=="custody":await _custody_case()
 elif case_name=="blocker":await _blocker_case()
 else:assert(false,"unknown case")
 assert(w.lake.births.is_empty() and steps>0 and max_step<.25)
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual Lake egress ",case_name," ",hz," shell=",shell_mode," native solver steps=",steps," max step=",max_step);quit()
