extends "res://qa/direct_hack_3d.gd"
func item_pin(id:String)->Vector2:
 var at:Vector2=ui.hud.hack_contact_rect(id).get_center()
 assert(ui.hud.hit(at)==id,str([id,at,ui.hud.hit(at)]));return at
func deselect_item():
 if p.selected():click(ui.hud.tool_center());await frames(2)
 assert(not p.selected())
func hold_item(id:String):
 var at:=item_pin(id);motion(at);button(at,true);await frames(ceili(hz*2.7))
 assert(not ui.editor.visible and ui._hud_contact_previews.is_empty())
 await frames(ceili(hz*.4))
 assert(ui.editor.visible and ui.editor.id==id and g.direct_hack.system_lease_valid(id) and g.script_recovery.report.access_id==id)
 assert(ui.editor.controls.has("portions") and (ui.editor.controls.size()==2 and ui.editor.controls.has("size") if p.hud_edit_record(id).kind=="food" else ui.editor.controls.size()==1 and not ui.editor.controls.has("size")))
 button(at,false);await frames(2)
func capacity(value:int):
 var point:Vector2=ui.hud.hack_contact_rect("BACKPACK").get_center()
 assert(ui.hud.hit(point)=="BACKPACK")
 motion(point);button(point,true);await frames(ceili(hz*3.1));assert(ui.editor.visible and ui.editor.id=="BACKPACK")
 button(point,false);await frames(2)
 g.apply_hack("BACKPACK",{"SLOT_CAPACITY":value});await frames(2)
 assert(not ui.editor.visible and p.capacity==value)
func set_portions(value:String):
 var slider:Control=ui.editor.controls["portions"]
 var field:LineEdit=slider.get_parent().get_node("ValueInput")
 click(field.get_global_rect().get_center());field.text=value;field.text_changed.emit(value)
 await save()
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_POCKET_HUD_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 for b:RigidBody3D in g.foxes.values():b.capture()
 var d:Node=g.direct_hack
 var donut:Dictionary=p.records.DONUT;var potion:Dictionary=p.records.HEALTH_POTION
 var donut_id:RID=donut.body.get_rid();var potion_id:RID=potion.body.get_rid();var effects:Array=potion.effects.duplicate(true)
 var held_item:="ITEM_DONUT"
 tap(KEY_I);await frames(2);assert(ui.hud.bag_open)
 g.apply_hack(held_item,{"portions":9});assert(donut.portions==1)
 click(item_pin(held_item));await frames(2);assert(p.active_id()=="DONUT" and not ui.editor.visible)
 await deselect_item()
 var at:=item_pin(held_item);motion(at);button(at,true);await frames(ceili(hz*3.1));button(at,false);await frames(2)
 assert(not ui.editor.visible and not d.flags.HACK_VIA_CURSOR and p.active_id()=="DONUT")
 await deselect_item()
 # Real local E at the stored item with a legitimate locked close camera.
 w.player.position=Stage.ground_point(Vector2(500.,430.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 tap(KEY_2);await frames(hz*2)
 g.select_tool("camera");await frames(2);tap(KEY_E);await frames(3);assert(g.camera_runtime.mode=="LOCKED")
 g.select_tool("wand");await frames(3)
 var found:=false
 for y:int in range(220,670,8):
  for x:int in range(100,1110,8):
   var base:=Stage.ground_point(Vector2(x,y))
   base.y=w.stage.height_at(Vector2(base.x,base.z),-4.)
   if not w.stage.is_walkable(base) or w.stage.in_water(base):continue
   var origin:Vector2=w.camera.unproject_position(base+Vector3.UP*.12)
   if origin.distance_to(at)>d._screen_reach()+38.:continue
   w.player.position=base+Vector3.UP*.08;w.player.velocity=Vector3.ZERO;await frames(3)
   for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
    face(dir)
    if d._choose().get("id","")==held_item:found=true;break
   if found:break
  if found:break
 assert(found,"No real physically reachable inventory slot with locked camera")
 motion(Vector2(900,300));key(KEY_E,true);await frames(ceili(hz*.3))
 assert(d.pending.get("id","")==held_item and ui._hud_contact_previews==[held_item])
 await frames(ceili(hz*2.85));key(KEY_E,false);assert(ui.editor.visible and ui.editor.id==held_item and d.system_lease_valid(held_item))
 await screenshot("01-local-E-stored-donut")
 await set_portions("2");assert(donut.portions==2 and not ui.editor.visible and donut.body.get_rid()==donut_id)
 # Unlock the cursor, real short clicks and drag still own the item.
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 g.camera_runtime.return_to_luna();tap(KEY_1);await frames(hz)
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(d._screen_reach()*.7,0.));await frames(3);key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false);assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 await toggle_field("HACK_VIA_CURSOR");await save();assert(d.flags.HACK_VIA_CURSOR)
 tap(KEY_I);await frames(2);assert(ui.hud.bag_open)
 click(item_pin(held_item));await frames(3);assert(p.active_id()=="DONUT" and p.drag.is_empty() and not ui.editor.visible)
 await deselect_item()
 await drag(item_pin(held_item),ui.hud.slot_visual_rect(4).get_center())
 assert(donut.slot==4 and p.slots[4]=="DONUT" and donut.body.get_rid()==donut_id and not ui.editor.visible and p.active_id()=="DONUT")
 await deselect_item()
 # Coalesced mouse movement can also mean a normal drag, never a secret
 # click. Release at a different slot without an intermediate motion.
 at=item_pin(held_item);motion(at);button(at,true);button(ui.hud.slot_visual_rect(3).get_center(),false);await frames(3)
 assert(donut.slot==3 and p.slots[3]=="DONUT" and donut.body.get_rid()==donut_id and not ui.editor.visible)
 await deselect_item()
 await hold_item(held_item);await screenshot("02-cursor-stored-portion-editor")
 await set_portions("2.5");assert(ui.editor.visible and donut.portions==2)
 await set_portions("3");assert(not ui.editor.visible and donut.portions==3 and donut.body.get_rid()==donut_id)
 await hold_item("ITEM_HEALTH_POTION");await set_portions("2")
 assert(not ui.editor.visible and potion.portions==2 and potion.body.get_rid()==potion_id and potion.effects==effects)
 # Actual capacity hide must not leave the hidden item as a hack target.
 await capacity(0)
 assert(donut.slot==3 and p.slots[3]=="DONUT" and p.hud_edit_record(held_item).is_empty() and not d._is_hud_hack_id(held_item))
 g.apply_hack(held_item,{"portions":9});assert(donut.portions==3)
 await capacity(6)
 assert(p.hud_edit_record(held_item).body==donut.body and ui.hud.items[3]=="DONUT")
 await hold_item(held_item)
 var token:String=g.wands.hack_wand_token();g.wands.modes[token]="PLAYFUL";await frames(3)
 assert(not ui.editor.visible);g.apply_hack(held_item,{"portions":15});assert(donut.portions==3)
 g.wands.modes[token]="DEVELOPER"
 # Drag from actual item icon to a real dry floor, preserving same body.
 await drag(item_pin(held_item),safe_drop(donut));await frames(ceili(hz*1.1))
 assert(donut.slot<0 and donut.body.visible and not donut.body.freeze and donut.body.get_rid()==donut_id and donut.portions==3 and not p.selected())
 assert(p.hud_edit_record(held_item).is_empty() and not d._is_hud_hack_id(held_item))
 g.apply_hack(held_item,{"portions":16});assert(donut.portions==3)
 await screenshot("03-same-physical-donut-on-floor")
 print("PASS stored consumables true local E/cursor permissions, actual portion change, short click, physical drag handoff, same real RID and effects, no hidden or stale edit ",hz)
 quit()
