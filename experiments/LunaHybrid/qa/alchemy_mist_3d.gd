extends "res://qa/alchemy_chill_3d.gd"
func _witness():
 var sg:Node=builder.staging_game;witness={"clouds":sg.alchemy.mist.snapshot(),"hero_rid":sg.world.player.get_rid(),"fox_rid":sg.foxes.MEADOWS_FOX.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_MIST_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R23")==[{"id":"MIST","value":14}])
 var home:Vector3=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;fox.relocate_local(w.player.global_position+Vector3.RIGHT*.53);await frames(hz/2)
 var hero_rid:RID=w.player.get_rid();var rid:RID=fox.get_rid();var hp:int=fox.hp
 assert(fox.apply_changes({"behavior_mode":"ATTACK","ai_enabled":true,"luna_relation":"HOSTILE"}))
 await frames(ceili(hz*.18));assert(fox.pursuit.angry and fox.pursuit.phase=="WINDUP",str([fox.pursuit.phase,fox.global_position,w.player.global_position]))
 await shot("01-real-attack-before-mist")
 var id:String=await brew(["Hydro","Pyro"]);await drink(id);await frames(3)
 assert(a.mist.clouds.size()==1 and a.mist.obscures(fox,w.player) and not fox.pursuit.angry and fox.pursuit.phase=="",str([a.mist.snapshot(),fox.pursuit.phase]))
 var health:float=g.health;var at:Vector3=fox.global_position;await frames(hz)
 assert(g.health==health and fox.hp==hp and fox.get_rid()==rid and fox.global_position.distance_to(at)<.18)
 await shot("02-real-mist-stops-attack")
 var origin:Vector3=a.mist.clouds[0].at
 # Moving away does not drag the volume; the same actual fox can see Luna again.
 var remote:Vector3=Stage.ground_point(Vector2(854,490))
 w.player.position=remote+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;fox.relocate_local(remote+Vector3.RIGHT*.53);await frames(hz/2)
 assert(not a.mist.obscures(fox,w.player) and a.mist.clouds[0].at==origin and fox.pursuit.angry)
 assert(fox.apply_changes({"behavior_mode":"IDLE","ai_enabled":false}));fox.pursuit.clear()
 await shot("03-real-fixed-cloud-not-attached")
 # Actual thrown vial hits the physical terrain, not a cursor overlay.
 var aim:Vector3=w.player.global_position+Vector3.LEFT*1.1+Vector3.BACK*.20;aim.y=0.
 assert(w.stage.is_walkable(aim))
 id=await brew(["Hydro","Pyro"]);await _throw_ground(id,aim)
 assert(a.mist.clouds.size()==2 and a.mist.clouds[1].at.distance_to(aim)<.25,str([a.last_launch_hit,a.mist.snapshot(),aim]))
 await shot("04-real-thrown-mist")
 id=await brew(["Hydro","Pyro"]);await drink(id);assert(a.mist.clouds.size()==3)
 # Fourth clear physical release replaces oldest, not the most recent.
 w.player.position=remote+Vector3.BACK*.48+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 id=await brew(["Hydro","Pyro"]);await drink(id);assert(a.mist.clouds.size()==3 and a.mist.clouds[0].at!=origin and a.mist.clouds[2].art.get_parent()==a.mist)
 await shot("05-real-three-volume-cap")
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and temporal.mist_clouds.size()==3 and a.mist.valid_snapshot(temporal.mist_clouds))
 var forged:Dictionary=temporal.duplicate(true);forged.mist_clouds.append(forged.mist_clouds[-1].duplicate());assert(core._validate(forged,true).is_empty())
 forged=temporal.duplicate(true);forged.mist_clouds[0].at[0]=10000.;assert(core._validate(forged,true).is_empty())
 await frames(ceili(hz*.3));assert(a.mist.clouds[-1].remaining<temporal.mist_clouds[-1].remaining)
 assert(core.restore(temporal),core.last_rejection);assert(a.mist.snapshot()==temporal.mist_clouds and fox.get_rid()==rid and w.player.get_rid()==hero_rid)
 await frames(3);await _quiet()
 var path:="user://luna_hybrid_profile_qa_mist_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path)
 assert(witness.isolated and witness.hero_rid!=hero_rid and witness.fox_rid!=rid and core._canon(witness.clouds)==core._canon(saved.core.mist_clouds))
 builder.queue_free()
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+18.
 while not a.mist.clouds.is_empty() and g.world_clock.world_seconds<until:await physics_frame
 assert(a.mist.clouds.is_empty() and not a.mist.obscures(fox,w.player))
 assert(g.world_clock.set_pace_scale(1.));await frames(4);await shot("06-real-mist-expiry")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R23 real local fog, actual hostile perception loss/recovery, thrown terrain, three cloud limit, isolated snapshot and expiry ",hz," shell=",shell_mode);quit()
