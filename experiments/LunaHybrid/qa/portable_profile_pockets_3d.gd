extends "res://qa/pocket_hud_hack_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const Recipe=preload("res://mechanics/alchemy_recipes_3d.gd")
const Lake=preload("res://world/lake_stage.gd")
var host:Node
var a:Node
var shell:=false
var builder:Node
var store:RefCounted
var witnessed:Dictionary={}
var path:=""

func _cleanup():
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
func _write_forged(payload:Dictionary):
 var e:Dictionary={"kind":Store.KIND,"format":Store.FORMAT,"payload":payload,"sha256":Store._canonical(payload).sha256_text()}
 var f:=FileAccess.open(path,FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(e,"",true,true));f.close()
func _bag(open:bool):
 if ui.hud.bag_open!=open:tap(KEY_I);await frames(3)
 assert(ui.hud.bag_open==open)
func _take(id:String):
 await _bag(true);await deselect_item();click(ui.hud.slot_visual_rect(p.records[id].slot).get_center());await frames(3);assert(p.active_id()==id)
func _ground(at:Vector3):
 w.player.position=at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2);assert(w.player.is_on_floor())
func _travel():
 await deselect_item();await _bag(false);g.select_tool("wand");await frames(3)
 await _ground(w.lake.gate_point());assert(w.lake.near_gate());tap(KEY_E);await frames(hz);assert(w.player.is_on_floor())
func _rune(id:String):
 for b in a.panel._runes:
  if b.rune_id==id:click(b.get_global_rect().get_center());await process_frame;return
 assert(false,"Missing real rune")
func _brew(ids:Array[String])->String:
 await deselect_item();await _bag(false);motion(Vector2(900.,200.));g.select_tool("mia-lab");await frames(2);tap(KEY_E);await process_frame;assert(a.active() and paused,str([g.active_tool,g.modal(),p.selected(),g.inventory.dragging_id]))
 for id:String in ids:await _rune(id)
 assert(a.panel._picks==ids and not a.panel._brew.disabled)
 var count:int=p.records.size();click(a.panel._brew.get_global_rect().get_center());await process_frame;assert(a.panel._mixing)
 await create_timer(.76,true).timeout;await process_frame
 assert(not a.active() and not paused and p.records.size()==count+1 and p.selected())
 var item:Dictionary=p.active_record();assert(item.effects==Recipe.effects(Recipe.resolve(ids)) and item.portions==1)
 return item.id
func _fresh():
 if shell:
  host=Session.instantiate();host.preferences_path="user://luna_hybrid_profile_qa_pockets_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets;a=g.alchemy
 await _ground(Stage.ground_point(Vector2(640.,455.)))
 var i:=0
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false);b.capture()
 for b:RigidBody3D in g.foxes.values():
  await move_fox(b,w.player.global_position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.3);i+=1
 await frames(hz)
func _wait_quiet():
 for i in 150:
  var core:RefCounted=g.world_history.restore_core;var data:Dictionary=core.capture(true)
  if not data.is_empty() and not core._validate(data,true).is_empty():return
  await frames(1)
 assert(false,"portable quiet state failed: "+g.world_history.restore_core.last_rejection)
func _witness():
 var sw:Node=builder.staging_world;var sg:Node=builder.staging_game;var sp:Node=sg.pockets;var rows:Dictionary={}
 for id:String in sp.records:
  var r:Dictionary=sp.records[id];var b:RigidBody3D=r.body
  rows[id]={"rid":b.get_rid(),"model":r.model.get_instance_id(),"kind":r.kind,"effects":r.effects.duplicate(true),"edible":r.edible,"portions":r.portions,"slot":r.slot,"position":b.global_position,"visible":b.visible,"freeze":b.freeze,"collision":b.collision_layer,"native":r.model.get_parent()==b and b.get_parent()==sp}
 witnessed={"records":rows,"slots":sp.slots.duplicate(),"capacity":sp.capacity,"serial":sg.alchemy.serial,"learned":sg.alchemy.learned.duplicate(true),"rng":str(sg.alchemy.rng.state),"consumed":sp.consumed,"last":sp.last_consumed,"isolated":sw.get_world_3d()!=w.get_world_3d(),"region":sg.camera_runtime.region()}
func _assert_witness(payload:Dictionary)->bool:
 var snapshot:Dictionary=payload.core.pockets;var alch:Dictionary=payload.core.extensions.alchemy
 assert(witnessed.isolated and witnessed.region==payload.core.region and witnessed.slots==snapshot.slots and witnessed.capacity==int(snapshot.capacity) and witnessed.records.size()==snapshot.items.size())
 assert(witnessed.serial==int(alch.serial) and witnessed.rng==alch.rng and Store._canonical(witnessed.learned)==Store._canonical(alch.learned))
 assert(witnessed.consumed==int(snapshot.progress.consumed) and witnessed.last==snapshot.progress.last_consumed)
 for row:Dictionary in snapshot.items:
  var r:Dictionary=witnessed.records[row.id];var source:Dictionary=p.records[row.id]
  assert(r.rid!=source.body.get_rid() and r.model!=source.model.get_instance_id() and r.native and r.kind==row.kind and r.portions==int(row.portions) and r.edible==row.edible and r.slot==int(row.slot) and Store._canonical(r.effects)==Store._canonical(row.effects))
  assert(r.position.distance_to(g.world_history.restore_core.read_vec(row.position))<.004 and r.visible==(r.slot<0) and r.freeze==(r.slot>=0) and r.collision==(4 if r.slot<0 else 0))
 return true

func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_POCKETS_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(p.owns("DONUT") and p.owns("HEALTH_POTION"))
 # True E consumption removes the initial physical potion, never respawns
 # it merely because a new world was opened.
 await _take("HEALTH_POTION");g.health=40.;tap(KEY_E);await frames(ceili(hz*.65));assert(not p.owns("HEALTH_POTION") and p.consumed==1)
 # Real donut floor editor, preserving the original native model on use.
 g.select_tool("wand");await frames(3);await _bag(true)
 var donut:Dictionary=p.records.DONUT;var donut_rid:RID=donut.body.get_rid()
 await drag(ui.hud.slot_visual_rect(donut.slot).get_center(),safe_drop(donut));await frames(ceili(hz*1.1));await _bag(false)
 assert(donut.slot<0 and p._reachable(donut));face(donut.body.global_position-w.player.global_position);tap(KEY_E);await frames(ceili(hz*1.2))
 assert(ui.editor.visible and ui.editor.id=="DONUT")
 await toggle_field("HEAL_ENABLED");ui.editor.controls["HEAL_AMOUNT"].value=20;ui.editor.controls.portions.value=3;await save()
 motion(aim("DONUT"));tap(KEY_F);await frames(ceili(hz*.4));assert(donut.slot>=0 and donut.body.get_rid()==donut_rid and donut.portions==3)
 # Real laboratory UI: one dropped, another kept and hacked to two doses,
 # a learned recipe consumed, then another brew in the opposite region.
 var wind:String=await _brew(["Anemo"]);var wind_row:Dictionary=p.records[wind]
 await drag(ui.hud.slot_visual_rect(wind_row.slot).get_center(),safe_drop(wind_row));await frames(ceili(hz*1.1));assert(wind_row.slot<0)
 var fire:String=await _brew(["Pyro"]);assert(fire=="BREWED_VIAL_2")
 await deselect_item();g.select_tool("wand");await frames(2)
 # QA unlock fixture; actual three-second stored-item editor is tested.
 g.direct_hack.flags.HACK_VIA_CURSOR=true
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 await hold_item("ITEM_"+fire);await set_portions("2");assert(p.records[fire].portions==2)
 await deselect_item()
 var heal:String=await _brew(["Eterna"]);tap(KEY_E);await frames(ceili(hz*.65));assert(not p.owns(heal) and p.consumed==2 and p.last_consumed==heal)
 # Actual supported random spatial dose advances the real recipe RNG.
 # No fabricated state value is used merely to exercise serialization.
 var shift:String=await _brew(["Electro","Cosmo"]);var before_rng:int=a.rng.state;var shift_rid:RID=w.player.get_rid()
 tap(KEY_E);await frames(hz);assert(not p.owns(shift) and p.consumed==3 and p.last_consumed==shift and a.rng.state!=before_rng and w.player.get_rid()==shift_rid and a.shift_visuals.is_empty())
 await _travel();assert(w.lake.inside)
 await _ground(Lake.ground_point(Vector2(480.,665.)))
 var energy:String=await _brew(["Electro","Hydro"])
 assert(a.serial==5 and a.learned.size()==5 and p.records.size()==4 and wind_row.body.global_position.x<20.)
 var energy_row:Dictionary=p.records[energy]
 await deselect_item();await drag(ui.hud.slot_visual_rect(energy_row.slot).get_center(),ui.hud.slot_visual_rect(5).get_center());assert(energy_row.slot==5)
 await deselect_item();g.select_tool("wand");await frames(3);await capacity(3)
 assert(p.capacity==3 and p.slots[5]==energy and not p.records[energy].body.visible)
 await screenshot("01-live-hidden-slot-and-finite-doses")
 await _bag(false);await frames(hz*13);await _wait_quiet()
 var source_rid:RID=w.player.get_rid();var source_ids:Dictionary={}
 for id:String in p.records:source_ids[id]=p.records[id].body.get_rid()
 path="user://luna_hybrid_profile_qa_brews_%s_%s.json"%["shell" if shell else "world",hz];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,path);assert(_assert_witness(saved))
 assert(saved.core.pockets.items.size()==4 and saved.core.pockets.progress.consumed==3 and saved.core.extensions.alchemy.serial==5 and not p.owns("HEALTH_POTION") and not p.owns(heal))
 g.health=71.;await _wait_quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var newer:Dictionary=store.read(Profile.valid_payload,path)
 # Valid envelope alone cannot authorize an unavailable recipe or change
 # the finite dose of a real vial into an arbitrary set of effects.
 var forged:Dictionary=newer.duplicate(true)
 for row:Dictionary in forged.core.pockets.items:
  if row.id==fire:row.effects=[{"id":"HEAL","value":100}]
 assert(Profile.valid_payload(forged));_write_forged(forged)
 var recovered:Dictionary=await builder.validate_disk(g,store,path)
 assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved));assert(_assert_witness(recovered))
 forged=newer.duplicate(true);forged.core.extensions.alchemy.learned["ALC-R46"]=true;_write_forged(forged)
 recovered=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved));assert(_assert_witness(recovered))
 assert(w.player.get_rid()==source_rid and w.lake.inside and g.health==71. and p.consumed==3)
 for id:String in source_ids:assert(p.records[id].body.get_rid()==source_ids[id])
 # Fresh actual game scene, not the live source. Read saved disk state and
 # prove a restored dose remains genuinely usable via original E input.
 builder.queue_free()
 if shell:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();await _travel();assert(w.lake.inside)
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,recovered),profile.last_rejection)
 assert(p.capacity==3 and p.slots[5]==energy and p.owns(fire) and p.records[fire].portions==2 and p.records[wind].body.global_position.x<20. and not p.owns("HEALTH_POTION") and not p.owns(heal))
 g.select_tool("wand");await frames(3);await _bag(true);await capacity(6)
 assert(p.capacity==6 and p.slots[5]==energy)
 await screenshot("02-fresh-loaded-bag-expanded")
 await _take("DONUT");g.health=35.;tap(KEY_E);await frames(ceili(hz*.65))
 assert(g.health==55. and p.records.DONUT.portions==2 and p.consumed==4 and p.last_consumed=="DONUT")
 var next:String=await _brew(["Anemo"]);assert(next=="BREWED_VIAL_6" and a.serial==6 and p.records[next].portions==1)
 await screenshot("03-restored-dose-used-next-real-brew")
 _cleanup()
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS real starting/created consumption, edited food and two-dose vial, ground in other region, hidden bag slot, exact learned/rng/serial, malformed recipes rejected and actual restored E dose and next brew ",hz," shell=",shell)
 quit()
