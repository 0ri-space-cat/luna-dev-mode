extends "res://qa/notebook_control_flow_3d.gd"
# Actual public Hourglass secret gesture, not a direct clock assignment.
func pointer(at:Vector2,down:Variant=null):
 if down==null:
  var m:=InputEventMouseMotion.new();m.position=at;m.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(m,true)
 else:
  var e:=InputEventMouseButton.new();e.position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=bool(down);root.push_input(e,true)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_STOP_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://luna_qa_notebook_stop_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;panel=g.notebook.panel
 var fox:Node=g.foxes.MEADOWS_FOX;var turtle:Node
 for b in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="turtle":turtle=b
 assert(turtle!=null)
 var ids:Array=[fox.get_instance_id(),fox.get_rid(),turtle.get_instance_id(),turtle.get_rid()];var speed:=float(fox.get_parameter("speed"));var mass:=float(fox.get_parameter("mass"));var turtle_mass:=float(turtle.get_parameter("mass"))
 await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3)
 await new_doc('NAME "Ожидание после прыжка"\nBIND FOX = "%s"\nON NOTEBOOK\nWHEN LUNA.JUMP\n FOX.MASS + 0.1\n WAIT 3 SECONDS\n FOX.MOVE_SPEED + 0.2\nEND'%fox.entity_id)
 await new_doc('NAME "Таймер мира"\nBIND SHELL = "%s"\nON NOTEBOOK\nEVERY 3 SECONDS\n SHELL.MASS + 0.1\nEND'%turtle.entity_id)
 assert(g.notebook.programs.size()==2);await shot("01-original-wait-and-timer-programs")
 var waiting_program:Dictionary=g.notebook.programs[1];var timer_program:Dictionary=g.notebook.programs[2]
 tap(KEY_ESCAPE);await frames(3);tap(KEY_SPACE);await frames(hz/4)
 assert(g.notebook.waiting.size()==1 and waiting_program.executions==1 and timer_program.executions==0 and absf(float(fox.get_parameter("mass"))-mass-.1)<.01)
 await select_tool("hourglass");var hud:Control=g.hud.hud
 var edge:Vector2=hud.hourglass_arc_point(.1);var beyond:Vector2=hud.hourglass_secret_point(-1)
 pointer(edge,true);pointer(beyond);pointer(beyond,false);await frames(3)
 assert(g.world_clock.scale()==0. and g.world_clock.simulation_scale()==0.)
 var before:=float(g.notebook.waiting.values()[0].remaining);var elapsed:=float(timer_program.timers[0]);var clock:float=g.world_clock.world_seconds
 await frames(hz*4)
 assert(g.notebook.waiting.size()==1 and g.notebook.waiting.values()[0].remaining==before and timer_program.timers[0]==elapsed and g.world_clock.world_seconds==clock)
 assert(waiting_program.executions==1 and timer_program.executions==0 and is_equal_approx(float(fox.get_parameter("speed")),speed) and is_equal_approx(float(turtle.get_parameter("mass")),turtle_mass));await shot("02-real-stop-holds-wait-and-clock")
 click(hud.hourglass_arc_point(1.));await frames(3);assert(g.world_clock.scale()==1.)
 await frames(ceili(maxf(before,3.-elapsed)*hz)+hz/4)
 assert(g.notebook.waiting.is_empty() and waiting_program.executions==1 and timer_program.executions==1)
 assert(absf(float(fox.get_parameter("mass"))-mass-.1)<.01 and absf(float(fox.get_parameter("speed"))-speed-.2)<.01 and absf(float(turtle.get_parameter("mass"))-turtle_mass-.1)<.01)
 assert(ids==[fox.get_instance_id(),fox.get_rid(),turtle.get_instance_id(),turtle.get_rid()]);await shot("03-real-resume-exacts-once")
 await frames(hz/2);assert(waiting_program.executions==1 and timer_program.executions==1 and g.notebook.waiting.is_empty())
 print("PASS actual STOP preserves pending WAIT and timer world phase, normal pointer resume exactly once, same native bodies ",hz);quit()
