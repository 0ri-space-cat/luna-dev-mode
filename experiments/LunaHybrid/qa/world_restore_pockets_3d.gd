extends "res://qa/pocket_consumables.gd"
const Stage=preload("res://world/hybrid_stage.gd")
const Restore=preload("res://mechanics/world_restore_3d.gd")
class FaultCore extends Restore:
 var fail_once:=true
 func _matches(plan:Dictionary)->bool:
  if fail_once:fail_once=false;return false
  return super._matches(plan)
func witness():
 await frames(hz*2)
 var choice:Dictionary=g.world_history.checkpoint(.5)
 assert(not choice.is_empty() and choice.state.get("core_restore_ready",false),str([g.world_history.restore_core._quiet(),choice.get("stamp")]))
 return choice
func drop_from(slot:int,r:Dictionary):
 if not ui.hud.bag_open:tap(KEY_I);await frames(2)
 await drag(ui.hud.slot_visual_rect(slot).get_center(),safe_drop(r))
 assert(r.slot<0 and r.body.visible and not r.body.freeze and not p.selected())
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 await frames(ceili(hz*1.1))
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 var i:=0
 for b in g.foxes.values():
  b.record.set_parameter("ai_enabled",false);b.capture()
  await frames(2)
  var at:Vector3=w.player.position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.65
  at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
  assert(b.release_at(at));i+=1
 await frames(hz)
 var h:Node=g.world_history;var r:Dictionary=p.records.DONUT
 var rid:RID=r.body.get_rid();var model:Node3D=r.model
 var vial:Dictionary=p.records.HEALTH_POTION;var vial_rid:RID=vial.body.get_rid()
 var carried:Dictionary=await witness()
 await drop_from(1,r)
 assert(p._reachable(r),str(r.body.global_position))
 assert(h.restore_checkpoint(carried),h.last_restore_rejection)
 assert(r.slot==1 and p.slots[1]=="DONUT" and r.body.freeze and not r.body.visible and r.body.get_rid()==rid and r.model==model)
 await frames(hz)
 await drop_from(1,r)
 var ground:Dictionary=await witness()
 var historical:Dictionary={}
 for row in ground.state.core.pockets.items:
  if row.id=="DONUT":historical=row.duplicate(true)
 assert(not historical.is_empty() and historical.slot==-1 and historical.last_support!=null)
 var historical_at:Vector3=h.restore_core.read_vec(historical.position)
 motion(aim("DONUT"));tap(KEY_E);await frames(ceili(hz*.65))
 assert(r.slot>=0 and p.selected() and r.body.freeze and r.body.get_rid()==rid)
 assert(not h.restore_checkpoint(ground) and h.last_restore_rejection=="unsupported_active_state")
 tap(KEY_I);await frames(2)
 await drag(ui.hud.slot_visual_rect(r.slot).get_center(),ui.hud.slot_visual_rect(3).get_center())
 assert(r.slot==3 and p.slots[3]=="DONUT")
 click(ui.hud.tool_center());await frames(2)
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 assert(not p.selected())
 var before:Dictionary=p.snapshot();var branch:int=h.branch
 var forged:Dictionary=ground.state.core.duplicate(true)
 for row in forged.pockets.items:
  if row.id=="DONUT":row.portions=16
 assert(not h.restore_core.restore(forged) and h.restore_core.last_rejection=="unsupported_pocket_change")
 assert(p.snapshot()==before)
 # A real new obstacle at the past position refuses without changing pockets.
 var wall:=StaticBody3D.new();wall.collision_layer=8;w.add_child(wall)
 var c:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.32,.45,.32);c.shape=box;wall.add_child(c);wall.global_position=historical_at
 await frames(3)
 assert(not h.restore_checkpoint(ground) and h.last_restore_rejection=="pocket_geometry",h.last_restore_rejection)
 assert(r.slot==3 and p.slots[3]=="DONUT")
 wall.queue_free();await frames(3)
 var normal:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(ground) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(r.slot==3 and p.slots[3]=="DONUT" and r.body.get_rid()==rid and r.model==model and h.branch==branch)
 h.restore_core=normal;await frames(3)
 assert(h.restore_checkpoint(ground),h.last_restore_rejection)
 assert(r.slot==-1 and not p.slots.has("DONUT") and r.body.visible and not r.body.freeze and r.body.get_rid()==rid and r.model==model and vial.body.get_rid()==vial_rid and vial.slot==0)
 assert(r.body.global_position.distance_to(historical_at)<.004 and r.portions==1 and r.effects.is_empty() and h.branch==branch+1)
 await frames(ceili(hz*.5))
 motion(aim("DONUT"));tap(KEY_E);await frames(ceili(hz*.65))
 assert(r.slot>=0 and r.body.get_rid()==rid and r.model==model)
 # The distinct potion geometry also uses the actual UI drop path, not
 # a substituted donut. Restore the original carried slot and model.
 p.deselect();await frames(4)
 var before_vial:Dictionary=await witness()
 var vial_model:Node3D=vial.model
 await drop_from(0,vial)
 assert(vial.slot==-1 and vial.body.visible and not vial.body.freeze and vial.body.get_rid()==vial_rid)
 assert(h.restore_checkpoint(before_vial),h.last_restore_rejection)
 assert(vial.slot==0 and vial.body.freeze and vial.model==vial_model and vial.body.get_rid()==vial_rid and vial.effects==[{"id":"HEAL","value":25},{"id":"REGEN","value":12}])
 await frames(hz)
 var before_eating:Dictionary=await witness();var former_slot:int=r.slot
 tap(KEY_I);await frames(2);click(ui.hud.slot_visual_rect(former_slot).get_center());tap(KEY_E);await frames(ceili(hz*.65))
 assert(not p.owns("DONUT") and not p.selected())
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 assert(not h.restore_core.restore(before_eating.state.core,false,true) and h.restore_core.last_rejection=="unsupported_pocket_change")
 assert(h.restore_checkpoint(before_eating),h.last_restore_rejection)
 assert(p.owns("DONUT") and r.body.get_rid()==rid and r.model==model and p.owns("HEALTH_POTION") and vial.body.get_rid()==vial_rid)
 print("PASS real donut and vial drag/drop/pickup, immutable ground and carried custody, same RIDs/models, raw portion refusal and immutable consumed identity return, blocked geometry, atomic rollback ",hz);quit()
