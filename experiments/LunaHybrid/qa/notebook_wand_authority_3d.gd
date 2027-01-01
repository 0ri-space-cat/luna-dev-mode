extends "res://qa/wand_upgrade_3d.gd"
var console:Control
var panel:Control
var authority_witness:Dictionary={}
func outer(local:Vector2)->Vector2:
 if is_instance_valid(host):
  var rect:Rect2=host.game_rect()
  return rect.position+local*rect.size/Vector2(host.game_viewport.size)
 return local
func select_real(id:String):
 if g.active_tool==id:return
 var h:Control=g.hud.hud
 tap(KEY_TAB);await frames(2);assert(h.wheel_open)
 click(outer(h.screen(h.wheel_center())));await frames(2);assert(h.catalog_open)
 var index:int=h.catalog_tools().find(id);assert(index>=0)
 var sz:Vector2=Vector2(w.get_viewport().get_visible_rect().size)
 var point:Vector2=sz*.5+(h.catalog_tile(index).get_center()-h.DESIGN*.5)*h.vitals_scale(sz)
 click(outer(point));await frames(2);assert(g.active_tool==id and not h.catalog_open)
func terminal_open():
 await select_real("laptop");tap(KEY_ENTER);await frames(hz*3)
 panel=g.notebook.panel
 if panel.wm.active!="console" or not panel.wm.is_open("console"):
  click(outer(panel.dock_by_id.console.get_global_rect().get_center()));await frames(4)
 console=panel.console;assert(console._eligible())
func submit(command:String,expect:=true):
 click(outer(console.field.get_global_rect().get_center()));await frames(2);assert(console.field.has_focus())
 console.field.text=command;tap(KEY_ENTER);await frames(4)
 assert(console.last_command.text==command and console.status_icon.text==("✓" if expect else "×"),command+" "+console.feedback.text)
func terminal_close():
 tap(KEY_ESCAPE);await frames(3);assert(not panel.visible and not console._eligible());await select_real("wand")
func approach_fox(b:RigidBody3D):
 for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
  var at:Vector3=g.floor_point(b.global_position+dir*.82)
  if not at.is_finite() or not w.stage.is_walkable(at):continue
  w.player.position=at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
  w.girl.rotation.y=atan2(b.global_position.x-w.player.global_position.x,b.global_position.z-w.player.global_position.z)
  if g.ordinary_hack_reachable(b):return
 assert(false,"Actual fox approach unavailable")
func authority_stage():
 var sg:Node=builder.staging_game;var sw:Node=sg.wands
 authority_witness={"authority":sw.authority_snapshot(),"original":sg.inventory.records.wand.body.get_rid(),"copy":sg.inventory.records["wand-copy"].body.get_rid(),"natural":sw.modes.duplicate(true),"contact":sw.upgrade_witness.duplicate(true),"retained":sw.retained_body,"effective":sw.effective_mode(sw.hack_wand_token()),"live":sw.authority_quiet(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func remove_world():
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_WAND_TERMINAL_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(ws.modes=={Pair.ORIGINAL:"PLAYFUL"} and ws.authority_snapshot().is_empty() and ws.upgrade_witness.is_empty() and not w.developer_demo)
 await _quiet();var history_before:Dictionary=g.world_history.restore_core.capture();assert(not history_before.is_empty())
 var orig_rid:RID=inv.records.wand.body.get_rid();var orig_model:Node3D=inv.records.wand.model;var fox:RigidBody3D=g.foxes.MEADOWS_FOX
 await terminal_open();await submit("SET WAND_LEVEL UNKNOWN",false);await submit("SET WAND_LEVEL DEVELOPER;",false)
 assert(ws.authority_snapshot().is_empty());await submit("SET WAND_LEVEL ORDINARY")
 assert(console.feedback.text=="OK    WAND_LEVEL = ORDINARY" and ws.effective_mode(Pair.ORIGINAL)=="ORDINARY" and ws.authority_snapshot()[Pair.ORIGINAL].origin=="TERMINAL" and ws.upgrade_witness.is_empty() and ws.modes[Pair.ORIGINAL]=="PLAYFUL");await shot("01-original-terminal-ordinary")
 await terminal_close();assert(not ws.set_terminal_mode("DEVELOPER",g.notebook.terminal,console) and not ws.hack_wand_basic() and not ws.hack_wand_developer())
 await _quiet();assert(not g.world_history.restore_core.restore(history_before) and g.world_history.restore_core.last_rejection=="unsupported_wand_authority_change")
 await approach_fox(fox);tap(KEY_E);await frames(hz*2);assert(not ui.editor.visible and g.direct_hack.pending.is_empty())
 await terminal_open();await submit("SET WAND_MODE PLAYFUL");await terminal_close();assert(ws.hack_wand_basic() and not ws.hack_wand_developer())
 await approach_fox(fox);tap(KEY_E);await frames(ceili(hz*1.5));assert(ui.editor.visible and ui.editor.id==fox.entity_id);await shot("02-real-playful-fox-hack");tap(KEY_ESCAPE);await frames(4)
 assert(not ui.editor.visible and ws.upgrade_witness.is_empty())
 await terminal_open();await submit("SET ACCESS_LEVEL WAND DEVELOPER");assert(ws.effective_mode(Pair.ORIGINAL)=="DEVELOPER" and ws.modes[Pair.ORIGINAL]=="PLAYFUL" and ws.upgrade_witness.is_empty());await shot("03-original-terminal-developer");await terminal_close()
 assert(ws.hack_wand_developer() and inv.records.wand.body.get_rid()==orig_rid and inv.records.wand.model==orig_model)
 await _travel();assert(w.lake.inside)
 var shoreline:=Lake.shore_y(640.);w.player.position=Lake.ground_point(Vector2(640.,shoreline+12.))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO;await frames(hz/3)
 var wet:Vector2=w.camera.unproject_position(Lake.ground_point(Vector2(640.,shoreline-25.)));assert(ws._wet_point(wet).is_finite());await drag_wand(wet)
 var c:Dictionary=inv.records["wand-copy"];var copy_rid:RID=c.body.get_rid();var copy_model:Node3D=c.model
 assert(ws.effective_mode(Pair.DUPLICATE)=="DEVELOPER" and ws.authority_snapshot()[Pair.DUPLICATE].origin=="LAKE_COPY" and ws.modes=={Pair.ORIGINAL:"PLAYFUL",Pair.DUPLICATE:"PLAYFUL"} and ws.upgrade_witness.is_empty() and ws.authority_quiet());await shot("04-real-copy-inherits-effective-mode")
 await frames(hz);await _near_body("wand-copy");motion(aim_at("wand-copy"));tap(KEY_F);await frames(5);assert(ws.retained_body=="wand-copy" and ws.hack_wand_developer())
 await terminal_open();await submit("SET WAND_LEVEL ORDINARY");await terminal_close();assert(ws.retained_body=="wand-copy" and not ws.hack_wand_basic() and ws.effective_mode(Pair.ORIGINAL)=="DEVELOPER" and ws.upgrade_witness.is_empty());await shot("05-real-copy-ordinary-original-developer")
 await frames(hz);await _quiet()
 path="user://luna_hybrid_profile_qa_terminal_wand_%s_%s.json"%["shell" if shell_mode else "world",hz];_cleanup();builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(authority_stage)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var terminal_disk:Dictionary=store.read(Profile.valid_payload,path);assert(not terminal_disk.core.has("wand_upgrade") and authority_witness.contact.is_empty() and authority_witness.effective=="ORDINARY" and authority_witness.natural==ws.modes and authority_witness.authority==ws.authority_snapshot() and authority_witness.original!=orig_rid and authority_witness.copy!=copy_rid and authority_witness.live and authority_witness.isolated)
 var bad:=terminal_disk.duplicate(true);bad.core.wand_authority[Pair.ORIGINAL].level="GOD";assert(not Profile.valid_payload(bad))
 bad=terminal_disk.duplicate(true);bad.core.wand_authority[Pair.ORIGINAL].origin="LAKE_COPY";assert(not Profile.valid_payload(bad))
 bad=terminal_disk.duplicate(true);bad.core.wand_authority[Pair.DUPLICATE].source=Pair.ORIGINAL;assert(not Profile.valid_payload(bad))
 bad=terminal_disk.duplicate(true);bad.core.artifacts.erase("wand-copy");assert(not Profile.valid_payload(bad))
 bad=terminal_disk.duplicate(true);bad.core.wand_modes[Pair.ORIGINAL]="DEVELOPER";assert(not await builder._try_validate(g,bad) and builder.last_rejection=="portable_wand_custody")
 assert(ws.upgrade_witness.is_empty() and inv.records.wand.body.get_rid()==orig_rid and inv.records["wand-copy"].body.get_rid()==copy_rid and c.model==copy_model)
 # The authentic ordinary-copy terminal state loads in a fresh normal world;
 # it never needs a fabricated developer-start or natural Lake witness.
 await remove_world();await _fresh();await _travel();assert(w.lake.inside)
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,terminal_disk),profile.last_rejection)
 assert(not w.developer_demo and ws.upgrade_witness.is_empty() and ws.retained_body=="wand-copy" and not ws.hack_wand_basic() and ws.effective_mode(Pair.ORIGINAL)=="DEVELOPER" and ws.authority_quiet())
 var new_orig:RID=inv.records.wand.body.get_rid();var new_copy:RID=inv.records["wand-copy"].body.get_rid();assert(new_orig!=orig_rid and new_copy!=copy_rid);await shot("06-real-restored-terminal-authority")
 # A real physical exchange reads the other body's own authority. It is not
 # a global flag; only the retained body is edited by the console.
 await frames(hz);await _near_body("wand");motion(aim_at("wand"));tap(KEY_F);await frames(5);assert(ws.retained_body=="wand" and ws.hack_wand_developer())
 await terminal_open();await submit("SET WAND_LEVEL PLAYFUL");await terminal_close();assert(ws.hack_wand_basic() and ws.effective_mode(Pair.DUPLICATE)=="ORDINARY" and ws.upgrade_witness.is_empty())
 await frames(hz/2);await _near_body("wand-copy");c=inv.records["wand-copy"]
 w.girl.rotation.y=atan2(c.body.global_position.x-w.player.global_position.x,c.body.global_position.z-w.player.global_position.z);motion(aim_at("wand-copy"));await frames(3)
 assert(ws.can_upgrade_other("wand-copy"));key(KEY_E,true);await frames(ceili(hz*2.7));assert(ws.upgrade_witness.is_empty() and ws.effective_mode(Pair.DUPLICATE)=="ORDINARY")
 for i in ceili(hz*4.):
  if not ws.upgrade_witness.is_empty():break
  await frames(1)
 key(KEY_E,false);assert(ws.upgrade_witness=={"source":Pair.ORIGINAL,"target":Pair.DUPLICATE} and ws.modes[Pair.DUPLICATE]=="DEVELOPER" and ws.authority_snapshot()[Pair.DUPLICATE].origin=="CONTACT" and ws.effective_mode(Pair.DUPLICATE)=="DEVELOPER",str([ws.upgrade_witness,g.direct_hack.last_bonk,g.direct_hack.pending]));await shot("07-real-natural-contact-not-terminal")
 await frames(hz/2);await _near_body("wand-copy");motion(aim_at("wand-copy"));tap(KEY_F);await frames(5);assert(ws.retained_body=="wand-copy" and ws.hack_wand_developer() and inv.records.wand.body.get_rid()==new_orig and c.body.get_rid()==new_copy)
 await _quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var contact_disk:Dictionary=store.read(Profile.valid_payload,path);assert(contact_disk.core.wand_upgrade==ws.upgrade_witness and authority_witness.contact==ws.upgrade_witness and authority_witness.effective=="DEVELOPER" and authority_witness.live)
 _cleanup();builder.queue_free();if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS original WAND_LEVEL actual console, ordinary/playful/developer physical authority, genuine independent Lake clone mode, terminal-only staged reload without fake witness, actual later contact and disk identity ",hz," shell=",shell_mode);quit()
