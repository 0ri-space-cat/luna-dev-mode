extends "res://qa/direct_hack_3d.gd"
const Lake=preload("res://world/lake_stage.gd")
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_BASIC_WAND_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 var d:Node=g.direct_hack;var token:String=g.wands.hack_wand_token()
 # Set the existing physical wand's bank tier as the QA fixture, not a
 # gameplay shortcut or a newly granted system flag. Test genuine inputs.
 g.wands.modes[token]="PLAYFUL"
 assert(d.authority() and not d.advanced() and not g.self_hack.authority() and not d.cursor_enabled())
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 var fox:RigidBody3D=g.foxes["MEADOWS_FOX"]
 for b in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.capture()
 await frames(hz/2)
 await move_fox(fox,w.player.global_position+Vector3.RIGHT*.8)
 face(Vector3.RIGHT);motion(target(fox));await frames(3)
 assert(d.highlighted==null)
 tap(KEY_E);assert(d.pending.get("id","")==fox.entity_id)
 await frames(ceili(hz*1.2));assert(ui.editor.visible and ui.editor.id==fox.entity_id and d.body_lease_valid(fox) and d.feedback.active())
 await screenshot("01-basic-fox-hack")
 g.apply_hack(fox.entity_id,{"speed":.8});await frames(3)
 assert(not ui.editor.visible and is_equal_approx(float(fox.get_parameter("speed")),.8))
 face(Vector3.RIGHT);tap(KEY_E);await frames(ceili(hz*1.2));assert(ui.editor.visible)
 g.wands.modes[token]="ORDINARY";await frames(3)
 assert(not ui.editor.visible and not d.authority() and not d.feedback.active())
 g.apply_hack(fox.entity_id,{"speed":1.2})
 assert(is_equal_approx(float(fox.get_parameter("speed")),.8))
 face(Vector3.RIGHT);tap(KEY_E);await frames(hz);assert(not ui.editor.visible and d.pending.is_empty())
 # Ordinary tier cannot use identity actions or low-level legacy UI.
 var count:int=g.foxes.size();g.copy_entity(fox.entity_id);g.delete_entity(fox.entity_id);assert(g.foxes.size()==count)
 g.wands.modes[token]="PLAYFUL";fox.capture();await frames(3)
 tap(KEY_I);await frames(2);var r:Dictionary=p.records.DONUT
 await drag(ui.hud.slot_visual_rect(1).get_center(),safe_drop(r));await frames(ceili(hz*1.1))
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 face(r.body.global_position-w.player.global_position);motion(Vector2(900,500));await frames(2)
 tap(KEY_E);assert(d.pending.get("id","")=="DONUT")
 await frames(ceili(hz*1.2))
 assert(ui.editor.visible and ui.editor.id=="DONUT" and p.food_editor_valid("DONUT") and d.feedback.active())
 await screenshot("02-basic-donut-hack")
 # Use a shrink for deterministic physical clearance; same real body.
 var rid:RID=r.body.get_rid()
 g.apply_hack("DONUT",{"size":.8});await frames(hz*2)
 assert(not ui.editor.visible and is_equal_approx(float(r.size),.8) and r.body.get_rid()==rid)
 face(r.body.global_position-w.player.global_position);tap(KEY_E);await frames(ceili(hz*1.2))
 assert(ui.editor.visible and p.food_editor_valid("DONUT"))
 g.wands.modes[token]="ORDINARY";await frames(3);assert(not ui.editor.visible and not p.food_editor_valid("DONUT"))
 assert(not p.commit("DONUT",{"size":1.}) and is_equal_approx(float(r.size),.8))
 g.wands.modes[token]="PLAYFUL"
 # Even if advanced cursor flags were remembered, basic mode cannot
 # activate them or reveal the cursor, self or HUD secret.
 d.flags.HACK_VIA_CURSOR=true;d.flags.DRAG_ENTITIES=true;d.flags.DRAG_PLAYER=true
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(d._screen_reach()*.7,0.));await frames(3)
 assert(d._cursor_near() and d.highlighted==null)
 key(KEY_E,true);await frames(hz*7);key(KEY_E,false)
 assert(not ui.editor.visible and d.pending.is_empty() and not d.discoveries.cursor and not d.discoveries.self and not d.feedback.active())
 var clock:Vector2=ui.hud.clock_rect().get_center()
 motion(clock);button(clock,true);await frames(hz*7);button(clock,false)
 assert(not ui.editor.visible and not d.discoveries.interface and not d.cursor_enabled() and d.drag.is_empty())
 # Real playable copy, produced by ordinary Lake travel and deep water.
 w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/3)
 assert(w.lake.near_gate());tap(KEY_E);await frames(hz/3);assert(w.lake.inside)
 w.player.position=Lake.ground_point(Vector2(610.,Lake.shore_y(610.)-35.))+Vector3.UP*.06
 await frames(hz);assert(w.lake.clones.has("LUNA_LAKE_COPY"))
 var clone:Node3D=w.lake.clones["LUNA_LAKE_COPY"]
 var at:=Lake.ground_point(Vector2(610.,620.))
 w.player.position=at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 clone.position=at+Vector3.RIGHT*.8+Vector3.UP*.1;clone.velocity=Vector3.ZERO;clone.ai_enabled=false;clone.action="ROAM"
 await frames(hz/2);face(Vector3.RIGHT)
 assert(g.ordinary_hack_reachable(clone) and not d._valid_body(clone))
 tap(KEY_E);await frames(hz*2);assert(not ui.editor.visible and d.pending.is_empty())
 var size_before:float=clone.body_size;g.apply_hack(clone.entity_id,{"size":.8})
 assert(is_equal_approx(clone.body_size,size_before))
 # Same physical retained wand with developer authority does unlock the
 # playable avatar, with its normal E strike and no timing/style change.
 g.wands.modes[token]="DEVELOPER";assert(d._valid_body(clone))
 face(Vector3.RIGHT);tap(KEY_E);await frames(ceili(hz*1.2))
 assert(ui.editor.visible and ui.editor.id==clone.entity_id and d.body_lease_valid(clone))
 await screenshot("03-advanced-avatar-hack")
 g.wands.modes[token]="PLAYFUL";await frames(3)
 assert(not ui.editor.visible and not d.feedback.active() and not d.cursor_enabled())
 print("PASS basic physical fox/donut, real E and glitch, ordinary no hack, downgrade, no cursor/HUD/self/clone leak, advanced clone ",hz);quit()
