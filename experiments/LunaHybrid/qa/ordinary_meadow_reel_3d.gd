extends "res://qa/direct_hack_3d.gd"
## Proof-only real Meadow playthrough, no overlays/special system secrets.
var out:=""
var frame_index:=0
var pointer:=Vector2(934,485)
var cursor_image:Image
var native:=false
var fox:RigidBody3D
var axo:RigidBody3D
func motion(point:Vector2,held:=false):
 pointer=point;super.motion(point,held)
func button(point:Vector2,down:bool,which:=MOUSE_BUTTON_LEFT):
 pointer=point;super.button(point,down,which)
func physical(k:Key,down:bool):
 var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;Input.parse_input_event(e);Input.flush_buffered_events()
func capture(n:int):
 for i in n:
  await physics_frame;await process_frame
  if native:
   await RenderingServer.frame_post_draw
   var img:Image=root.get_texture().get_image();img.convert(Image.FORMAT_RGBA8)
   if cursor_image!=null and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
    img.blend_rect(cursor_image,Rect2i(Vector2i.ZERO,cursor_image.get_size()),Vector2i(pointer.round())-Vector2i(4,4))
   assert(img.save_jpg(out.path_join("%05d.jpg"%frame_index),.94)==OK)
  frame_index+=1
func log_step(s:String):print("REEL ",frame_index," ",s)
func approach(b:RigidBody3D):
 # Ordinary left click near its feet requests real locomotion.
 var direction:Vector3=b.global_position-w.player.global_position;direction.y=0.
 var k:Key=KEY_D if direction.x>0. else KEY_A
 if absf(direction.z)>absf(direction.x):k=KEY_S if direction.z>0 else KEY_W
 physical(k,true);await capture(4);physical(k,false);await capture(5)
 for i in 16:
  if g.ordinary_hack_reachable(b):break
  physical(k,true);await capture(1)
 physical(k,false);await capture(4)
 # If click-to-walk changes the facing more precisely, use it, without
 # moving coordinates directly or granting remote-hack permission.
 if g.direct_hack._choose().get("id","")!=b.entity_id:
  var to:Vector3=b.global_position-direction.normalized()*.65
  motion(w.camera.unproject_position(to));click(pointer);await capture(12)
 assert(g.ordinary_hack_reachable(b),str([b.species,b.global_position,w.player.global_position]))
 assert(g.direct_hack._choose().get("id","")==b.entity_id,str([b.species,g.direct_hack._choose(),w.girl.rotation.y,b.global_position,w.player.global_position]))
func change_size(b:RigidBody3D,new_size:float):
 await approach(b);motion(target(b));await capture(6)
 tap(KEY_E);await capture(41)
 assert(ui.editor.visible and ui.editor.id==b.entity_id,str([b.species,ui.editor.id,g.direct_hack.last_bonk_failure]))
 log_step("actual hack "+b.species)
 var editor:Control=ui.editor;var idx:int=editor._slot_tabs.find("Физика");assert(idx>=0)
 var tab:Button=editor.get_node("WandTab_%d"%idx);click(tab.get_global_rect().get_center());await capture(12)
 var slider:HSlider=editor.controls["size"];var box:LineEdit=slider.get_parent().get_node("ValueInput");click(box.get_global_rect().get_center());await capture(4)
 # Real UI field receives input via keyboard; no direct body mutation.
 var all:=InputEventKey.new();all.keycode=KEY_A;all.physical_keycode=KEY_A;all.ctrl_pressed=true;all.pressed=true;root.push_input(all,true);all.pressed=false;root.push_input(all,true)
 var val:=str(new_size)
 for ch:String in val:
  var e:=InputEventKey.new();e.unicode=ch.unicode_at(0);e.keycode=e.unicode;e.pressed=true;root.push_input(e,true);e.pressed=false;root.push_input(e,true)
  await capture(3)
 assert(is_equal_approx(float(editor.pending.get("size",-1.)),new_size),str(editor.pending))
 await capture(9);click(editor.global_position+Vector2(226,editor.size.y-41));await capture(48)
 assert(not ui.editor.visible and absf(float(b.get_parameter("size"))-new_size)<.001 and absf(b.size_current-new_size)<.025)
 log_step("size applied "+b.species+" "+str(new_size))
func wheel(id:String):
 assert(ui.hud.favorites.has(id));var h:Control=ui.hud
 click(h.tool_center());await capture(12);assert(h.wheel_open)
 var slot:int=h.favorites.find(id);var pos:Vector2=h.screen(h.wheel_center())+(h.wheel_slot(h.wheel_center(),slot)-h.wheel_center())*h.vitals_scale(root.size)
 assert(h.wheel_slot_at(pos)==slot);click(pos);await capture(12);assert(g.active_tool==id,str([id,g.active_tool]))
func paint(b:RigidBody3D,hue:float):
 var hit:=target(b);motion(hit);await capture(5);click(hit);await capture(10)
 assert(ui.remote.visible and ui.remote._paint_kind=="hybrid_"+b.species,str([b.species,ui.remote.visible,ui.remote._paint_kind]))
 var center:Vector2=ui.remote.hue_wheel.get_global_rect().get_center();var radius:float=minf(ui.remote.hue_wheel.size.x,ui.remote.hue_wheel.size.y)*.425
 var pt:=center+Vector2.from_angle(-PI*.5+TAU*hue)*radius;motion(pt);await capture(5);click(pt);await capture(13)
 assert(not ui.remote.submit.disabled);click(ui.remote.submit.get_global_rect().get_center());await capture(52)
 assert(not ui.remote.visible and b.color_progress>=1. and b.paint_color!=b.original_color)
 log_step("remote paint "+b.species)
func cast(slot:int,at:Vector3,continuous:=false):
 click(ui.hud.spell_center(slot));await capture(8);var id:int=g.spell;var releases:int=g.releases
 var pt:Vector2=w.camera.unproject_position(at);motion(pt);await capture(5);key(KEY_SHIFT,true);await capture(5)
 button(pt,true);await capture(36 if continuous else 2);button(pt,false);key(KEY_SHIFT,false);await capture(36)
 assert(g.releases>releases,str([slot,id,g.releases,releases]));log_step("real cast "+str(id))
func test():
 hz=30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);out=OS.get_environment("LUNA_ORDINARY_REEL");native=not out.is_empty() and DisplayServer.get_name()!="headless"
 if native:
  DirAccess.make_dir_recursive_absolute(out);cursor_image=load("res://assets/ui/cursor/prism.png").get_image()
 w=Meadow.instantiate();w.meadow_cat_enabled=true;root.add_child(w);current_scene=w;await frames(hz)
 g=w.gameplay;ui=g.hud;p=g.pockets
 # Initial save fixture: regular Meadow with purchased tools and nearby
 # friendly fauna. No teleports, edits to actors, or resets during filming.
 g.wands.modes[g.wands.hack_wand_token()]="PLAYFUL";g.select_tool("wand");ui.hud.favorites[5]="remote"
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;face(Vector3.RIGHT)
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  match b.species:
   "fox":fox=b;await move_fox(b,w.player.global_position+Vector3.RIGHT*2.9)
   "axolotl":axo=b;await move_fox(b,w.player.global_position+Vector3.LEFT*.92)
   "turtle":await move_fox(b,w.player.global_position+Vector3(-1.7,0.,1.35))
   "cat":await move_fox(b,w.player.global_position+Vector3(1.7,0.,1.35))
 await frames(hz/2)
 assert(g.luna_nap.begin(20.),str([w.player.position,w.player.is_on_floor(),g.luna_nap.can_begin()]))
 await frames(ceili(hz*2.0));assert(g.luna_nap.asleep() and g.luna_nap.amount>.98)
 # Fox uses genuine follow AI; this is a friendly animal in a prepared
 # save. Its locomotion and subsequent contacts remain ordinary physics.
 fox.record.set_parameter("luna_relation","FRIEND");fox.record.set_parameter("behavior_mode","FOLLOW");fox.record.set_parameter("ai_enabled",true)
 var start_dist:float=fox.global_position.distance_to(w.player.global_position)
 motion(Vector2(930,485));await capture(30);tap(KEY_SPACE);await capture(48)
 assert(not g.luna_nap.active() and fox.global_position.distance_to(w.player.global_position)<start_dist-.25,str([start_dist,fox.global_position,w.player.global_position]))
 log_step("real wake + fox approach")
 await change_size(fox,1.42)
 await change_size(axo,1.28)
 await wheel("remote");await paint(fox,.59);await paint(axo,.29)
 await wheel("wand");motion(Vector2(850,425));await capture(12)
 var origin:Vector3=w.player.global_position
 physical(KEY_D,true);await capture(15);physical(KEY_SPACE,true);await capture(5);physical(KEY_SPACE,false);await capture(18);physical(KEY_D,false);await capture(22)
 assert(w.player.global_position.distance_to(origin)>.25 and w.player.is_on_floor())
 log_step("real jump and movement")
 var a:Vector3=w.player.global_position+Vector3(2.4,.7,-.15)
 await cast(0,a);await cast(1,w.player.global_position+Vector3(-2.2,.60,-.18),true)
 await capture(40)
 assert(not w.stage.underlayer_visible and not g.script_recovery.report.visible and not ui.editor.visible and not ui.remote.visible)
 print("PASS ORDINARY MEADOW REEL ",frame_index," actual wake, AI follow, two local creature hacks, size, remote paint x2, movement, jump and true spell actions. No secret hacks.")
 quit()
