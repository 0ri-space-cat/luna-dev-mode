extends "res://qa/alchemy_glow_3d.gd"
# Same real shell/world QA and ordinary laboratory input; no synthetic dose.
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX;var sa:Node=sg.alchemy
 var hero:Dictionary=sa.state[sg.world.player.get_instance_id()];var fox:Dictionary=sa.state[b.get_instance_id()]
 witness={"hero":hero.wet_remaining,"fox":fox.wet_remaining,"hero_art":hero.wet_art.get_parent()==sg.world.player,"fox_art":fox.wet_art.get_parent()==b,"hero_rid":sg.world.player.get_rid(),"fox_rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func _wet(b:Node3D)->bool:return b.has_meta("alchemy_wet_active")
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_HYDRO_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 assert(Recipes.effects("ALC-R02")==[{"id":"HYDRO","value":10}])
 var hero_rid:RID=w.player.get_rid();var base_color:Color=w.daylight.local_shade(w.player.global_position)
 var id:String=await brew(["Pyro"]);await drink(id);assert(w.player.has_meta("alchemy_burn_active"))
 await shot("01-real-burning-luna")
 id=await brew(["Hydro"]);await drink(id)
 assert(not _wet(w.player) and not w.player.has_meta("alchemy_burn_active"));var hero_hp:float=g.health
 await frames(hz);assert(g.health==hero_hp);await shot("02-first-hydro-extinguishes")
 id=await brew(["Hydro"]);await drink(id);await frames(ceili(hz*.65))
 var hero:Dictionary=a.state[w.player.get_instance_id()]
 assert(_wet(w.player) and hero.wet_remaining>8. and hero.wet_art.get_parent()==w.player and w.player.get_rid()==hero_rid and g.health==hero_hp)
 var mat:ShaderMaterial=w.girl.rig.get_node("body").material_override
 var expected:Color=w.daylight.local_shade(w.player.global_position)*Color("#82aed4")
 assert((mat.get_shader_parameter("daylight_ambient") as Vector3).distance_to(Vector3(expected.r,expected.g,expected.b))<.01)
 await shot("03-real-wet-luna")
 var before:float=hero.wet_remaining;var pos:Vector3=w.player.global_position
 id=await brew(["Pyro"]);await drink(id)
 assert(_wet(w.player) and not w.player.has_meta("alchemy_burn_active") and hero.wet_remaining<before and g.health==hero_hp)
 Input.action_press("walk_forward");await frames(ceili(hz*.55));Input.action_release("walk_forward");await frames(4)
 assert(w.player.global_position.distance_to(pos)>.20 and _wet(w.player))
 await shot("04-wet-luna-walks")
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=await target_fox();var rid:RID=fox.get_rid();var hp:int=fox.hp;var fur:Color=fox.paint_color
 id=await brew(["Pyro"]);await throw_to(id,fox);assert(fox.has_meta("alchemy_burn_active"))
 id=await brew(["Hydro"]);await throw_to(id,fox);assert(not fox.has_meta("alchemy_burn_active") and not _wet(fox));hp=fox.hp
 id=await brew(["Hydro"]);await throw_to(id,fox);await frames(ceili(hz*.55))
 assert(_wet(fox) and fox.paint_color==fur and fox.hp==hp and fox.get_rid()==rid)
 var fa:Dictionary=a.state[fox.get_instance_id()]
 assert(fa.wet_art.get_parent()==fox and not fox.has_meta("water_bubble") and fox.grounded)
 fox.record.set_parameter("luna_relation","HOSTILE");fox.record.set_parameter("behavior_mode","ATTACK");fox.record.set_parameter("ai_enabled",true)
 var health_before:float=g.health;await frames(hz)
 assert(not fox.pursuit.angry and fox.pursuit.phase=="" and g.health==health_before and fox.hp==hp and _wet(fox))
 await shot("05-real-wet-fox-calm")
 fox.record.set_parameter("ai_enabled",false);fox.record.set_parameter("behavior_mode","IDLE")
 # Actual second dose refreshes same art; fire cannot replace wetness.
 var art:Node3D=fa.wet_art;var prior:float=fa.wet_remaining
 id=await brew(["Hydro"]);await throw_to(id,fox);assert(fa.wet_art==art and fa.wet_remaining>prior)
 id=await brew(["Pyro"]);await throw_to(id,fox);assert(_wet(fox) and not fox.has_meta("alchemy_burn_active") and fox.hp==hp)
 # Renew Luna just before atomic snapshot and true staged load.
 id=await brew(["Hydro"]);await drink(id);await frames(4)
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture();assert(not temporal.is_empty())
 var l:float=temporal.temporary_statuses["@LUNA"].wet;var f:float=temporal.temporary_statuses.MEADOWS_FOX.wet
 var forged:Dictionary=temporal.duplicate(true);forged.temporary_statuses.MEADOWS_FOX.burn=2.
 assert(core._validate(forged).is_empty())
 await frames(ceili(hz*.6));assert(a.state[w.player.get_instance_id()].wet_remaining<l)
 assert(core.restore(temporal),core.last_rejection);assert(is_equal_approx(a.state[w.player.get_instance_id()].wet_remaining,l) and is_equal_approx(a.state[fox.get_instance_id()].wet_remaining,f) and w.player.get_rid()==hero_rid and fox.get_rid()==rid)
 await frames(4);await _quiet()
 var path:="user://luna_hybrid_profile_qa_hydro_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path);l=saved.core.temporary_statuses["@LUNA"].wet;f=saved.core.temporary_statuses.MEADOWS_FOX.wet
 assert(witness.isolated and witness.hero_art and witness.fox_art and witness.hero_rid!=hero_rid and witness.fox_rid!=rid and is_equal_approx(witness.hero,l) and is_equal_approx(witness.fox,f))
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();g.set_meta(&"profile_import_staging",true);var profile:=Profile3D.new();assert(profile.restore_staging(g,saved),profile.last_rejection)
 fox=g.foxes.MEADOWS_FOX;assert(fox.get_rid()!=rid and _wet(fox) and _wet(w.player) and is_equal_approx(a.state[w.player.get_instance_id()].wet_remaining,l) and is_equal_approx(a.state[fox.get_instance_id()].wet_remaining,f))
 await frames(ceili(hz*.45));await shot("06-real-wet-fresh-profile")
 id=await brew(["Limbo"]);await drink(id);await frames(3);assert(not _wet(w.player) and _wet(fox))
 assert((w.girl.rig.get_node("body").material_override.get_shader_parameter("daylight_ambient") as Vector3).distance_to(Vector3(base_color.r,base_color.g,base_color.b))<.06)
 await shot("07-real-selective-clear")
 # Wait actual local clock and ensure default palette and AI are restored.
 assert(g.world_clock.set_pace_scale(4.))
 for i in hz*12:
  if not _wet(fox):break
  await frames(1)
 assert(not _wet(fox) and fox.paint_color==fur and fox.hp==hp)
 assert(g.world_clock.set_pace_scale(1.));await frames(5);await shot("08-real-wet-expired")
 # Isolated fixture calls the actual elemental impact entry point, not
 # an invented wetness flag: ordinary fire keeps direct hit damage but
 # cannot leave a contradictory burn, and ordinary ice replaces wetness.
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 fox=await target_fox();fox.record.set_parameter("ai_enabled",false)
 id=await brew(["Hydro"]);await throw_to(id,fox);assert(_wet(fox))
 hp=fox.hp;fox.spell_contact(0,Vector3.RIGHT);await frames(3)
 assert(_wet(fox) and fox.burned<=0. and not fox.has_meta("alchemy_burn_active") and fox.hp==hp-8)
 fox.spell_contact(1,Vector3.RIGHT);await frames(3)
 assert(not _wet(fox) and fox.frozen>0.)
 id=await brew(["Hydro"]);await throw_to(id,fox);assert(not _wet(fox) and fox.frozen>0.)
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R02 real Hydro brew/throw, fire-first quench, wet no damage/lift, calm hostile, re-dose, Clear/expiry, true same-ID history & fresh profile ",hz," shell=",shell_mode);quit()
