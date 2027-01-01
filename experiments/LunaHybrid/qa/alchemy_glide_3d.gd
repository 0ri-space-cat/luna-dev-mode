extends "res://qa/alchemy_chill_3d.gd"
func _remaining(b:Node3D)->float:return float(a.state.get(b.get_instance_id(),{}).get("glide_remaining",0.))
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX;var sa:Node=sg.alchemy
 witness={"hero":sa.state[sg.world.player.get_instance_id()].glide_remaining,"fox":sa.state[b.get_instance_id()].glide_remaining,"hero_rid":sg.world.player.get_rid(),"fox_rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d(),"lift":sg.world.player.has_meta("alchemy_glide_lift")}
func _jump_measure(tag:="")->Vector2:
 assert(w.player.is_on_floor());tap(KEY_SPACE);var elapsed:=0.;var peak:=0.;var departed:=false
 for i in hz*4:
  await frames(1);elapsed+=1./float(hz);peak=maxf(peak,w.player.global_position.y)
  if not w.player.is_on_floor():departed=true
  if not tag.is_empty() and i==ceili(hz*.27):await shot(tag)
  if departed and w.player.is_on_floor():break
 assert(departed and w.player.is_on_floor(),str([elapsed,peak,w.player.global_position]))
 return Vector2(elapsed,peak)
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_GLIDE_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R25")==[{"id":"GLIDE","value":14}] and Recipes.effects("ALC-R35")==[{"id":"GLIDE","value":36}])
 var home:Vector3=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var hero_rid:RID=w.player.get_rid();var base_speed:float=g.luna_speed;var normal:Vector2=await _jump_measure("01-real-normal-jump")
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.10);await frames(hz/2)
 var at:Vector3=fox.global_position;var rid:RID=fox.get_rid();var mass:float=fox.mass
 fox.relocate_local(at+Vector3.UP*.70);await frames(ceili(hz*.15));var fall:float=fox.sim_velocity().y
 fox.relocate_local(at);await frames(hz/2)
 var id:String=await brew(["Anemo","Cosmo"]);tap(KEY_E)
 for i in hz:
  if w.player.has_meta("alchemy_glide_active") and not w.player.is_on_floor():break
  await frames(1)
 assert(not p.owns(id) and w.player.has_meta("alchemy_glide_active") and not w.player.is_on_floor() and w.player.velocity.y>0. and w.player.get_rid()==hero_rid)
 await shot("02-real-glide-initial-lift")
 await frames(hz);assert(w.player.is_on_floor())
 var glide:Vector2=await _jump_measure("03-real-glide-jump")
 assert(glide.x>normal.x*1.45 and g.luna_speed==base_speed and w.player.get_rid()==hero_rid,str([normal,glide]))
 id=await brew(["Anemo","Cosmo"]);await throw_to(id,fox);await frames(2)
 assert(fox.has_meta("alchemy_glide_active") and is_equal_approx(fox.gravity_scale,.24) and fox.mass==mass and fox.get_rid()==rid,str([fox.gravity_scale,fox.global_position]))
 fox.relocate_local(at+Vector3.UP*.70);await frames(ceili(hz*.15));var slow_fall:float=fox.sim_velocity().y
 assert(absf(slow_fall)<absf(fall)*.55 and slow_fall<0.,str([fall,slow_fall]))
 await shot("04-real-fauna-slow-fall")
 fox.relocate_local(at);await frames(hz)
 var art:Node3D=a.state[fox.get_instance_id()].glide_art
 id=await brew(["Anemo","Cosmo","Tempo"]);await throw_to(id,fox);assert(_remaining(fox)>35. and a.state[fox.get_instance_id()].glide_art==art)
 var wet:Vector3=_best_wet();fox.relocate_local(wet+Vector3.UP*.01);await frames(4)
 assert(w.lake.meadow.liquid_contact(fox.global_position) and is_equal_approx(fox.gravity_scale,1.) and not art.visible and _remaining(fox)>0.)
 fox.relocate_local(at);await frames(hz/2);assert(is_equal_approx(fox.gravity_scale,.24))
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and temporal.temporary_statuses["@LUNA"].glide>0. and temporal.temporary_statuses.MEADOWS_FOX.glide>0.)
 var l:float=temporal.temporary_statuses["@LUNA"].glide;var f:float=temporal.temporary_statuses.MEADOWS_FOX.glide
 var forged:Dictionary=temporal.duplicate(true);forged.temporary_statuses.MEADOWS_FOX.glide=61.;assert(core._validate(forged,true).is_empty())
 await frames(ceili(hz*.3));assert(_remaining(fox)<f)
 assert(core.restore(temporal),core.last_rejection);assert(is_equal_approx(_remaining(fox),f) and is_equal_approx(_remaining(w.player),l) and fox.get_rid()==rid and not w.player.has_meta("alchemy_glide_lift"))
 await frames(3);await _quiet()
 var path:="user://luna_hybrid_profile_qa_glide_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path)
 assert(witness.isolated and witness.hero_rid!=hero_rid and witness.fox_rid!=rid and not witness.lift and is_equal_approx(witness.hero,saved.core.temporary_statuses["@LUNA"].glide) and is_equal_approx(witness.fox,saved.core.temporary_statuses.MEADOWS_FOX.glide))
 builder.queue_free()
 id=await brew(["Limbo"]);await drink(id);assert(_remaining(w.player)==0. and _remaining(fox)>0.)
 var restored:Vector2=await _jump_measure("05-real-glide-cleared");assert(absf(restored.x-normal.x)<.12,str([restored,normal]))
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+40.
 while fox.has_meta("alchemy_glide_active") and g.world_clock.world_seconds<until:await physics_frame
 assert(not fox.has_meta("alchemy_glide_active") and _remaining(fox)==0. and fox.get_rid()==rid and fox.mass==mass)
 assert(g.world_clock.set_pace_scale(1.));await frames(4);assert(is_equal_approx(fox.gravity_scale,1.));await shot("06-real-glide-expiry")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R25/R35 actual initial lift, native jump duration, real fauna slow fall, exact timers, isolated profile, clear and expiry ",hz," shell=",shell_mode," normal/glide ",normal," ",glide);quit()
