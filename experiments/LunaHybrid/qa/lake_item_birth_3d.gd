extends "res://qa/world_restore_brew_3d.gd"
const LakeItems=preload("res://mechanics/lake_item_receipts_3d.gd")
func _wet_target(row:Dictionary)->Vector2:
 for x:float in [450.,510.,570.,630.,690.,750.,810.]:
  var dry:=Lake.ground_point(Vector2(x,Lake.shore_y(x)+20.))
  if w.player.global_position.distance_to(dry)>.06:await _ground(dry)
  for offset:float in [25.,28.,32.,36.,42.]:
   var wet:=Lake.ground_point(Vector2(x,Lake.shore_y(x)-offset))
   wet.y=.02
   var screen:Vector2=w.camera.unproject_position(wet)
   var point:Vector3=w.lake.item_birth.contact(screen,row)
   if point.is_finite() and w.lake.item_birth.free_shore(row,point).is_finite():return screen
 assert(false,"no actual reachable deep Lake contact")
 return Vector2.INF
func _dip(row:Dictionary,shot:="",settle:=true)->Vector2:
 if not ui.hud.bag_open:tap(KEY_I);await frames(2)
 var screen:=await _wet_target(row)
 assert(row.slot>=0 and w.lake.item_birth.contact(screen,row).is_finite(),str([row.slot,ui.hud.hit(screen),screen]))
 await drag(ui.hud.slot_visual_rect(row.slot).get_center(),screen)
 await frames(ceili(hz*.20))
 if not shot.is_empty():await screenshot(shot)
 if settle:await frames(ceili(hz*.8))
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 return screen
func _edit_donor():
 var j:=0
 for animal:RigidBody3D in g.foxes.values():await move_fox(animal,Stage.ground_point(Vector2(400.+j*62.,565.)));j+=1
 await _ground(Stage.ground_point(Vector2(640.,455.)))
 var food:Dictionary=p.records.DONUT
 g.select_tool("wand");await frames(3)
 tap(KEY_I);await frames(2);await drag(ui.hud.slot_visual_rect(food.slot).get_center(),safe_drop(food));await frames(hz)
 tap(KEY_I);await frames(2)
 w.girl.rotation.y=atan2(food.body.global_position.x-w.player.global_position.x,food.body.global_position.z-w.player.global_position.z)
 tap(KEY_E);await frames(ceili(hz*1.25))
 assert(ui.editor.visible and ui.editor.id=="DONUT")
 await toggle_field("HEAL_ENABLED");ui.editor.controls.HEAL_AMOUNT.value=20;ui.editor.controls.portions.value=3;ui.editor.controls.size.value=.8;await save()
 await frames(hz*2)
 assert(food.portions==3 and food.effects==[{"id":"HEAL","value":20}] and is_equal_approx(float(food.size),.8) and not p.size_busy(food))
 motion(aim("DONUT"));tap(KEY_F);await frames(ceili(hz*.65));assert(food.slot>=0)
 await _quiet()
var stage_native:Dictionary={}
func _lake_witness():
 var sw:Node=builder.staging_world
 stage_native={}
 for id:String in sw.gameplay.pockets.records:
  var r:Dictionary=sw.gameplay.pockets.records[id]
  if str(r.get("lake_birth",""))==id:stage_native[id]={"native":PocketHistory.identity(sw.gameplay.pockets,r),"slot":r.slot,"kind":r.kind,"effects":r.effects.duplicate(true),"portions":r.portions,"visible":r.body.visible}
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_LAKE_ITEMS_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();a=g.alchemy
 var modified:=OS.get_environment("LUNA_LAKE_MODIFIED")=="1"
 if modified:await _edit_donor()
 await _travel();assert(w.lake.inside)
 # The gate intentionally chooses LOCKED framing; original camera input
 # unlocks it before requesting a genuine historical checkpoint.
 await _ground(Lake.ground_point(Vector2(450.,Lake.shore_y(450.)+20.)))
 g.select_tool("camera");await frames(3)
 if g.camera_runtime.mode==g.camera_runtime.LOCKED:tap(KEY_E);await frames(3)
 assert(w.lake.inside and w.stage==w.lake.cave and g.camera_runtime.mode==g.camera_runtime.FOLLOW)
 g.select_tool("wand");await frames(3)
 var b:Dictionary=p.records.DONUT;var vial:Dictionary=p.records.HEALTH_POTION
 var original:=PocketHistory.identity(p,b);var vial_native:=PocketHistory.identity(p,vial)
 await _wet_target(b)
 var before:=await _checkpoint();var h:Node=g.world_history
 await _dip(b,"01-materializing-pale-overlay",false)
 assert(b.slot<0 and b.body.visible and not b.body.freeze and PocketHistory.identity(p,b)==original,str([b.slot,b.body.visible,b.body.freeze,w.lake.item_birth.ledger,w.player.global_position]))
 assert(p.owns("DONUT_LAKE_COPY_1"),str([w.lake.item_birth.ledger,p.records.keys(),b.body.global_position]))
 var copy:Dictionary=p.records.DONUT_LAKE_COPY_1
 var native:=PocketHistory.identity(p,copy)
 assert(native!=original and copy.kind=="food" and copy.effects==b.effects and copy.portions==b.portions and is_equal_approx(float(copy.size),float(b.size)) and copy.collider.shape.size.distance_to(b.collider.shape.size)<.0001 and copy.body.get_parent()==p and copy.model.get_parent()==copy.body and copy.slot<0 and not w.lake.cave.in_water(copy.body.global_position))
 await screenshot("01-donut-native-birth")
 var after:=await _checkpoint()
 assert(w.lake.global_cooldown>0. and float(w.lake.cooldowns.get(b.id,0.))>0.)
 if not ui.hud.bag_open:tap(KEY_I);await frames(2)
 var wet:=await _wet_target(vial)
 # The global wait is half the source wait; while still cooling, dipping
 # returns the original safely but does not permit a second birth.
 if not ui.hud.bag_open:tap(KEY_I);await frames(2)
 var start:Vector2=ui.hud.slot_visual_rect(vial.slot).get_center()
 motion(start);button(start,true);motion(wet,true);await frames(1)
 assert(not p.drag.is_empty() and w.lake.global_cooldown>.10,str([w.lake.global_cooldown,p.drag]))
 button(wet,false);await frames(3)
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 assert(vial.slot<0 and PocketHistory.identity(p,vial)==vial_native and not p.owns("VIAL_LAKE_COPY_2"),str([vial.slot,w.lake.item_birth.ledger,w.lake.global_cooldown,wet]))
 await frames(hz*5)
 assert(h.restore_checkpoint(after),h.last_restore_rejection)
 assert(p.owns(copy.id) and PocketHistory.identity(p,copy)==native and vial.slot>=0 and PocketHistory.identity(p,vial)==vial_native)
 await frames(hz*6)
 await _dip(vial,"02-materializing-vial")
 assert(p.owns("VIAL_LAKE_COPY_2"),str([w.lake.item_birth.ledger,p.records.keys()]))
 var vcopy:Dictionary=p.records.VIAL_LAKE_COPY_2
 assert(vcopy.kind=="drink" and vcopy.effects==vial.effects and vcopy.portions==vial.portions and PocketHistory.identity(p,vcopy)!=vial_native)
 await screenshot("02-vial-native-birth")
 if modified:
  var near:Vector3=copy.body.global_position+Vector3(0.,0.,.65);near.y=w.stage.height_at(Vector2(near.x,near.z),0.)
  await _ground(near);g.select_tool("wand");await frames(3);motion(aim(copy.id));tap(KEY_F);await frames(ceili(hz*.65))
  assert(copy.slot>=0,"actual copied food must be normally pickable")
  g.health=40.;await _use(copy.id)
  assert(copy.portions==2 and b.portions==3 and p.consumed==1 and g.health>=59.9 and PocketHistory.identity(p,copy)==native)
 await _quiet()
 var payload:Dictionary=h.restore_core.capture(true)
 assert(not payload.is_empty() and payload.extensions.lake_items==w.lake.item_birth.snapshot())
 var staged:=preload("res://shell/profile_pockets_3d.gd").plan(g,payload)
 assert(not staged.is_empty() and staged.rows.has(copy.id) and staged.rows.has(vcopy.id))
 var forged:Dictionary=payload.duplicate(true)
 forged.extensions.lake_items.copies[1].parent="DONUT"
 assert(preload("res://shell/profile_pockets_3d.gd").plan(g,forged).is_empty(),"a fabricated vial source must fail")
 path="user://luna_hybrid_profile_qa_lake_items_%s_%s.json"%["shell" if shell else "world",hz];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_lake_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,path)
 assert(not saved.is_empty() and stage_native.has(copy.id) and stage_native.has(vcopy.id))
 assert(stage_native[copy.id].native!=native and stage_native[vcopy.id].native!=PocketHistory.identity(p,vcopy) and stage_native[copy.id].kind=="food" and stage_native[vcopy.id].kind=="drink" and stage_native[copy.id].visible==(not modified) and stage_native[vcopy.id].visible)
 assert(stage_native[copy.id].effects==copy.effects and stage_native[copy.id].portions==copy.portions and stage_native[vcopy.id].effects==vcopy.effects)
 builder.queue_free();_cleanup();await frames(3);await _quiet()
 assert(not h.restore_core.restore(before.state.core,false,true),"raw dictionary cannot cross birth")
 before.branch=h.branch
 var old_core:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 var old_pockets:=PocketHistory._canon(PocketHistory.capture(p))
 assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(PocketHistory._canon(PocketHistory.capture(p))==old_pockets and PocketHistory.identity(p,copy)==native and PocketHistory.identity(p,b)==original)
 h.restore_core=old_core;await frames(3);await _quiet()
 before.branch=h.branch;assert(h.restore_checkpoint(before),h.last_restore_rejection)
 assert(w.lake.item_birth.snapshot().is_empty() and p.owns(b.id) and p.owns(vial.id) and PocketHistory.identity(p,b)==original and PocketHistory.identity(p,vial)==vial_native and not p.owns(copy.id) and not p.owns(vcopy.id) and p.consumed==0)
 await frames(3);assert(not is_instance_valid(copy.body) and not is_instance_valid(vcopy.body))
 await screenshot("03-native-rewind")
 # Real ordinary dry drop followed by native rigid-body momentum into the
 # lake. No direct copy call or fabricated wet flag is used in this test.
 await _wet_target(b)
 tap(KEY_I);await frames(2)
 var original_slot:int=b.slot
 await drag(ui.hud.slot_visual_rect(original_slot).get_center(),Vector2(5.,5.));await frames(5)
 assert(b.slot==original_slot and w.lake.item_birth.snapshot().is_empty())
 var dry_screen:=safe_drop(b)
 await drag(ui.hud.slot_visual_rect(original_slot).get_center(),dry_screen);await frames(hz)
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 assert(b.slot<0 and not p.owns("DONUT_LAKE_COPY_1"))
 var px:=Lake.source_point(b.body.global_position)
 var wet_point:=Lake.ground_point(Vector2(px.x,Lake.shore_y(px.x)-52.))
 var velocity:Vector3=wet_point-b.body.global_position;velocity.y=0.
 b.body.apply_central_impulse(velocity.normalized()*b.body.mass*5.5+Vector3.UP*.08)
 var touched:=false
 for i in hz*4:
  touched=touched or w.lake.cave.copy_water(b.body.global_position)
  if p.owns("DONUT_LAKE_COPY_1"):break
  await frames(1)
 assert(touched or w.lake.cave.copy_water(b.body.global_position))
 assert(p.owns("DONUT_LAKE_COPY_1") and PocketHistory.identity(p,b)==original and PocketHistory.identity(p,p.records.DONUT_LAKE_COPY_1)!=native)
 await screenshot("04-real-autonomous-wet-contact")
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS native Lake UI dip, same original body/RID/model, distinct copies, real cooldown denial, staged portable, forged parent refusal, failed rollback, immutable birth rewind, invalid drop, actual autonomous wet contact ",hz," shell=",shell," edited source+consumption=",modified)
 quit()
