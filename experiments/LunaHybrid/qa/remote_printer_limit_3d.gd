extends "res://qa/remote_printer_3d.gd"
## Genuine printed objects are spent every time. The 18th one can be
## consumed, but the 19th print cannot be created or reuse its identity.
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);shell=false
 await _fresh();a=g.alchemy;printer=g.remote_printer
 var j:=0
 for b:RigidBody3D in g.foxes.values():await move_fox(b,Stage.ground_point(Vector2(400.+j*62.,565.)));j+=1
 await _ground(Stage.ground_point(Vector2(640.,455.)))
 var food:Dictionary=p.records.DONUT
 tap(KEY_I);await frames(2);await drag(ui.hud.slot_visual_rect(food.slot).get_center(),safe_drop(food));await frames(hz)
 if ui.hud.bag_open:tap(KEY_I);await frames(3)
 for i in hz:
  if printer.seen:break
  await frames(1)
 assert(printer.seen and printer.prints.is_empty())
 # Keep original observed donor on its real ground and use a separate
 # authored clear meadow patch for the repeated accepted print/use route.
 await _ground(Stage.ground_point(Vector2(810.,455.)))
 var physical_ids:Dictionary={}
 for i in RemoteState.MAX_CREATED:
  var row:=await _print("DONUT","")
  var id:String=row.id;var rid:RID=row.body.get_rid()
  assert(id==RemoteState.id_for("DONUT",i+1) and not physical_ids.has(rid));physical_ids[rid]=true
  motion(aim(id));tap(KEY_F);await frames(ceili(hz*.65));assert(row.slot>=0,str([i,row.body.global_position,w.player.global_position,p._reachable(row)]))
  await _use(id);assert(not p.owns(id) and p.consumed==i+1 and printer.prints.size()==i+1)
 await _open_remote(["DONUT"]);await _choose("DONUT")
 var screen:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.RIGHT*.9)
 click(screen);await frames(hz)
 assert(printer.placing() and printer.pending.is_empty() and printer.prints.size()==RemoteState.MAX_CREATED and not p.owns("REMOTE_DONUT_19"))
 tap(KEY_ESCAPE);await frames(3);assert(not printer.busy() and p.consumed==RemoteState.MAX_CREATED)
 print("PASS real 18 Remote prints and finite E use; 19th rejected after consumption ",hz)
 quit()
