extends "res://qa/direct_hack_3d.gd"
# Proof-only: genuine game input with capture of native viewport and exact OS cursor.
var reel_root:=""
var scene:=""
var frame_index:=0
var cursor_image:Image
var pointer:=Vector2(1100,500)
var d:Node
var fx:Node
var fox:RigidBody3D
var turtle:RigidBody3D
var section_rows:Array[String]=[]

func motion(point:Vector2,held:=false):
 pointer=point
 super.motion(point,held)
func button(point:Vector2,down:bool,which:=MOUSE_BUTTON_LEFT):
 pointer=point
 super.button(point,down,which)
func chapter(label:String):
 scene=label;frame_index=0
 if not reel_root.is_empty():DirAccess.make_dir_recursive_absolute(reel_root.path_join(scene))
func capture(n:int):
 if reel_root.is_empty() or DisplayServer.get_name()=="headless":
  await frames(n);frame_index+=n;return
 for i in n:
  await RenderingServer.frame_post_draw
  var img:Image=root.get_texture().get_image()
  img.convert(Image.FORMAT_RGBA8)
  # OS hardware cursor is not returned by viewport capture. Composite the
  # exact game asset at the exact injected pointer coordinate and hotspot.
  if cursor_image!=null and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
   var dest:=Vector2i(pointer.round())-Vector2i(4,4)
   img.blend_rect(cursor_image,Rect2i(Vector2i.ZERO,cursor_image.get_size()),dest)
  assert(img.save_jpg(reel_root.path_join(scene).path_join("%04d.jpg"%frame_index),.94)==OK)
  frame_index+=1
  await process_frame
func check_open(id:String):
 assert(ui.editor.visible and ui.editor.id==id,str([id,ui.editor.id,d.pending,d.last_bonk_failure]))
func close():
 ui.close_hack();await frames(3)
func record_unlock(show:bool):
 fox.capture();turtle.capture();await frames(3)
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT)
 var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(d._screen_reach()*.7,0.));await frames(3)
 assert(d._cursor_near() and d.highlighted==null)
 if show:
  chapter("03-cursor");await capture(12)
 key(KEY_E,true);await frames(1)
 if show:await capture(ceili(hz*6.15))
 else:await frames(ceili(hz*6.15))
 key(KEY_E,false)
 check_open("PLAYER_CURSOR");assert(not d.flags.HACK_VIA_CURSOR and fx.active())
 if show:await capture(hz)
 await toggle_field("HACK_VIA_CURSOR")
 if show:await capture(18)
 await save();assert(d.flags.HACK_VIA_CURSOR)
 if show:await capture(10)
func move_to_meadow():
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
func local_targets():
 await move_to_meadow()
 await move_fox(fox,w.player.global_position+Vector3.RIGHT*.85)
 await move_fox(turtle,w.player.global_position+Vector3.LEFT*.85)
 face(Vector3.RIGHT);motion(target(fox));await frames(3)
 assert(not d.cursor_enabled() and d.highlighted==null)
 chapter("02-creature")
 await capture(12)
 tap(KEY_E);assert(d.pending.get("id","")==fox.entity_id and not ui.editor.visible)
 await capture(ceili(hz*.80));check_open(fox.entity_id);assert(d.last_bonk.get("error",INF)<.12 and fx.active())
 await capture(hz);await close();await capture(12)
 fox.capture();turtle.capture();await frames(3)
 tap(KEY_I);await frames(2);var r:Dictionary=p.records.DONUT
 await drag(ui.hud.slot_visual_rect(1).get_center(),safe_drop(r));await frames(ceili(hz*1.1))
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 face(r.body.global_position-w.player.global_position);motion(Vector2(900,500));await frames(2)
 chapter("01-food");await capture(12)
 tap(KEY_E);assert(d.pending.get("id","")=="DONUT",str([d.pending,d._choose(),r.body.global_position,w.player.global_position]));await capture(ceili(hz*.90));check_open("DONUT");assert(d.last_bonk.get("error",INF)<.12,str([d.last_bonk,d.pending,w.player.global_position]));await capture(ceili(hz*.45));await close();await capture(10)
 # Put actual donut away to keep cursor-facing discovery clear.
 await record_unlock(true)
func remote_targets():
 await record_unlock(false)
 await frames(ceili(hz*2.7))
 assert(not g.script_recovery.report.visible)
 await move_fox(fox,w.player.global_position+Vector3.LEFT*3.)
 assert(not g.ordinary_hack_reachable(fox))
 chapter("04-cursor-creature")
 motion(Vector2(1100,550));await capture(12)
 var point:=target(fox);motion(point);await frames(2);assert(d.highlighted==fox and not ui.editor.visible)
 await capture(18)
 click(point);await frames(1);check_open(fox.entity_id);assert(fx.active())
 await capture(ceili(hz*1.15));await close();await capture(10)
 fox.capture();await frames(3)
 chapter("06-cursor-hud")
 var hud_point:Vector2=ui.hud.hack_contact_rect("MANA").get_center()
 motion(hud_point);await capture(12)
 click(hud_point);await frames(3);assert(not ui.editor.visible)
 button(hud_point,true);await frames(1)
 await capture(ceili(hz*3.35));assert(not ui.editor.visible and ui._hud_contact_previews==["VITALS"])
 await capture(ceili(hz*2.8));check_open("VITALS");assert(ui._hud_contact_previews==["VITALS"] and g.script_recovery.report.access_id=="VITALS")
 await capture(hz);button(hud_point,false);await close();await capture(10);await frames(ceili(hz*2.7))
 chapter("09-repeat-vitals")
 var repeat:Vector2=ui.hud.hack_contact_rect("STAMINA").get_center()
 motion(repeat);await capture(12);button(repeat,true);await frames(1)
 await capture(ceili(hz*3.1));check_open("VITALS");button(repeat,false);await capture(hz);await close();await frames(ceili(hz*2.7))
 chapter("10-inventory-panel")
 tap(KEY_I);await frames(3);var slot:Vector2=ui.hud.slot_visual_rect(2).get_center()
 motion(slot);await capture(12);button(slot,true);await frames(1);await capture(ceili(hz*3.1));check_open("BACKPACK");assert(fx.visual_id=="INVENTORY_PANEL");button(slot,false);await capture(hz);await close()
 if ui.hud.bag_open:tap(KEY_I);await frames(3)
 await frames(ceili(hz*2.7))
 chapter("07-cursor-self")
 var self_point:Vector2=g.self_hack.bounds().get_center();motion(self_point);await capture(12)
 button(self_point,true);await frames(1)
 await capture(ceili(hz*5.65));assert(not ui.editor.visible)
 await capture(ceili(hz*.47));check_open("LUNA");assert(fx.target==w.player and g.script_recovery.report.access_id=="LUNA")
 button(self_point,false);await capture(hz);await close();await frames(ceili(hz*2.7))
 chapter("11-tool-slot")
 g.select_tool("compass");await frames(4)
 var tool_point:Vector2=ui.hud.tool_center();motion(tool_point);await capture(12)
 button(tool_point,true);await frames(1);await capture(ceili(hz*3.1));check_open("GRAVITY_COMPASS");assert(d.slot_lease_valid("GRAVITY_COMPASS"));button(tool_point,false);await capture(hz);await close()
func local_hud_self():
 # Actual local HUD contact using the real camera tool as in verified HUD QA.
 g.select_tool("camera");await frames(2);tap(KEY_E);await frames(3);assert(g.camera_runtime.mode=="LOCKED")
 g.select_tool("wand");await frames(3)
 var local_id:=""
 var found:=false
 for id:String in ["BACKPACK","CLOCK","MINIMAP","VITALS","PORTRAIT"]:
  var rect:Rect2=ui.hud.hack_contact_rect(id)
  for y:int in range(90,690,8):
   for x:int in range(20,1250,8):
    var at:=Stage.ground_point(Vector2(x,y));at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
    if not w.stage.is_walkable(at) or w.stage.in_water(at):continue
    var origin:Vector2=w.camera.unproject_position(at+Vector3.UP*.12)
    if not rect.grow(d._screen_reach()+3.).has_point(origin):continue
    # Prefer showing the real character, not an off-screen body.
    if origin.y<150. or origin.x<55. or origin.x>1225.:continue
    w.player.position=at+Vector3.UP*.08;w.player.velocity=Vector3.ZERO;await frames(3)
    for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
     face(dir)
     if d._choose().get("id","")==id:found=true;local_id=id;break
    if found:break
   if found:break
  if found:break
 if not found:
  var mana_point:Vector2=ui.hud.hack_contact_rect("MANA").get_center()
  for y:int in range(90,520,8):
   for x:int in range(120,1150,8):
    var at:=Stage.ground_point(Vector2(x,y));at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
    if not w.stage.is_walkable(at) or w.stage.in_water(at):continue
    var origin:Vector2=w.camera.unproject_position(at+Vector3.UP*.12)
    if origin.distance_to(mana_point)>d._screen_reach()+3.:continue
    w.player.position=at+Vector3.UP*.08;w.player.velocity=Vector3.ZERO;await frames(3)
    for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
     face(dir)
     if d._choose().get("id","")=="VITALS":found=true;local_id="VITALS";break
    if found:break
   if found:break
 assert(found)
 print("LOCAL HUD CONTACT ",local_id," Luna screen ",w.camera.unproject_position(w.player.global_position))
 motion(Vector2(900,650));chapter("05-local-hud");await capture(12)
 key(KEY_E,true);await frames(1)
 await capture(ceili(hz*3.3));assert(d.pending.get("id","")==local_id and (ui._hud_contact_previews.is_empty() if local_id=="BACKPACK" else ui._hud_contact_previews==[local_id]))
 await capture(ceili(hz*2.85));key(KEY_E,false);check_open(local_id);await capture(hz);await close();await capture(10)
 g.camera_runtime.return_to_luna();await move_to_meadow()
 motion(Vector2(1100,500));face(Vector3.RIGHT);await frames(hz)
 chapter("08-self-E");await capture(12)
 key(KEY_E,true);await frames(1)
 await capture(ceili(hz*2.7));assert(d.self_progress()<0. and not ui.editor.visible and not fx.active() and g.tool_blend<.08)
 await capture(ceili(hz*2.75));assert(d.self_progress()>0. and not ui.editor.visible and not fx.active())
 await capture(ceili(hz*.74));check_open("LUNA");assert(fx.target==w.player)
 key(KEY_E,false);await capture(ceili(hz*1.2));await close()
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 reel_root=OS.get_environment("LUNA_ROUTE_REEL")
 if not reel_root.is_empty():
  cursor_image=Image.load_from_file("res://assets/ui/cursor/prism.png");cursor_image.convert(Image.FORMAT_RGBA8)
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets;d=g.direct_hack;fx=d.feedback
 assert(fx.style_variant==2 and not d.flags.HACK_VIA_CURSOR)
 fox=g.foxes["MEADOWS_FOX"]
 for body in g.foxes.values():
  body.record.set_parameter("ai_enabled",false);body.capture()
  if body.species=="turtle":turtle=body
 await frames(3)
 match OS.get_environment("LUNA_ROUTE_SCENARIO"):
  "local":await local_targets()
  "remote":await remote_targets()
  "system":await local_hud_self()
  _:assert(false,"Unknown route proof")
 print("PASS whole actual hack route ",OS.get_environment("LUNA_ROUTE_SCENARIO")," ",hz)
 quit()
