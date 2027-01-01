extends "res://qa/portable_profile_clones_3d.gd"
const PocketHistory=preload("res://mechanics/temporal_pockets_3d.gd")
const Restore=preload("res://mechanics/world_restore_3d.gd")
class FaultCore extends Restore:
 var fail_once:=true
 func _matches(plan:Dictionary)->bool:
  if fail_once:fail_once=false;return false
  return super._matches(plan)
func _quiet():
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 if p.selected():click(ui.hud.tool_center());await frames(2)
 var h:Node=g.world_history
 for i in hz*4:
  var raw:Dictionary=h.restore_core.capture()
  if not raw.is_empty() and not h.restore_core._validate(raw).is_empty():return
  await frames(1)
 assert(false,h.restore_core.last_rejection)
func _checkpoint()->Dictionary:
 await _quiet();await frames(hz)
 var h:Node=g.world_history;var selected:Dictionary=h.checkpoint(.1)
 assert(not selected.is_empty() and selected.state.core_restore_ready and selected.state.core.has("temporal_pockets"))
 return selected
func _use(id:String):
 var r:Dictionary=p.records[id];assert(r.slot>=0)
 if not ui.hud.bag_open:tap(KEY_I);await frames(2)
 click(ui.hud.slot_visual_rect(r.slot).get_center());await frames(2);assert(p.active_id()==id)
 tap(KEY_E);assert(p.busy())
 await frames(ceili(hz*.65));assert(not p.busy())
 if p.selected():click(ui.hud.tool_center());await frames(2)
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 await frames(3)
func _same_native(r:Dictionary,native:Array):
 assert(PocketHistory.identity(p,r)==native)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CONSUMED_HISTORY_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 var j:=0
 for b:RigidBody3D in g.foxes.values():await move_fox(b,Stage.ground_point(Vector2(400.+j*62.,565.)));j+=1
 await _ground(Stage.ground_point(Vector2(640.,455.)))
 var food:Dictionary=p.records.DONUT;var potion:Dictionary=p.records.HEALTH_POTION
 var food_id:=PocketHistory.identity(p,food);var vial_id:=PocketHistory.identity(p,potion)
 # Real HUD drop, native E/bonk editor, finite two portions and healing.
 tap(KEY_I);await frames(2);await drag(ui.hud.slot_visual_rect(food.slot).get_center(),safe_drop(food));await frames(hz)
 tap(KEY_I);await frames(2)
 w.girl.rotation.y=atan2(food.body.global_position.x-w.player.global_position.x,food.body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*1.25))
 assert(ui.editor.visible and ui.editor.id=="DONUT")
 await toggle_field("HEAL_ENABLED");ui.editor.controls.HEAL_AMOUNT.value=20;ui.editor.controls.portions.value=2;await save()
 assert(food.portions==2 and food.effects==[{"id":"HEAL","value":20}] and food.portion_revision==1)
 motion(aim("DONUT"));tap(KEY_F);await frames(ceili(hz*.65));assert(food.slot>=0,str([p._reachable(food),food.slot,food.body.global_position,w.player.global_position,ui.editor.visible]))
 g.health=40.;var before_food:=await _checkpoint();var h:Node=g.world_history
 await screenshot("01-actual-two-portion-food")
 await _use("DONUT");assert(p.owns("DONUT") and food.portions==1 and food.spent_count==1 and p.consumed==1 and absf(g.health-60.)<.1);_same_native(food,food_id)
 var after_first:=await _checkpoint();await screenshot("02-after-first-real-bite")
 await _use("DONUT");assert(not p.owns("DONUT") and p.retired.has("DONUT") and PocketHistory._retired_ok(food) and p.consumed==2 and g.health>=79.9);_same_native(food,food_id)
 var before_vial:=await _checkpoint();await screenshot("03-after-last-bite-empty-slot")
 await _use("HEALTH_POTION");assert(not p.owns("HEALTH_POTION") and p.retired.has("HEALTH_POTION") and PocketHistory._retired_ok(potion) and p.consumed==3 and p.last_consumed=="HEALTH_POTION" and g.health>99.)
 assert(w.player.has_meta("alchemy_regen_active") or h.restore_core._status_capture().rows.get("@LUNA",{}).has("regen"))
 var post_vial:=await _checkpoint();await screenshot("04-after-real-potion")
 await frames(hz);var post_regen:float=post_vial.state.core.temporary_statuses["@LUNA"].regen
 assert(h.restore_checkpoint(post_vial),h.last_restore_rejection)
 assert(not p.owns("DONUT") and not p.owns("HEALTH_POTION") and p.consumed==3 and absf(float(h.restore_core._status_capture().rows["@LUNA"].regen)-post_regen)<.001)
 before_vial.branch=h.branch;after_first.branch=h.branch;before_food.branch=h.branch;await frames(3);await _quiet()
 # Both actual consumed bodies absent from HUD and inaccessible by ray.
 assert(p.slots.all(func(id):return id.is_empty()) and not ui.hud.instance_item_art.has("DONUT") and not ui.hud.instance_item_art.has("HEALTH_POTION"))
 _same_native(potion,vial_id)
 assert(not p.create_consumable("DONUT","food",[],1))
 # Raw caller cannot revive a consumed ID even via generic history flag.
 assert(not h.restore_core.restore(before_vial.state.core,false,true) and h.restore_core.last_rejection=="unsupported_pocket_change")
 for row:Dictionary in h._records:
  if row.stamp!=before_vial.stamp:continue
  var mark:Variant=row.witnesses["POCKET_LIFETIME"];row.witnesses["POCKET_LIFETIME"]=["forged"]
  assert(not h.restore_checkpoint(before_vial) and h.last_restore_rejection=="pocket_witness")
  row.witnesses["POCKET_LIFETIME"]=mark;break
 var old_core:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds;var dead:=PocketHistory.capture(p)
 assert(not h.restore_checkpoint(before_vial) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(PocketHistory._canon(dead)==PocketHistory._canon(PocketHistory.capture(p)) and h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001 and not p.owns("HEALTH_POTION"));_same_native(potion,vial_id)
 h.restore_core=old_core;await frames(3);await _quiet()
 before_vial.state.core.pockets.items[0].portions=16
 assert(h.restore_checkpoint(before_vial),h.last_restore_rejection)
 assert(p.owns("HEALTH_POTION") and potion.portions==1 and potion.spent_count==0 and p.consumed==2 and not p.owns("DONUT") and p.last_consumed=="DONUT" and absf(g.health-float(before_vial.state.core.player.health))<.01);_same_native(potion,vial_id)
 await frames(3);await screenshot("05-restored-same-physical-vial")
 await _use("HEALTH_POTION");assert(not p.owns("HEALTH_POTION") and p.consumed==3);_same_native(potion,vial_id)
 await _quiet();after_first.branch=h.branch;assert(h.restore_checkpoint(after_first),h.last_restore_rejection)
 assert(p.owns("DONUT") and food.portions==1 and food.spent_count==1 and p.owns("HEALTH_POTION") and p.consumed==1 and absf(g.health-60.)<.01);_same_native(food,food_id);_same_native(potion,vial_id)
 await frames(3);await screenshot("06-restored-one-portion-donut-and-vial")
 await _use("DONUT");assert(not p.owns("DONUT") and p.consumed==2);_same_native(food,food_id)
 await _quiet();before_food.branch=h.branch;assert(h.restore_checkpoint(before_food),h.last_restore_rejection)
 assert(p.owns("DONUT") and food.portions==2 and food.spent_count==0 and potion.portions==1 and p.consumed==0 and p.last_consumed.is_empty() and absf(g.health-40.)<.01);_same_native(food,food_id);_same_native(potion,vial_id)
 await frames(3);await screenshot("07-restored-two-portions-and-real-health")
 # A deliberate editor change is not a real spend and cannot be passed
 # off as consumption history even with an authentic old checkpoint.
 tap(KEY_I);await frames(2);await drag(ui.hud.slot_visual_rect(food.slot).get_center(),safe_drop(food));await frames(hz)
 tap(KEY_I);await frames(2);w.girl.rotation.y=atan2(food.body.global_position.x-w.player.global_position.x,food.body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*1.25));assert(ui.editor.visible and ui.editor.id=="DONUT")
 ui.editor.controls.portions.value=3;await save();assert(food.portions==3 and food.portion_revision==2)
 await _quiet();before_food.branch=h.branch;assert(not h.restore_checkpoint(before_food) and h.last_restore_rejection=="unsupported_pocket_change")
 assert(food.portions==3 and p.consumed==0);_same_native(food,food_id)
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable finite food and potion consumption, actual E/editor, same native RID/model, partial and final portion, effects/custody/counters, raw and witness refusal, atomic rollback ",hz," shell=",shell)
 quit()
