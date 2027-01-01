extends "res://qa/hybrid_hourglass.gd"
const Session=preload("res://shell/session_3d.tscn")
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_STOP_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://hourglass_stop_guards_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;ui=g.hud;fox=g.foxes.MEADOWS_FOX
 for body:RigidBody3D in g.foxes.values():body.capture()
 await put_fox_at(Stage.ground_point(Vector2(725,455)));await frames(hz)
 assert(fox.grounded and fox.begin_earth_encase());fox.begin_portal_route()
 assert(fox.earth_encased and fox.freeze and not fox.portal_pending())
 fox.end_earth_encase();assert(not fox.freeze and not fox.earth_encased)
 # A real native portal custody, then explicit test-only overlap fault
 # reproduces the cleanup guard without adding an impossible player action.
 var at:Vector3=fox.global_position;fox.begin_portal_route();assert(fox.portal_pending() and fox.freeze)
 fox.earth_encased=true;fox.end_earth_encase()
 assert(fox.portal_pending() and fox.freeze and not fox.earth_encased)
 fox.finish_portal_route(at,Vector3.ZERO);await frames(3);assert(not fox.portal_pending() and not fox.freeze)
 fox.capture()
 var food:Dictionary=g.pockets.records.DONUT;var anchor:=Vector3.INF
 for radius:float in [.85,1.05,1.25]:
  for n:int in 16:
   var p:Vector3=w.player.global_position+Vector3(cos(n*TAU/16.),0.,sin(n*TAU/16.))*radius;p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)
   anchor=g.pockets._floor_anchor(food,p)
   if anchor.is_finite():break
  if anchor.is_finite():break
 assert(anchor.is_finite());g.pockets._place(food,anchor);var b:RigidBody3D=food.body;var rid:RID=b.get_rid();await frames(hz)
 assert(g.pockets._reachable(food))
 g.select_tool("hourglass");await frames(3);await rate(.1)
 b.linear_velocity=Vector3(0.,.4,0.)
 assert(g.pockets._reachable(food),str([b.linear_velocity,food.pace])) # native .4 accepted, canonical 4 is not the formerly approved gate
 b.linear_velocity=Vector3.ZERO;await rate(8.)
 b.linear_velocity=Vector3(0.,.9,0.)
 assert(not g.pockets._reachable(food),str([b.linear_velocity,food.pace])) # native .9 rejected, canonical .1125 would wrongly accept
 var edge:Vector2=ui.hud.hourglass_arc_point(.1);var beyond:Vector2=ui.hud.hourglass_secret_point(-1)
 button(edge,true);motion(beyond);button(beyond,false);await frames(3)
 assert(g.world_clock.scale()==0. and StopMotion.owns(b) and b.freeze and g.pockets._reachable(food))
 await rate(1.);assert(not b.freeze and b.get_rid()==rid)
 print("PASS unchanged positive native pickup thresholds .1x/8x, real earth/portal custody guard, exact STOP lease and same body release; ",hz);quit()
