extends "res://qa/time_forward_core_3d.gd"
func send_button(v:Vector2,down:bool):
 var e:=InputEventMouseButton.new();e.position=v;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func drag_donut(r:Dictionary):
 var ui:Node=g.hud
 if not ui.hud.bag_open:tap(KEY_I);await frames(3)
 var from:Vector2=ui.hud.slot_visual_rect(r.slot).get_center()
 var destination:=Vector2.INF
 for radius:float in [.85,1.05,1.25,1.4]:
  for i in 12:
   var angle:=TAU*float(i)/12.
   var at:Vector3=w.player.global_position+Vector3(cos(angle)*radius,0.,sin(angle)*radius)
   at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
   var pos:Vector2=w.camera.unproject_position(at)
   if p._surface(r,pos).is_finite():destination=pos;break
  if destination.is_finite():break
 assert(destination.is_finite())
 motion(from);send_button(from,true)
 var m:=InputEventMouseMotion.new();m.position=destination;m.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(m,true);await frames(2)
 assert(not p.drag.is_empty(),str([p.candidate,p.drag]))
 send_button(destination,false);await frames(3)
 assert(r.slot<0 and r.body.visible and not r.body.freeze)
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 await frames(ceili(hz*1.1))
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_DONUT_EPISODE_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1";await _fresh()
 await _move_fixture(Stage.ground_point(Vector2(640,455)))
 var i:=0
 for b:RigidBody3D in g.foxes.values():
  b.capture();await frames(2)
  var at:Vector3=w.player.global_position+Vector3(cos(PI*.5+i*TAU/3.),0,sin(PI*.5+i*TAU/3.))*2.4
  at.y=w.stage.height_at(Vector2(at.x,at.z),-4.);assert(b.release_at(at));i+=1
 await frames(hz)
 var r:Dictionary=p.records.DONUT;var fid:RID=r.body.get_rid();var model:Node3D=r.model;var count:int=p.records.size()
 var hero_rid:RID=w.player.get_rid();var f:Node=g.time_forward
 var token:String=g.wands.hack_wand_token()
 g.wands.modes[token]="PLAYFUL"
 assert(g.wands.hack_wand_basic() and not g.wands.hack_wand_developer() and r.slot>=0)
 await drag_donut(r)
 assert(r.size==1. and p._reachable(r))
 var at:Vector3=r.body.global_position
 g.select_tool("time-button");await frames(hz/2);await _quiet()
 var before:float=g.world_clock.world_seconds
 f.rng.seed=1234
 assert(f.begin_with_episodes());await frames(10)
 print("DONUT START mode=",f.nap_episodes.mode," goal=",f.nap_episodes.goal," actor=",w.player.global_position," donut=",r.body.global_position)
 await _absent_elapsed(f)
 print("DONUT END ",f.last_episode," size ",r.size," current ",r.size_current," requested ",f.nap_episodes.donut_requested," failed ",f.nap_episodes.donut_failed," actor ",w.player.global_position," target ",r.body.global_position)
 assert(f.result=="COMPLETED" and absf(f.end_seconds-before-60.)<=.035 and f.last_episode=="GIANT_DONUT",str([f.last_episode,f.nap_episodes.mode,f.nap_episodes.donut_failed]))
 assert(r.body.get_rid()==fid and r.model==model and p.records.size()==count and w.player.get_rid()==hero_rid)
 assert(r.size>=1.6 and not p.size_busy(r) and r.collider.shape.size.distance_to(r.base_box*float(r.size))<.003 and r.body.global_position.distance_to(at)<.35 and r.slot<0)
 assert(r.portions==1 and r.effects.is_empty() and not g.luna_nap.active() and g.active_tool=="time-button")
 await shot("01-real-giant-donut-return")
 await _quiet()
 # Make the same donor small again through the player's real physical
 # editor. Now a second hour with no hack-capable wand has a valid small
 # donut but no authority. It must not resize or manufacture anything.
 g.select_tool("wand");await frames(3)
 var offset:Vector3=r.body.global_position-w.player.global_position
 w.girl.rotation.y=atan2(offset.x,offset.z)
 var ui:Node=g.hud
 var point:Vector2=w.camera.unproject_position(r.body.global_position)
 motion(point);tap(KEY_E);await frames(ceili(hz*1.2))
 assert(ui.editor.visible and ui.editor.id=="DONUT")
 ui.editor.controls.size.value=1.
 click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(hz*2)
 assert(not ui.editor.visible and r.size==1. and not p.size_busy(r))
 g.select_tool("time-button");await frames(hz/2);await _quiet()
 g.wands.modes[token]="ORDINARY"
 assert(not g.wands.hack_wand_basic())
 f.rng.seed=1234
 assert(f.begin_with_episodes());await _absent_elapsed(f)
 assert(f.result=="COMPLETED" and f.last_episode!="GIANT_DONUT" and r.size==1. and r.body.get_rid()==fid and p.records.size()==count)
 g.wands.modes[token]="DEVELOPER"
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual GIANT_DONUT using carried wand authority and physical size, retained IDs, no spawned donor, true world hour ",hz," shell=",shell_mode);quit()
