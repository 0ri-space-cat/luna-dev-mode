extends "res://qa/portable_profile_wands_3d.gd"
var tier_witness:Dictionary={}
func _fresh():
 if shell_mode:
  host=Session.instantiate();host.developer_demo=false;host.preferences_path="user://luna_qa_normal_wand_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();w.developer_demo=false;root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;inv=g.inventory;ws=g.wands;ui=g.hud
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz)
func _tiers():
 var sg:Node=builder.staging_game;var sw:Node=sg.wands
 tier_witness={"mode":sw.modes.duplicate(true),"upgrade":sw.upgrade_witness.duplicate(true),"developer":sg.world.developer_demo,"retained":sw.retained_body,"physical":sg.inventory.physical_carried(sw.retained_body)}
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_WAND_UPGRADE_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(ws.modes=={Pair.ORIGINAL:"PLAYFUL"} and ws.hack_wand_basic() and not ws.hack_wand_developer() and not w.developer_demo)
 var original:RID=inv.records.wand.body.get_rid()
 await _travel();assert(w.lake.inside)
 var shoreline:=Lake.shore_y(640.)
 w.player.position=Lake.ground_point(Vector2(640.,shoreline+12.))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
 await frames(hz/3)
 var wet:Vector2=w.camera.unproject_position(Lake.ground_point(Vector2(640.,shoreline-25.)))
 assert(ws._wet_point(wet).is_finite());await drag_wand(wet)
 var c:Dictionary=inv.records["wand-copy"];var copy:RID=c.body.get_rid();var model:Node3D=c.model
 assert(ws.modes=={Pair.ORIGINAL:"PLAYFUL",Pair.DUPLICATE:"PLAYFUL"} and copy!=original and inv.physical_carried("wand"))
 await frames(ceili(hz*.65));await _near_body("wand-copy")
 var cp:=aim_at("wand-copy")
 w.girl.rotation.y=atan2(c.body.global_position.x-w.player.global_position.x,c.body.global_position.z-w.player.global_position.z)
 motion(cp);await frames(3);assert(ws.can_upgrade_other("wand-copy") and g.direct_hack.highlighted==null)
 # Tap, early release and ordinary click must not leak the secret.
 tap(KEY_E);await frames(hz);assert(ws.modes[Pair.DUPLICATE]=="PLAYFUL" and g.direct_hack.pending.is_empty() and not ui.editor.visible)
 key(KEY_E,true);await frames(ceili(hz*2.7))
 assert(g.direct_hack.pending.kind=="wand_upgrade" and g.direct_hack.highlighted==null and not g.direct_hack.discoveries.wand_upgrade and not ws.upgrade_pulse.active())
 key(KEY_E,false);await frames(2);assert(ws.upgrade_witness.is_empty() and g.direct_hack.pending.is_empty())
 # Six-second first discovery with no prehint then a real contact.
 w.girl.rotation.y=atan2(c.body.global_position.x-w.player.global_position.x,c.body.global_position.z-w.player.global_position.z)
 key(KEY_E,true);await frames(ceili(hz*3.35))
 assert(g.direct_hack.pending.kind=="wand_upgrade" and g.direct_hack.highlighted==c.body and ws.modes[Pair.DUPLICATE]=="PLAYFUL")
 await shot("01-real-second-wand-focus")
 for i in ceili(hz*3.2):
  if not ws.upgrade_witness.is_empty():break
  await frames(1)
 key(KEY_E,false)
 assert(ws.upgrade_witness=={"source":Pair.ORIGINAL,"target":Pair.DUPLICATE} and ws.modes[Pair.DUPLICATE]=="DEVELOPER" and ws.modes[Pair.ORIGINAL]=="PLAYFUL",str([g.direct_hack.last_bonk,g.direct_hack.last_bonk_failure,ws.upgrade_witness,g.direct_hack.pending]))
 assert(ws.hack_wand_basic() and not ws.hack_wand_developer() and g.direct_hack.discoveries.wand_upgrade and c.body.get_rid()==copy and c.model==model)
 await shot("02-upgraded-real-ground-wand")
 await frames(hz/2);await _near_body("wand-copy");motion(aim_at("wand-copy"));tap(KEY_F);await frames(4)
 assert(ws.retained_body=="wand-copy" and ws.hack_wand_developer() and inv.physical_carried("wand-copy") and not inv.physical_carried("wand") and c.body.get_rid()==copy)
 await shot("03-real-advanced-wand-in-hand")
 # Same real ground original still has its original basic permissions.
 await _near_body("wand");motion(aim_at("wand"));tap(KEY_F);await frames(4)
 assert(ws.retained_body=="wand" and ws.hack_wand_basic() and not ws.hack_wand_developer() and inv.records.wand.body.get_rid()==original)
 await _near_body("wand-copy");motion(aim_at("wand-copy"));tap(KEY_F);await frames(4)
 assert(ws.hack_wand_developer())
 # True normal-start portable profile verifies against an independently
 # constructed normal world, never against a forged developer entry.
 await _quiet()
 path="user://luna_hybrid_profile_qa_normal_wand_%s_%s.json"%["shell" if shell_mode else "world",hz];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_tiers)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,path)
 assert(tier_witness.mode==ws.modes and tier_witness.upgrade==ws.upgrade_witness and not tier_witness.developer and tier_witness.retained=="wand-copy" and tier_witness.physical)
 assert(saved.core.wand_modes==ws.modes and saved.core.wand_upgrade==ws.upgrade_witness)
 # Without witnessed upgrade a normal profile cannot simply assert an
 # advanced tier. Staging refuses while leaving active physical IDs.
 var forged:Dictionary=saved.duplicate(true);forged.core.erase("wand_upgrade")
 assert(not await builder._try_validate(g,forged) and builder.last_rejection=="portable_wand_custody",builder.last_rejection)
 assert(ws.hack_wand_developer() and inv.records["wand-copy"].body.get_rid()==copy)
 builder.queue_free();_cleanup()
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS normal mode real lake dip, no early leak, six second physical upgrade, independent retained rights, true profile staging ",hz," shell=",shell_mode);quit()
