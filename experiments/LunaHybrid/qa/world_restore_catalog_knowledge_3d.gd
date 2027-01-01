extends "res://qa/world_restore_structural_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const CatalogHistory=preload("res://mechanics/temporal_catalog_3d.gd")
var host:Node
var shell:=false
func key(k:Key,down:bool):
 var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;Input.parse_input_event(e);Input.flush_buffered_events()
func _ground(at:Vector3):
 w.player.position=at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2);assert(w.player.is_on_floor())
func _quiet():
 var h:Node=g.world_history
 for i in hz*4:
  var raw:Dictionary=h.restore_core.capture()
  if not raw.is_empty() and not h.restore_core._validate(raw).is_empty():return
  await frames(1)
 assert(false,"actual quiet catalog frame: "+h.restore_core.last_rejection)
func _checkpoint()->Dictionary:
 await _quiet();var h:Node=g.world_history;var prior:float=h.now
 for i in hz*4:
  await frames(1)
  var c:Dictionary=h.checkpoint(.1)
  if not c.is_empty() and c.stamp>=prior and c.state.core_restore_ready:return c
 assert(false,"no genuine subsequent record: "+h.restore_core.last_rejection);return {}
func _encounter(turtle:RigidBody3D):
 assert(not g.catalog.known.has("turtle"))
 # Real movement input makes a previously concealed native species
 # enter actual camera and ray reach. No dictionary discovery injection.
 key(KEY_D,true)
 for i in hz*6:
  if g.catalog.known.has("turtle"):break
  await frames(1)
 key(KEY_D,false);await frames(3)
 assert(g.catalog.known.has("turtle") and g.catalog.discovery_receipts.turtle[0]==turtle.entity_id and g.catalog.discovery_receipts.turtle[1]==str(turtle.get_instance_id()),str([g.catalog.known,w.player.position,turtle.position]))
func _print(shot_name:String)->RigidBody3D:
 await open_catalog();await choose("turtle")
 panel._size_slider.value=1.2;panel._speed_slider.value=0.;panel._palette.value=4
 await shot(shot_name);await print_selected()
 var b:RigidBody3D=g.foxes.get(g.catalog.last_id)
 assert(is_instance_valid(b) and b.species=="turtle" and b.get_meta(&"catalog_printed",false) and b.record.get_components().is_empty() and b.remote_hue>=0.)
 b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz);return b
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CATALOG_HISTORY_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell:
  host=Session.instantiate();host.preferences_path="user://luna_qa_catalog_knowledge_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w
 g=w.gameplay;panel=g.catalog.panel
 var turtle:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="turtle":turtle=b
 assert(is_instance_valid(turtle))
 # Before first physical tick, conceal the authored turtle using the
 # same native capture/release fixture as other QA. No known flags erased.
 turtle.capture();await frames(3)
 await _ground(Stage.ground_point(Vector2(350.,455.)))
 assert(turtle.release_at(Stage.ground_point(Vector2(900.,455.))));await frames(hz)
 assert(not g.catalog.known.has("turtle"),str(g.catalog.known))
 await select_tool("catalog");await frames(hz)
 var h:Node=g.world_history;var before:=await _checkpoint();var known_before:Dictionary=g.catalog.known.duplicate(true);var before_serial:int=g.serial
 assert(not before.state.core.extensions.catalog.has("turtle"))
 await shot("01-before-real-first-encounter")
 await _encounter(turtle);await shot("02-real-turtle-encounter")
 var after_discovery:=await _checkpoint();var receipt:Array=g.catalog.discovery_receipts.turtle.duplicate(true)
 var first:=await _print("03-actual-catalog-config");var id:String=first.entity_id;var ids:=CatalogHistory.mark(g,first);var print_serial:int=g.serial
 assert(not ids.is_empty() and ids[1].size()==4 and ids[1][0]==print_serial and print_serial>before_serial and g.catalog.last_id==id)
 var after_print:=await _checkpoint();await shot("04-real-printed-turtle")
 first.damage(17);assert(first.apply_changes({"size":.86}));await frames(hz*2);await _quiet()
 assert(first.hp==83 and CatalogHistory.mark(g,first)==ids)
 await shot("05-changed-native-print")
 assert(h.restore_checkpoint(after_print),h.last_restore_rejection)
 assert(first.hp==100 and absf(first.size_current-float(after_print.state.core.fauna[id].size))<.001 and CatalogHistory.mark(g,first)==ids and g.catalog.discovery_receipts.turtle==receipt)
 await frames(3);await shot("06-same-native-print-restored")
 before.branch=h.branch;after_discovery.branch=h.branch
 # Raw caller cannot edit discovery or remove actual native prints.
 assert(not h.restore_core.restore(before.state.core,false,true) and h.restore_core.last_rejection=="catalog_history_identity")
 var forged:Dictionary=h.restore_core.capture();forged.extensions.catalog.turtle=false;forged.temporal_catalog.known.turtle=false
 assert(not h.restore_core.restore(forged) and h.restore_core.last_rejection=="catalog_history_identity" and g.catalog.known.has("turtle"))
 # A marked factory body without the genuine process print receipt is
 # not a later authorized birth. Negative fixture only; no fake creation.
 var birth:Variant=first.get_meta(&"catalog_history_birth");first.remove_meta(&"catalog_history_birth")
 assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="catalog_history_identity" and g.foxes[id]==first)
 first.set_meta(&"catalog_history_birth",birth);assert(CatalogHistory.mark(g,first)==ids)
 for row:Dictionary in h._records:
  if row.stamp!=before.stamp:continue
  var mark:Variant=row.witnesses["CATALOG"];row.witnesses["CATALOG"]=["forged"]
  assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="catalog_witness");row.witnesses["CATALOG"]=mark;break
 await _quiet();var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds
 var fault:=FaultCore.new();fault.setup(h);var normal:RefCounted=h.restore_core;h.restore_core=fault
 assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001 and g.catalog.known.has("turtle") and g.catalog.discovery_receipts.turtle==receipt and CatalogHistory.mark(g,first)==ids and g.foxes[id]==first and first.visible and not first.freeze)
 h.restore_core=normal;await frames(3);await _quiet()
 assert(h.restore_checkpoint(after_discovery),h.last_restore_rejection)
 assert(g.catalog.known.has("turtle") and g.catalog.discovery_receipts.turtle==receipt and not g.foxes.has(id) and first.is_queued_for_deletion() and g.serial==before_serial)
 await frames(3);assert(not is_instance_valid(first));await shot("07-discovery-kept-print-gone")
 before.branch=h.branch;await _quiet();before.state.core.extensions.catalog["turtle"]=true
 assert(h.restore_checkpoint(before),h.last_restore_rejection)
 assert(g.catalog.known==known_before and not g.catalog.discovery_receipts.has("turtle") and g.foxes.has(turtle.entity_id) and g.serial==before_serial and g.catalog.last_id==before.state.core.catalog_last_id)
 await frames(3);assert(not g.catalog.known.has("turtle"));await shot("08-before-discovery-restored")
 await open_catalog();assert(not g.catalog.forms().any(func(f):return f.id=="turtle"));await shot("09-catalog-form-not-yet-known");tap(KEY_ESCAPE);await frames(3);assert(not paused)
 await _encounter(turtle);var repeat:=await _print("10-real-rediscovery-and-reprint")
 assert(repeat.entity_id==id and CatalogHistory.mark(g,repeat)!=ids and g.serial==print_serial)
 await shot("11-fresh-native-print-after-rediscovery")
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable Catalog actual discovery, UI print, same native identity, raw and witness refusal, rollback, restored knowledge and genuine reprint ",hz," shell=",shell);quit()
