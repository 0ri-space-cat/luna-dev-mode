extends "res://qa/scanner_transfer_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
var host:Node
var shell_mode:=false
var builder:Node
var store:RefCounted
var witness:Dictionary={}
var path:=""
var donor_id:=""
var fox_id:=""
var copied_id:=""
func _cleanup():
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
func _forged(payload:Dictionary):
 var e:Dictionary={"kind":Store.KIND,"format":Store.FORMAT,"payload":payload,"sha256":Store._canonical(payload).sha256_text()}
 var f:=FileAccess.open(path,FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(e,"",true,true));f.close()
func _fresh():
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_hybrid_profile_qa_generated_module_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;bank=g.module_bank;panel=g.scanner.panel
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="axolotl":donor_id=b.entity_id
  elif b.species=="fox":fox_id=b.entity_id
 await frames(hz)
func _editor_copy(b:RigidBody3D)->RigidBody3D:
 g.select_tool("wand");await frames(3)
 if not g.ordinary_hack_reachable(b):
  for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
   var near:Vector3=g.floor_point(b.global_position+dir*.87)
   if not near.is_finite() or not w.stage.is_walkable(near) or w.stage.in_water(near):continue
   w.player.position=near+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
   if g.ordinary_hack_reachable(b):break
 assert(g.ordinary_hack_reachable(b))
 w.girl.rotation.y=atan2(b.global_position.x-w.player.global_position.x,b.global_position.z-w.player.global_position.z)
 tap(KEY_E);await frames(ceili(hz*2.7));assert(g.hud.editor.visible and g.hud.editor.id==b.entity_id)
 var copy_button:Button
 for child:Node in g.hud.editor.get_children():
  if child is Button and child.tooltip_text=="Копировать":copy_button=child;break
 assert(is_instance_valid(copy_button) and not copy_button.disabled)
 var before:Array=g.foxes.keys().duplicate();click(copy_button.get_global_rect().get_center());await frames(3)
 assert(g.foxes.size()==before.size()+1 and not g.hud.editor.visible)
 for id:String in g.foxes:
  if not before.has(id):return g.foxes[id]
 assert(false);return null
func _near_scanner_body(b:RigidBody3D):
 # QA approaches the actual target instead of making the UI accept an
 # out-of-reach native body. Other authored bodies remain untouched.
 for dir:Vector3 in [Vector3.BACK,Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD]:
  var at:Vector3=g.floor_point(b.global_position+dir*.85)
  if not at.is_finite() or not w.stage.is_walkable(at):continue
  w.player.position=at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/3)
  var target:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*.33*b.size_current)
  if g.target_fox(target)==b:return
 assert(false,"Actual scanner target could not be approached")
func open_body(b:RigidBody3D):
 await _near_scanner_body(b);await super.open_body(b)
func _witness():
 var sg:Node=builder.staging_game;var sb:RefCounted=sg.module_bank
 var f:RigidBody3D=sg.foxes[fox_id];var d:RigidBody3D=sg.foxes[donor_id]
 witness={"fox_rid":f.get_rid(),"donor_rid":d.get_rid(),"stock":sb.stock(),"fox":sb.instances(f),"donor":sb.instances(d),"count":sb._count(TOKEN),"phase":sb.phases.get(fox_id,0.),"hp":f.hp,"isolation":sg.world.get_world_3d()!=w.get_world_3d()}
func _quiet():
 for i in 150:
  var core:RefCounted=g.world_history.restore_core;var data:Dictionary=core.capture(true)
  if not data.is_empty() and not core._validate(data,true).is_empty():return
  await frames(1)
 assert(false,"portable quiet state failed: "+g.world_history.restore_core.last_rejection)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_MODULES_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 var donor:RigidBody3D=g.foxes[donor_id];var fox:RigidBody3D=await _editor_copy(g.foxes[fox_id]);copied_id=fox.entity_id;fox_id=copied_id;assert(fox.get_meta(&"profile_spawn_origin")=="hack_copy")
 var d_rid:=donor.get_rid();var f_rid:=fox.get_rid()
 # Fixture only to separate the actual native rigid bodies for reliable
 # mouse targeting; no module moves take place except the real UI drag.
 # Use the authored separate spawn positions.
 await frames(hz/2)
 assert(bank._count(TOKEN)==1 and bank.instances(donor).has(TOKEN))
 await open_body(donor);await drag(tile(0),panel._bank_rows.get_child(0).get_global_rect().get_center());assert(bank.stock().has(TOKEN) and bank.instances(donor).is_empty())
 await shot("01-real-module-in-stock")
 await close_panel();await _quiet()
 path="user://luna_hybrid_profile_qa_generated_module_%s_%s.json"%["shell" if shell_mode else "world",hz];_cleanup();builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var cached:Dictionary=store.read(Profile.valid_payload,path)
 var temporal:Dictionary=g.world_history.restore_core.capture()
 assert(not temporal.is_empty())
 assert(witness.isolation and witness.count==1 and witness.stock.has(TOKEN) and witness.fox.is_empty() and witness.donor.is_empty() and witness.fox_rid!=f_rid and witness.donor_rid!=d_rid)
 await open_body(fox);await drag(tile(1),panel._target_rows.get_child(0).get_global_rect().get_center());assert(bank.instances(fox).has(TOKEN) and bank.stock().is_empty())
 await shot("02-real-module-in-fox-before-save")
 await close_panel();fox.damage(24);await frames(ceili(.85*hz));await _quiet()
 var core:RefCounted=g.world_history.restore_core
 assert(core._validate(temporal).is_empty() and core.last_rejection=="unsupported_module_or_mode_change","Portable staging did not weaken ordinary temporal restore: "+core.last_rejection)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var installed:Dictionary=store.read(Profile.valid_payload,path)
 var phase:float=installed.core.module_phases[fox_id];var hp:int=int(installed.core.fauna[fox_id].hp)
 assert(phase>0. and phase<2. and witness.count==1 and witness.stock.is_empty() and witness.fox.has(TOKEN) and witness.donor.is_empty() and is_equal_approx(witness.phase,phase) and witness.hp==hp)
 # A checksum-valid duplicate, forged permanent ability, or invalid phase
 # cannot be mistaken for a second token or actual elapsed regeneration.
 var forged:Dictionary=installed.duplicate(true);forged.core.module_stock=installed.core.fauna[fox_id].components.ABILITY_SET.instances.duplicate(true);_forged(forged)
 var recovered:Dictionary=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(cached) and bank.instances(fox).has(TOKEN))
 forged=installed.duplicate(true);forged.core.module_phases[fox_id]=3.0;_forged(forged)
 recovered=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(cached))
 forged=installed.duplicate(true);forged.core.fauna[fox_id].components.ABILITY_SET.ids=["FLY"];_forged(forged)
 recovered=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(cached) and bank._count(TOKEN)==1 and fox.get_rid()==f_rid)
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();fox_id=copied_id
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,installed),profile.last_rejection)
 var restored:RigidBody3D=g.foxes[fox_id];var restored_donor:RigidBody3D=g.foxes[donor_id]
 assert(restored.get_meta(&"profile_spawn_origin")=="hack_copy" and restored.get_rid()!=f_rid and restored_donor.get_rid()!=d_rid and bank._count(TOKEN)==1 and bank.instances(restored).has(TOKEN) and bank.instances(restored_donor).is_empty() and restored.hp==hp and is_equal_approx(bank.phases[fox_id],phase))
 await frames(ceili((2.-phase)*hz)+2);assert(restored.hp==hp+1)
 await open_body(restored);await shot("03-real-restored-fox-module")
 await drag(tile(0),panel._bank_rows.get_child(0).get_global_rect().get_center());assert(bank.stock().has(TOKEN) and bank.instances(restored).is_empty() and bank._count(TOKEN)==1)
 await shot("04-real-resumed-transfer")
 await close_panel();_cleanup()
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS conserved native generated recipient module, actual scanner stock/installed transfer, independent disk stage, forged duplicate/ability/phase fallback, fractional real heal and new transfer ",hz," shell=",shell_mode)
 quit()
