extends "res://qa/alchemy_glow_3d.gd"
func _remaining(b:Node3D)->float:return float(a.state.get(b.get_instance_id(),{}).get("angel_remaining",0.))
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX;var sa:Node=sg.alchemy
 witness={"hero":sa.state[sg.world.player.get_instance_id()].angel_remaining,"fox":sa.state[b.get_instance_id()].angel_remaining,"hero_rid":sg.world.player.get_rid(),"fox_rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d(),"glow":sa.glow_sources().size()}
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_ANGEL_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R38")==[{"id":"GLOW","value":18},{"id":"REGEN","value":18},{"id":"ANGEL_AURA","value":18}])
 var home:Vector3=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.52);await frames(hz/2)
 var rid:RID=fox.get_rid();var hero_rid:RID=w.player.get_rid()
 g.health=75.
 var id:String=await brew(["Amora","Eterna","Lumo"]);await drink(id);assert(_remaining(w.player)>17. and w.player.has_meta("alchemy_glow_active") and a.glow_sources().size()==1)
 assert(fox.apply_changes({"behavior_mode":"ATTACK","ai_enabled":true,"luna_relation":"HOSTILE"}))
 var distance:float=fox.global_position.distance_to(w.player.global_position)
 await frames(hz);assert(a.angel_target(fox)==w.player and not fox.pursuit.angry and fox.pursuit.phase=="" and fox.global_position.distance_to(w.player.global_position)<distance-.15 and g.health>75.,str([distance,fox.global_position,w.player.global_position,g.health,fox.pursuit.phase]))
 await shot("01-real-angel-attracts-hostile-fox")
 assert(fox.apply_changes({"behavior_mode":"IDLE","ai_enabled":false}));fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.15);fox.damage(12);await frames(hz/2)
 var hp:int=fox.hp;id=await brew(["Amora","Eterna","Lumo"]);await throw_to(id,fox);await frames(ceili(hz*1.1))
 assert(_remaining(fox)>15. and fox.has_meta("alchemy_glow_active") and fox.hp>hp and a.glow_sources().size()==2 and fox.get_rid()==rid)
 var turtle:RigidBody3D=g.foxes.MEADOWS_TURTLE_2
 turtle.relocate_local(fox.global_position+Vector3.RIGHT*1.3);await frames(hz/2)
 assert(turtle.apply_changes({"behavior_mode":"WANDER","ai_enabled":true}))
 distance=turtle.global_position.distance_to(fox.global_position);await frames(hz)
 assert(a.angel_target(turtle)==fox and turtle.global_position.distance_to(fox.global_position)<distance-.08,str([distance,turtle.global_position,fox.global_position]))
 assert(turtle.apply_changes({"behavior_mode":"IDLE","ai_enabled":false}));await frames(hz/2)
 await shot("02-real-two-angel-sources")
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and temporal.temporary_statuses["@LUNA"].angel>0. and temporal.temporary_statuses.MEADOWS_FOX.angel>0.)
 var l:float=temporal.temporary_statuses["@LUNA"].angel;var f:float=temporal.temporary_statuses.MEADOWS_FOX.angel
 var forged:Dictionary=temporal.duplicate(true);forged.temporary_statuses.MEADOWS_FOX.angel=31.;assert(core._validate(forged,true).is_empty())
 await frames(ceili(hz*.3));assert(_remaining(fox)<f)
 assert(core.restore(temporal),core.last_rejection);assert(is_equal_approx(_remaining(fox),f) and is_equal_approx(_remaining(w.player),l) and fox.get_rid()==rid and w.player.get_rid()==hero_rid and a.glow_sources().size()==2)
 await frames(3);await _quiet()
 var path:="user://luna_hybrid_profile_qa_angel_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path)
 assert(witness.isolated and witness.hero_rid!=hero_rid and witness.fox_rid!=rid and witness.glow==2 and is_equal_approx(witness.hero,saved.core.temporary_statuses["@LUNA"].angel) and is_equal_approx(witness.fox,saved.core.temporary_statuses.MEADOWS_FOX.angel))
 builder.queue_free()
 id=await brew(["Limbo"]);await drink(id);assert(_remaining(w.player)==0. and _remaining(fox)>0. and a.glow_sources().size()==1 and not w.player.has_meta("alchemy_angel_active"))
 await shot("03-real-selective-clear")
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+20.
 while fox.has_meta("alchemy_angel_active") and g.world_clock.world_seconds<until:await physics_frame
 assert(not fox.has_meta("alchemy_angel_active") and _remaining(fox)==0. and fox.get_rid()==rid and a.glow_sources().is_empty())
 assert(g.world_clock.set_pace_scale(1.));await frames(4);await shot("04-real-angel-expired")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R38 real three-effect Angel brew, nearest actual source attracts hostile and other fauna, exact isolated profile, clear and expiry ",hz," shell=",shell_mode);quit()
