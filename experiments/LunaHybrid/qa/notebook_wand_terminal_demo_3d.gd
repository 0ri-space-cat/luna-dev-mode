extends "res://qa/notebook_wand_authority_3d.gd"
const Language=preload("res://mechanics/notebook_language_3d.gd")
func _fresh():
 if shell_mode:
  host=Session.instantiate();host.developer_demo=true;host.preferences_path="user://luna_qa_terminal_demo_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();w.developer_demo=true;root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;inv=g.inventory;ws=g.wands;ui=g.hud
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_WAND_TERMINAL_DEMO_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();assert(w.developer_demo and ws.hack_wand_developer() and ws.authority_snapshot().is_empty())
 var rid:RID=inv.records.wand.body.get_rid();var model:Node3D=inv.records.wand.model
 await terminal_open();await submit("SET WAND_LEVEL PLAYFUL");assert(ws.effective_mode(Pair.ORIGINAL)=="PLAYFUL");await shot("01-original-playful")
 await submit("SET WAND_LEVEL UNKNOWN",false);await submit("SET WAND_LEVEL DEVELOPER;",false);assert(ws.effective_mode(Pair.ORIGINAL)=="PLAYFUL");await shot("02-original-invalid")
 await submit("set  wand_mode  ordinary");assert(ws.effective_mode(Pair.ORIGINAL)=="ORDINARY");await shot("03-original-ordinary")
 assert(not Language.parse('NAME "Нет"\nON NOTEBOOK\nWHEN LUNA.JUMP\n SET WAND_LEVEL DEVELOPER\nEND',{}).ok)
 await submit("SET WAND_LEVEL DEVELOPER");await submit("SET ACCESS_LEVEL WAND DEVELOPER");assert(ws.effective_mode(Pair.ORIGINAL)=="DEVELOPER");await shot("04-original-developer")
 await submit("SET WAND_LEVEL PLAYFUL");await terminal_close();assert(ws.hack_wand_basic() and not ws.hack_wand_developer() and ws.modes=={Pair.ORIGINAL:"DEVELOPER"} and ws.upgrade_witness.is_empty() and not ws.duplicate_exists and inv.records.wand.body.get_rid()==rid and inv.records.wand.model==model)
 assert(not ws.set_terminal_mode("DEVELOPER",g.notebook.terminal,console))
 if is_instance_valid(host):assert(not host.desktop_unlocked())
 await _quiet();path="user://luna_hybrid_profile_qa_terminal_demo_%s_%s.json"%["shell" if shell_mode else "world",hz];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();var seen:Dictionary={}
 builder.staging_restored.connect(func():
  var sg:Node=builder.staging_game;var sw:Node=sg.wands
  seen.ok=sg.world.developer_demo and sw.modes=={Pair.ORIGINAL:"DEVELOPER"} and sw.effective_mode(Pair.ORIGINAL)=="PLAYFUL" and sw.upgrade_witness.is_empty() and sw.authority_quiet() and sg.inventory.records.wand.body.get_rid()!=rid)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);assert(seen.get("ok",false))
 var data:Dictionary=store.read(Profile.valid_payload,path);assert(data.core.wand_modes=={Pair.ORIGINAL:"DEVELOPER"} and not data.core.has("wand_upgrade") and data.core.wand_authority[Pair.ORIGINAL].level=="PLAYFUL")
 await remove_world();await _fresh();g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,data),profile.last_rejection)
 assert(ws.hack_wand_basic() and not ws.hack_wand_developer() and ws.modes=={Pair.ORIGINAL:"DEVELOPER"} and ws.upgrade_witness.is_empty() and inv.records.wand.body.get_rid()!=rid and ws.authority_quiet());await shot("05-real-restored-demo-playful")
 if is_instance_valid(host):assert(not host.desktop_unlocked())
 _cleanup();builder.queue_free();if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS original F6 developer-demo terminal aliases, ordinary/playful/developer, closed console and script refusal, genuine disk reload no forged natural witness ",hz," shell=",shell_mode);quit()
