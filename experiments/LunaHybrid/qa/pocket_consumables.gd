extends SceneTree
# Original F5 backpack UI through actual pointer/key input; same rigid
# physical donut from slot to world, editor, pocket, mouth and final removal.
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var ui:Node
var p:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func motion(point:Vector2,held:=false):
 var e:=InputEventMouseMotion.new();e.position=point;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;root.push_input(e,true)
func button(point:Vector2,down:bool,which:=MOUSE_BUTTON_LEFT):
 var e:=InputEventMouseButton.new();e.button_index=which;e.position=point;e.pressed=down;root.push_input(e,true)
func click(point:Vector2,which:=MOUSE_BUTTON_LEFT):motion(point);button(point,true,which);button(point,false,which)
func key(code:Key,down:bool):
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;root.push_input(e,true)
func tap(code:Key):key(code,true);key(code,false)
func screenshot(name:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
 assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func drag(start:Vector2,end:Vector2):
 motion(start);button(start,true);motion(end,true);await frames(1)
 assert(not p.drag.is_empty() and not ui.hud.dragged_item.is_empty(),str([p.candidate,p.drag,start,end,ui.hud.hit(start)]))
 button(end,false);await frames(3)
 assert(p.drag.is_empty() and ui.hud.dragged_item.is_empty())
func safe_drop(r:Dictionary)->Vector2:
 for radius:float in [.85,1.05,1.25,1.4]:
  for i in 12:
   var a:=TAU*float(i)/12.
   var at:Vector3=w.player.global_position+Vector3(cos(a)*radius,0.,sin(a)*radius)
   at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
   var screen:Vector2=w.camera.unproject_position(at)
   if p._surface(r,screen).is_finite():return screen
 assert(false,"No actual valid drop point")
 return Vector2.INF
func aim(id:String)->Vector2:
 var b:RigidBody3D=p.records[id].body
 for d:Vector3 in [Vector3.ZERO,Vector3.UP*.03,Vector3.DOWN*.02,Vector3.RIGHT*.02]:
  var point:Vector2=w.camera.unproject_position(b.global_position+d)
  if p.pointed(point)==id:return point
 assert(false,str([id,b.global_position,b.visible,b.freeze]))
 return Vector2.INF
func toggle_field(id:String):
 var c:CheckButton=ui.editor.controls[id];var scroll:ScrollContainer=ui.editor._scroll
 scroll.scroll_vertical=maxi(0,roundi(c.get_parent().position.y-scroll.size.y*.42));await process_frame
 click(c.get_global_rect().get_center());await frames(2)
func save():
 click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(2)

func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_POCKET_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;preload("res://qa/legacy_wand_profile_fixture.gd").install(g);ui=g.hud;p=g.pockets
 for b in g.foxes.values():b.capture()
 var r:Dictionary=p.records["DONUT"];var rid:RID=r.body.get_rid();var model:Node3D=r.model
 assert(r.effects.is_empty() and r.portions==1 and p.slots[1]=="DONUT" and r.body.freeze and not r.body.visible)
 tap(KEY_I);await frames(2);assert(ui.hud.bag_open)
 click(ui.hud.slot_visual_rect(1).get_center());await frames(2)
 assert(p.active_id()=="DONUT" and ui._selected_pocket())
 assert(ui.hud.hit(ui.hud.spell_center(0)).is_empty())
 var count:int=g.releases;var mana:float=g.mana
 key(KEY_SHIFT,true);tap(KEY_Q);key(KEY_SHIFT,false);tap(KEY_H);tap(KEY_ENTER);tap(KEY_F);await frames(2)
 assert(g.releases==count and g.mana>=mana and not ui.editor.visible and not ui.remote.visible and not g.pull_held)
 await screenshot("01-active-pocket")
 # First click restores tool without opening wheel, second click opens it.
 click(ui.hud.tool_center());await frames(2);assert(not p.selected() and not ui.hud.wheel_open)
 click(ui.hud.slot_visual_rect(1).get_center());await frames(2)
 await drag(ui.hud.slot_visual_rect(1).get_center(),ui.hud.slot_visual_rect(3).get_center())
 assert(p.slots[3]=="DONUT" and p.slots[1]=="" and r.body.get_rid()==rid and r.model==model)
 # Invalid drop on health HUD stays in pocket.
 await drag(ui.hud.slot_visual_rect(3).get_center(),Vector2(260,30));assert(p.slots[3]=="DONUT")
 var point:=safe_drop(r)
 await drag(ui.hud.slot_visual_rect(3).get_center(),point)
 assert(r.slot<0 and r.body.visible and not r.body.freeze and p.slots[3].is_empty() and not p.selected())
 await frames(ceili(hz*1.1));assert(r.body.get_rid()==rid and p._reachable(r),str([r.body.global_position,r.body.linear_velocity]))
 await screenshot("02-physical-donut")
 tap(KEY_I);await frames(2);assert(not ui.hud.bag_open)
 var screen:=aim("DONUT")
 w.girl.rotation.y=atan2(r.body.global_position.x-w.player.global_position.x,r.body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*1.2))
 assert(ui.editor.visible and ui.editor.id=="DONUT")
 assert(ui.editor.controls.has("HEAL_ENABLED") and ui.editor.controls.has("portions"))
 await toggle_field("HEAL_ENABLED")
 ui.editor.controls["HEAL_AMOUNT"].value=20
 ui.editor.controls["portions"].value=2
 await screenshot("03-donut-real-effect-editor")
 await save()
 assert(not ui.editor.visible and r.portions==2 and r.effects==[{"id":"HEAL","value":20}],str([r.portions,r.effects,ui.editor.pending]))
 assert(r.body.get_rid()==rid and r.model==model)
 # E points to actual grounded body; it stows the same physical identity.
 motion(aim("DONUT"));tap(KEY_F);await frames(2)
 assert(r.slot>=0 and p.slots[r.slot]=="DONUT" and r.body.freeze and r.body.get_rid()==rid)
 assert(not p.pickup_flight.is_empty() and r.model==model)
 await frames(ceili(hz*.30));assert(p.pickup_flight.is_empty() and not r.body.visible)
 tap(KEY_I);await frames(2);assert(ui.hud.bag_open)
 click(ui.hud.slot_visual_rect(r.slot).get_center());await frames(2);assert(p.active_id()=="DONUT")
 g.health=35.
 tap(KEY_E);await frames(3)
 assert(p.busy() and g.health==35. and r.portions==2 and model.get_parent()==w.girl.rig)
 await frames(ceili(hz*.075));await screenshot("04-real-donut-eating")
 await frames(ceili(hz*.43))
 assert(g.health==55. and r.portions==1 and r.body.get_rid()==rid and model.get_parent()==r.body and not p.busy(),str([g.health,r.portions,p.eating]))
 # Explicit click requires captured ID and matching release; cancel on outside.
 motion(ui.hud.slot_visual_rect(r.slot).get_center());await frames(2)
 assert(ui._consume_offer.get("id","")=="DONUT")
 var dose:Vector2=ui._consume_offer.rect.get_center()
 motion(dose);button(dose,true);motion(Vector2(15,15),true);button(Vector2(15,15),false);await frames(3)
 assert(g.health==55. and r.portions==1 and not p.busy())
 motion(ui.hud.slot_visual_rect(r.slot).get_center());await frames(2)
 click(ui._consume_offer.rect.get_center());await frames(ceili(hz*.58))
 assert(g.health==75. and not p.owns("DONUT") and not p.slots.has("DONUT") and not p.selected() and is_instance_valid(model) and p.retired.has("DONUT") and model.get_parent()==r.body and not model.visible and r.body.freeze and r.body.collision_layer==0 and r.body.get_rid()==rid,str([g.health,p.slots,p.eating]))
 # Canonical plain donut never earns invented effects or food statistics.
 assert(not p.create_consumable("INVALID_FOOD","food",[{"id":"FLY","value":10}],p.first_free_slot()))
 assert(p.create_consumable("PLAIN_DONUT","food",[],p.first_free_slot()))
 var plain:Dictionary=p.records["PLAIN_DONUT"]
 click(ui.hud.slot_visual_rect(plain.slot).get_center());await frames(2);tap(KEY_E);await frames(ceili(hz*.60))
 assert(g.health==75. and not p.owns("PLAIN_DONUT"))
 await screenshot("05-consumed-stats")
 print("PASS actual F5 pocket drag/reorder/invalid cancel, real floor and E pickup same RID, original donut neutral, explicit edited HEAL and 2 portions, hand bite timing, captured consume and no tool conflict, last dose removes live identity and hides native history tombstone ",hz)
 quit()
