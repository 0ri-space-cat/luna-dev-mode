extends "res://qa/alchemy_glow_3d.gd"
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX
 witness={"alive":b.record.get_parameter("alive"),"hp":b.hp,"remaining":b.life_suspended_remaining,"rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_DORMANT_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R28")==[{"id":"DORMANT","value":60}])
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=await target_fox();fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.10);await frames(hz/2)
 var hp:int=fox.hp;var rid:RID=fox.get_rid();var identity:String=fox.entity_id;var initial_hp:float=g.health
 var special:String=await brew(["Mori","Tempo"]);tap(KEY_E);await frames(ceili(hz*.65))
 assert(p.owns(special) and g.health==initial_hp and not p.busy())
 await throw_to(special,fox);await frames(hz/2)
 assert(not fox.record.get_parameter("alive") and fox.life_suspended_remaining>58. and fox.hp==hp and fox.get_rid()==rid and not fox.freeze and not fox.in_stasis())
 assert(fox.model.blink_stage==5)
 await shot("01-real-suspended-fox")
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and not temporal.fauna[identity].parameters.alive and temporal.fauna[identity].life_suspended>0.)
 var prior:float=temporal.fauna[identity].life_suspended
 var fake:Dictionary=temporal.duplicate(true);fake.fauna[identity].life_suspended=61.;assert(core._validate(fake,true).is_empty())
 fake=temporal.duplicate(true);fake.fauna[identity].parameters.alive=true;assert(core._validate(fake,true).is_empty())
 await frames(ceili(hz*.5));assert(fox.life_suspended_remaining<prior)
 assert(core.restore(temporal),core.last_rejection);assert(is_equal_approx(fox.life_suspended_remaining,prior) and fox.get_rid()==rid and not fox.record.get_parameter("alive"))
 await frames(3);await _quiet()
 var path:="user://luna_hybrid_profile_qa_dormant_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path)
 assert(witness.isolated and witness.rid!=rid and not witness.alive and witness.hp==hp and is_equal_approx(witness.remaining,saved.core.fauna[identity].life_suspended))
 builder.queue_free()
 var clear:String=await brew(["Limbo"]);await throw_to(clear,fox);await frames(4)
 assert(fox.record.get_parameter("alive") and fox.life_suspended_remaining==0. and fox.hp==hp and fox.get_rid()==rid)
 await shot("02-real-neutralized")
 # A permanent disabled life parameter is not automatically revived by CLEAR.
 assert(fox.apply_changes({"alive":false}));clear=await brew(["Limbo"]);await throw_to(clear,fox)
 assert(not fox.record.get_parameter("alive") and fox.life_suspended_remaining==0.)
 assert(fox.apply_changes({"alive":true}));special=await brew(["Mori","Tempo"]);await throw_to(special,fox)
 assert(fox.life_suspended_remaining>58.)
 assert(fox.apply_changes({"alive":true}));assert(fox.life_suspended_remaining==0.)
 special=await brew(["Mori","Tempo"]);await throw_to(special,fox)
 assert(fox.life_suspended_remaining>58.)
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+65.
 while not fox.record.get_parameter("alive") and g.world_clock.world_seconds<until:await physics_frame
 assert(fox.record.get_parameter("alive") and fox.life_suspended_remaining==0. and fox.get_rid()==rid and fox.hp==hp)
 assert(g.world_clock.set_pace_scale(1.));await frames(hz/2);await shot("03-real-expired")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R28 real reversible life suspension, profile, clear and expiry, permanent death untouched ",hz," shell=",shell_mode);quit()
