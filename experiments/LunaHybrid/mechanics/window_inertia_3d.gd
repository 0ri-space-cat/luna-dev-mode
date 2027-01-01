extends RefCounted
## The authored F6 window acceleration law, sampled at physical ticks,
## not mouse event frequency. The 3D projection turns screen impulses into
## ground-plane world velocities. Only true title movement reaches this.
const Law=preload("res://mechanics/window_jolt_law.gd")
const SPEED_CAP:=Law.SPEED_CAP
const JOLT_CAP:=Law.JOLT_CAP
var host:Control
var pending:=Vector2.ZERO
var speed:=Vector2.ZERO
var last_world_jolt:=Vector3.ZERO
var applied_count:=0
var dizzy:Node3D
func setup(owner:Control):host=owner
func add_title_motion(delta:Vector2):
 if delta.is_finite():pending+=delta
func reset():
 pending=Vector2.ZERO;speed=Vector2.ZERO;last_world_jolt=Vector3.ZERO
func active()->bool:return pending.length_squared()>.001 or speed.length_squared()>4.
func permitted()->bool:
 if not is_instance_valid(host) or not is_instance_valid(host.world):return false
 var w:Node=host.world;var g:Node=w.gameplay
 if not is_instance_valid(g) or not is_instance_valid(w.lake):return false
 return host.display_mode==host.WINDOWED and host.desktop_unlocked() and not host.minimized and not host.resizing and not host.desktop.is_menu_open() and not host.get_tree().paused and not g.modal() and g.health>0. and not g.door_runtime.busy() and not g.portals.player_transit.active() and not g.direct_hack.busy() and not g.hud.map_drag.busy() and not g.pockets.busy() and not g.camera_runtime.released_luna and not w.stage.underlayer_visible
func _floor_point(screen:Vector2)->Vector3:
 var w:Node=host.world;var cam:Camera3D=w.camera
 var ray:=cam.project_ray_normal(screen)
 var origin:=cam.project_ray_origin(screen)
 var result:Variant=Plane(Vector3.UP,0.).intersects_ray(origin,ray)
 return result if result is Vector3 else Vector3.INF
func projected_jolt(pixels:Vector2)->Vector3:
 var mid:Vector2=Vector2(host.game_viewport.size)*.5
 var a:=_floor_point(mid);var b:=_floor_point(mid+pixels)
 if not a.is_finite() or not b.is_finite():return Vector3.ZERO
 # 240 authoring pixels per second is a physical reference ceiling,
 # independent of the current render/window scale and camera zoom.
 var dv:=b-a;dv.y=0.
 return dv.limit_length(JOLT_CAP*host.world.Stage.UNIT/maxf(.25,host.world.Stage.S))
func step(dt:float):
 if not permitted() or not is_finite(dt) or dt<=0.:reset();return
 var motion:=pending;pending=Vector2.ZERO
 var next:=Law.sample(speed,motion,dt)
 var jolt:Vector2=Law.jolt(speed,next);speed=next
 last_world_jolt=Vector3.ZERO
 if jolt.length()<=2.:return
 last_world_jolt=projected_jolt(jolt.limit_length(JOLT_CAP))
 if last_world_jolt.length_squared()<.00001:return
 _apply(last_world_jolt)
 applied_count+=1
func sensitivity(mass_value:float,grounded:bool)->float:
 return (1. if grounded else .65)/sqrt(clampf(mass_value,.35,30.))
func _same_region(body:Node3D)->bool:
 if is_instance_valid(host.world.temporal_realm) and host.world.temporal_realm.realm.active:return false
 return is_instance_valid(body) and not body.is_queued_for_deletion() and body.is_visible_in_tree() and (body.global_position.x>20.)==host.world.lake.inside
func _delta(v:Vector3,jolt:Vector3,mass_value:float,grounded:bool)->Vector3:
 # Add only the incremental window velocity. Maintain a faster existing
 # launch instead of clamping unrelated real physics.
 var planar:=Vector3(v.x,0.,v.z)
 var cap:=maxf(2.8,planar.length())
 return (planar+jolt*sensitivity(mass_value,grounded)).limit_length(cap)-planar
func _apply(jolt:Vector3):
 var w:Node=host.world;var g:Node=w.gameplay
 if not is_instance_valid(dizzy):
  dizzy=preload("res://mechanics/window_dizzy_fx_3d.gd").new();w.add_child(dizzy);dizzy.setup(w)
 if not (is_instance_valid(w.temporal_realm) and w.temporal_realm.escaping()) and not w.player.has_meta("alchemy_sink_active") and not w.player_outside and g.world_clock.luna_scale()>0. and not g.ride.busy() and not g.hand_carry.busy():
  if w.window_slide.add(_delta(w.window_slide.velocity,jolt,g.luna_effective_mass(),w.player.is_on_floor()),w.player,w.girl,w.stage):
   g.cancel_pointer();g.click_goal=Vector3.INF;g.click_run=false;g.magic_held=false;w.jump_queued=false;w.magic_jump_kind=-1
 if g.world_clock.simulation_scale()<=0.:return
 for b:RigidBody3D in g.foxes.values():
  if not _same_region(b) or b.stored or b.held or b.hand_carried or b.mounted or b.freeze or b.portal_pending() or b.in_stasis() or b.frozen>0. or b.earth_encased or b.has_meta("flora_rooted") or b.has_meta("water_bubble") or not bool(b.get_parameter("alive")):continue
  var dv:=_delta(b.sim_velocity(),jolt,b.mass,b.grounded)
  if dv.is_zero_approx():continue
  b.take_window_jolt(dv)
 for c:CharacterBody3D in w.lake.clones.values():
  if not _same_region(c) or c.portal_in_transit or c.in_stasis() or c.action=="BIRTH" or g.direct_hack.dragging_subject(c):continue
  c.window_slide.add(_delta(c.window_slide.velocity,jolt,1.,c.is_on_floor()),c,c.girl,w.stage)
 # Only already-materialized real, loose, movable objects. Never create
 # records, drag anchored doors, stored items or an object in a flight.
 for id:String in g.inventory.records:
  var r:Dictionary=g.inventory.records[id];var b:RigidBody3D=r.body
  if id=="luna-door" or r.carried or not _same_region(b) or b.freeze or b.collision_layer!=4 or r.model.get_parent()!=b:continue
  _item(r,b,jolt,g.inventory._grounded(r))
 for id:String in g.pockets.records:
  var r:Dictionary=g.pockets.records[id];var b:RigidBody3D=r.body
  if r.slot>=0 or not _same_region(b) or b.freeze or b.collision_layer!=4 or r.model.get_parent()!=b or g.pockets.pickup_flight.get("id","")==id or g.pockets.eating.get("id","")==id:continue
  _item(r,b,jolt,g.inventory._grounded(r))
func _item(r:Dictionary,b:RigidBody3D,jolt:Vector3,grounded:bool):
 var pace:float=r.pace
 if pace<=0.:return
 var dv:=_delta(b.linear_velocity/pace,jolt,b.mass,grounded)
 if dv.is_zero_approx():return
 b.sleeping=false;b.apply_central_impulse(dv*b.mass*pace)
