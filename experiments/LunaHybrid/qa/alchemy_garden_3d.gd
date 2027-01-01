extends "res://qa/alchemy_glow_3d.gd"
func _witness():
 var sg:Node=builder.staging_game;witness={"garden":sg.alchemy.garden.snapshot(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_GARDEN_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R33")==[{"id":"GARDEN","value":24}])
 var home:Vector3=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var origin:Vector3=w.player.global_position;var fox:RigidBody3D=g.foxes.MEADOWS_FOX;var turtle:RigidBody3D=g.foxes.MEADOWS_TURTLE_2;var axo:RigidBody3D=g.foxes.MEADOWS_AXOLOTL_4
 fox.relocate_local(origin+Vector3.RIGHT*.90);turtle.relocate_local(origin+Vector3.FORWARD*1.1);axo.relocate_local(origin+Vector3.RIGHT*2.7);await frames(hz/2)
 g.health=70.;fox.hp=70;fox.record.set_parameter("health",70);turtle.hp=70;turtle.record.set_parameter("health",70);axo.hp=70;axo.record.set_parameter("health",70)
 var id:String=await brew(["Eterna","Flora","Hydro"]);await drink(id)
 assert(a.garden.active() and is_instance_valid(a.garden.art) and is_instance_valid(a.garden.field) and a.garden.art.mesh.get_surface_count()==1 and a.garden.field.mesh.get_surface_count()==1 and a.garden.calm(w.player) and a.garden.calm(fox) and a.garden.calm(turtle) and not a.garden.calm(axo))
 # A physical wall excludes one nearby target even inside radius.
 var wall:=StaticBody3D.new();wall.collision_layer=8;w.add_child(wall)
 var col:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(.65,1.3,.12);col.shape=sh;wall.add_child(col);wall.global_position=(turtle.global_position+origin)*.5+Vector3.UP*.3
 await frames(2);assert(not a.garden.calm(turtle))
 var before:int=turtle.hp
 await frames(ceili(hz*1.25));assert(g.health>=72. and fox.hp>=72 and turtle.hp==before and axo.hp<=71 and not a.garden.calm(axo),str([g.health,fox.hp,turtle.hp,before,axo.hp,a.garden.remaining,a.garden.calm(w.player),a.garden.calm(fox)]))
 assert(fox.apply_changes({"behavior_mode":"ATTACK","luna_relation":"HOSTILE","ai_enabled":true}))
 var prior:float=g.health;await frames(hz);assert(fox.pursuit.phase=="" and not fox.pursuit.angry and g.health>=prior and fox.record.get_parameter("luna_relation")=="HOSTILE")
 await shot("01-real-florarium-heals-calms")
 wall.free();assert(fox.apply_changes({"ai_enabled":false}));await frames(hz/2);await _quiet()
 var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and temporal.garden.remaining>0.)
 var fake:Dictionary=temporal.duplicate(true);fake.garden.remaining=41.;assert(core._validate(fake,true).is_empty())
 await frames(ceili(hz*.3));assert(core.restore(temporal),core.last_rejection)
 assert(is_equal_approx(a.garden.remaining,float(temporal.garden.remaining)))
 await frames(3);await _quiet()
 var path:="user://luna_hybrid_profile_qa_garden_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path)
 assert(witness.isolated and is_equal_approx(float(witness.garden.remaining),float(saved.core.garden.remaining)) and Vector3(witness.garden.at[0],witness.garden.at[1],witness.garden.at[2]).distance_to(Vector3(saved.core.garden.at[0],saved.core.garden.at[1],saved.core.garden.at[2]))<.001,str([witness,saved.core.garden]))
 builder.queue_free()
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+25.
 while a.garden.active() and g.world_clock.world_seconds<until:await physics_frame
 assert(not a.garden.active() and not a.garden.calm(fox) and not is_instance_valid(a.garden.art))
 assert(g.world_clock.set_pace_scale(1.));await frames(hz/2);await shot("02-real-florarium-expired")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R33 real florarium, native flowers, 2HP/second, calm without persistent relationship, LOS, profile & expiry ",hz," shell=",shell_mode);quit()
