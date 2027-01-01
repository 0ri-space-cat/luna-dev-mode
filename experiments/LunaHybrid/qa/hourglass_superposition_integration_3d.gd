extends "res://qa/notebook_control_stop_3d.gd"
const Stage=preload("res://world/hybrid_stage.gd")
func right_secret():
 var h:Control=g.hud.hud;var edge:Vector2=h.hourglass_arc_point(8.);var beyond:Vector2=h.hourglass_secret_point(1)
 pointer(edge,true);pointer(beyond);pointer(beyond,false);await frames(3)
 assert(g.world_clock.superposition_active() and g.world_clock.scale()==8.)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_STOP_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://luna_qa_notebook_superposition_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;panel=g.notebook.panel
 var fox:Node=g.foxes.MEADOWS_FOX;var turtle:Node
 for b in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="turtle":turtle=b
 assert(turtle!=null)
 var remote:Dictionary=g.inventory.record("remote");var anchor:Vector3=Vector3.INF
 for i in 12:
  var pt:Vector3=Stage.ground_point(Vector2(550.+i*12.,500.));pt.y=w.stage.height_at(Vector2(pt.x,pt.z),-4.)
  if not w.stage.is_walkable(pt):continue
  var beside:Vector3=pt+Vector3.BACK*.58;beside.y=w.stage.height_at(Vector2(beside.x,beside.z),-4.)
  if not w.stage.is_walkable(beside):continue
  w.player.position=beside+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(4)
  anchor=g.inventory.floor_anchor("remote",pt,1.6)
  if anchor.is_finite():break
 assert(anchor.is_finite());g.inventory.commit_ground("remote",anchor,true);assert(not remote.carried)
 var body:RigidBody3D=remote.body;var rid:RID=body.get_rid();var hero:RID=w.player.get_rid();var fox_rid:RID=fox.get_rid();await frames(hz*2)
 assert(body.global_basis.y.dot(Vector3.UP)>.85 and body.has_method("reset_rest"))
 var speed:=float(fox.get_parameter("speed"));var mass:=float(turtle.get_parameter("mass"))
 await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3)
 await new_doc('NAME "Пауза за пределами мира"\nBIND RED = "%s"\nON NOTEBOOK\nWHEN LUNA.JUMP\n RED.MASS + 0.1\n WAIT 12 SECONDS\n RED.MOVE_SPEED + 0.2\nEND'%fox.entity_id)
 await new_doc('NAME "Таймер мира"\nBIND SHELL = "%s"\nON NOTEBOOK\nEVERY 12 SECONDS\n SHELL.MASS + 0.1\nEND'%turtle.entity_id)
 var waiter:Dictionary=g.notebook.programs[1];var timer:Dictionary=g.notebook.programs[2]
 tap(KEY_ESCAPE);await frames(3);w.player.global_position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 assert(w.player.is_on_floor());tap(KEY_SPACE);await frames(hz/4)
 assert(g.notebook.waiting.size()==1 and waiter.executions==1 and timer.executions==0,"waiting=%s executions=%s timer=%s floor=%s"%[g.notebook.waiting.size(),waiter.executions,timer.executions,w.player.is_on_floor()])
 await select_tool("hourglass");assert(g.world_clock.affects_luna)
 var before:float=g.notebook.waiting.values()[0].remaining;var phase:float=timer.timers[0];var tick:float=g.world_clock.world_seconds
 await right_secret();var realm:Node3D=w.temporal_realm
 while g.world_clock.world_seconds-tick<2.5:await physics_frame
 assert(g.notebook.waiting.size()==1 and before-float(g.notebook.waiting.values()[0].remaining)>2. and float(timer.timers[0])-phase>2.)
 Input.action_press("walk_right")
 for i in 20:
  if realm.escaping():break
  await physics_frame
 Input.action_release("walk_right");assert(realm.escaping())
 for i in 300:
  if realm.realm.active and not realm.escaping():break
  await physics_frame
 assert(realm.realm.active and body.get_rid()==rid and body.freeze and fox.get_rid()==fox_rid and w.player.get_rid()==hero)
 var exact_wait:float=g.notebook.waiting.values()[0].remaining;var exact_timer:float=timer.timers[0];var exact_clock:float=g.world_clock.world_seconds;var exact_pose:Transform3D=body.global_transform
 await frames(hz/2);tap(KEY_SPACE);await frames(hz)
 assert(g.notebook.waiting.size()==1 and g.notebook.waiting.values()[0].remaining==exact_wait and timer.timers[0]==exact_timer and g.world_clock.world_seconds==exact_clock and body.global_transform==exact_pose and body.get_rid()==rid and body.freeze)
 assert(waiter.executions==1 and timer.executions==0 and float(fox.get_parameter("speed"))==speed and float(turtle.get_parameter("mass"))==mass)
 await shot("01-actual-void-freezes-clock-and-ground-item")
 tap(KEY_HOME);await frames(3)
 assert(not realm.realm.active and not body.freeze and body.get_rid()==rid and w.player.get_rid()==hero and fox.get_rid()==fox_rid and body.global_position.distance_to(exact_pose.origin)<.08)
 await frames(ceili(maxf(exact_wait,12.-exact_timer)*hz)+hz/4)
 assert(g.notebook.waiting.is_empty() and waiter.executions==1 and timer.executions==1 and absf(float(fox.get_parameter("speed"))-speed-.2)<.01 and absf(float(turtle.get_parameter("mass"))-mass-.1)<.01 and body.get_rid()==rid and body.global_basis.y.dot(Vector3.UP)>.85)
 await shot("02-actual-home-resumes-original-clock-and-rest-body")
 print("PASS native Superposition advances Crystal at 8x, White Void freezes WAIT/timer and actual item pose/RIDs, Home resumes exactly once at 1x; ",hz);quit()
