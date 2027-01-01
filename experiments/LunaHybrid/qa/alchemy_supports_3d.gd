extends "res://qa/alchemy_glow_3d.gd"
func _witness():
 var sg:Node=builder.staging_game;var ss:Node=sg.alchemy.supports
 var deck:Dictionary=ss.entries[1]
 witness={"rows":ss.snapshot(),"isolated":sg.world.get_world_3d()!=w.get_world_3d(),"on_tree":is_instance_valid(deck.body) and deck.body.collision_layer==1 and absf(sg.world.player.global_position.y-deck.at.y-float(ss.HEIGHTS.TREE_SUPPORT))<.075}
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
 await _quiet()
 var hot_core:RefCounted=g.world_history.restore_core;var hot_snapshot:Dictionary=hot_core.capture()
 assert(not hot_snapshot.is_empty() and hot_snapshot.alchemy_supports[0].cool>0. and hot_snapshot.alchemy_supports[0].cool<3.)
 var hot_time:float=hot_snapshot.alchemy_supports[0].cool
 await frames(ceili(hz*.3));assert(hot_core.restore(hot_snapshot),hot_core.last_rejection)
 magma=a.supports.entries[0]
 assert(is_equal_approx(float(magma.cool),hot_time) and not is_instance_valid(magma.body))
 await frames(hz*3)
 assert(magma.cool==0. and is_instance_valid(magma.body) and magma.body.collision_layer==1 and magma.age>.15 and g.health<hp and w.player.get_rid()==rid)
 var hit:=_floor_at(magma.at);assert(not hit.is_empty() and hit.collider==magma.body and absf(hit.position.y-magma.at.y-float(a.supports.HEIGHTS.MAGMA))<.015,str(hit))
 assert(a.supports.quiet())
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
 await shot("02b-real-tree-grown")
 # The physical character actually stands on the deck. A fixture places
 # it above the platform; native gravity and move_and_slide land it.
 w.player.global_position=tree.at+Vector3.UP*.40;w.player.velocity=Vector3.ZERO
 await frames(hz/2)
 var base_y:float=tree.at.y+float(a.supports.HEIGHTS.TREE_SUPPORT)
 assert(w.player.is_on_floor() and absf(w.player.global_position.y-base_y)<.075 and w.player.get_rid()==rid,str([w.player.global_position,base_y,w.player.is_on_floor()]))
 await shot("03-real-luna-on-tree-platform")
 assert(a.supports.plan("MAGMA",tree.at,24.).is_empty())
 assert(a.supports.quiet())
 await _quiet()
 var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and temporal.alchemy_supports.size()==2,core.last_rejection)
 var point:Vector3=w.player.global_position
 var fake:Dictionary=temporal.duplicate(true);fake.alchemy_supports[0].cool=4.;assert(core._validate(fake,true).is_empty())
 fake=temporal.duplicate(true);fake.alchemy_supports[1].at=fake.alchemy_supports[0].at.duplicate();assert(core._validate(fake,true).is_empty())
 await frames(ceili(hz*.3));assert(core.restore(temporal),core.last_rejection)
 assert(w.player.get_rid()==rid and w.player.global_position.distance_to(point)<.01 and is_equal_approx(float(a.supports.entries[0].remaining),float(temporal.alchemy_supports[0].remaining)))
 await frames(3);await _quiet()
 var path:="user://luna_hybrid_profile_qa_supports_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile3D.valid_payload,path)
 assert(witness.isolated and witness.on_tree and witness.rows.size()==2 and is_equal_approx(float(witness.rows[1].remaining),float(saved.core.alchemy_supports[1].remaining)),str(witness))
 builder.queue_free()
 # Exercise the actual restored fresh physics space after its next
 # solver steps, not solely the synchronous pre-step staging witness.
 var independent:=Builder.new();root.add_child(independent)
 assert(independent._construct(g));await frames(hz/2)
 var import_profile:=Profile3D.new()
 assert(import_profile.restore_staging(independent.staging_game,saved),import_profile.last_rejection)
 await frames(hz/3)
 var staged:Node=independent.staging_world;var staged_deck:Dictionary=independent.staging_game.alchemy.supports.entries[1]
 var ray:=PhysicsRayQueryParameters3D.create(staged.player.global_position+Vector3.UP*.15,staged.player.global_position-Vector3.UP*.15,1);ray.exclude=[staged.player.get_rid()]
 var rebuilt:Dictionary=staged.get_world_3d().direct_space_state.intersect_ray(ray)
 assert(staged.player.is_on_floor() and absf(staged.player.global_position.y-staged_deck.at.y-float(a.supports.HEIGHTS.TREE_SUPPORT))<.075 and not rebuilt.is_empty() and rebuilt.collider==staged_deck.body,str([staged.player.global_position,rebuilt]))
 independent._dispose();independent.queue_free()
 tree=a.supports.entries[1]
 await shot("04-real-supports-restored")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 assert(g.world_clock.set_pace_scale(8.));await _wait_sim(27.)
 assert(g.world_clock.set_pace_scale(1.));await frames(hz/2)
 assert(a.supports.entries.is_empty() and w.player.is_on_floor() and absf(w.player.global_position.y-tree.at.y)<.075 and w.player.get_rid()==rid)
 await shot("05-real-supports-expired")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R17/R18 real hot-to-cooled magma, bounded physical tree support, permanent anchors rejected, profile on actual deck, expiry and same native body ",hz," shell=",shell_mode);quit()
