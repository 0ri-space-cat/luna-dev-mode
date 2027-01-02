extends SceneTree
## The optional authored cat roster has a portable variant witness. Old
## no-cat disk profiles load unchanged even from an opt-in current world.
## New cat profiles reconstruct their matching authored world once.
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Builder=preload("res://shell/profile_stage_builder_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
var host:Node
var w:Node
var g:Node
var builder:Node
var hz:=60
var shell:=false
var witnessed:Dictionary={}
func _initialize():call_deferred("test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func replace_world(enabled:bool):
 if is_instance_valid(host):host.queue_free();host=null;w=null;current_scene=null;await frames(3)
 if shell:
  host=Session.instantiate();host.meadow_cat_enabled=enabled;host.preferences_path="user://luna_hybrid_profile_qa_cat_variant_prefs.cfg"
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:
  host=Meadow.instantiate();host.meadow_cat_enabled=enabled;root.add_child(host);current_scene=host;w=host
 g=w.gameplay;await frames(hz/2)
 assert(w.meadow_cat_enabled==enabled)
 await settle_world()
func settle_world():
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false);b.capture()
 await frames(3)
 var count:int=g.foxes.size();var i:=0
 for b:RigidBody3D in g.foxes.values():
  var angle:=float(i)*TAU/count;var at:Vector3=w.player.global_position+Vector3(cos(angle),0.,sin(angle))*1.48
  at.y=w.stage.height_at(Vector2(at.x,at.z),-4.);assert(b.release_at(at));i+=1
 await frames(hz)
func wait_quiet(portable:=true):
 var core:RefCounted=g.world_history.restore_core
 for i in 180:
  var data:Dictionary=core.capture(portable)
  if not data.is_empty() and not core._validate(data,portable).is_empty():return data
  await frames(1)
 assert(false,"quiet capture failed: "+core.last_rejection);return {}
func cat_in(game:Node)->RigidBody3D:
 var rows:Array=game.foxes.values().filter(func(b):return is_instance_valid(b) and b.species=="cat")
 assert(rows.size()<=1,"Authored cat duplicate")
 return rows[0] if not rows.is_empty() else null
func witness():
 var sg:Node=builder.staging_game;var c:=cat_in(sg)
 witnessed={"enabled":sg.world.meadow_cat_enabled,"roster":sg.foxes.size(),"cat":null}
 witnessed.stock=sg.module_bank.stock()
 witnessed.protected_cat=is_instance_valid(c) and sg.module_bank.protected_by_nine_lives(c)
 witnessed.protected_fox=sg.module_bank.protected_by_nine_lives(sg.foxes.get("MEADOWS_FOX"))
 if is_instance_valid(c):witnessed.cat={"id":c.entity_id,"rid":c.get_rid(),"record":c.record.id,"mass":c.mass,"size":c.size_current,"coat":c.paint_color.to_html(),"hue":c.remote_hue}
func cleanup(path:String):
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 builder=Builder.new();root.add_child(builder);builder.staging_restored.connect(witness)
 var p:RefCounted=Profile.new();var store:RefCounted=Store.new()
 var old_path:="user://luna_hybrid_profile_qa_cat_variant_old_%s_%s.json"%[hz,shell];var new_path:="user://luna_hybrid_profile_qa_cat_variant_new_%s_%s.json"%[hz,shell];cleanup(old_path);cleanup(new_path)
 await replace_world(false);await wait_quiet();assert(cat_in(g)==null)
 assert(await builder.validate_and_save(g,store,old_path),builder.last_rejection)
 var old_payload:Dictionary=store.read(Profile.valid_payload,old_path)
 assert(not old_payload.has("authored_cat") and not witnessed.enabled and witnessed.cat==null)
 var old_count:int=witnessed.roster
 await replace_world(true);await wait_quiet();var cat:=cat_in(g);assert(is_instance_valid(cat));var rid:=cat.get_rid();var record:RefCounted=cat.record
 assert(g.foxes.size()==old_count+1)
 # Read actual verified old disk file with opt-in live source. No injected
 # cat, no fabricated deletion, no serial bump, no mutation to the source.
 var old_read:Dictionary=await builder.validate_disk(g,store,old_path)
 assert(Store._canonical(old_read)==Store._canonical(old_payload) and not witnessed.enabled and witnessed.cat==null and witnessed.roster==old_count)
 assert(cat_in(g)==cat and cat.get_rid()==rid and cat.record==record)
 assert(cat.apply_changes({"size":1.22,"mass":1.45,"speed":.62}))
 cat.begin_recolor(Color("#87bfe8"),.57);await frames(ceili(hz*2.5))
 var saved:Dictionary=await wait_quiet(false);var old_coat:Color=cat.paint_color;var old_mass:float=cat.mass;var old_size:float=cat.size_current
 assert(cat.apply_changes({"size":.86,"mass":.7}));await frames(ceili(hz*2.0));await wait_quiet(false)
 var core:RefCounted=g.world_history.restore_core
 assert(core.restore(saved),core.last_rejection)
 assert(cat_in(g)==cat and cat.get_rid()==rid and cat.record==record and absf(cat.mass-old_mass)<.001 and absf(cat.size_current-old_size)<.001 and cat.paint_color==old_coat)
 await frames(5);await wait_quiet()
 assert(await builder.validate_and_save(g,store,new_path),builder.last_rejection)
 var new_payload:Dictionary=store.read(Profile.valid_payload,new_path);assert(new_payload.authored_cat and witnessed.enabled and witnessed.roster==old_count+1 and witnessed.cat.id==cat.entity_id and witnessed.cat.record==cat.record.id and witnessed.cat.rid!=rid and witnessed.cat.coat==cat.paint_color.to_html())
 assert(cat_in(g)==cat and cat.get_rid()==rid and cat.record==record)
 await replace_world(false);await wait_quiet();assert(cat_in(g)==null)
 # New cat profile loaded from a non-opt-in source binds matching authored
 # roster only in independent staging; no duplicates or source mutation.
 var new_read:Dictionary=await builder.validate_disk(g,store,new_path)
 assert(witnessed.protected_cat and not witnessed.protected_fox and witnessed.stock.is_empty())
 assert(Store._canonical(new_read)==Store._canonical(new_payload) and witnessed.enabled and witnessed.roster==old_count+1 and witnessed.cat.id==new_payload.core.fauna.keys().filter(func(id):return new_payload.core.fauna[id].species=="cat")[0] and cat_in(g)==null)
 var donor:String=witnessed.cat.id
 var original:Dictionary=new_payload.core.fauna[donor].components.ABILITY_SET.instances
 assert(original.size()==1 and original.keys()==new_payload.core.profile_nine_lives)
 var legacy:Dictionary=new_payload.duplicate(true)
 legacy.core.erase("profile_nine_lives")
 legacy.core.fauna[donor].components.erase("ABILITY_SET")
 assert(await builder._try_validate(g,legacy) and witnessed.protected_cat,builder.last_rejection)
 assert(legacy.core.fauna[donor].components.is_empty())
 var moved:Dictionary=new_payload.duplicate(true)
 moved.core.fauna[donor].components.ABILITY_SET.instances={}
 assert(not await builder._try_validate(g,moved),"Missing Nine Lives")
 moved.core.module_stock=original.duplicate(true)
 assert(await builder._try_validate(g,moved) and not witnessed.protected_cat and witnessed.stock==original,builder.last_rejection)
 moved.core.fauna.MEADOWS_FOX.components["ABILITY_SET"]={"ids":[],"instances":original.duplicate(true)}
 assert(not await builder._try_validate(g,moved),"Duplicate Nine Lives")
 moved.core.module_stock={}
 assert(await builder._try_validate(g,moved) and witnessed.protected_fox and not witnessed.protected_cat,builder.last_rejection)
 var forged:Dictionary=new_payload.duplicate(true);forged.erase("authored_cat")
 assert(Profile.valid_payload(forged) and not await builder._try_validate(g,forged))
 assert(cat_in(g)==null and g.foxes.size()==old_count)
 cleanup(old_path);cleanup(new_path)
 print("PASS CAT PROFILE VARIANT: legacy no-cat disk unchanged, new authored cat reconstructs once; live temporal restore preserves RID/record; forged missing variant rejected; ","shell" if shell else "world"," ",hz)
 quit()
