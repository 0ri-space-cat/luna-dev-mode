extends "res://qa/portable_profile_generated_care_3d.gd"
const TOKEN:="MEADOWS_AXOLOTL_REGENERATION"
var printed_id:=""
var module_witness:Dictionary={}
func _approach(b:RigidBody3D):
 for dir:Vector3 in [Vector3.BACK,Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD]:
  var at:Vector3=g.floor_point(b.global_position+dir*.85)
  if not at.is_finite() or not w.stage.is_walkable(at):continue
  w.player.position=at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/3)
  var point:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*.38*b.size_current)
  if g.target_fox(point)==b:return
 assert(false,"Actual target unavailable")
func _native_drag(tile:Control,to:Vector2):
 var start:=tile.get_global_rect().get_center()
 var e:=InputEventMouseMotion.new();e.position=start;root.push_input(e,true)
 var down:=InputEventMouseButton.new();down.position=start;down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(down,true)
 await process_frame
 for target:Vector2 in [start.lerp(to,.1),to]:
  var motion:=InputEventMouseMotion.new();motion.position=target;motion.relative=target-start;motion.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(motion,true);await process_frame
 assert(root.gui_is_dragging())
 var up:=InputEventMouseButton.new();up.position=to;up.button_index=MOUSE_BUTTON_LEFT;up.pressed=false;root.push_input(up,true);await process_frame
 assert(not root.gui_is_dragging())
func _module_witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes[printed_id]
 module_witness={"id":b.entity_id,"rid":b.get_rid(),"model":b.model.get_instance_id(),"stock":sg.module_bank.stock(),"phase":sg.module_bank.phases.get(printed_id,0.),"count":sg.module_bank._count(TOKEN),"module":sg.module_bank.instances(b).has(TOKEN),"catalog":b.get_meta(&"catalog_printed",false),"stored":b.stored,"hp":b.hp,"care":sg.tama_runtime.meters(b),"linked":sg.capsule==b,"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CATALOG_MODULE_PET_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 var donor:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  if b.species=="axolotl":donor=b
 assert(is_instance_valid(donor) and g.module_bank.instances(donor).has(TOKEN))
 g.select_tool("scanner");await frames(3);await _approach(donor)
 await click(w.camera.unproject_position(donor.global_position+Vector3.UP*.38*donor.size_current));await process_frame
 var scanner:Control=g.scanner.panel;assert(scanner.visible and paused)
 var tile:Control
 for e:Dictionary in scanner._entries:
  if e.side==0 and e.id=="REGENERATION":tile=e.button;break
 assert(is_instance_valid(tile));await _native_drag(tile,scanner._bank_rows.get_child(0).get_global_rect().get_center())
 assert(g.module_bank.stock().has(TOKEN) and g.module_bank.instances(donor).is_empty());tap(KEY_ESCAPE);await frames(3)
 g.select_tool("catalog");await frames(3);tap(KEY_ENTER);await frames(3)
 var catalog:Control=g.catalog.panel;assert(catalog.visible and paused);await frames(9)
 for i in 4:
  if catalog._selected.get("id","")=="fox":break
  catalog._step(1)
 assert(catalog._selected.id=="fox");await click(catalog._open_card.get_global_rect().get_center());await process_frame
 assert(catalog._configuring and catalog._abilities.get_child_count()==1)
 await click(catalog._abilities.get_child(0).get_global_rect().get_center());await process_frame;assert(catalog._tokens==[TOKEN]);await shot("01-real-catalog-explicit-module")
 await click(catalog._summon.get_global_rect().get_center());await process_frame;assert(not catalog.visible and not g.catalog.pending.is_empty());await frames(ceili(.85*hz));assert(g.catalog.pending.is_empty())
 var fox:RigidBody3D=g.foxes[g.catalog.last_id];printed_id=fox.entity_id;assert(fox.get_meta(&"catalog_printed",false) and g.module_bank.instances(fox).has(TOKEN) and g.module_bank._count(TOKEN)==1)
 fox.record.set_parameter("behavior_mode","IDLE");fox.record.set_parameter("ai_enabled",false)
 var rid:RID=fox.get_rid();var model_id:int=fox.model.get_instance_id();fox.damage(30);await frames(ceili(.45*hz));await _approach(fox);await capture(fox);await select_handheld();await open_handheld();await care("treat");await care("play");await shot("02-real-catalog-pet-care");tap(KEY_ENTER);await frames(4)
 await _quiet();path="user://luna_hybrid_profile_qa_catalog_module_pet_%s_%s.json"%["shell" if shell_mode else "world",hz];_cleanup();builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_module_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,path);var phase:float=saved.core.module_phases.get(printed_id,0.);var hp:int=int(saved.core.fauna[printed_id].hp)
 assert(phase>0. and phase<2. and module_witness.isolated and module_witness.module and module_witness.catalog and module_witness.stored and module_witness.linked and module_witness.count==1 and module_witness.stock.is_empty() and module_witness.rid!=rid and module_witness.model!=model_id and module_witness.hp==hp and is_equal_approx(module_witness.phase,phase) and module_witness.care.is_equal_approx(Vector2(.55,.96)))
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,saved),profile.last_rejection)
 fox=g.foxes[printed_id];assert(fox.get_rid()!=rid and fox.stored and g.capsule==fox and fox.hp==hp and g.module_bank.instances(fox).has(TOKEN) and g.module_bank._count(TOKEN)==1 and is_equal_approx(g.module_bank.phases[printed_id],phase) and tama.meters(fox).is_equal_approx(Vector2(.55,.96)))
 await frames(5);await select_handheld();await open_handheld();await shot("03-real-fresh-catalog-pet-care");await care("wash");tap(KEY_ENTER);await frames(4);await release(fox);assert(not fox.stored and fox.get_meta(&"catalog_printed",false) and g.module_bank.instances(fox).has(TOKEN))
 var before:int=fox.hp;await frames(ceili(hz*2.15));assert(fox.hp>=before+1 and g.module_bank._count(TOKEN)==1);await shot("04-real-restored-catalog-pet-released-and-healing")
 _cleanup()
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual Catalog print with explicit conserved module, real captured care and fractional regen stage, fresh hidden physical pet, actual resumed care/release/healing ",hz," shell=",shell_mode);quit()
