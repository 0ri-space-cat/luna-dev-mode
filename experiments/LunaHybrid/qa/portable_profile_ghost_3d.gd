extends "res://qa/alchemy_glow_3d.gd"
func _remaining(b:Node3D)->float:return float(a.ghost.rows.get(b.get_instance_id(),{}).get("remaining",0.))
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX;var sa:Node=sg.alchemy;var hero:Node3D=sg.world.player
 witness={"hero":sa.ghost.rows[hero.get_instance_id()].remaining,"fox":sa.ghost.rows[b.get_instance_id()].remaining,"hero_rid":hero.get_rid(),"fox_rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d(),"lift":hero.has_meta("alchemy_glide_lift"),"pairs":hero.get_collision_exceptions().has(b) and b.get_collision_exceptions().has(hero)}
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_GHOST_PROFILE_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1";await _fresh()
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.10);await frames(hz/2)
 var hero_rid:RID=w.player.get_rid();var fox_rid:RID=fox.get_rid()
 var id:String=await brew(["Eterna","Mori","Tempo"]);await drink(id);await frames(hz)
 id=await brew(["Eterna","Mori","Tempo"]);await throw_to(id,fox);await frames(hz)
 assert(w.player.has_meta("alchemy_ghost_active") and fox.has_meta("alchemy_ghost_active") and w.player.is_on_floor())
 await _quiet()
 var core:RefCounted=g.world_history.restore_core;var stable:Dictionary=core.capture(true)
 assert(stable.profile_ghost.size()==2 and core.capture().is_empty())
 var forged:Dictionary=stable.duplicate(true);forged.profile_ghost.MEADOWS_FOX=99.;assert(core._validate(forged,true).is_empty())
 forged=stable.duplicate(true);forged.profile_ghost.MEADOWS_FOX=0.;assert(core._validate(forged,true).is_empty())
 forged=stable.duplicate(true);forged.profile_ghost.NOT_A_BODY=2.;assert(core._validate(forged,true).is_empty())
 var overlap:Vector3=w.player.global_position;w.player.global_position=fox.global_position;w.player.velocity=Vector3.ZERO;await frames(3)
 assert(core.capture(true).is_empty() or core._validate(core.capture(true),true).is_empty())
 w.player.global_position=overlap;w.player.velocity=Vector3.ZERO;await frames(4);await _quiet()
 await shot("01-real-ghost-before-save")
 var path:="user://luna_hybrid_profile_qa_ghost_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile3D.valid_payload,path);var hero_left:float=saved.core.profile_ghost["@LUNA"];var fox_left:float=saved.core.profile_ghost.MEADOWS_FOX
 assert(witness.isolated and witness.pairs and not witness.lift and witness.hero_rid!=hero_rid and witness.fox_rid!=fox_rid and is_equal_approx(witness.hero,hero_left) and is_equal_approx(witness.fox,fox_left),str(witness))
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh()
 g.set_meta(&"profile_import_staging",true);var profile:=Profile3D.new();assert(profile.restore_staging(g,saved),profile.last_rejection)
 fox=g.foxes.MEADOWS_FOX;assert(fox.get_rid()!=fox_rid and is_equal_approx(_remaining(w.player),hero_left) and is_equal_approx(_remaining(fox),fox_left) and not w.player.has_meta("alchemy_glide_lift") and w.player.get_collision_exceptions().has(fox))
 await frames(4);assert(w.player.is_on_floor() and w.player.velocity.y<=.01)
 await shot("02-real-fresh-ghost-profile")
 var from:float=w.player.global_position.x;Input.action_press("walk_right");await frames(ceili(hz*1.2));Input.action_release("walk_right");await frames(3)
 assert(w.player.global_position.x>from+.5 and w.player.global_position.x>fox.global_position.x+.1)
 a.ghost.clear_body(w.player);await frames(3)
 assert(not w.player.has_meta("alchemy_ghost_active") and fox.has_meta("alchemy_ghost_active"))
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+35.
 while fox.has_meta("alchemy_ghost_active") and g.world_clock.world_seconds<until:await physics_frame
 assert(not fox.has_meta("alchemy_ghost_active") and a.ghost.pairs.is_empty());assert(g.world_clock.set_pace_scale(1.));await frames(4);await shot("03-real-restored-ghost-expired")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS settled ghost portable profile, real independent RIDs, no lift replay, rejects overlap and invalid ids/time, physical crossing and expiry ",hz," shell=",shell_mode);quit()
