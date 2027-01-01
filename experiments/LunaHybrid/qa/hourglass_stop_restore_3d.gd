extends "res://qa/hybrid_hourglass.gd"
const Session=preload("res://shell/session_3d.tscn")
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
func quiet_state(core:RefCounted)->Dictionary:
 for i in hz*5:
  var data:Dictionary=core.capture()
  if not data.is_empty() and not core._validate(data,false).is_empty():return data
  await frames(1)
 assert(false,"STOP restore quiet state rejected: "+core.last_rejection)
 return {}
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_STOP_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://hourglass_stop_qa_%s_%s.cfg"%[hz,get_script().resource_path.get_file()]
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2)
 g=w.gameplay;ui=g.hud;fox=g.foxes.MEADOWS_FOX
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 var i:=0
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("ai_enabled",false);b.capture();await frames(2)
  var p:Vector3=w.player.position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.15
  p.y=w.stage.height_at(Vector2(p.x,p.z),-4.);assert(b.release_at(p));i+=1
 g.select_tool("hourglass");await frames(hz*3)
 var core:RefCounted=g.world_history.restore_core
 var normal:Dictionary=await quiet_state(core)
 var edge:Vector2=ui.hud.hourglass_arc_point(.1);var beyond:Vector2=ui.hud.hourglass_secret_point(-1)
 button(edge,true);motion(beyond);button(beyond,false);await frames(5)
 assert(g.world_clock.scale()==0. and fox.freeze)
 var stopped:Dictionary=await quiet_state(core);var rid:RID=fox.get_rid()
 assert(stopped.clock.rate==0. and stopped.clock.effective==0. and stopped.clock.luna_base==0.)
 assert(core.restore(normal),core.last_rejection);await frames(4)
 assert(fox.get_rid()==rid and not fox.freeze and g.world_clock.scale()==1.)
 assert(core.restore(stopped),core.last_rejection);await frames(4)
 assert(fox.get_rid()==rid and fox.freeze and StopMotion.owns(fox) and g.world_clock.scale()==0.)
 var p:Vector3=fox.global_position;var t:float=g.world_clock.world_seconds;await seconds(.5)
 assert(fox.global_position.distance_to(p)<.001 and g.world_clock.world_seconds==t)
 await rate(1.);assert(not fox.freeze and fox.get_rid()==rid)
 # Install a real F6-shaped notebook timer through the ordinary paused panel.
 g.select_tool("laptop");await frames(3);tap(KEY_ENTER);await frames(hz*3)
 assert(g.notebook.owns_pause and paused)
 click(g.notebook.panel.new_button.get_global_rect().get_center());await frames(3)
 var source:='NAME "STOP Clock"\nBIND RED = "%s"\nON NOTEBOOK\n\nEVERY 3 SECONDS\n    RED.SPEED + 0.1\nEND'%fox.entity_id
 g.notebook.panel.code.text=source;click(g.notebook.panel.create_button.get_global_rect().get_center());await process_frame
 assert(g.notebook.programs.size()==1)
 tap(KEY_ESCAPE);await frames(3);assert(not paused)
 g.select_tool("hourglass");await frames(3)
 button(edge,true);motion(beyond);button(beyond,false);await frames(3)
 assert(g.world_clock.scale()==0. and g.tool_is_carried("laptop"))
 var program:Dictionary=g.notebook.programs.values()[0];var timers:Dictionary=program.timers.duplicate(true);var jobs:int=program.executions
 await seconds(3.2)
 assert(program.timers==timers and program.executions==jobs)
 await rate(1.);await seconds(3.2);assert(program.executions>jobs)
 print("PASS STOP quiet transactional restore both directions, actual native identity and release, real paused notebook timer; ",hz);quit()
