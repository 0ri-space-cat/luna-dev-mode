extends "res://qa/luna_selected_status_3d.gd"
const Recipes=preload("res://mechanics/alchemy_recipes_3d.gd")
func run():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 out=OS.get_environment("LUNA_SHARED_PROOF");if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://shared_luna_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for b in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.record.set_parameter("behavior_mode","IDLE")
 check(w.lake.control_foundation==null,"shipping setup accidentally installs foundation")
 await ground(w.lake.gate_point());key(KEY_E,true);key(KEY_E,false);await frames(hz)
 if not w.lake.inside:print("FAIL actual E gate");quit(1);return
 var x:=610.
 w.player.position=Lake.ground_point(Vector2(x,Lake.shore_y(x)-35.))+Vector3.UP*.06;w.player.velocity=Vector3.ZERO
 # Real normal Lake births from the physical original water contact.
 for i in range(hz*9):
  await physics_frame
  if w.lake.clones.size()>=2:break
 if w.lake.clones.size()!=2:print("FAIL real two births ",w.lake.clones.keys());quit(1);return
 var a:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY"]
 var b:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY_2"]
 await ground(Lake.ground_point(Vector2(525,665)))
 for i in range(hz*14):
  if w.lake.births.is_empty() and a.action!="BIRTH" and b.action!="BIRTH" and a.is_on_floor() and b.is_on_floor():break
  await physics_frame
 if not w.lake.births.is_empty() or a.action=="BIRTH" or b.action=="BIRTH":print("FAIL real clone birth egress ",w.lake.births," ",a.action," ",b.action);quit(1);return
 # Only legal starting positions are fixture setup; no movement is
 # synthesized after the native control assignment.
 a.configure_control(false,"NONE");b.configure_control(false,"NONE")
 for pair in [[a,Vector2(440,650)],[b,Vector2(800,620)]]:
  var p:=Lake.ground_point(pair[1]);check(w.stage.is_walkable(p) and not w.stage.in_water(p),"dry clone start")
  pair[0].global_position=p+Vector3.UP*.1;pair[0].velocity=Vector3.ZERO;pair[0].region="DUPLICATION_LAKE"
 await ground(Lake.ground_point(Vector2(525,650)))
 if g.camera_runtime.mode!="FOLLOW":
  g.select_tool("camera");await frames(3);key(KEY_E,true);key(KEY_E,false);await frames(4);g.select_tool("wand");await frames(3)
 var original:CharacterBody3D=w.player
 var rid0:=original.get_rid();var rid1:=a.get_rid();var rid2:=b.get_rid()
 var models:=[w.girl.get_instance_id(),a.girl.get_instance_id(),b.girl.get_instance_id()]
 var frozen:=a.global_position
 key(KEY_D,true);await frames(ceili(hz*.3));key(KEY_D,false);await frames(3)
 check(a.global_position.distance_to(frozen)<.04 and not a.accepts_player_input(),"default no shared input")
 await ground(Lake.ground_point(Vector2(525,650)))
 var registry:=Registry.new()
 check(registry.setup(w),"registry actual canonical original");w.lake.control_foundation=registry
 check(registry.assign_clone(a.entity_id,false,"NONE") and registry.assign_clone(b.entity_id,false,"NONE"),"native test authorization of independent bodies")
 registry.selection_enabled=true
 var original_state:RefCounted=w.body_state_for(original);var a_state:RefCounted=w.body_state_for(a)
 original_state.health=91.;a_state.health=62.
 var physical_id:String=g.inventory.physical_id("wand");var wand:Dictionary=g.inventory.record(physical_id)
 var wand_rid:RID=wand.body.get_rid();var wand_model:int=wand.model.get_instance_id()

 var alchemy:Node=g.alchemy
 for recipe in ["ALC-R22","ALC-R02","ALC-R01","ALC-R38","ALC-R44"]:
  assert(alchemy.apply_dose(Recipes.effects(recipe)),recipe)
 await frames(hz)
 assert(original_state.physical_size>1.45 and original.has_meta("alchemy_energy_active") and original.has_meta("alchemy_wet_active") and original.has_meta("alchemy_stone_active") and original.has_meta("alchemy_angel_active"))
 assert(registry.assign_clone(a.entity_id,false,"PLAYER"))
 g.select_tool("wand");await frames(3)
 point_actor(a);await frames(1);key(KEY_E,true,true);key(KEY_E,false,true);await frames(3)
 assert(w.player==a and registry.original_source=="PLAYER" and a_state.physical_size==1.)
 var original_lease:Dictionary=alchemy.state[original.get_instance_id()]
 assert(original_lease.wet_art.get_parent()==original and original_lease.glow_light.get_parent()==original and original_lease.stone_art.get_parent()==original and original_lease.angel_art.get_parent()==original)
 assert(not a.has_meta("alchemy_wet_active") and not a.has_meta("alchemy_energy_active") and not a.has_meta("alchemy_stone_active"))
 var op:Vector3=original.global_position;var ap:Vector3=a.global_position
 key(KEY_W,true);await frames(ceili(hz*.75));key(KEY_W,false);await frames(3)
 var old:float=Vector2(original.position.x-op.x,original.position.z-op.z).length();var new:float=Vector2(a.position.x-ap.x,a.position.z-ap.z).length()
 assert(old>new*1.35 and new>.3,str([old,new]))
 await shot("01-real-passive-hero-energy-wet-stone-aura-size")
 # The faster body is now beyond the near E switch range but within a
 # genuine flask throw. Real lab, physical item release and capsule hit.
 assert(original.global_position.distance_to(a.global_position)>registry.INTERACT_REACH)
 original_state.health=45.;a_state.health=62.
 var dose:String=await brew_real(["Eterna"])
 click(w.camera.unproject_position(original.global_position+Vector3.UP*.38));await frames(3)
 assert(not g.pockets.owns(dose) and alchemy.flights.size()==1)
 for z in range(hz*3):
  await frames(1)
  if alchemy.flights.is_empty():break
 assert(alchemy.flights.is_empty() and alchemy.last_launch_hit.target=="LUNA",str(alchemy.last_launch_hit))
 assert(original_state.health>45. and a_state.health==62.)
 await frames(hz/2)
 var pools:Array=alchemy.puddles.snapshot()
 assert(pools.any(func(row):return "@LUNA" in row.hit and "@"+a.entity_id not in row.hit),str(pools))
 var core:RefCounted=g.world_history.restore_core
 g.select_tool("camera");await frames(hz)
 var snapshot:Dictionary=core.capture(true)
 assert(not snapshot.is_empty() and snapshot.temporary_statuses["@LUNA"].has("energy") and snapshot.temporary_statuses["@LUNA"].has("wet") and snapshot.temporary_statuses["@LUNA"].has("stone") and snapshot.temporary_statuses["@LUNA"].has("angel") and snapshot.temporary_statuses["@LUNA"].has("scale_lease"))
 assert(snapshot.potion_puddles.any(func(row):return "@LUNA" in row.hit))
 # The old receiver moves to a legal distant dry support. The selected
 # copy is placed just over the real spill for this contact fixture;
 # native floor contact and actual polygon, not an injected hit flag,
 # apply the second distinct logical dose.
 var pool:Dictionary=snapshot.potion_puddles[0]
 var target:Vector3=core.read_vec(pool.at)
 var remote:Vector3=Lake.ground_point(Vector2(675,665));assert(w.stage.is_walkable(remote) and not w.stage.in_water(remote))
 original.global_position=remote+Vector3.UP*.1;original.velocity=Vector3.ZERO;await frames(hz/2)
 await ground(target);await frames(3)
 var both:Array=alchemy.puddles.snapshot()
 assert(both.any(func(row):return "@LUNA" in row.hit and "@"+a.entity_id in row.hit) and a_state.health>62.,str(both))
 var builder:=StageBuilder.new();root.add_child(builder);var store:=Store.new()
 var path:="user://luna_hybrid_profile_qa_hero_puddle_%d.json"%hz
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 var staged:Dictionary={}
 builder.staging_restored.connect(func():staged["puddles"]=builder.staging_game.alchemy.puddles.snapshot())
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var disk:Dictionary=store.read(Profile.valid_payload,path)
 assert(core._canon(staged.puddles)==core._canon(disk.core.potion_puddles) and disk.core.potion_puddles.any(func(row):return "@LUNA" in row.hit and "@"+a.entity_id in row.hit))
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 # Actual thermal law clears only the old body's wet cue. Then Clear
 # removes its own aura/light/stone and returns its real capsule size.
 assert(alchemy._apply(original,Recipes.effects("ALC-R05"),original.global_position,Vector3.ZERO,true))
 assert(original.has_meta("alchemy_chill_active") and not original.has_meta("alchemy_wet_active") and not a.has_meta("alchemy_chill_active"))
 assert(alchemy._apply(original,Recipes.effects("ALC-R09"),original.global_position,Vector3.ZERO,true))
 await frames(hz)
 assert(absf(original_state.physical_size-1.)<.02 and not original.has_meta("alchemy_glow_active") and not original.has_meta("alchemy_stone_active") and not original.has_meta("alchemy_angel_active"))
 assert(a_state.physical_size==1. and g.health>62. and alchemy.state[a.get_instance_id()].regen>0. and original.get_rid()==rid0 and a.get_rid()==rid1)
 print("PASS private real passive hero size energy wet stone angel art, distinct physical motion, actual Eterna flask capsule/puddle identity for both native bodies, staged portable spill, body-local Chill/Clear")
 quit(0)
