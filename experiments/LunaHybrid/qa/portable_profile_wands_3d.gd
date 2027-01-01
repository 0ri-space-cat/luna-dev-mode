extends "res://qa/wand_pair_profiles.gd"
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
func _cleanup():
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
func _forged(payload:Dictionary):
 var e:Dictionary={"kind":Store.KIND,"format":Store.FORMAT,"payload":payload,"sha256":Store._canonical(payload).sha256_text()}
 var f:=FileAccess.open(path,FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(e,"",true,true));f.close()
func _fresh():
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_hybrid_profile_qa_wand_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;inv=g.inventory;ws=g.wands;ui=g.hud
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz)
func _travel():
 w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz/2);assert(w.lake.near_gate());tap(KEY_E);await frames(hz)
func _witness():
 var sg:Node=builder.staging_game;var si:Node=sg.inventory;var sw:Node=sg.wands
 var a:Dictionary=si.records["wand"];var b:Dictionary=si.records["wand-copy"]
 witness={"original":a.body.get_rid(),"copy":b.body.get_rid(),"original_model":a.model.get_instance_id(),"copy_model":b.model.get_instance_id(),"original_carried":a.carried,"copy_carried":b.carried,"retained":sw.retained_body,"slots":sw.magic.loadouts.duplicate(true),"original_at":a.body.global_position,"copy_at":b.body.global_position,"held":sg.held_mesh==b.model,"lake":sg.world.lake.inside,"isolation":sg.world.get_world_3d()!=w.get_world_3d()}
func _quiet():
 for i in 150:
  var core:RefCounted=g.world_history.restore_core;var data:Dictionary=core.capture(true)
  if not data.is_empty() and not core._validate(data,true).is_empty():return
  await frames(1)
 assert(false,"portable quiet state failed: "+g.world_history.restore_core.last_rejection)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_WANDS_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 var orig_rid:RID=inv.records.wand.body.get_rid();var orig_model:int=inv.records.wand.model.get_instance_id()
 var initial:Array=ws.magic.slots.duplicate();assert(initial.size()==4 and not ws.duplicate_exists and not initial.has(12))
 await _travel();assert(w.lake.inside)
 var shoreline:=Lake.shore_y(640.)
 w.player.position=Lake.ground_point(Vector2(640.,shoreline+12.))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
 await frames(hz/3)
 var wet:Vector2=w.camera.unproject_position(Lake.ground_point(Vector2(640.,shoreline-25.)))
 assert(ws._wet_point(wet).is_finite());await drag_wand(wet)
 assert(ws.duplicate_exists and inv.physical_carried("wand") and not inv.physical_carried("wand-copy"))
 var c:Dictionary=inv.records["wand-copy"];var copy_rid:RID=c.body.get_rid();var copy_model:int=c.model.get_instance_id()
 await frames(ceili(hz*.65));assert(inv._grounded(c))
 await _near_body("wand-copy");var cp:=aim_at("wand-copy")
 w.girl.rotation.y=atan2(c.body.global_position.x-w.player.global_position.x,c.body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7))
 assert(ui.editor.visible and ui.editor.id==Pair.DUPLICATE)
 await toggle(initial[0]);await toggle(12);await save_editor();assert(not ui.editor.visible and ws.magic.loadouts[Pair.DUPLICATE].slots.has(12) and ws.magic.loadouts[Pair.ORIGINAL].slots==initial)
 motion(cp);tap(KEY_F);await frames(3);assert(ws.retained_body=="wand-copy" and inv.physical_carried("wand-copy") and not inv.physical_carried("wand"))
 var love_slot:int=ws.magic.slots.find(12);click(ui.hud.spell_center(love_slot));await frames(ceili(hz*.7));assert(ws.magic.selected==12 and not ws.legacy_preview)
 await shot("01-real-edited-held-copy")
 await _quiet()
 path="user://luna_hybrid_profile_qa_wand_%s_%s.json"%["shell" if shell_mode else "world",hz];_cleanup();builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var held:Dictionary=store.read(Profile.valid_payload,path)
 assert(witness.isolation and witness.lake and witness.held and witness.copy_carried and not witness.original_carried and witness.retained=="wand-copy" and witness.original!=orig_rid and witness.copy!=copy_rid and witness.original_model!=orig_model and witness.copy_model!=copy_model and witness.slots[Pair.ORIGINAL].slots==initial and witness.slots[Pair.DUPLICATE].selected==12)
 var dry:=Vector2.INF
 for radius:float in [.72,.95,1.20]:
  if dry.is_finite():break
  for i in 12:
   var a:=TAU*float(i)/12.;var point:Vector3=w.player.position+Vector3(cos(a)*radius,0.,sin(a)*radius)
   point.y=w.stage.height_at(Vector2(point.x,point.z),-4.);var screen:Vector2=w.camera.unproject_position(point)
   if inv._surface("wand",screen).is_finite():dry=screen;break
 assert(dry.is_finite());await drag_wand(dry);await frames(ceili(hz*.9));assert(not inv.carried("wand") and not inv.physical_carried("wand") and not inv.physical_carried("wand-copy"))
 # Do not let an actual tunneled native body pass as a grounded pickup
 # checkpoint. The physical contact and velocity limits are unchanged.
 for id:String in ["wand","wand-copy"]:
  var row:Dictionary=inv.records[id];var body:RigidBody3D=row.body
  assert(inv._grounded(row) and body.global_position.y>=w.stage.height_at(Vector2(body.global_position.x,body.global_position.z),-99.) and Vector2(body.linear_velocity.x,body.linear_velocity.z).length()<=.6 and absf(body.linear_velocity.y)<=1.,"physical supported wand "+id)
 await shot("02-real-two-grounded-wands")
 await _quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var grounded:Dictionary=store.read(Profile.valid_payload,path);assert(witness.lake and not witness.copy_carried and not witness.original_carried and not witness.held and witness.retained=="wand-copy")
 # A genuine old-format row preserves the exact visible model and logical
 # custody after its collision-envelope migration, without altering disk.
 var core:RefCounted=g.world_history.restore_core
 var legacy:Dictionary=grounded.duplicate(true)
 for id:String in ["wand","wand-copy"]:
  var state:Dictionary=legacy.core.artifacts[id];var record:Dictionary=inv.records[id]
  var delta:float=(float(state.wand_envelope)-float(record.legacy_wand_height))*.5
  var pose:Basis=Basis.from_euler(core.read_vec(state.rotation))
  state.position=core.vec(core.read_vec(state.position)-pose.y*delta)
  state.last_support=core.vec(core.read_vec(state.last_support)-Vector3.UP*delta);state.erase("wand_envelope")
 _forged(legacy);var migrated:Dictionary=await builder.validate_disk(g,store,path)
 assert(not store.recovered_backup and Store._canonical(migrated)==Store._canonical(legacy) and witness.retained=="wand-copy" and witness.slots[Pair.DUPLICATE].selected==12 and witness.original_at.distance_to(core.read_vec(grounded.core.artifacts.wand.position))<.003 and witness.copy_at.distance_to(core.read_vec(grounded.core.artifacts["wand-copy"].position))<.003)
 var impossible:Dictionary=legacy.duplicate(true);impossible.core.artifacts["wand-copy"].position[1]=-.605;_forged(impossible)
 var recovered_floor:Dictionary=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered_floor)==Store._canonical(held) and not inv.physical_carried("wand-copy") and inv.records["wand-copy"].body.get_rid()==copy_rid)
 var impossible_new:Dictionary=grounded.duplicate(true);impossible_new.core.artifacts["wand-copy"].position[1]=-.605;_forged(impossible_new)
 recovered_floor=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered_floor)==Store._canonical(held))
 var forged:Dictionary=grounded.duplicate(true);forged.core.artifacts.wand.carried=true;forged.core.artifacts["wand-copy"].carried=true;_forged(forged)
 var recovered:Dictionary=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(held))
 forged=grounded.duplicate(true);forged.core.wand_modes[Pair.DUPLICATE]="PLAYFUL";_forged(forged)
 recovered=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(held) and not inv.physical_carried("wand-copy") and inv.records["wand-copy"].body.get_rid()==copy_rid)
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();await _travel();assert(w.lake.inside)
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,grounded),profile.last_rejection)
 assert(ws.duplicate_exists and ws.retained_body=="wand-copy" and not inv.physical_carried("wand") and not inv.physical_carried("wand-copy") and inv.records.wand.body.get_rid()!=orig_rid and inv.records["wand-copy"].body.get_rid()!=copy_rid and ws.magic.loadouts[Pair.ORIGINAL].slots==initial and ws.magic.loadouts[Pair.DUPLICATE].selected==12)
 await frames(ceili(hz*.5));await shot("03-real-fresh-two-grounded-wands")
 await _near_body("wand-copy");motion(aim_at("wand-copy"));tap(KEY_E);await frames(5)
 assert(inv.physical_carried("wand-copy") and g.held_mesh==inv.records["wand-copy"].model and g.spell==12)
 await shot("04-real-resumed-pickup")
 await _near_body("wand");motion(aim_at("wand"));tap(KEY_F);await frames(5)
 assert(ws.retained_body=="wand" and inv.physical_carried("wand") and not inv.physical_carried("wand-copy") and ws.magic.slots==initial and g.held_mesh==inv.records.wand.model)
 await shot("05-real-resumed-original-exchange")
 await frames(hz);await _travel();assert(not w.lake.inside)
 await _quiet();builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var remote:Dictionary=store.read(Profile.valid_payload,path)
 assert(not witness.lake and witness.original_carried and not witness.copy_carried and witness.copy_at.x>20. and remote.core.region=="MEADOWS")
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh()
 g.set_meta(&"profile_import_staging",true);profile=Profile.new();assert(profile.restore_staging(g,remote),profile.last_rejection)
 assert(not w.lake.inside and ws.retained_body=="wand" and inv.physical_carried("wand") and inv.records["wand-copy"].body.global_position.x>20.)
 await _travel();assert(w.lake.inside);await frames(5);await _near_body("wand-copy");motion(aim_at("wand-copy"));tap(KEY_F);await frames(5)
 assert(ws.retained_body=="wand-copy" and inv.physical_carried("wand-copy") and ws.magic.selected==12)
 await shot("06-real-cross-region-return-and-exchange")
 _cleanup()
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS real Lake dip, independent spell loadouts, held and two-ground disk staging, forged custody/mode fallback, fresh actual pickup and cross-region exchange ",hz," shell=",shell_mode)
 quit()
