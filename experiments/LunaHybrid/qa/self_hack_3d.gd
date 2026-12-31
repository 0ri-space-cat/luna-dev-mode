extends "res://qa/direct_hack_3d.gd"
# Secret self-hack must not be leaked by ordinary clicks or a portrait.
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_SELF_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 var d:Node=g.direct_hack;var self_hack:Node=g.self_hack
 for b:RigidBody3D in g.foxes.values():b.capture()
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var bounds:Rect2=self_hack.bounds();var point:=bounds.get_center()
 assert(bounds.has_area() and self_hack.zone(point))
 await screenshot("01-luna")
 click(ui.hud.hack_contact_rect("PORTRAIT").get_center());await frames(3);assert(not ui.editor.visible)
 motion(point);button(point,true);await frames(hz*4);button(point,false);await frames(2)
 assert(not ui.editor.visible and d.pending.is_empty())
 # Six-second E, early release and movement/focus cancellation.
 motion(Vector2(1100,550));face(Vector3.RIGHT)
 key(KEY_E,true);await frames(ceili(hz*2.8));assert(d.self_progress()<0. and not ui.editor.visible)
 await frames(ceili(hz*.5));assert(d.self_progress()>0. and not ui.editor.visible)
 key(KEY_E,false);await frames(3);assert(d.pending.is_empty())
 key(KEY_E,true);await frames(hz);Input.action_press("walk_left");await frames(ceili(hz*.3));Input.action_release("walk_left")
 assert(d.pending.is_empty());key(KEY_E,false);await frames(hz)
 face(Vector3.RIGHT)
 key(KEY_E,true);await frames(hz);g.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT);await frames(2)
 assert(d.pending.is_empty() and not d.e_down);key(KEY_E,false)
 face(Vector3.RIGHT);key(KEY_E,true);await frames(ceili(hz*5.7))
 assert(not ui.editor.visible and d.self_progress()>0.)
 await screenshot("02-self-cast")
 await frames(ceili(hz*.4));assert(ui.editor.visible and ui.editor.id=="LUNA")
 key(KEY_E,false);await frames(2)
 await screenshot("03-real-physical-editor")
 g.apply_hack("LUNA",{"size":1.2});await frames(hz)
 assert(absf(w.physical_size-1.2)<.01 and self_hack.bounds().size.y>bounds.size.y*1.1)
 await screenshot("04-resized-luna")
 # No editor means no forged mutation, even when the real wand is held.
 g.apply_hack("LUNA",{"size":1.4});assert(w.size_goal==1.2)
 var wand:String=g.wands.hack_wand_token()
 g.wands.modes[wand]="PLAYFUL";assert(not self_hack.authority())
 key(KEY_E,true);await frames(hz*7);key(KEY_E,false);assert(not ui.editor.visible)
 g.wands.modes[wand]="DEVELOPER"
 print("PASS six-second self E, silent first 3, pose, early release/move/focus cancel, real size, developer and portrait guard ",hz);quit()
