extends "res://qa/alchemy_chill_3d.gd"
func _remaining(b:Node3D)->float:return float(a.state.get(b.get_instance_id(),{}).get("remaining",0.))
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX;var sa:Node=sg.alchemy
 witness={"hero":sa.state[sg.world.player.get_instance_id()].remaining,"hero_mass":sg.luna_effective_mass(),"fox":sa.state[b.get_instance_id()].remaining,"mass":b.mass,"base":b.get_parameter("mass"),"size":b.size_current,"goal":b.size_goal,"hero_rid":sg.world.player.get_rid(),"fox_rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_TITAN_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R26")==[{"id":"TITAN","value":16}])
 var home:Vector3=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.35);await frames(hz/2)
 var rid:RID=fox.get_rid();var hero_rid:RID=w.player.get_rid();var initial_speed:float=g.luna_speed;var base:float=fox.mass;var size:float=fox.size_current;var hp:int=fox.hp
 var at:Vector3=fox.global_position;var speed:float=await _fox_walk(fox);assert(speed>.1)
 fox.relocate_local(at);await frames(hz/2)
 var id:String=await brew(["Geo"]);await throw_to(id,fox);assert(fox.mass==base*4.)
 id=await brew(["Cosmo","Geo"]);await throw_to(id,fox);await frames(hz)
 assert(fox.has_meta("alchemy_titan_active") and fox.has_meta("alchemy_stone_active") and is_equal_approx(fox.mass,base*5.) and is_equal_approx(float(fox.get_parameter("mass")),base) and absf(fox.size_current-size*1.8)<.015 and fox.get_rid()==rid and fox.hp==hp and absf(fox.drive_speed()-float(fox.get_parameter("speed"))*.52)<.001,str([fox.size_current,fox.mass,fox.drive_speed()]))
 var giant:float=await _fox_walk(fox);assert(giant>speed*.35 and giant<speed*.70,str([speed,giant]))
 fox.relocate_local(at);await frames(hz/2)
 await shot("01-real-titan-fox")
 id=await brew(["Cosmo","Geo"]);await drink(id);await frames(hz)
 assert(w.player.has_meta("alchemy_titan_active") and g.luna_effective_mass()==5. and absf(w.physical_size-1.55)<.015 and w.player.get_rid()==hero_rid and g.luna_speed==initial_speed)
 var slow:float=await _player_walk();assert(slow>initial_speed*.45 and slow<initial_speed*.59,str(slow))
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 await shot("02-real-titan-both")
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and temporal.temporary_statuses["@LUNA"].scale_lease.mode=="TITAN" and temporal.temporary_statuses.MEADOWS_FOX.scale_lease.mode=="TITAN")
 var l:float=temporal.temporary_statuses["@LUNA"].scale_lease.remaining;var f:float=temporal.temporary_statuses.MEADOWS_FOX.scale_lease.remaining
 var forged:Dictionary=temporal.duplicate(true);forged.temporary_statuses.MEADOWS_FOX.scale_lease.expected=2.2;assert(core._validate(forged,true).is_empty())
 await frames(ceili(hz*.3));assert(_remaining(fox)<f)
 assert(core.restore(temporal),core.last_rejection);assert(is_equal_approx(_remaining(fox),f) and is_equal_approx(_remaining(w.player),l) and fox.get_rid()==rid and fox.mass==base*5. and g.luna_effective_mass()==5.)
 await frames(3);await _quiet()
 var path:="user://luna_hybrid_profile_qa_titan_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path)
 assert(witness.isolated and witness.hero_rid!=hero_rid and witness.fox_rid!=rid and witness.hero_mass==5. and witness.mass==base*5. and witness.base==base and is_equal_approx(witness.hero,saved.core.temporary_statuses["@LUNA"].scale_lease.remaining) and is_equal_approx(witness.fox,saved.core.temporary_statuses.MEADOWS_FOX.scale_lease.remaining))
 await shot("03-real-restored-titan")
 builder.queue_free()
 # Replacing Titan by a normal size effect releases 5x weight without erasing a fresh independent stone dose.
 id=await brew(["Geo"]);await throw_to(id,fox);assert(fox.mass==base*5.)
 id=await brew(["Cosmo","Eterna"]);assert(Recipes.resolve(["Cosmo","Eterna"])=="ALC-R44");await throw_to(id,fox);await frames(hz)
 assert(not fox.has_meta("alchemy_titan_active") and fox.has_meta("alchemy_stone_active") and fox.mass==base*4. and absf(fox.size_current-size*1.6)<.02)
 await shot("04-normal-grow-replaces-titan")
 id=await brew(["Limbo"]);await drink(id);await frames(hz);assert(g.luna_effective_mass()==1. and absf(w.physical_size-1.)<.02)
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+25.
 while (fox.has_meta("alchemy_size_active") or fox.has_meta("alchemy_stone_active")) and g.world_clock.world_seconds<until:await physics_frame
 assert(g.world_clock.set_pace_scale(1.));await frames(hz)
 assert(not fox.has_meta("alchemy_size_active") and not fox.has_meta("alchemy_stone_active") and fox.mass==base and absf(fox.size_current-size)<.02 and fox.hp==hp and fox.get_rid()==rid,str([fox.has_meta("alchemy_size_active"),fox.has_meta("alchemy_stone_active"),fox.mass,fox.size_current,fox.size_goal,fox.hp,fox.get_rid(),a.state.get(fox.get_instance_id(),{})]))
 await frames(4);await shot("05-real-expiry")
 # Natural Titan expiry, while an independently newer Stone lease survives.
 fox.relocate_local(at);await frames(hz/2)
 id=await brew(["Cosmo","Geo"]);await throw_to(id,fox);await frames(hz);assert(fox.mass==base*5.)
 id=await brew(["Geo"]);await throw_to(id,fox);assert(fox.mass==base*5. and fox.has_meta("alchemy_stone_active"))
 assert(g.world_clock.set_pace_scale(8.));until=g.world_clock.world_seconds+18.
 while fox.has_meta("alchemy_titan_active") and g.world_clock.world_seconds<until:await physics_frame
 assert(not fox.has_meta("alchemy_titan_active") and fox.has_meta("alchemy_stone_active") and fox.mass==base*4.)
 assert(g.world_clock.set_pace_scale(1.));await frames(hz)
 assert(absf(fox.size_current-size)<.025 and fox.get_rid()==rid)
 await shot("06-real-natural-titan-expiry-stone-survives")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R26 real Titan 1.8 size within current clearance, 5x mass priority, .52 drive, real profile and clean replacement ",hz," shell=",shell_mode);quit()
