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
 # With Luna stopped too, the only clock must still be recoverable after
 # an actual catalog icon drop: original F6 reachable suspended pickup.
 var inv:Node=g.inventory;var glass:Dictionary=inv.record("hourglass");var glass_rid:RID=glass.body.get_rid()
 tap(KEY_TAB);await frames(2);assert(ui.hud.wheel_open)
 click(ui.hud.screen(ui.hud.wheel_center()));await frames(2);assert(ui.hud.catalog_open)
 var index:int=ui.hud.catalog_tools().find("hourglass");assert(index>=0)
 var size:Vector2=w.get_viewport().get_visible_rect().size
 var tile:Rect2=ui.hud.catalog_tile(index)
 var from:Vector2=size*.5+(tile.position+Vector2(tile.size.x*.5,43.)-ui.hud.DESIGN*.5)*ui.hud.vitals_scale(size)
 var target:=Vector2.INF
 for radius:float in [.85,1.05,1.25]:
  for n:int in 16:
   var p:Vector3=w.player.global_position+Vector3(cos(n*TAU/16.),0.,sin(n*TAU/16.))*radius
   p.y=w.stage.height_at(Vector2(p.x,p.z),-4.);var screen:Vector2=w.camera.unproject_position(p)
   var at:Vector3=inv._surface("hourglass",screen)
   if at.is_finite() and (at+Vector3.UP*.16).distance_to(w.player.global_position)<1.50:target=screen;break
  if target.is_finite():break
 assert(target.is_finite())
 motion(from,false);button(from,true);motion(target,true);await frames(3);assert(inv.dragging_id=="hourglass")
 button(target,false);await frames(3)
 assert(not inv.carried("hourglass") and glass.body.get_rid()==glass_rid and StopMotion.owns(glass.body) and glass.body.freeze and not inv._grounded(glass))
 await shot("04-stopped-hourglass-native-suspended-drop")
 await UtilityFixture.pickup(self,"hourglass")
 assert(glass.body.get_rid()==glass_rid and not StopMotion.held(glass.body) and g.world_clock.scale()==0.)
 # A valid floor placement whose elevated UI release would exceed Luna's
 # actual reach is refused rather than strand the only recovery control.
 var unsafe:=Vector2.INF
 for radius:float in [1.45,1.48,1.50,1.52,1.55,1.58]:
  for n:int in 48:
   var p:Vector3=w.player.global_position+Vector3(cos(n*TAU/48.),0.,sin(n*TAU/48.))*radius
   p.y=w.stage.height_at(Vector2(p.x,p.z),-4.);var screen:Vector2=w.camera.unproject_position(p)
   var at:Vector3=inv._surface("hourglass",screen)
   if at.is_finite() and (at+Vector3.UP*.16).distance_to(w.player.global_position)>1.605:
    var sweep:=PhysicsShapeQueryParameters3D.new();sweep.shape=glass.collider.shape;sweep.transform=Transform3D(Basis.IDENTITY,at);sweep.collision_mask=1|2|4|8;sweep.exclude=[glass_rid];sweep.motion=Vector3.UP*.16
    var clear:PackedFloat32Array=w.get_world_3d().direct_space_state.cast_motion(sweep)
    if clear.size()==2 and clear[0]>=.997:unsafe=screen;break
  if unsafe.is_finite():break
 assert(unsafe.is_finite())
 tap(KEY_TAB);await frames(2);click(ui.hud.screen(ui.hud.wheel_center()));await frames(2);assert(ui.hud.catalog_open)
 motion(from,false);button(from,true);motion(unsafe,true);await frames(3);assert(inv.dragging_id=="hourglass")
 button(unsafe,false);await frames(3)
 assert(inv.carried("hourglass") and inv.last_rejection=="stopped_reach" and not glass.body.visible and ui.hud.returning_drag_item=="TOOL_PREVIEW/hourglass")
 await seconds(.3)
 if ui.hud.catalog_open:tap(KEY_ESCAPE);await frames(3)
 g.select_tool("hourglass");await frames(3)
 var p:Vector3=fox.global_position;var t:float=g.world_clock.world_seconds;await seconds(.5)
 assert(fox.global_position.distance_to(p)<.001 and g.world_clock.world_seconds==t)
 await rate(1.);assert(not fox.freeze and fox.get_rid()==rid)
 # Install a real F6-shaped notebook timer through the ordinary paused panel.
 g.select_tool("laptop");await frames(3);tap(KEY_ENTER);await frames(hz*3)
 assert(g.notebook.owns_pause and paused)
 click(g.notebook.panel.new_button.get_global_rect().get_center());await frames(3)
 var source:='NAME "STOP Clock"\nBIND RED = "%s"\nON NOTEBOOK\n\nEVERY 3 SECONDS\n    RED.SPEED + 0.1\nEND'%fox.entity_id
 var ed:Control=g.notebook.panel.editor_view
 click(ed.controls.code.get_global_rect().get_center());await frames(3);ed.editor.text=source;ed.editor.text_changed.emit();await frames(3)
 assert(not ed.install_button.disabled,ed.editor.text);click(ed.install_button.get_global_rect().get_center());await process_frame
 assert(g.notebook.programs.size()==1)
 tap(KEY_ESCAPE);await frames(3);assert(not paused)
 g.select_tool("hourglass");await frames(3)
 button(edge,true);motion(beyond);button(beyond,false);await frames(3)
 assert(g.world_clock.scale()==0. and g.tool_is_carried("laptop"))
 var program:Dictionary=g.notebook.programs.values()[0];var timers:Dictionary=program.timers.duplicate(true);var jobs:int=program.executions
 await seconds(3.2)
 assert(program.timers==timers and program.executions==jobs)
 await rate(1.);await seconds(3.2);assert(program.executions>jobs)
 print("PASS STOP quiet transactional restore both directions, actual native identity and release, real paused notebook timer and safe original showcase STOP drop/retrieval; ",hz);quit()
