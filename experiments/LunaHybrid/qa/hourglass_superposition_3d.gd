extends "res://qa/hybrid_hourglass.gd"
const Session=preload("res://shell/session_3d.tscn")
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
func right_secret():
 var edge:Vector2=ui.hud.hourglass_arc_point(8.);var beyond:Vector2=ui.hud.hourglass_secret_point(1)
 button(edge,true);motion(beyond);button(beyond,false);await frames(3)
 assert(g.world_clock.scale()==8. and g.world_clock.superposition_active() and ui.hud.hourglass_secret_side()==1)
func stop_secret():
 var edge:Vector2=ui.hud.hourglass_arc_point(.1);var beyond:Vector2=ui.hud.hourglass_secret_point(-1)
 button(edge,true);motion(beyond);button(beyond,false);await frames(3)
 assert(g.world_clock.scale()==0. and not g.world_clock.superposition_active() and ui.hud.hourglass_secret_side()==-1)
func place_roster():
 w.player.global_position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 for b:RigidBody3D in g.foxes.values():b.capture()
 await frames(3)
 var i:=0
 for b:RigidBody3D in g.foxes.values():
  var placed:=false
  for attempt in 24:
   var angle:=i*TAU/3.+TAU*attempt/24.
   var at:Vector3=w.player.global_position+Vector3(cos(angle),0.,sin(angle))*1.18
   at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
   if not w.stage.is_walkable(at) or w.stage.in_water(at) or not b.can_place(at,b.size_current):continue
   if b.release_at(at):placed=true;break
  assert(placed,"fixture cannot release %s at actual clear native point"%b.entity_id)
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",true);i+=1
  await frames(3)
 await frames(hz)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_SUPERPOSITION_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://hourglass_superposition_qa_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;ui=g.hud;fox=g.foxes.MEADOWS_FOX
 for b:RigidBody3D in g.foxes.values():b.capture()
 g.select_tool("hourglass");await frames(3);await open_affects(false);await place_roster()
 var clock:RefCounted=g.world_clock;var temporal:Node3D=w.temporal_realm
 temporal.rng.seed=34187;temporal.realm.rng.seed=1742
 var normal:Vector2=ui.hud.hourglass_arc_point(1.);var beyond:Vector2=ui.hud.hourglass_secret_point(1)
 button(normal,true);motion(beyond);button(beyond,false);await frames(3)
 assert(clock.scale()==8. and not clock.superposition_active() and ui.hud.hourglass_secret_side()==0)
 await rate(1.);await seconds(2.1)
 var h:Node=g.world_history;var past:Dictionary=h.checkpoint(.1);var count:int=h.count()
 assert(not past.is_empty())
 await right_secret();var id:RID=fox.get_rid();var start:float=g.physics_clock;var day:float=clock.day_minute;var sim:float=clock.world_seconds;var idle:float=w.clock
 await seconds(.55)
 var elapsed:float=g.physics_clock-start
 assert(absf(fposmod(clock.day_minute-day,1440.)-elapsed*300.)<.08 and absf(clock.world_seconds-sim-elapsed*8.)<.2 and absf(w.clock-idle-elapsed*3.)<.05)
 assert(temporal.subjects.has(fox.entity_id) and temporal.subjects[fox.entity_id].jumps>=2 and fox.get_rid()==id and fox.has_meta(&"temporal_discrete"),str(temporal.subjects))
 assert(temporal.echoes.has(fox.entity_id) and temporal.echoes[fox.entity_id].size()==3)
 var visible_echoes:=0
 for ghost:Node3D in temporal.echoes[fox.entity_id]:
  assert(ghost.get_script()==null and ghost.has_meta(&"temporal_projection_only") and not ghost is PhysicsBody3D)
  if ghost.visible:visible_echoes+=1
 assert(visible_echoes>0)
 await shot("01-original-right-detent-native-echoes")
 assert(h.count()<=count and h.restore_core.capture().is_empty() and not h.restore_checkpoint(past) and h.last_restore_rejection=="superposition")
 var at:Vector3=w.player.global_position
 Input.action_press("walk_forward");await seconds(.35);Input.action_release("walk_forward")
 assert(w.player.global_position.distance_to(at)>.15 and not temporal.busy() and clock.luna_scale()==1.)
 # Canceled adjustment retains the actual special state and marker.
 button(beyond,true);motion(normal);tap(KEY_ESCAPE);await frames(3);assert(clock.superposition_active() and ui.hud.hourglass_secret_side()==1)
 await stop_secret();assert(temporal.subjects.is_empty() and temporal.echoes.is_empty() and StopMotion.owns(fox) and fox.freeze)
 await rate(1.);assert(not fox.freeze and fox.get_rid()==id)
 # Now actual ordinary editor opts Luna into the right-overshoot escape.
 for b:RigidBody3D in g.foxes.values():b.capture()
 await open_affects(true);await place_roster()
 var fox_id:RID=fox.get_rid();var hero_id:RID=w.player.get_rid();var old_stage:Node3D=w.stage
 await right_secret()
 var home:Vector3=w.player.global_position;var fixed_cam:Transform3D=w.camera.global_transform;var frozen_calendar:float=clock.world_seconds
 Input.action_press("walk_forward")
 for i in 12:
  if temporal.escaping():break
  await physics_frame
 Input.action_release("walk_forward");assert(temporal.escaping() and not w.girl.visible and not g.hud.hud.visible)
 for i in 240:
  if temporal.escape_age>=.26:break
  await physics_frame
 assert(temporal.escape_age>=.24 and not temporal.realm.active and w.camera.global_transform==fixed_cam)
 await shot("02-original-real-escape-white-fade")
 for i in 280:
  if temporal.realm.active:break
  await physics_frame
 assert(temporal.realm.active and temporal.escape_age>=.50 and temporal.escape_age<.53 and w.stage==temporal.realm and g.hud.actor.location_id=="META_WHITE_VOID" and g.camera_runtime.region()=="META_WHITE_VOID" and w.player.get_rid()==hero_id and not clock.superposition_active() and clock.scale()==1. and not g.hud.hud.visible)
 assert(clock.world_seconds==frozen_calendar and fox.freeze and fox.get_rid()==fox_id and h.restore_core.capture(true).is_empty())
 var stopped_fox:Vector3=fox.global_position;var void_time:float=clock.world_seconds
 for i in 120:
  if not temporal.escaping():break
  await physics_frame
 assert(not temporal.escaping() and temporal.realm.active)
 await frames(hz/2);assert(w.player.is_on_floor() and w.girl.visible and temporal.realm.is_walkable(w.player.global_position))
 var landing:Vector3=w.player.global_position
 await shot("03-native-white-void-real-floor")
 Input.action_press("walk_right");await frames(hz/2);Input.action_release("walk_right")
 assert(w.player.global_position.distance_to(landing)>.2 and clock.world_seconds==void_time and fox.global_position==stopped_fox)
 tap(KEY_SPACE);await frames(6);assert(w.player.global_position.y>.12 and w.player.velocity.y>0.)
 await shot("04-native-white-void-real-jump")
 tap(KEY_HOME);await frames(3)
 assert(not temporal.realm.active and w.stage==old_stage and g.hud.actor.location_id=="MEADOWS" and g.camera_runtime.region()=="MEADOWS" and w.player.get_rid()==hero_id and w.player.global_position.distance_to(home)<.12 and clock.scale()==1. and g.hud.hud.visible and not fox.freeze and fox.get_rid()==fox_id)
 await shot("05-home-return-original-native-scene")
 print("PASS original superposition detent/calendar/3x idle, native safe discrete AI/three visual-only echoes, history gap/STOP, exact escape timeline and actual same-Luna White Void floor/walk/jump/Home; ",hz);quit()
