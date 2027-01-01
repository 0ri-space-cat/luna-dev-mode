extends "res://qa/alchemy_glow_3d.gd"
func _floor_at(p0:Vector3)->Dictionary:
 var q:=PhysicsRayQueryParameters3D.create(p0+Vector3.UP*.70,p0-Vector3.UP*.15,1);q.exclude=[w.player.get_rid()]
 return w.get_world_3d().direct_space_state.intersect_ray(q)
func _wait_sim(seconds:float):
 var until:float=g.world_clock.world_seconds+seconds
 while g.world_clock.world_seconds<until:await physics_frame
 await process_frame
func _cast_ground(id:String,at:Vector3):
 assert(p.active_id()==id)
 var screen:Vector2=w.camera.unproject_position(at);click(screen);await frames(3);assert(not p.owns(id) and a.flights.size()==1)
 for i in hz*2:
  await physics_frame
  if a.flights.is_empty():break
 await process_frame
 assert(a.flights.is_empty())
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_SUPPORT_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1";await _fresh()
 assert(Recipes.effects("ALC-R17")==[{"id":"MAGMA","value":24}] and Recipes.effects("ALC-R18")==[{"id":"TREE_SUPPORT","value":26}])
 var home:Vector3=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var origin:Vector3=w.player.global_position;var rid:RID=w.player.get_rid();var hp:float=g.health
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;fox.relocate_local(origin+Vector3.RIGHT*2.7);await frames(hz/2)
 var id:String=await brew(["Geo","Pyro"]);await drink(id)
 assert(a.supports.entries.size()==1)
 var magma:Dictionary=a.supports.entries[0];assert(magma.kind=="MAGMA" and magma.cool>0. and not is_instance_valid(magma.body) and is_instance_valid(magma.art))
 assert(w.player.has_meta("alchemy_burn_active"))
 await shot("01-real-hot-magma")
 await frames(hz*3)
 assert(magma.cool==0. and is_instance_valid(magma.body) and magma.body.collision_layer==1 and magma.age>.15 and g.health<hp and w.player.get_rid()==rid)
 var hit:=_floor_at(magma.at);assert(not hit.is_empty() and hit.collider==magma.body and absf(hit.position.y-magma.at.y-float(a.supports.HEIGHTS.MAGMA))<.015,str(hit))
 assert(g.world_history.restore_core.capture().is_empty())
 # Temporary surfaces cannot be used as stable phase or portal landings.
 var shape:CapsuleShape3D=w.collider.shape
 var supported:Vector3=magma.at+Vector3.UP*(float(a.supports.HEIGHTS.MAGMA)+.03)
 var exclusions:Array[RID]=[rid];assert(not g.spatial_wand._dry_support(shape,supported,exclusions))
 var screen:Vector2=w.camera.unproject_position(magma.at+Vector3.UP*float(a.supports.HEIGHTS.MAGMA))
 assert(g.portals.candidate(screen,.55).is_empty())
 await shot("02-real-cooled-physical-magma")
 # Ground projection at a real, nearby dry patch, not an injected support.
 var dest:Vector3=origin+Vector3.LEFT*1.35
 assert(not a.supports.plan("TREE_SUPPORT",dest,26.).is_empty())
 id=await brew(["Flora","Geo"]);await _cast_ground(id,dest);await frames(ceili(hz*.35))
 assert(a.supports.entries.size()==2,str([a.last_launch_hit,a.supports.entries.size()]))
 var tree:Dictionary=a.supports.entries[1];assert(tree.kind=="TREE_SUPPORT" and tree.body.collision_layer==1 and tree.age>=.23)
 hit=_floor_at(tree.at)
 assert(not hit.is_empty() and hit.collider==tree.body and absf(hit.position.y-tree.at.y-float(a.supports.HEIGHTS.TREE_SUPPORT))<.015,str(hit))
 # The physical character actually stands on the deck. A fixture places
 # it above the platform; native gravity and move_and_slide land it.
 w.player.global_position=tree.at+Vector3.UP*.40;w.player.velocity=Vector3.ZERO
 await frames(hz/2)
 var base_y:float=tree.at.y+float(a.supports.HEIGHTS.TREE_SUPPORT)
 assert(w.player.is_on_floor() and absf(w.player.global_position.y-base_y)<.075 and w.player.get_rid()==rid,str([w.player.global_position,base_y,w.player.is_on_floor()]))
 await shot("03-real-luna-on-tree-platform")
 assert(a.supports.plan("MAGMA",tree.at,24.).is_empty())
 assert(g.world_history.restore_core.capture(true).is_empty())
 assert(g.world_clock.set_pace_scale(8.));await _wait_sim(27.)
 assert(g.world_clock.set_pace_scale(1.));await frames(hz/2)
 assert(a.supports.entries.is_empty() and w.player.is_on_floor() and absf(w.player.global_position.y-tree.at.y)<.075 and w.player.get_rid()==rid)
 await shot("04-real-supports-expired")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R17/R18 real hot-to-cooled magma, bounded physical tree support, permanent anchors rejected, expiry and same native body ",hz," shell=",shell_mode);quit()
