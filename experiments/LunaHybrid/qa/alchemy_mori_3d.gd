extends "res://qa/alchemy_glow_3d.gd"
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX
 witness={"alive":b.record.get_parameter("alive"),"hp":b.hp,"rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_MORI_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R13")==[{"id":"MORI"}])
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=await target_fox();fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.10);await frames(hz/2)
 var hp:int=fox.hp;var rid:RID=fox.get_rid();var identity:String=fox.entity_id;var initial_hp:float=g.health
 var special:String=await brew(["Mori"]);tap(KEY_E);await frames(ceili(hz*.65))
 assert(p.owns(special) and g.health==initial_hp and not p.busy())
 await shot("01-real-self-refused")
 # A temporary living status must not survive the permanent life toggle.
 var light:String=await brew(["Lumo"]);await throw_to(light,fox);assert(fox.has_meta("alchemy_glow_active"))
 assert(p.owns(special));assert(p.select_slot(int(p.records[special].slot)))
 await frames(3);assert(p.active_id()==special)
 await throw_to(special,fox);await frames(hz/2)
 assert(not fox.record.get_parameter("alive") and fox.hp==hp and fox.get_rid()==rid and g.foxes[identity]==fox and not fox.has_meta("alchemy_glow_active") and not a.state.has(fox.get_instance_id()))
 assert(fox.model.blink_stage==5)
 await shot("02-real-eternal-sleep")
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and not temporal.fauna[identity].parameters.alive and temporal.fauna[identity].hp==hp)
 var path:="user://luna_hybrid_profile_qa_mori_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);assert(witness.isolated and witness.rid!=rid and not witness.alive and witness.hp==hp)
 builder.queue_free()
 assert(fox.apply_changes({"alive":true}));await frames(hz/2);assert(fox.record.get_parameter("alive") and fox.hp==hp and fox.get_rid()==rid)
 await shot("03-real-alive-parameter-restored")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R13 actual brew, self refused, real non-HP life toggle, status cleanup, fresh profile and revival ",hz," shell=",shell_mode);quit()
