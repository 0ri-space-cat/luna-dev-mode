extends "res://qa/alchemy_chill_3d.gd"
func _iced(b:Node3D)->bool:return b.has_meta("alchemy_ice_active")
func _remaining(b:Node3D)->float:return float(a.state.get(b.get_instance_id(),{}).get("ice_remaining",0.))
func _wait_thaw(b:Node3D,maximum:float):
 for i in ceili(hz*maximum):
  if not _iced(b):break
  await frames(1)
 assert(not _iced(b),str([_remaining(b),maximum]))
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_ICE_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R20")==[{"id":"ICE","value":40}] and Recipes.effects("ALC-R37")==[{"id":"ICE","value":75}])
 var home:Vector3=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var hero_rid:RID=w.player.get_rid();var hp:float=g.health
 var id:String=await brew(["Hydro","Cryo"]);await drink(id);await frames(ceili(hz*.3))
 assert(_iced(w.player) and _remaining(w.player)>4. and _remaining(w.player)<=5. and is_instance_valid(a.luna_ice_visual) and not p.busy() and not a.cold_surfaces.active())
 var rig:Skeleton3D=w.girl.rig;var pose:Quaternion=rig.get_bone_pose_rotation(w.girl.joints.Head);var foot:Vector3=w.player.global_position
 var active:String=g.active_tool
 await shot("01-real-short-luna-statue")
 Input.action_press("walk_left");tap(KEY_SPACE);tap(KEY_3);await frames(hz);Input.action_release("walk_left")
 assert(w.player.global_position.distance_to(foot)<.04 and rig.get_bone_pose_rotation(w.girl.joints.Head).is_equal_approx(pose) and g.active_tool==active and w.player.get_rid()==hero_rid)
 assert(g.world_history.restore_core.capture().is_empty() and g.world_history.restore_core.capture(true).is_empty())
 await shot("02-frozen-pose-and-physical-identity")
 await _wait_thaw(w.player,6.);await frames(4);assert(g.health==hp and not is_instance_valid(a.luna_ice_visual))
 Input.action_press("walk_left");await frames(ceili(hz*.55));Input.action_release("walk_left");await frames(3);assert(w.player.global_position.distance_to(foot)>.20)
 await shot("03-real-thaw-moves")
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 id=await brew(["Hydro","Cryo","Tempo"]);await drink(id);assert(_iced(w.player) and _remaining(w.player)>7. and _remaining(w.player)<=8.)
 await shot("04-extended-luna-cap")
 await _wait_thaw(w.player,9.);await frames(3)
 var fox:RigidBody3D=await target_fox();var rid:RID=fox.get_rid();var fur:Color=fox.paint_color;var foxhp:int=fox.hp
 id=await brew(["Hydro"]);await throw_to(id,fox);assert(fox.has_meta("alchemy_wet_active"))
 id=await brew(["Hydro","Cryo"]);await throw_to(id,fox);await frames(ceili(hz*.4))
 assert(_iced(fox) and not fox.has_meta("alchemy_wet_active") and _remaining(fox)>38. and is_equal_approx(fox.frozen,_remaining(fox)) and g.ice_prisons.has(fox.entity_id) and fox.paint_color==fur and fox.hp==foxhp)
 var prison:Node3D=g.ice_prisons[fox.entity_id];var fox_pose:Transform3D=fox.model.torso.transform
 var fox_at:Vector3=fox.global_position;fox.record.set_parameter("behavior_mode","WANDER");fox.record.set_parameter("ai_enabled",true);fox.wander_dir=Vector3.RIGHT;fox.wander_timer=100.
 await frames(hz);assert(fox.global_position.distance_to(fox_at)<.04 and fox.model.torso.transform.is_equal_approx(fox_pose))
 fox.record.set_parameter("ai_enabled",false);fox.record.set_parameter("behavior_mode","IDLE")
 await shot("05-real-fox-statue")
 id=await brew(["Hydro","Cryo","Tempo"]);await throw_to(id,fox);assert(_remaining(fox)>73. and g.ice_prisons[fox.entity_id]==prison and fox.get_rid()==rid)
 var left:float=_remaining(fox)
 id=await brew(["Cryo"]);await throw_to(id,fox);assert(_remaining(fox)<left and not _chilled(fox))
 id=await brew(["Hydro"]);await throw_to(id,fox);assert(_iced(fox) and not fox.has_meta("alchemy_wet_active"))
 fox.spell_contact(1,Vector3.RIGHT);await frames(3);assert(_remaining(fox)>60. and is_equal_approx(fox.frozen,_remaining(fox)))
 await shot("06-extended-fox-same-prism")
 id=await brew(["Pyro"]);await throw_to(id,fox);await frames(4)
 assert(not _iced(fox) and fox.frozen<=.01 and not fox.has_meta("alchemy_burn_active") and not g.ice_prisons.has(fox.entity_id) and fox.get_rid()==rid and fox.hp==foxhp)
 await shot("07-first-pyro-thaws")
 # Near authored water on dry land: the drink freezes a support instead
 # of Luna, as in the actual F6 special-case, with full 40/75 duration.
 var wet:=_best_wet();var area:String=a.cold_surfaces.area_at(wet);var dry:=_dry_near(wet)
 assert(dry.is_finite());w.player.position=dry+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 id=await brew(["Hydro","Cryo"]);await drink(id);await frames(3)
 assert(not _iced(w.player) and a.cold_surfaces.patches.has(area) and a.cold_surfaces.patches[area].remaining>39. and not w.stage.liquid_contact(wet))
 var body:StaticBody3D=a.cold_surfaces.patches[area].body;var srid:RID=body.get_rid();assert(_floor_hit(wet).collider==body)
 await shot("08-real-near-water-freeze")
 id=await brew(["Hydro","Cryo","Tempo"]);await drink(id)
 assert(not _iced(w.player) and a.cold_surfaces.patches[area].remaining>74. and a.cold_surfaces.patches[area].body.get_rid()==srid)
 await shot("09-extended-support-same-rid")
 id=await brew(["Pyro"]);await _throw_ground(id,wet);await frames(5)
 assert(not a.cold_surfaces.active() and w.stage.liquid_contact(wet) and _floor_hit(wet).collider==w.stage.floor)
 await shot("10-real-melt-support")
 # The extended variant also works by real thrown ground contact.
 id=await brew(["Hydro","Cryo","Tempo"]);await _throw_ground(id,wet);await frames(3)
 assert(a.cold_surfaces.patches[area].remaining>74. and not _iced(w.player))
 assert(g.world_clock.set_pace_scale(8.))
 for i in hz*90:
  if not a.cold_surfaces.active():break
  await frames(1)
 assert(not a.cold_surfaces.active() and w.stage.liquid_contact(wet));assert(g.world_clock.set_pace_scale(1.));await frames(3)
 await shot("11-real-extended-support-expiry")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R20/R37 actual brew/drink/throw, 5/8 Luna caps, 40/75 fauna and water timers, real statue pose/RID, thermal thaw, near-water branch, no duplicate support ",hz," shell=",shell_mode);quit()
