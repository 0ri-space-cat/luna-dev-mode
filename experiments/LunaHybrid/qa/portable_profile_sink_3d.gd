extends "res://qa/alchemy_glow_3d.gd"
func _remaining(b:Node3D)->float:return float(a.sink.rows.get(b.get_instance_id(),{}).get("remaining",0.))
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX;var sa:Node=sg.alchemy;var hero:Node3D=sg.world.player
 witness={"hero":sa.sink.rows[hero.get_instance_id()].remaining,"fox":sa.sink.rows[b.get_instance_id()].remaining,"hero_rid":hero.get_rid(),"fox_rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d(),"positions":[hero.global_position,b.global_position],"layer":hero.collision_layer,"fox_layer":b.collision_layer,"frozen":b.freeze}
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_SINK_PROFILE_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1";await _fresh()
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.10);await frames(hz/2)
 var hero_rid:RID=w.player.get_rid();var fox_rid:RID=fox.get_rid()
 var hero_id:String=await brew(["Geo","Hydro"]);var hero_slot:int=p.records[hero_id].slot
 var clear_id:String=await brew(["Limbo"]);var clear_slot:int=p.records[clear_id].slot
 var id:String=await brew(["Geo","Hydro"]);await throw_to(id,fox)
 assert(p.select_slot(hero_slot));await drink(hero_id);await frames(6)
 assert(w.player.has_meta("alchemy_sink_active") and fox.has_meta("alchemy_sink_active"))
 await _quiet()
 var core:RefCounted=g.world_history.restore_core;var stable:Dictionary=core.capture(true)
 assert(stable.profile_sink.size()==2 and core.capture().is_empty())
 var forged:Dictionary=stable.duplicate(true);forged.profile_sink.MEADOWS_FOX.remaining=21.;assert(core._validate(forged,true).is_empty())
 forged=stable.duplicate(true);forged.profile_sink.MEADOWS_FOX.point[0]+=1.;assert(core._validate(forged,true).is_empty())
 forged=stable.duplicate(true);forged.profile_sink.NOT_A_BODY=forged.profile_sink.MEADOWS_FOX.duplicate();assert(core._validate(forged,true).is_empty())
 var actual:Vector3=w.player.global_position;var fauna_at:Vector3=fox.global_position
 await shot("01-real-sink-before-save")
 var path:="user://luna_hybrid_profile_qa_sink_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile3D.valid_payload,path);var hero_left:float=saved.core.profile_sink["@LUNA"].remaining;var fox_left:float=saved.core.profile_sink.MEADOWS_FOX.remaining
 assert(witness.isolated and witness.layer==32 and witness.fox_layer==32 and witness.frozen and witness.hero_rid!=hero_rid and witness.fox_rid!=fox_rid and is_equal_approx(witness.hero,hero_left) and is_equal_approx(witness.fox,fox_left) and actual.distance_to(witness.positions[0])<.002 and fauna_at.distance_to(witness.positions[1])<.002,str(witness))
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh()
 g.set_meta(&"profile_import_staging",true);var profile:=Profile3D.new();assert(profile.restore_staging(g,saved),profile.last_rejection)
 fox=g.foxes.MEADOWS_FOX;assert(fox.get_rid()!=fox_rid and is_equal_approx(_remaining(w.player),hero_left) and is_equal_approx(_remaining(fox),fox_left))
 await frames(4);assert(w.player.global_position.distance_to(actual)<.002 and fox.global_position.distance_to(fauna_at)<.002)
 await shot("02-real-fresh-sink-profile")
 assert(p.select_slot(clear_slot));await drink(clear_id);await frames(4)
 assert(not w.player.has_meta("alchemy_sink_active") and fox.has_meta("alchemy_sink_active"))
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+10.
 while fox.has_meta("alchemy_sink_active") and g.world_clock.world_seconds<until:await physics_frame
 assert(not fox.has_meta("alchemy_sink_active") and not a.sink.active());assert(g.world_clock.set_pace_scale(1.));await frames(hz/2);await shot("03-real-restored-sink-expired")
 assert(w.player.is_on_floor() and fox.grounded and fox.collision_layer==4,str([w.player.global_position,fox.global_position,w.player.is_on_floor(),fox.grounded,fox.collision_layer,fox.freeze]))
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS settled sunk profile, real submerged poses, same finite lease, no replay, physical clear and expiry ",hz," shell=",shell_mode);quit()
