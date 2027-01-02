extends "res://qa/world_restore_portals_3d.gd"
func _legal(slot:int)->Vector2:
 for y:int in range(220,620,28):
  for x:int in range(160,1130,50):
   var screen:=Vector2(x,y)
   if g.portal_e_context(screen).get("kind","")!="ORANGE":continue
   var c:Dictionary=pair.candidate(screen)
   if not c.is_empty() and pair.slot_valid(c,slot):return screen
 assert(false,"no genuine legal world portal candidate for "+str(slot))
 return Vector2.INF
func _key_shot(screen:Vector2,slot:int,k:Key):
 var before:int=pair.shot_serial
 motion(screen);tap(k);await frames(3)
 assert(pair.shot_serial==before+1 and not pair.mouths[slot].is_empty(),str([k,screen,g.portal_e_context(screen),pair.last_rejection]))
 await frames(hz*2);assert(pair.portal_ready(slot))
func _mouse_shot(screen:Vector2,slot:int):
 var before:int=pair.shot_serial
 click(screen,MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT);await frames(3)
 assert(pair.shot_serial==before+1 and not pair.mouths[slot].is_empty())
 await frames(hz*2);assert(pair.portal_ready(slot))
func _slot()->Vector2:
 var at:Vector2=ui.hud.tool_center()
 assert(ui.hud.hit(at)=="WAND_SLOT",str([at,ui.hud.hit(at)]))
 return at
func _gate_aim()->Vector2:
 var center:Vector2=w.camera.unproject_position(w.lake.gate_point()+Vector3.UP*(24.*Stage.UNIT))
 for offset:Vector2 in [Vector2.ZERO,Vector2(-20.,0),Vector2(20.,0),Vector2(0.,20.),Vector2(0.,-20.)]:
  var pos:=center+offset
  if not ui.is_pointer_over_ui(pos) and g.portal_e_context(pos).get("kind","")=="LAKE":return pos
 assert(false,"reachable Lake threshold has no actual intentional pointer")
 return Vector2.INF
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PORTAL_E_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();pair=g.portals
 var index:=0
 for animal:RigidBody3D in g.foxes.values():await move_fox(animal,Stage.ground_point(Vector2(400.+index*62.,565.)));index+=1
 await _ground(_portal_anchor(Stage.ground_point(Vector2(620.,515.))))
 var player_rid:RID=w.player.get_rid()
 g.select_tool("portal-gun");await frames(3)
 await _mouse_shot(_legal(0),0)
 await _key_shot(_legal(1),1,KEY_E)
 assert(pair.pair_ready());await screenshot("01-E-real-orange-linked")
 var before:int=pair.shot_serial
 motion(Vector2(70.,80.));await frames(2);assert(ui.hud.hit(Vector2(70.,80.))!="WAND_SLOT");tap(KEY_E);await frames(3)
 assert(pair.pair_ready() and pair.shot_serial==before,"non-slot HUD E cannot clear or fire")
 var rail:Vector2=ui.hud.portal_size_rect().get_center();assert(ui.hud.hit(rail)!="WAND_SLOT");motion(rail);tap(KEY_E);await frames(3);assert(pair.pair_ready() and pair.shot_serial==before)
 var blind_target:=_legal(1)
 key(KEY_V,true);await frames(hz);assert(not g.eyes_open())
 motion(blind_target);tap(KEY_E);tap(KEY_Q);await frames(3)
 assert(pair.pair_ready() and pair.shot_serial==before,"closed eyes forbid E/Q aiming")
 motion(_slot());tap(KEY_E);await frames(3);assert(pair.pair_mask()==0 and pair.shot_serial==before)
 key(KEY_V,false);await frames(hz);assert(g.eyes_open())
 await _key_shot(_legal(1),1,KEY_Q)
 await _mouse_shot(_legal(0),0)
 before=pair.shot_serial
 var bag_target:=_legal(1)
 tap(KEY_I);await frames(3);assert(ui.hud.bag_open)
 motion(_slot());tap(KEY_E);motion(bag_target);tap(KEY_E);tap(KEY_Q);await frames(3)
 assert(pair.pair_ready() and pair.shot_serial==before,"bag open owns the slot and prevents aim")
 tap(KEY_I);await frames(3)
 tap(KEY_X);await frames(3);assert(pair.pair_mask()==0)
 await _mouse_shot(_legal(1),1)
 motion(_slot());tap(KEY_E);await frames(3);assert(pair.pair_mask()==0)
 # The existing 3D shot path permits jumping; E shares it rather than
 # adding a separate air restriction. Slot cancellation also works in air.
 tap(KEY_SPACE);await frames(3)
 assert(not w.player.is_on_floor(),"actual jump input must establish air")
 var air:=_legal(1);before=pair.shot_serial
 motion(air);tap(KEY_E);await frames(1)
 assert(pair.shot_serial==before+1 and pair.pair_mask()==2)
 motion(_slot());tap(KEY_E);await frames(1)
 assert(not w.player.is_on_floor() and pair.pair_mask()==0 and pair.shot_serial==before+1)
 await frames(hz)
 # The gate's actual reach does not alone steal E from an intentional
 # orange shot. An explicit projected threshold still travels normally.
 await _ground(_portal_anchor(Stage.ground_point(Vector2(1110.,345.))))
 assert(w.lake.near_gate() and w.stage.source_point(w.player.global_position).distance_to(w.stage.source_point(w.lake.gate_point()))>18.)
 await _key_shot(_legal(1),1,KEY_E);assert(not w.lake.inside and not w.lake.label.visible)
 before=pair.shot_serial;motion(_slot());tap(KEY_E);await frames(3);assert(not w.lake.inside and pair.pair_mask()==0 and pair.shot_serial==before)
 await _key_shot(_legal(1),1,KEY_E);assert(not w.lake.inside)
 before=pair.shot_serial;var gate_screen:=_gate_aim()
 motion(gate_screen);await frames(2);assert(w.lake.label.visible and w.lake.label.text.contains("E"));tap(KEY_E);await frames(hz/2)
 assert(w.lake.inside and pair.shot_serial==before and pair.pair_mask()==2);await screenshot("02-E-explicit-lake-gate")
 # At actual touching distance E retains the physical threshold despite
 # stale world aim; no accidental new portal is accepted.
 await _ground(w.lake.gate_point())
 assert(w.lake.near_gate() and w.stage.source_point(w.player.global_position).distance_to(w.stage.source_point(w.lake.gate_point()))<=18.)
 motion(Vector2(640.,360.));tap(KEY_E);await frames(hz/2)
 assert(not w.lake.inside and pair.shot_serial==before and w.player.get_rid()==player_rid)
 tap(KEY_X);await frames(3);assert(pair.pair_mask()==0)
 # Create the real cross-region pair with E as the orange mouth input.
 await _ground(_portal_anchor(Stage.ground_point(Vector2(620.,515.))))
 var blue:=_portal_anchor(Stage.ground_point(Vector2(638.,455.)))
 await _mouth(blue,0)
 await _travel();assert(w.lake.inside and pair.pair_mask()==1)
 await _open_camera_follow();g.select_tool("portal-gun");await frames(3)
 var scale:Rect2=ui.hud.portal_size_rect();click(scale.position+Vector2(scale.size.x*.13,scale.size.y*.5));await frames(3)
 assert(pair.aim_scale<1.)
 var lake_exit:=_portal_anchor(Lake.ground_point(Vector2(310.,585.)))
 var e_point:Vector2=w.camera.unproject_position(lake_exit)
 assert(g.portal_e_context(e_point).get("kind","")=="ORANGE" and pair.slot_valid(pair.candidate(e_point),1))
 await _key_shot(e_point,1,KEY_E)
 assert(pair.pair_ready() and pair.mouths[0].stage==w.lake.meadow and pair.mouths[1].stage==w.lake.cave)
 await screenshot("03-E-real-cross-region-pair")
 g.select_tool("wand");await frames(3);await _ground(lake_exit+Vector3.BACK*.95)
 var traveled:int=pair.traversal_count;var saw:=false
 Input.action_press("walk_forward")
 for i in hz*8:
  await physics_frame
  if pair.player_transit.active():saw=true
  if pair.traversal_count>traveled:break
 Input.action_release("walk_forward");await process_frame
 assert(saw and pair.traversal_count==traveled+1 and not w.lake.inside and w.player.get_rid()==player_rid and w.player.global_position.distance_to(blue)<.9,str([pair.last_rejection,pair.last_travel,w.player.global_position]))
 await screenshot("04-E-real-physical-traversal")
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS contextual portal E orange, exact equipped slot clear, other HUD/closed eyes/bag, actual Q/RMB/X, 3D ground/air, explicit versus adjacent Lake threshold, same native cross-region collision and traversal ",hz," shell=",shell)
 quit()
