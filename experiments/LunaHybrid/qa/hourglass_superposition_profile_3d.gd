extends "res://qa/hourglass_superposition_3d.gd"
const Builder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
var witness:Dictionary={}
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_SUPERPOSITION_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://hourglass_superposition_disk_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;ui=g.hud;fox=g.foxes.MEADOWS_FOX
 for b:RigidBody3D in g.foxes.values():b.capture()
 g.select_tool("hourglass");await frames(3);await open_affects(false);await place_roster()
 var core:RefCounted=g.world_history.restore_core;var path:="user://luna_hybrid_profile_qa_superposition_%s.json"%hz
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 var source_rid:RID=w.player.get_rid();var source_world:World3D=w.get_world_3d();var source_fox:RID=fox.get_rid()
 w.temporal_realm.rng.seed=34187;await right_secret();await seconds(.3)
 var profile:=Profile.new();var portable:Dictionary={}
 for i in 250:
  # The source discards in-flight geometry; choose a truly quiet native gap.
  portable=profile.capture(g)
  if not portable.is_empty():break
  await physics_frame
 assert(not portable.is_empty(),profile.last_rejection)
 assert(portable.core.clock.superposition==true and portable.core.clock.rate==8. and not portable.core.clock.affects_luna and core.capture().is_empty())
 var live:Dictionary=core.capture(true);assert(not live.is_empty())
 var forged:Dictionary=live.duplicate(true);forged.clock.rate=1.;assert(core._validate(forged,true).is_empty() and core.last_rejection=="superposition_clock")
 var builder:=Builder.new();root.add_child(builder);var store:=Store.new()
 builder.staging_restored.connect(func():
  var staged:Node=builder.staging_game;var positions:Dictionary={}
  for id:String in staged.foxes:positions[id]={"position":staged.foxes[id].global_position,"rid":staged.foxes[id].get_rid()}
  witness={"flag":staged.world_clock.superposition_active(),"rate":staged.world_clock.scale(),"minute":staged.world_clock.day_minute,"world":builder.staging_world.get_world_3d(),"hero":builder.staging_world.player.get_rid(),"fauna":positions}
 )
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var data:Dictionary=store.read(Profile.valid_payload,path);assert(not data.is_empty() and data.core.clock.superposition and data.core.clock.rate==8.)
 var staged_ids:Array=witness.fauna.keys();staged_ids.sort()
 var saved_ids:Array=data.core.fauna.keys();saved_ids.sort()
 assert(witness.flag and witness.rate==8. and witness.world!=source_world and witness.hero!=source_rid and staged_ids==saved_ids,"staged flag=%s pace=%s different_world=%s different_hero=%s matching_ids=%s"%[witness.flag,witness.rate,witness.world!=source_world,witness.hero!=source_rid,staged_ids==saved_ids])
 for id:String in data.core.fauna:
  assert(witness.fauna[id].position.distance_to(core.read_vec(data.core.fauna[id].position))<.003 and witness.fauna[id].rid!=g.foxes[id].get_rid())
 assert(g.world_clock.superposition_active() and w.player.get_rid()==source_rid and fox.get_rid()==source_fox and w.get_world_3d()==source_world)
 var restored:Dictionary=await builder.validate_disk(g,store,path)
 assert(not restored.is_empty() and restored.core.clock.superposition and witness.flag and w.player.get_rid()==source_rid and fox.get_rid()==source_fox)
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 await rate(1.);assert(not g.world_clock.superposition_active())
 print("PASS original portable superposition bool at 8x, independent real native disk staging and reload, immutable history refused, correct logical bodies and live RID custody; ",hz);quit()
