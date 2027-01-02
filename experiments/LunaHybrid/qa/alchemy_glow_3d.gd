extends "res://qa/alchemy_thermal_tempo_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const Profile3D=preload("res://shell/profile_checkpoint_3d.gd")
const Builder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
var host:Node
var shell_mode:=false
var builder:Node
var witness:Dictionary={}
func _fresh():
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_glow_qa_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;a=g.alchemy;p=g.pockets
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz)
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX;var sa:Node=sg.alchemy
 var hero:Dictionary=sa.state[sg.world.player.get_instance_id()];var fox:Dictionary=sa.state[b.get_instance_id()]
 witness={"hero":hero.glow_remaining,"fox":fox.glow_remaining,"hero_light":hero.glow_light.get_parent()==sg.world.player,"fox_light":fox.glow_light.get_parent()==b,"hero_rid":sg.world.player.get_rid(),"fox_rid":b.get_rid(),"sources":sa.glow_sources().size(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func _quiet():
 for i in 150:
  var core:RefCounted=g.world_history.restore_core;var data:Dictionary=core.capture(true)
  if not data.is_empty() and not core._validate(data,true).is_empty():return
  await frames(1)
 assert(false,"portable quiet state failed: "+g.world_history.restore_core.last_rejection)
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_GLOW_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R08")==[{"id":"GLOW","value":35}])
 # Canonical night potion changes real calendar (not the glow shader).
 var id:String=await brew(["Limbo","Lumo"]);await drink(id);assert(g.world_clock.minute_of_day()>=1320)
 await frames(5);var dark:Color=w.daylight.outside_ambient;var tree:Node3D=w.maples.MEADOWS_MAPLE_ROUND
 assert(tree.model.get_surface_override_material(0).get_shader_parameter("daylight_ambient").is_equal_approx(Vector3(dark.r,dark.g,dark.b)))
 var at:Vector3=w.player.global_position;var shade:Color=w.daylight.local_shade(at);await shot("01-real-night-no-lumo")
 id=await brew(["Lumo"]);await drink(id);await frames(4)
 var hero:Dictionary=a.state[w.player.get_instance_id()];assert(hero.glow_remaining>33. and hero.glow_light is OmniLight3D and hero.glow_light.get_parent()==w.player and not hero.glow_light.shadow_enabled and a.glow_sources().size()==1)
 assert(w.lake.meadow._local_glow_active and not w.lake.cave._local_glow_count and w.daylight.local_shade(at).r>shade.r+.1 and w.daylight.local_shade(at+Vector3.RIGHT*3.).is_equal_approx(dark))
 if is_instance_valid(w.lake.meadow.curtain):
  var mat:ShaderMaterial=w.lake.meadow.curtain_grade
  assert(w.lake.meadow.curtain.material_override==mat and mat.get_shader_parameter("local_glow_count")==1 and mat.get_shader_parameter("local_glow_sources")==w.lake.meadow._local_glow_values)
 await shot("02-real-lumo-physical-local-light")
 var px0:Vector4=w.lake.meadow._local_glow_values[0]
 Input.action_press("walk_forward");await frames(ceili(hz*.75));Input.action_release("walk_forward");await frames(5)
 var px1:Vector4=w.lake.meadow._local_glow_values[0];assert(Vector2(px0.x,px0.y).distance_to(Vector2(px1.x,px1.y))>10. and hero.glow_light.get_parent()==w.player,str([px0,px1,w.player.global_position,at]))
 await shot("03-real-light-follows-player")
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(ceili(hz*.4))
 var fox:RigidBody3D=await target_fox();var rid:RID=fox.get_rid();var player_rid:RID=w.player.get_rid();var hp:int=fox.hp
 id=await brew(["Lumo"]);await throw_to(id,fox);await frames(4)
 assert(fox.hp==hp and fox.get_rid()==rid and fox.has_meta("alchemy_glow_active") and a.glow_sources().size()==2 and a.state[fox.get_instance_id()].glow_light.get_parent()==fox)
 await shot("04-real-second-lumo-source")
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture();assert(not temporal.is_empty())
 var temporal_left:float=temporal.temporary_statuses["@LUNA"].glow;await frames(hz);assert(a.state[w.player.get_instance_id()].glow_remaining<temporal_left)
 assert(core.restore(temporal),core.last_rejection);assert(is_equal_approx(a.state[w.player.get_instance_id()].glow_remaining,temporal_left) and w.player.get_rid()==player_rid and fox.get_rid()==rid)
 await frames(4);await _quiet();var path:="user://luna_hybrid_profile_qa_glow_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path);var hero_left:float=saved.core.temporary_statuses["@LUNA"].glow;var fox_left:float=saved.core.temporary_statuses.MEADOWS_FOX.glow
 assert(witness.isolated and witness.hero_light and witness.fox_light and witness.sources==2 and witness.hero_rid!=player_rid and witness.fox_rid!=rid and is_equal_approx(witness.hero,hero_left) and is_equal_approx(witness.fox,fox_left))
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();g.set_meta(&"profile_import_staging",true);var profile:=Profile3D.new();assert(profile.restore_staging(g,saved),profile.last_rejection)
 fox=g.foxes.MEADOWS_FOX;assert(fox.get_rid()!=rid and a.glow_sources().size()==2 and is_equal_approx(a.state[w.player.get_instance_id()].glow_remaining,hero_left) and is_equal_approx(a.state[fox.get_instance_id()].glow_remaining,fox_left));await frames(4);await shot("05-real-fresh-lumo-sources")
 g.select_tool("wand");await frames(3);w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2);tap(KEY_E);await frames(hz/2)
 assert(w.lake.inside and w.lake.cave._local_glow_count==1 and w.lake.meadow._local_glow_active and w.daylight.local_shade(w.player.global_position).r>w.daylight.CAVE_AMBIENT.r)
 await shot("05b-real-lumo-in-lake")
 w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2);tap(KEY_E);await frames(hz/2);assert(not w.lake.inside and w.lake.cave._local_glow_count==0)
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 id=await brew(["Limbo"]);await drink(id);await frames(5);assert(not w.player.has_meta("alchemy_glow_active") and fox.has_meta("alchemy_glow_active") and a.glow_sources().size()==1)
 await shot("06-real-cleared-player-lumo")
 # Remaining source times out in the actual simulation, no forced timer edit.
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+40.
 while fox.has_meta("alchemy_glow_active") and g.world_clock.world_seconds<until:await physics_frame
 assert(not fox.has_meta("alchemy_glow_active") and a.glow_sources().is_empty());assert(g.world_clock.set_pace_scale(1.));await frames(4)
 assert(not w.lake.meadow._local_glow_active);await shot("07-real-lumo-expired")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS real Lumo brew/drink/throw, physical localized world light and maple night grade, independent timed profile, clear and expiry ",hz," shell=",shell_mode);quit()
