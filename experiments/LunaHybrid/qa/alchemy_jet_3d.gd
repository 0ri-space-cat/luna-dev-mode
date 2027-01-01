extends "res://qa/alchemy_chill_3d.gd"
func _remaining(b:Node3D)->float:return float(a.state.get(b.get_instance_id(),{}).get("jet_remaining",0.))
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX;var sa:Node=sg.alchemy
 witness={"hero":sa.state[sg.world.player.get_instance_id()].jet_remaining,"fox":sa.state[b.get_instance_id()].jet_remaining,"hero_rid":sg.world.player.get_rid(),"fox_rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d(),"thrust":sg.world.player.has_meta("alchemy_jet_thrust") or b.has_meta("alchemy_jet_thrust")}
func _release_jump():Input.action_release("jump");await frames(2)
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_JET_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R24")==[{"id":"JET","value":12}] and Recipes.effects("ALC-R34")==[{"id":"JET","value":30}])
 var home:Vector3=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var hero_rid:RID=w.player.get_rid();var hp:float=g.health
 var id:String=await brew(["Anemo","Pyro"]);await drink(id);assert(_remaining(w.player)>11. and w.player.is_on_floor() and not w.player.has_meta("alchemy_jet_thrust"))
 await shot("01-real-jet-ready-on-ground")
 tap(KEY_SPACE);Input.action_press("jump");await frames(ceili(hz*.65))
 assert(w.player.global_position.y>.75 and w.player.global_position.y<=w.HYBRID_ASCENT_LIMIT+.035 and w.player.has_meta("alchemy_jet_thrust") and a.state[w.player.get_instance_id()].jet_art.visible and not w.player.is_on_floor(),str([w.player.global_position,w.player.velocity]))
 assert(g.world_history.restore_core.capture().is_empty())
 await shot("02-real-jet-held-space")
 await frames(hz/2);assert(w.player.global_position.y>.80 and w.player.global_position.y<=w.HYBRID_ASCENT_LIMIT+.035)
 await _release_jump();await frames(hz);assert(w.player.is_on_floor() and not a.state[w.player.get_instance_id()].jet_art.visible and not w.player.has_meta("alchemy_jet_thrust") and g.health==hp and w.player.get_rid()==hero_rid)
 await shot("03-real-released-thrust")
 id=await brew(["Anemo","Cosmo"]);await drink(id);await frames(hz);assert(w.player.is_on_floor() and w.player.has_meta("alchemy_glide_active") and _remaining(w.player)>0.)
 tap(KEY_SPACE);Input.action_press("jump");await frames(ceili(hz*.65))
 assert(w.player.has_meta("alchemy_jet_thrust") and not a.state[w.player.get_instance_id()].glide_art.visible and a.state[w.player.get_instance_id()].jet_art.visible)
 await _release_jump();await frames(ceili(hz*.2))
 assert(not w.player.is_on_floor() and a.state[w.player.get_instance_id()].glide_art.visible and not a.state[w.player.get_instance_id()].jet_art.visible)
 await shot("03b-real-glide-resumes-after-thrust")
 for i in hz*4:
  if w.player.is_on_floor():break
  await frames(1)
 assert(w.player.is_on_floor())
 var wet:Vector3=_best_wet();w.player.position=wet+Vector3.UP*.04;w.player.velocity=Vector3.ZERO;await frames(hz/2);assert(w.lake.meadow.liquid_contact(w.player.global_position))
 Input.action_press("jump");await frames(2);assert(not w.player.has_meta("alchemy_jet_thrust") and not a.state[w.player.get_instance_id()].jet_art.visible and w.player.is_on_floor())
 await _release_jump();w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.3);await frames(hz/2)
 var rid:RID=fox.get_rid();var fox_hp:int=fox.hp
 assert(fox.apply_changes({"size":1.35,"mass":2.,"rideable":true}));await frames(hz)
 id=await brew(["Anemo","Pyro","Tempo"]);await throw_to(id,fox);assert(_remaining(fox)>29. and not fox.has_meta("alchemy_jet_thrust"))
 fox.relocate_local(w.player.global_position+Vector3.BACK*.58);w.girl.rotation.y=0.;await frames(hz/2)
 motion(w.camera.unproject_position(fox.global_position+Vector3.UP*.45));tap(KEY_R);await frames(ceili(hz*.65));assert(g.ride.busy() and g.ride.mount==fox and fox.mass==3.,str([fox.global_position,w.player.global_position,fox.grounded,g.ride._candidate(fox)]))
 tap(KEY_SPACE);Input.action_press("jump");await frames(ceili(hz*.80))
 assert(g.ride.busy() and fox.global_position.y>.22 and w.player.global_position.y<=w.HYBRID_ASCENT_LIMIT+.20 and fox.has_meta("alchemy_jet_thrust") and a.state[fox.get_instance_id()].jet_art.visible,str([fox.global_position,w.player.global_position,fox.sim_velocity(),g.ride.busy()]))
 await shot("04-real-jet-mounted-fox")
 await _release_jump();await frames(ceili(hz*1.1));assert(g.ride.busy() and fox.grounded and not fox.has_meta("alchemy_jet_thrust") and not a.state[fox.get_instance_id()].jet_art.visible)
 tap(KEY_R);await frames(ceili(hz*.65));assert(not g.ride.busy() and fox.mass==2. and fox.get_rid()==rid and fox.hp==fox_hp)
 id=await brew(["Anemo","Pyro","Tempo"]);await drink(id);assert(_remaining(w.player)>29. and not w.player.has_meta("alchemy_jet_thrust"))
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and temporal.temporary_statuses["@LUNA"].jet>0. and temporal.temporary_statuses.MEADOWS_FOX.jet>0.)
 var l:float=temporal.temporary_statuses["@LUNA"].jet;var f:float=temporal.temporary_statuses.MEADOWS_FOX.jet
 var forged:Dictionary=temporal.duplicate(true);forged.temporary_statuses.MEADOWS_FOX.jet=46.;assert(core._validate(forged,true).is_empty())
 await frames(ceili(hz*.3));assert(_remaining(fox)<f)
 assert(core.restore(temporal),core.last_rejection);assert(is_equal_approx(_remaining(fox),f) and is_equal_approx(_remaining(w.player),l) and fox.get_rid()==rid and not w.player.has_meta("alchemy_jet_thrust"))
 await frames(3);await _quiet()
 var path:="user://luna_hybrid_profile_qa_jet_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path)
 assert(witness.isolated and witness.hero_rid!=hero_rid and witness.fox_rid!=rid and not witness.thrust and is_equal_approx(witness.hero,saved.core.temporary_statuses["@LUNA"].jet) and is_equal_approx(witness.fox,saved.core.temporary_statuses.MEADOWS_FOX.jet))
 builder.queue_free()
 id=await brew(["Limbo"]);await drink(id);assert(_remaining(w.player)==0. and _remaining(fox)>0.)
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+32.
 while fox.has_meta("alchemy_jet_active") and g.world_clock.world_seconds<until:await physics_frame
 assert(not fox.has_meta("alchemy_jet_active") and _remaining(fox)==0. and fox.get_rid()==rid and fox.mass==2. and fox.hp==fox_hp)
 assert(g.world_clock.set_pace_scale(1.));await frames(4);await shot("05-real-jet-expired")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R24/R34 real held Space jet, collision-limited Luna and mounted fox, water refusal, profile, clear and expiry ",hz," shell=",shell_mode);quit()
