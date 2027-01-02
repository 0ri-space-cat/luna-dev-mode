extends "res://qa/world_restore_brew_3d.gd"
const LakeItems=preload("res://mechanics/lake_item_receipts_3d.gd")
func _wet_target(row:Dictionary)->Vector2:
 for x:float in [450.,510.,570.,630.,690.,750.,810.]:
  var dry:=Lake.ground_point(Vector2(x,Lake.shore_y(x)+55.))
  await _ground(dry)
  for offset:float in [28.,36.,45.,55.,62.]:
   var wet:=Lake.ground_point(Vector2(x,Lake.shore_y(x)-offset))
   wet.y=w.stage.height_at(Vector2(wet.x,wet.z),0.)
   var screen:Vector2=w.camera.unproject_position(wet)
   var point:Vector3=w.lake.item_birth.contact(screen,row)
   if point.is_finite() and w.lake.item_birth.free_shore(row,point).is_finite():return screen
 assert(false,"no actual reachable deep Lake contact")
 return Vector2.INF
func _dip(row:Dictionary)->Vector2:
 var screen:=await _wet_target(row)
 if not ui.hud.bag_open:tap(KEY_I);await frames(2)
 assert(row.slot>=0)
 await drag(ui.hud.slot_visual_rect(row.slot).get_center(),screen)
 await frames(hz)
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 return screen
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_LAKE_ITEMS_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();a=g.alchemy
 await _travel();assert(w.lake.inside)
 var b:Dictionary=p.records.DONUT;var vial:Dictionary=p.records.HEALTH_POTION
 var original:=PocketHistory.identity(p,b);var vial_native:=PocketHistory.identity(p,vial)
 await _wet_target(b)
 var before:=await _checkpoint();var h:Node=g.world_history
 await _dip(b)
 assert(b.slot<0 and b.body.visible and not b.body.freeze and PocketHistory.identity(p,b)==original)
 assert(p.owns("DONUT_LAKE_COPY_1"),str([w.lake.item_birth.ledger,p.records.keys(),b.body.global_position]))
 var copy:Dictionary=p.records.DONUT_LAKE_COPY_1
 var native:=PocketHistory.identity(p,copy)
 assert(native!=original and copy.kind=="food" and copy.effects==b.effects and copy.portions==b.portions and copy.body.get_parent()==p and copy.model.get_parent()==copy.body and copy.slot<0 and not w.lake.cave.in_water(copy.body.global_position))
 await screenshot("01-donut-native-birth")
 var after:=await _checkpoint()
 assert(w.lake.global_cooldown>0. and float(w.lake.cooldowns.get(b.id,0.))>0.)
 var wet:=await _wet_target(vial)
 # The global wait is half the source wait; while still cooling, dipping
 # returns the original safely but does not permit a second birth.
 if w.lake.global_cooldown>0.:
  if not ui.hud.bag_open:tap(KEY_I);await frames(2)
  await drag(ui.hud.slot_visual_rect(vial.slot).get_center(),wet);await frames(3)
  if ui.hud.bag_open:tap(KEY_I);await frames(2)
  assert(vial.slot<0 and PocketHistory.identity(p,vial)==vial_native and not p.owns("VIAL_LAKE_COPY_2"))
 await frames(hz*5)
 assert(h.restore_checkpoint(after),h.last_restore_rejection)
 assert(p.owns(copy.id) and PocketHistory.identity(p,copy)==native and vial.slot>=0 and PocketHistory.identity(p,vial)==vial_native)
 await frames(hz*6)
 await _dip(vial)
 assert(p.owns("VIAL_LAKE_COPY_2"),str([w.lake.item_birth.ledger,p.records.keys()]))
 var vcopy:Dictionary=p.records.VIAL_LAKE_COPY_2
 assert(vcopy.kind=="drink" and vcopy.effects==vial.effects and vcopy.portions==vial.portions and PocketHistory.identity(p,vcopy)!=vial_native)
 await screenshot("02-vial-native-birth")
 await _quiet()
 var payload:Dictionary=h.restore_core.capture(true)
 assert(not payload.is_empty() and payload.extensions.lake_items==w.lake.item_birth.snapshot())
 var staged:=preload("res://shell/profile_pockets_3d.gd").plan(g,payload)
 assert(not staged.is_empty() and staged.rows.has(copy.id) and staged.rows.has(vcopy.id))
 assert(not h.restore_core.restore(before.state.core,false,true),"raw dictionary cannot cross birth")
 assert(h.restore_checkpoint(before),h.last_restore_rejection)
 assert(w.lake.item_birth.snapshot().is_empty() and p.owns(b.id) and p.owns(vial.id) and PocketHistory.identity(p,b)==original and PocketHistory.identity(p,vial)==vial_native and not p.owns(copy.id) and not p.owns(vcopy.id))
 await frames(3);assert(not is_instance_valid(copy.body) and not is_instance_valid(vcopy.body))
 await screenshot("03-native-rewind")
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS real lake consumables dip, exact physical source custody, independent bodies, global interval, portable plan and immutable native rewind ",hz," shell=",shell)
 quit()
