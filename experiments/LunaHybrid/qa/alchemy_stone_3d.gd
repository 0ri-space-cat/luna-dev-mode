extends "res://qa/alchemy_glow_3d.gd"
func _remaining(b:Node3D)->float:return float(a.state.get(b.get_instance_id(),{}).get("stone_remaining",0.))
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX;var sa:Node=sg.alchemy
 witness={"hero":sa.state[sg.world.player.get_instance_id()].stone_remaining,"hero_mass":sg.luna_effective_mass(),"fox":sa.state[b.get_instance_id()].stone_remaining,"mass":b.mass,"base":b.get_parameter("mass"),"hero_rid":sg.world.player.get_rid(),"fox_rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_STONE_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R01")==[{"id":"STONE","value":18}])
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=await target_fox();fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.10);await frames(hz/2)
 var rid:RID=fox.get_rid();var hero_rid:RID=w.player.get_rid();var hp:int=fox.hp;var base:float=fox.mass
 assert(g.luna_effective_mass()==1. and not g._reverse_for(fox) and a.impact_damage(fox,10)==10)
 var at:Vector3=fox.global_position;fox.relocate_local(at+Vector3.UP*.60);await frames(2)
 var vel0:Vector3=fox.linear_velocity;fox.sim_impulse(Vector3.RIGHT*.4);await frames(2)
 var normal:float=fox.linear_velocity.x-vel0.x
 fox.relocate_local(at);await frames(hz/2)
 var id:String=await brew(["Geo"]);await throw_to(id,fox)
 assert(is_equal_approx(fox.mass,base*4.) and is_equal_approx(float(fox.get_parameter("mass")),base) and _remaining(fox)>17. and fox.get_rid()==rid and fox.hp==hp and g._reverse_for(fox))
 assert(a.impact_damage(fox,10)==5 and a.impact_damage(fox,1)==1 and a.impact_damage(fox,0)==0)
 fox.relocate_local(at+Vector3.UP*.60);await frames(2)
 vel0=fox.linear_velocity;fox.sim_impulse(Vector3.RIGHT*.4);await frames(2);var heavy:float=fox.linear_velocity.x-vel0.x
 assert(normal>.1 and absf(heavy-normal*.25)<.02,str([normal,heavy]));fox.relocate_local(at);await frames(hz/2)
 assert(a.state[fox.get_instance_id()].stone_art.get_parent()==fox)
 await shot("01-real-fox-stone")
 # Physical mass edits are independent of the temporary multiplier.
 assert(fox.apply_changes({"mass":1.5}));assert(is_equal_approx(fox.mass,6.) and is_equal_approx(fox.own_mass(),6.))
 var initial_speed:float=g.luna_speed;var initial_size:float=w.physical_size
 id=await brew(["Geo"]);await drink(id)
 assert(g.luna_effective_mass()==4. and g.luna_speed==initial_speed and w.physical_size==initial_size and w.player.get_rid()==hero_rid and not g._reverse_for(fox) and a.impact_damage(w.player,8)==4)
 assert(a.state[w.player.get_instance_id()].stone_art.get_parent()==w.player)
 await shot("02-real-two-stone-wards")
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and temporal.temporary_statuses["@LUNA"].stone>0. and temporal.temporary_statuses.MEADOWS_FOX.stone>0.)
 var l:float=temporal.temporary_statuses["@LUNA"].stone;var f:float=temporal.temporary_statuses.MEADOWS_FOX.stone
 var forged:Dictionary=temporal.duplicate(true);forged.temporary_statuses.MEADOWS_FOX.stone=36.;assert(core._validate(forged,true).is_empty())
 await frames(ceili(hz*.3));assert(_remaining(fox)<f)
 assert(core.restore(temporal),core.last_rejection);assert(is_equal_approx(_remaining(fox),f) and is_equal_approx(_remaining(w.player),l) and fox.get_rid()==rid and fox.mass==6. and g.luna_effective_mass()==4.)
 await frames(3);await _quiet()
 var path:="user://luna_hybrid_profile_qa_stone_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path)
 assert(witness.isolated and witness.hero_rid!=hero_rid and witness.fox_rid!=rid and witness.hero_mass==4. and witness.mass==6. and witness.base==1.5 and is_equal_approx(witness.hero,saved.core.temporary_statuses["@LUNA"].stone) and is_equal_approx(witness.fox,saved.core.temporary_statuses.MEADOWS_FOX.stone))
 await shot("03-real-restored-physical-ward")
 builder.queue_free()
 id=await brew(["Limbo"]);await drink(id);assert(g.luna_effective_mass()==1. and g._reverse_for(fox) and _remaining(w.player)==0. and fox.mass==6.)
 await shot("04-real-luna-cleared")
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+20.
 while fox.has_meta("alchemy_stone_active") and g.world_clock.world_seconds<until:await physics_frame
 assert(not fox.has_meta("alchemy_stone_active") and fox.mass==1.5 and not g._reverse_for(fox) and fox.hp==hp and fox.get_rid()==rid)
 assert(g.world_clock.set_pace_scale(1.));await frames(4);await shot("05-real-expiry")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R01 real Stone 4x mass, real impulse, relative gravity gun, impact law, same-RID history, isolated profile and expiry ",hz," shell=",shell_mode);quit()
