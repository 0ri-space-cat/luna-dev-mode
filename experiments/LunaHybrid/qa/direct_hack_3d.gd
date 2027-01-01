extends "res://qa/pocket_consumables.gd"
const Stage=preload("res://world/hybrid_stage.gd")
func face(heading:Vector3):w.girl.rotation.y=atan2(heading.x,heading.z)
func move_fox(b:RigidBody3D,at:Vector3):
 at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
 if b.stored:assert(b.release_at(at))
 b.relocate_local(at);await frames(hz/2)
func target(b:RigidBody3D)->Vector2:
 for dy in [.38,.24,.55,.12]:
  var point:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*dy)
  if g.cursor_ray(point,1|2|4).get("collider")==b:return point
 assert(false,"real creature ray unavailable")
 return Vector2.INF
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_DIRECT_HACK_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets;var d:Node=g.direct_hack
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true;g.direct_hack.discoveries.self=true
 assert(not d.flags.HACK_VIA_CURSOR and d.authority())
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 var fox:RigidBody3D=g.foxes["MEADOWS_FOX"];var turtle:RigidBody3D
 for b in g.foxes.values():
  b.record.set_parameter("ai_enabled",false);b.capture()
  if b.species=="turtle":turtle=b
 await frames(hz/2)
 await move_fox(fox,w.player.global_position+Vector3.RIGHT*.8)
 await move_fox(turtle,w.player.global_position+Vector3.LEFT*.8)
 face(Vector3.RIGHT);motion(target(turtle));await frames(3)
 assert(d.highlighted==null and not ui.editor.visible)
 click(target(turtle));await frames(2);assert(not ui.editor.visible and d.pending.is_empty())
 g.click_goal=Vector3.INF;w.player.velocity=Vector3.ZERO;face(Vector3.RIGHT);await frames(3)
 tap(KEY_E);assert(d.pending.get("id","")==fox.entity_id and not ui.editor.visible)
 await frames(ceili(hz*1.15));assert(ui.editor.visible and ui.editor.id==fox.entity_id and d.pending.is_empty() and d.highlighted==fox and not g.script_recovery.report.visible)
 assert(d.last_bonk.id==fox.entity_id and d.last_bonk.error<.12)
 await screenshot("01-default-facing-hack");ui.close_hack();await frames(2)
 fox.capture();turtle.capture();await frames(3)
 # Simple real food target, click through pocket UI to drop; E then takes
 # exactly the ordinary instantaneous local route rather than mouse hack.
 tap(KEY_I);await frames(2);var r:Dictionary=p.records.DONUT
 await drag(ui.hud.slot_visual_rect(1).get_center(),safe_drop(r))
 await frames(ceili(hz*1.1))
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 var delta:Vector3=r.body.global_position-w.player.global_position;face(delta);motion(Vector2(900,500));await frames(2)
 tap(KEY_E);assert(d.pending.get("id","")=="DONUT")
 await frames(ceili(hz*1.2));assert(ui.editor.visible and ui.editor.id=="DONUT" and d.pending.is_empty() and d.last_bonk.error<.12)
 ui.close_hack();await frames(2)
 # Move Luna moderately away from the donut and use true facing local
 # cursor geometry, no UI hint is visible before opening its hidden editor.
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT)
 var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(d._screen_reach()*.70,0.));await frames(3)
 assert(d._cursor_near() and d.highlighted==null and not ui.editor.visible and not d.feedback.cursor_feedback.active())
 var saved_mouse_mode:=Input.mouse_mode
 tap(KEY_E);await frames(hz);assert(d.pending.is_empty() and not ui.editor.visible and not d.feedback.cursor_feedback.active())
 key(KEY_E,true);await frames(ceili(hz*.65))
 assert(d.pending.get("id","")=="PLAYER_CURSOR" and d.feedback.cursor_feedback.active(),str(d.pending))
 await frames(ceili(hz*2.5));key(KEY_E,false)
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR" and not d.flags.HACK_VIA_CURSOR and g.script_recovery.report.access_id=="PLAYER_CURSOR")
 assert(d.feedback.cursor_feedback.active() and d.last_bonk.id=="PLAYER_CURSOR" and d.last_bonk.get("screen_error",INF)<7.)
 assert(g.script_recovery.report.rows.all(func(row):return row[0].modulate==Color.WHITE))
 var portrait:TextureRect=ui.editor.get_node("TargetPortrait")
 assert(portrait.texture.resource_path=="res://assets/ui/cursor/prism.svg" and ProjectSettings.get_setting("display/mouse_cursor/custom_image")=="res://assets/ui/cursor/prism.png")
 await screenshot("02-cursor-editor")
 for flag in ["HACK_VIA_CURSOR","DRAG_ENTITIES","DRAG_PLAYER"]:
  var sw:CheckButton=ui.editor.controls[flag];click(sw.get_global_rect().get_center());await frames(2)
 await save();assert(d.flags.HACK_VIA_CURSOR and d.flags.DRAG_ENTITIES and d.flags.DRAG_PLAYER and not ui.editor.visible and not d.feedback.cursor_feedback.active() and Input.mouse_mode==saved_mouse_mode)
 # Remote fox placed on the same visible meadow, deliberately outside
 # ordinary physical reach. Instant hover and click use a real lease.
 var far:Vector3=w.player.global_position+Vector3.LEFT*3.0
 await move_fox(fox,far)
 assert(not g.ordinary_hack_reachable(fox))
 var hit:=target(fox);motion(hit);await frames(3)
 assert(d.highlighted==fox and not d.inks.is_empty())
 await screenshot("03-remote-hover")
 click(hit);await frames(2)
 assert(ui.editor.visible and ui.editor.id==fox.entity_id and d.body_lease_valid(fox))
 var rid:RID=fox.get_rid()
 g.apply_hack(fox.entity_id,{"speed":.8});await frames(2)
 assert(not ui.editor.visible and fox.get_rid()==rid and is_equal_approx(float(fox.record.get_parameter("speed")),.8))
 # Same physical identity drag: the actual body reserves its original
 # support while its own model follows the held cursor. Release commits
 # only onto a real dry position; click remains an instant editor.
 var previous:Vector3=fox.global_position
 var land:Vector3=previous+Vector3.RIGHT*.65;land.y=w.stage.height_at(Vector2(land.x,land.z),-4.)
 var from:=target(fox);var to:Vector2=from+w.camera.unproject_position(land)-w.camera.unproject_position(previous)
 motion(from);button(from,true);motion(to,true);await frames(3)
 assert(not d.drag.is_empty() and fox.global_position.distance_to(previous)<.02 and fox.model.global_position.distance_to(previous)>.3 and not ui.editor.visible)
 await screenshot("05-cursor-drag-fox")
 button(to,false);await frames(3)
 assert(d.drag.is_empty() and fox.get_rid()==rid and fox.global_position.distance_to(land)<.16 and not fox.freeze and not fox.held and not ui.editor.visible,str([fox.global_position,land,d.drag]))
 # Cancel an attempted UI drop without a hidden click or teleport.
 previous=fox.global_position;from=target(fox);motion(from);button(from,true);motion(Vector2(260,30),true);await frames(2)
 assert(not d.drag.is_empty());button(Vector2(260,30),false);await frames(3)
 assert(d.drag.is_empty() and fox.global_position.distance_to(previous)<.10 and not fox.freeze and not ui.editor.visible)
 # The one actual CharacterBody can be dragged independently through
 # the second permission; no copy, no ordinary movement while held.
 var luna_rid:RID=w.player.get_rid();var luna_from:Vector3=w.player.global_position
 var luna_land:Vector3=luna_from+Vector3.RIGHT*.6;luna_land.y=w.stage.height_at(Vector2(luna_land.x,luna_land.z),-4.)
 from=g.self_hack.bounds().get_center();to=from+w.camera.unproject_position(luna_land)-w.camera.unproject_position(luna_from)
 motion(from);button(from,true);motion(to,true);await frames(3)
 assert(d.dragging_player() and w.player.global_position.distance_to(luna_from)<.03 and not ui.editor.visible)
 await screenshot("06-cursor-drag-luna")
 button(to,false);await frames(4)
 assert(not d.dragging_player() and w.player.get_rid()==luna_rid and w.player.global_position.distance_to(luna_land)<.16 and w.girl.position.is_zero_approx() and not ui.editor.visible,str([w.player.global_position,luna_land]))
 # Clock ordinary short click cannot open; deliberate remote hold does.
 var clock:Vector2=ui.hud.clock_rect().get_center()
 click(clock);await frames(3);assert(not ui.editor.visible)
 motion(clock);button(clock,true);await frames(ceili(hz*2.8));assert(not ui.editor.visible)
 await frames(ceili(hz*.3));assert(ui.editor.visible and ui.editor.id=="CLOCK" and paused and g.script_recovery.report.access_id=="CLOCK")
 button(clock,false);ui.close_hack();await frames(3);assert(not paused)
 # Cursor self-hack is a real 3s sustained action, not an instant click.
 fox.capture();await frames(3)
 var self_point:Vector2=g.self_hack.bounds().get_center()
 click(self_point);await frames(4);assert(not ui.editor.visible)
 button(self_point,true);await frames(ceili(hz*2.7));assert(not ui.editor.visible)
 await frames(ceili(hz*.4));assert(ui.editor.visible and ui.editor.id=="LUNA" and g.script_recovery.report.access_id=="LUNA");button(self_point,false);ui.close_hack();await frames(3)
 d.discoveries.self=false
 # Local empty E: no hint/pose for the first three seconds, release
 # cancels, then true six seconds opens the self editor.
 motion(Vector2(1100,500));face(Vector3.RIGHT);await frames(hz)
 key(KEY_E,true);await frames(ceili(hz*2.8))
 assert(d.pending.get("kind","")=="self_e" and d.self_progress()<0. and not ui.editor.visible and g.tool_blend<.08,str([d.pending,g.tool_blend]))
 await frames(ceili(hz*.6));assert(d.self_progress()>0. and g.tool_blend>0. and not ui.editor.visible)
 key(KEY_E,false);await frames(2);assert(d.pending.is_empty() and not ui.editor.visible)
 await frames(hz)
 key(KEY_E,true);await frames(ceili(hz*5.6));assert(not ui.editor.visible)
 await screenshot("04-self-wand-pose")
 await frames(ceili(hz*.5));assert(ui.editor.visible and ui.editor.id=="LUNA" and g.script_recovery.report.access_id=="LUNA")
 assert(d.last_bonk.id=="LUNA" and d.last_bonk.error<.12 and d.last_bonk.pose.tip.distance_to(d.last_bonk.contact)<.12)
 key(KEY_E,false);ui.close_hack()
 print("PASS direct E facing, instant physical action, tangible strike and delayed system, real cursor editor, unlocked remote hover/click, both real creature/player drag, invalid drop rollback, clock and self hold, early cancel ",hz)
 quit()
