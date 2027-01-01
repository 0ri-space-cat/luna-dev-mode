extends "res://qa/notebook_console_species_3d.gd"
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_CAT_CONSOLE_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.meadow_cat_enabled=true;host.preferences_path="user://luna_qa_console_cat_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();w.meadow_cat_enabled=true;root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;panel=g.notebook.panel
 assert(w.meadow_cat_enabled and actual_bodies("cat").size()==1)
 for b in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 var initial:Array=g.foxes.keys();var serial_before:int=g.serial
 await open_console();await submit("SPAWN CAT");assert(console.feedback.text=="OK    SPAWN CAT × 1" and g.serial==serial_before+1)
 var added:Node=new_species(initial,"cat");assert(is_instance_valid(added) and actual_bodies("cat").size()==2 and added.get_meta(&"profile_spawn_origin")=="console_spawn" and added.record.get_components().is_empty())
 added.record.set_parameter("behavior_mode","IDLE");added.record.set_parameter("ai_enabled",false)
 await submit("SET MASS ENTITY.CAT 2",false);await shot("01-original-cat-console")
 tap(KEY_ESCAPE);await frames(hz*2);await shot("02-real-authored-and-summoned-cat")
 var payload:Dictionary=await quiet_profile();assert(payload.authored_cat and payload.core.console_state.births.has(added.entity_id))
 var id:String=added.entity_id;var rid:RID=added.get_rid();var path:="user://luna_hybrid_profile_qa_console_cat_%d_%s.json"%[hz,"shell" if is_instance_valid(host) else "direct"]
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 var builder:=StageBuilder.new();root.add_child(builder);var store:=Store.new();var seen:Dictionary={}
 builder.staging_restored.connect(func():
  var staged:Node=builder.staging_game;var b:Node=staged.foxes.get(id);seen["ok"]=staged.world.meadow_cat_enabled and is_instance_valid(b) and b.species=="cat" and b.get_rid()!=rid and b.get_meta(&"profile_spawn_origin")=="console_spawn" and staged.foxes.values().filter(func(c):return c.species=="cat").size()==2)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);assert(seen.get("ok",false))
 var saved:Dictionary=store.read(Profile.valid_payload,path);assert(saved.authored_cat and saved.core.fauna.has(id) and added.get_rid()==rid)
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder.queue_free();print("PASS F6 optional authored Cat variant permits a real separate CAT summon and portable identity, default/no-cat gating preserved ",hz);quit()
