extends "res://qa/world_restore_brew_3d.gd"
## Real F6 Enter -> original menu -> choose -> cursor ghost -> LMB -> print.
## A 3D native consumable is born exactly at paint impact, never a fauna.
const RemoteState=preload("res://mechanics/remote_printer_state_3d.gd")
var printer:Node
var printed_witness:Dictionary={}
func _open_remote(expected:Array):
 await _quiet()
 tap(KEY_4);await frames(3);assert(g.active_tool=="remote" and g.tool_is_carried("remote"))
 tap(KEY_ENTER);await frames(3)
 assert(ui.remote.visible and printer.mode=="menu",str([g.active_tool,ui.remote.visible,printer.mode]))
 var ids:Array=ui.remote._entries.map(func(row):return row.id)
 assert(ids==expected,str([ids,expected]))
func _choose(kind:String):
 assert(ui.remote._item_buttons.has(kind))
 click(ui.remote._item_buttons[kind].get_global_rect().get_center());await frames(2)
 assert(ui.remote._chosen==kind and not ui.remote.submit.disabled)
 click(ui.remote.submit.get_global_rect().get_center());await frames(3)
 assert(printer.placing() and not ui.remote.visible,str([printer.mode,ui.remote.visible]))
func _legal()->Vector2:
 var base:Vector3=w.player.global_position
 var floor_count:=0;var sample_floor:=Vector3.INF
 for radius:float in [.85,1.05,1.25,1.40]:
  for i in 24:
   var theta:=TAU*float(i)/24.;var point:Vector3=base+Vector3(cos(theta)*radius,0.,sin(theta)*radius)
   point.y=w.stage.height_at(Vector2(point.x,point.z),-4.)
   var screen:Vector2=w.camera.unproject_position(point)
   var floor_at:Vector3=printer._floor_at(screen)
   if floor_at.is_finite():floor_count+=1;sample_floor=floor_at
   if printer._anchor(floor_at).is_finite():return screen
 assert(false,"no actual grounded print footprint "+str([floor_count,sample_floor,base,printer.preview_shape.size if printer.preview_shape!=null else Vector3.ZERO,printer.prints.size()]))
 return Vector2.INF
func _print(kind:String,prefix:String)->Dictionary:
 var ids:Array=["DONUT"]
 if a.recipe_brewed("ALC-R12"):ids.append("ALC-R12")
 await _open_remote(ids);if not prefix.is_empty():await screenshot(prefix+"-menu")
 await _choose(kind)
 var serial:int=printer.prints.size()+1;var id:String=RemoteState.id_for(kind,serial);var count:int=p.records.size();var fauna:int=g.foxes.size()
 var invalid:=Vector2(70.,75.);click(invalid);await frames(3)
 assert(printer.placing() and not p.owns(id) and p.records.size()==count and printer.prints.size()==serial-1)
 var screen:=_legal();motion(screen);await frames(3)
 assert(printer.point.is_finite() and printer.ghost.visible)
 var at:Vector3=printer.point
 if not prefix.is_empty():await screenshot(prefix+"-ghost")
 click(screen);await frames(ceili(hz*.65))
 assert(not printer.placing() and printer.busy() and not p.owns(id) and p.records.size()==count)
 if not prefix.is_empty():await screenshot(prefix+"-rain")
 await frames(ceili(hz*1.35))
 assert(not printer.busy() and printer.prints.size()==serial and p.owns(id) and p.records.size()==count+1 and g.foxes.size()==fauna,str([printer.snapshot(),p.records.keys(),printer.mode,printer.pending]))
 var row:Dictionary=p.records[id]
 assert(row.remote_print==kind and RemoteState.row_valid(kind,row) and row.kind==("food" if kind=="DONUT" else "drink") and row.portions==1 and row.slot<0 and row.model.get_parent()==row.body and row.body.collision_layer==4 and not row.body.freeze)
 assert(Vector2(row.body.global_position.x,row.body.global_position.z).distance_to(Vector2(at.x,at.z))<.13)
 if not prefix.is_empty():await screenshot(prefix+"-native-item")
 return row
func _printer_witness():
 var sg:Node=builder.staging_game;var rows:Dictionary={}
 for id:String in sg.pockets.records:
  var r:Dictionary=sg.pockets.records[id]
  if not str(r.get("remote_print","")).is_empty():rows[id]={"kind":r.remote_print,"rid":r.body.get_rid(),"native":r.model.get_parent()==r.body,"effects":r.effects.duplicate(true)}
 printed_witness={"remote":sg.remote_printer.snapshot(),"rows":rows,"isolated":builder.staging_world.get_world_3d()!=w.get_world_3d()}
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_REMOTE_PRINT_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();a=g.alchemy;printer=g.remote_printer;var h:Node=g.world_history
 var j:=0
 for b:RigidBody3D in g.foxes.values():await move_fox(b,Stage.ground_point(Vector2(400.+j*62.,565.)));j+=1
 await _ground(Stage.ground_point(Vector2(640.,455.)))
 assert(not printer.seen and printer.prints.is_empty() and not a.recipe_brewed("ALC-R12"))
 await _open_remote([]);assert(ui.remote.submit.disabled);await screenshot("01-locked-original-menu")
 tap(KEY_ESCAPE);await frames(3);assert(not printer.busy())
 var source:Dictionary=p.records.DONUT;var source_rid:RID=source.body.get_rid()
 tap(KEY_I);await frames(2);await drag(ui.hud.slot_visual_rect(source.slot).get_center(),safe_drop(source));await frames(hz)
 if ui.hud.bag_open:tap(KEY_I);await frames(3)
 assert(source.slot<0 and source.body.get_rid()==source_rid)
 for i in hz:
  if printer.seen:break
  await frames(1)
 assert(printer.seen and printer.prints.is_empty())
 # Exact menu contents: observed donut, real alchemy knowledge not yet.
 await _open_remote(["DONUT"]);await _choose("DONUT");motion(_legal())
 tap(KEY_ESCAPE);await frames(3);assert(not printer.busy() and printer.prints.is_empty() and not paused,str([printer.mode,printer.pending,paused,ui.pause_menu.visible]))
 print("REMOTE observed and actual Escape cancelled")
 var before:=await _checkpoint()
 var food:=await _print("DONUT","02-donut")
 print("REMOTE native donut committed")
 var food_rid:RID=food.body.get_rid();assert(food_rid!=source_rid and source.body.get_rid()==source_rid and a.serial==0)
 # Actual original Eterna brew makes healing formula independently known.
 var brew:=await _brew("Eterna","03-real-Eterna")
 assert(brew.id=="BREWED_VIAL_1" and a.recipe_brewed("ALC-R12"))
 print("REMOTE actual Eterna brewed")
 # The first print and donor still occupy their real ground. Move Luna
 # to a different authored clear meadow patch before the second print.
 await _quiet();await _ground(Stage.ground_point(Vector2(810.,455.)))
 var before_vial:=await _checkpoint()
 var vial:=await _print("ALC-R12","04-healing")
 print("REMOTE native healing vial committed")
 var vial_rid:RID=vial.body.get_rid()
 assert(vial_rid!=brew.body.get_rid() and a.serial==1 and printer.prints==["DONUT","ALC-R12"])
 await _quiet();await frames(hz);await screenshot("05-both-physical-prints")
 # Disk profile: fresh independent bodies, same logical print ledger and
 # original physical kind; no new brew journal entries or fauna.
 path="user://luna_hybrid_profile_qa_remote_print_%s_%s.json"%[hz,shell];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_printer_witness)
 await _wait_quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 print("REMOTE independent staging saved")
 var saved:Dictionary=store.read(Profile.valid_payload,path)
 assert(printed_witness.isolated and printed_witness.remote==printer.snapshot() and printed_witness.rows.size()==2)
 assert(printed_witness.rows[food.id].rid!=food_rid and printed_witness.rows[vial.id].rid!=vial_rid and printed_witness.rows[food.id].native and printed_witness.rows[vial.id].native)
 assert(saved.core.extensions.remote_printer.prints==["DONUT","ALC-R12"] and saved.core.extensions.alchemy.serial==1)
 # Raw state cannot delete native later births; genuine immutable history
 # can undo print, without changing unrelated brew/source/native identity.
 assert(not h.restore_core.restore(before_vial.state.core,false,true),h.restore_core.last_rejection)
 assert(p.owns(vial.id) and vial.body.get_rid()==vial_rid)
 assert(h.restore_checkpoint(before_vial),h.last_restore_rejection)
 assert(not p.owns(vial.id) and printer.prints==["DONUT"] and p.owns(food.id) and food.body.get_rid()==food_rid and a.serial==1)
 await frames(3);assert(not is_instance_valid(vial.body));await _quiet()
 before.branch=h.branch;assert(h.restore_checkpoint(before),h.last_restore_rejection)
 assert(not p.owns(food.id) and not p.owns(brew.id) and a.serial==0 and printer.seen and printer.prints.is_empty() and source.body.get_rid()==source_rid)
 await frames(3);assert(not is_instance_valid(food.body))
 var repeat:=await _print("DONUT","06-real-repeat-after-rewind")
 assert(repeat.id=="REMOTE_DONUT_1" and repeat.body.get_rid()!=food_rid)
 _cleanup()
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS original Remote Enter/real observation and recipe gates, explicit invalid and legal placement, exact physical print identity, no fauna, portable staging, immutable print rewind and repeat ",hz," shell=",shell)
 quit()
