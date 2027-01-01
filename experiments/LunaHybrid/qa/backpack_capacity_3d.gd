extends "res://qa/direct_hack_3d.gd"
func bag_pin()->Vector2:
 var rect:Rect2=ui.hud.hack_contact_rect("BACKPACK")
 for fx:float in [.5,.4,.6]:
  for fy:float in [.5,.7,.3]:
   var point:=rect.position+rect.size*Vector2(fx,fy)
   if ui.hud.hit(point)=="BACKPACK":return point
 assert(false,"real visible backpack hit unavailable")
 return Vector2.INF
func open_bag_hack():
 var point:=bag_pin()
 motion(point);button(point,true);await frames(ceili(hz*2.7));assert(not ui.editor.visible)
 await frames(ceili(hz*.4));assert(ui.editor.visible and ui.editor.id=="BACKPACK" and g.direct_hack.system_lease_valid("BACKPACK"))
 assert(g.script_recovery.report.access_id=="BACKPACK")
 button(point,false);await frames(2)
func set_count(text:String):
 var slider:Control=ui.editor.controls["SLOT_CAPACITY"]
 var control:LineEdit=slider.get_parent().get_node("ValueInput")
 click(control.get_global_rect().get_center());control.text=text;control.text_changed.emit(text)
 await save()
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_BACKPACK_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 for b in g.foxes.values():b.capture()
 var r:Dictionary=p.records.DONUT;var identity:RID=r.body.get_rid();var model:Node3D=r.model
 assert(p.capacity==6 and p.slots.size()==6 and p.slots[1]=="DONUT")
 g.apply_hack("BACKPACK",{"SLOT_CAPACITY":12});assert(p.capacity==6)
 click(bag_pin());await frames(2);assert(ui.hud.bag_open and not ui.editor.visible)
 click(bag_pin());await frames(2);assert(not ui.hud.bag_open)
 # No mouse-based interface hack before the real cursor unlock.
 button(bag_pin(),true);await frames(ceili(hz*3.1));button(bag_pin(),false);await frames(2)
 assert(not ui.editor.visible and not g.direct_hack.flags.HACK_VIA_CURSOR)
 if ui.hud.bag_open:click(bag_pin());await frames(2)
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(g.direct_hack._screen_reach()*.7,0.));await frames(3);key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false)
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 await toggle_field("HACK_VIA_CURSOR");await save()
 assert(g.direct_hack.flags.HACK_VIA_CURSOR)
 # Deliberate unlocked short click is still ordinary, moved hold cancels.
 click(bag_pin());await frames(2);assert(ui.hud.bag_open and not ui.editor.visible)
 var bp:=bag_pin();motion(bp);button(bp,true);await frames(hz);motion(Vector2(600,380),true);await frames(ceili(hz*2.3));button(Vector2(600,380),false);await frames(2)
 assert(ui.hud.bag_open and not ui.editor.visible and g.direct_hack.pending.is_empty())
 await open_bag_hack();await screenshot("01-backpack-real-editor")
 await set_count("-1");assert(ui.editor.visible and p.capacity==6 and not ui.editor.validation_error.is_empty())
 await set_count("12");assert(not ui.editor.visible and ui.hud.items.size()==12 and p.slots.size()==12 and p.capacity==12)
 await screenshot("02-expanded-real-inventory")
 await drag(ui.hud.slot_visual_rect(1).get_center(),ui.hud.slot_visual_rect(8).get_center())
 assert(r.slot==8 and p.slots[8]=="DONUT" and r.body.get_rid()==identity)
 click(ui.hud.tool_center());await frames(2);assert(not p.selected())
 if not ui.hud.bag_open:click(bag_pin());await frames(2)
 await open_bag_hack();await set_count("0")
 assert(p.capacity==0 and p.slots.size()==12 and p.slots[8]=="DONUT" and ui.hud.items.is_empty() and not p.select_slot(8) and p.first_free_slot()==-1 and r.body.get_rid()==identity and r.body.freeze and r.model==model)
 await screenshot("03-zero-with-hidden-real-item")
 # An atomic snapshot stores the visibility state as well as unchanged
 # hidden item storage. No creation/delete; restore exactly.
 if ui.hud.bag_open:click(bag_pin());await frames(2)
 # Restore the real fixture fauna to legal custody before taking a
 # whole-world history checkpoint; three captured bodies would not be
 # an admissible capsule state in the production history contract.
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var i:=0
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  var at:Vector3=w.player.position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.65
  at.y=w.stage.height_at(Vector2(at.x,at.z),-4.);assert(b.release_at(at));i+=1
 await frames(hz*3)
 var h:Node=g.world_history
 var hidden:Dictionary=h.checkpoint(.5)
 assert(not hidden.is_empty() and hidden.state.core_restore_ready and hidden.state.core.pockets.capacity==0,str([h.restore_core._quiet(),p.snapshot(),hidden.get("stamp")]))
 await open_bag_hack();await set_count("12")
 assert(p.capacity==12 and p.slots[8]=="DONUT" and ui.hud.items[8]=="DONUT")
 await frames(hz*3)
 assert(h.restore_checkpoint(hidden),h.last_restore_rejection)
 assert(p.capacity==0 and p.slots[8]=="DONUT" and ui.hud.items.is_empty() and r.body.get_rid()==identity and r.model==model)
 await open_bag_hack();await set_count("12")
 if not ui.hud.bag_open:click(bag_pin());await frames(2)
 assert(p.capacity==12 and ui.hud.items[8]=="DONUT" and r.body.get_rid()==identity and not r.body.visible)
 await screenshot("04-restored-real-hidden-item")
 print("PASS actual backpack HUD E/cursor permissions, short click, long hold, capacity zero hides without deleting, expansion restores same RID, atomic history ",hz)
 quit()
