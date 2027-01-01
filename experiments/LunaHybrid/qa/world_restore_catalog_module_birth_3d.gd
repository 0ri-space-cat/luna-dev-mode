extends "res://qa/world_restore_modules_3d.gd"
const CatalogHistory=preload("res://mechanics/temporal_catalog_3d.gd")
func _select(id:String):
 if g.active_tool==id:return
 var h:Control=g.hud.hud
 tap(KEY_TAB);await frames(2);assert(h.wheel_open)
 click(h.screen(h.wheel_center()));await frames(2);assert(h.catalog_open)
 var index:int=h.catalog_tools().find(id);assert(index>=0)
 var size:Vector2=root.get_visible_rect().size
 var at:Vector2=size*.5+(h.catalog_tile(index).get_center()-h.DESIGN*.5)*h.vitals_scale(size)
 click(at);await frames(3);assert(g.active_tool==id and not h.catalog_open)
func _reveal_print(b:RigidBody3D):
 # The native summon is free to land behind Luna in projection. Move
 # Luna with ordinary game input so the actual new model is unobscured,
 # rather than changing the model, camera, or physical creature.
 var start:=InputEventKey.new();start.keycode=KEY_A;start.physical_keycode=KEY_A;start.pressed=true;Input.parse_input_event(start);Input.flush_buffered_events()
 for i in hz*2:
  var a:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.65)
  var c:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*.33*b.size_current)
  if absf(a.x-c.x)>115.:break
  await frames(1)
 var stop:=InputEventKey.new();stop.keycode=KEY_A;stop.physical_keycode=KEY_A;stop.pressed=false;Input.parse_input_event(stop);Input.flush_buffered_events();await frames(5)
 var a:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.65);var c:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*.33*b.size_current)
 assert(absf(a.x-c.x)>90. and root.get_visible_rect().has_point(c),str([a,c]))
func _print_module(name:String)->RigidBody3D:
 await _select("catalog");tap(KEY_ENTER);await frames(3)
 var c:Control=g.catalog.panel;assert(c.visible and paused);await frames(9)
 for i in 4:
  if c._selected.get("id","")=="fox":break
  c._step(1)
 assert(c._selected.id=="fox")
 click(c._open_card.get_global_rect().get_center());await process_frame
 assert(c._configuring and c._abilities.get_child_count()==1)
 c._speed_slider.value=0.;c._size_slider.value=1.15;c._palette.value=4
 click(c._abilities.get_child(0).get_global_rect().get_center());await process_frame
 assert(c._tokens==[TOKEN]);await shot(name)
 click(c._summon.get_global_rect().get_center());await process_frame
 assert(not c.visible and not paused and not g.catalog.pending.is_empty());await frames(ceili(.85*hz))
 var b:RigidBody3D=g.foxes.get(g.catalog.last_id)
 assert(is_instance_valid(b) and b.species=="fox" and b.get_meta(&"catalog_printed",false) and bank.instances(b).has(TOKEN) and bank.stock().is_empty() and bank._count(TOKEN)==1 and b.has_meta(&"module_catalog_birth"))
 b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz);await _reveal_print(b);return b
func _near_body(b:RigidBody3D):
 for dir:Vector3 in [Vector3.BACK,Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD]:
  var at:Vector3=g.floor_point(b.global_position+dir*.85)
  if not at.is_finite() or w.stage.in_water(at) or not w.stage.is_walkable(at):continue
  w.player.position=at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/3)
  var point:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*.33*b.size_current)
  if g._near(b) and g.target_fox(point)==b:return
 assert(false,"could not approach actual module carrier")
func _store(b:RigidBody3D):
 await _near_body(b);await _select("tamagotchi")
 click(w.camera.unproject_position(b.global_position+Vector3.UP*.33*b.size_current));await frames(ceili(hz*.65))
 assert(g.capsule==b and b.stored and b.freeze and not b.visible)
func _release():
 assert(is_instance_valid(g.capsule));var b:RigidBody3D=g.capsule
 for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
  var at:Vector3=g.floor_point(w.player.global_position+dir*.85)
  if not at.is_finite() or w.stage.in_water(at) or not b.can_place(at,b.size_current):continue
  click(w.camera.unproject_position(at));await frames(ceili(hz*.65))
  if not is_instance_valid(g.capsule):break
 assert(not is_instance_valid(g.capsule) and not b.stored and b.visible)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CATALOG_MODULE_HISTORY_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell:
  host=Session.instantiate();host.preferences_path="user://luna_qa_catalog_module_history_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w
 g=w.gameplay;bank=g.module_bank;panel=g.scanner.panel
 var donor:RigidBody3D;var ordinary:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="axolotl":donor=b
  elif b.species=="fox":ordinary=b
 await frames(hz);await _select("tamagotchi");await frames(3);await select_scanner();await frames(hz)
 var native_d:=_native(donor);var native_o:=_native(ordinary);var h:Node=g.world_history
 donor.damage(22);var authored:=await _checkpoint();var original:Dictionary=authored.state.core
 assert(original.temporal_modules[1]==donor.entity_id and original.module_phases.has(donor.entity_id))
 await open_body(donor);await shot("01-real-authored-donor");await close_panel()
 await _extract(donor,"02-actual-donor-to-bank")
 var before:=await _checkpoint();var before_serial:int=g.serial
 assert(before.state.core.temporal_modules[1]=="BANK")
 var first:=await _print_module("03-real-catalog-selected-module");var id:String=first.entity_id;var first_native:=_native(first);var first_mark:=CatalogHistory.mark(g,first);var birth:Variant=first.get_meta(&"module_catalog_birth").duplicate(true);var print_serial:int=g.serial
 assert(print_serial>before_serial and birth[1]==bank.history_receipt and birth[2]==first_mark)
 await shot("04-real-module-bearing-print")
 first.damage(30);var after:=await _checkpoint();var saved:Dictionary=after.state.core
 assert(saved.temporal_modules[1]==id and saved.module_phases.has(id) and saved.module_phases[id]>0. and saved.module_phases[id]<2.)
 await frames(ceili((2.-float(saved.module_phases[id]))*hz)+4);assert(first.hp>int(saved.fauna[id].hp))
 await shot("05-actual-printed-fox-heals")
 await _quiet();assert(h.restore_checkpoint(after),h.last_restore_rejection)
 assert(_native(first)==first_native and CatalogHistory.mark(g,first)==first_mark and first.hp==int(saved.fauna[id].hp) and absf(float(bank.phases[id])-float(saved.module_phases[id]))<.00001 and bank._count(TOKEN)==1)
 await frames(2);await shot("06-same-native-holder-fraction-restored")
 before.branch=h.branch;authored.branch=h.branch
 await _store(first);await _quiet()
 var stored_refused:bool=not h.restore_checkpoint(before)
 assert(stored_refused and h.last_restore_rejection=="catalog_history_identity" and g.capsule==first and _native(first)==first_native and bank.instances(first).has(TOKEN),h.last_restore_rejection)
 await shot("07-real-stored-carrier-refusal")
 await _release();await _quiet()
 assert(not h.restore_core.restore(before.state.core,false,true) and h.last_restore_rejection=="catalog_history_identity")
 # A factory mark, arbitrary changed revision, missing native selected
 # token receipt, or forged historical witness cannot authorize a discard.
 first.remove_meta(&"module_catalog_birth")
 assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="unsupported_module_or_mode_change" and g.foxes[id]==first and bank.instances(first).has(TOKEN))
 var wrong:Array=birth.duplicate(true);wrong[1][2]=["wrong-native"]
 first.set_meta(&"module_catalog_birth",wrong)
 assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="unsupported_module_or_mode_change")
 first.set_meta(&"module_catalog_birth",birth)
 for row:Dictionary in h._records:
  if row.stamp!=before.stamp:continue
  var mark:Variant=row.witnesses["MODULE_CUSTODY"];row.witnesses["MODULE_CUSTODY"]=["forged"]
  assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="module_witness");row.witnesses["MODULE_CUSTODY"]=mark;break
 var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds;var phase:Dictionary=bank.phases.duplicate(true);var hp:int=first.hp;var receipt:Array=bank.history_receipt.duplicate(true)
 var normal:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.00001 and bank.phases==phase and first.hp==hp and bank.history_receipt==receipt and bank.instances(first).has(TOKEN) and bank._count(TOKEN)==1 and _native(first)==first_native and first.visible and not first.freeze and g.foxes[id]==first)
 h.restore_core=normal;await frames(3);await _quiet()
 assert(h.restore_checkpoint(before),h.last_restore_rejection)
 # Before the queued native body is freed, its real record is already
 # cleared. The bank holds the single conserved token, not a second copy.
 assert(not g.foxes.has(id) and first.is_queued_for_deletion() and first.record.get_component("ABILITY_SET").get("instances",{}).is_empty() and bank.stock().has(TOKEN) and bank._count(TOKEN)==1 and bank.phases.is_empty() and g.serial==before_serial)
 await frames(3);assert(not is_instance_valid(first));await open_body(donor);await shot("08-restored-bank-and-discarded-birth");await close_panel()
 var repeat:=await _print_module("09-actual-repeat-selected-module");assert(repeat.entity_id==id and _native(repeat)!=first_native and CatalogHistory.mark(g,repeat)!=first_mark and g.serial==print_serial and bank._count(TOKEN)==1)
 await shot("10-fresh-native-repeat-print")
 # Real later extraction from that genuine born body must also allow
 # its discard. The one token now belongs to another existing body.
 await _near_body(repeat);await _extract(repeat,"11-real-extraction-from-repeated-print")
 await _near_body(ordinary);await _embed(ordinary,"12-real-installation-on-existing-fox")
 assert(bank.instances(ordinary).has(TOKEN) and bank.instances(repeat).is_empty() and bank._count(TOKEN)==1)
 authored.branch=h.branch;await _quiet()
 assert(h.restore_checkpoint(authored),h.last_restore_rejection)
 assert(not g.foxes.has(id) and repeat.is_queued_for_deletion() and repeat.record.get_component("ABILITY_SET").get("instances",{}).is_empty() and bank.instances(donor).has(TOKEN) and bank.instances(ordinary).is_empty() and bank.stock().is_empty() and bank._count(TOKEN)==1 and _native(donor)==native_d and _native(ordinary)==native_o and donor.hp==int(original.fauna[donor.entity_id].hp) and absf(float(bank.phases[donor.entity_id])-float(original.module_phases[donor.entity_id]))<.00001)
 await frames(3);assert(not is_instance_valid(repeat));await open_body(donor);await shot("13-restored-original-donor-and-phase");await close_panel()
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable actual module-bearing Catalog birth, conserved native token and phase, genuine Scanner transfer, stored and forged refusal, atomic rollback, discarded birth and fresh real repeat ",hz," shell=",shell);quit()
