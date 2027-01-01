extends "res://qa/portable_profile_pockets_3d.gd"
const Bank=preload("res://items3d/item_bank_3d.gd")
func _check_variant(id:String)->bool:
 var row:Dictionary=p.records[id];var variant:=Bank.food_variant(id)
 assert(row.model.name=="Snack_"+variant and row.model.get_parent()==row.body and row.collider.shape.size.is_finite())
 var icon:Texture2D=ui.hud.pocket_art(id);assert(icon!=null and icon.resource_path.ends_with("/"+variant+".png"),str([id,icon.resource_path]))
 return true
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();assert(p.set_capacity(12))
 var variants:=["PIZZA","SUSHI","CUPCAKE","CAKE","BURGER"]
 for id in variants:
  var effects: Array=[{"id":"HEAL","value":7}] if id=="BURGER" else []
  assert(p.create_consumable(id,"food",effects,p.first_free_slot(),Vector3.INF,2 if id=="SUSHI" else 1));assert(_check_variant(id))
 g.select_tool("wand");await frames(3);await _bag(true)
 var pizza:Dictionary=p.records.PIZZA;var rid:RID=pizza.body.get_rid()
 await drag(ui.hud.slot_visual_rect(pizza.slot).get_center(),safe_drop(pizza));await frames(ceili(hz*1.1));await _bag(false)
 assert(pizza.slot<0 and p._reachable(pizza));face(pizza.body.global_position-w.player.global_position);tap(KEY_E);await frames(ceili(hz*1.2))
 assert(ui.editor.visible and ui.editor.id=="PIZZA");ui.editor.controls.size.value=.82;await save();assert(absf(pizza.size-.82)<.01 and pizza.body.get_rid()==rid)
 await _bag(true);await deselect_item();await drag(ui.hud.slot_visual_rect(p.records.BURGER.slot).get_center(),ui.hud.slot_visual_rect(9).get_center());assert(p.records.BURGER.slot==9)
 await deselect_item();assert(p.set_capacity(4));assert(p.slots[9]=="BURGER");await _bag(false);await frames(hz*2);await _wait_quiet()
 path="user://luna_hybrid_profile_qa_item_bank_%s_%s.json"%["shell" if shell else "world",hz];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,path);assert(_assert_witness(saved))
 var forged:Dictionary=saved.duplicate(true)
 for row in forged.core.pockets.items:
  if row.id=="BURGER":row.id="FAKE_FOOD"
 forged.core.pockets.slots[9]="FAKE_FOOD";_write_forged(forged)
 var bad:Dictionary=await builder.validate_disk(g,store,path);assert(bad.is_empty(),str(builder.last_rejection))
 _write_forged(saved);builder.queue_free()
 if shell:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh()
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,saved),profile.last_rejection)
 assert(p.capacity==4 and p.slots[9]=="BURGER" and p.records.SUSHI.portions==2 and absf(p.records.PIZZA.size-.82)<.01)
 for id in variants:assert(_check_variant(id))
 assert(p.set_capacity(12));await _take("BURGER");g.health=40.;tap(KEY_E);await frames(ceili(hz*.65));assert(p.last_consumed=="BURGER" and not p.owns("BURGER") and g.health==47.)
 _cleanup()
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS ITEM BANK PORTABLE: exact variants, physical pizza editor and RID, hidden burger restored, forged names rejected, real finite burger consumption ",hz," shell=",shell)
 quit()
