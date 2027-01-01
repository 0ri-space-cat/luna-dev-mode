extends Node
## First real F6 absence controller. The same player walks and jumps
## through the ordinary physical entry point while the actual world
## ticks; no teleport, fake hour, substitute avatar, or invented episode.
## The public time-button remains disabled pending full contract parity.
const Stage=preload("res://world/hybrid_stage.gd")
const DURATION:=60.
const MAX_WALL_MSEC:=45000
const MAX_STEPS:=18000
var g:Node
var w:Node
var subject:CharacterBody3D
var region:Node3D
var reset_id:=-1
var remaining:=0.
var elapsed_world:=0.
var start_seconds:=0.
var end_seconds:=0.
var end_minute:=0.
var result:="NONE"
var goal:=Vector3.INF
var previous:=Vector3.ZERO
var rest:=0.
var stuck:=0.
var hopped:=false
var tried_gate:=false
var gate:=false
var gates_crossed:=0
var walked_distance:=0.
var steps:=0
var max_delta:=0.
var started:=0
var watchdog:Timer
var cover:CanvasLayer
var rng:=RandomNumberGenerator.new()
var episodes_enabled:=false
var episode:=""
var last_episode:=""
func setup(game:Node):
 g=game;w=g.world;name="TimeForward3D"
 rng.randomize()
func active()->bool:return is_instance_valid(subject)
func _eligible()->bool:
 return active() and subject==w.player and g.health>0. and not w.player_outside and w.stage==region and reset_id==w.reset_count and g.active_tool=="time-button" and g.tool_is_carried("time-button") and not g.modal() and not g.world_clock.superposition_active() and not g.portals.player_transit.active() and not g.door_runtime.busy() and not g.ride.busy() and not g.hand_carry.busy() and not g.camera_runtime.released_luna and not g.direct_hack.dragging_player()
func begin()->bool:return _begin(false)
# The production button will use this explicit real episode controller.
# The independent core validation remains able to exercise pure walking.
func begin_with_episodes()->bool:return _begin(true)
func _begin(with_episodes:bool)->bool:
 if active() or w.profile_staging or get_tree().paused or not is_instance_valid(w.player) or not w.player.is_on_floor() or g.active_tool!="time-button" or not g.tool_is_carried("time-button") or w.player.has_meta("alchemy_sink_active") or w.player.has_meta("alchemy_ghost_active") or w.player.has_meta("alchemy_rooted") or w.player.has_meta("alchemy_ice_active") or not g.world_history.restore_core._quiet(true):return false
 var scene:Node=get_tree().current_scene
 if not is_instance_valid(scene) or (scene!=w and not scene.is_ancestor_of(w)):return false
 if not g.world_clock.begin_absence(DURATION):result="REFUSED";return false
 subject=w.player;region=w.stage;reset_id=w.reset_count
 remaining=DURATION;elapsed_world=0.;start_seconds=g.world_clock.world_seconds
 episodes_enabled=with_episodes;episode="";last_episode=""
 goal=Vector3.INF;previous=subject.global_position;rest=0.;stuck=0.;hopped=false;tried_gate=false;gate=false;gates_crossed=0;walked_distance=0.;steps=0;max_delta=0.;started=Time.get_ticks_msec();result="RUNNING"
 g.cancel_pointer();g.click_goal=Vector3.INF;g.click_run=false;g.magic_held=false;w.jump_queued=false;w.magic_jump_kind=-1
 watchdog=Timer.new();watchdog.process_mode=Node.PROCESS_MODE_ALWAYS;watchdog.ignore_time_scale=true;watchdog.wait_time=.1;add_child(watchdog);watchdog.timeout.connect(_watch);watchdog.start()
 if DisplayServer.get_name()!="headless":
  cover=CanvasLayer.new();cover.layer=71;add_child(cover)
  var shade:=ColorRect.new();shade.color=Color("#101426");shade.mouse_filter=Control.MOUSE_FILTER_STOP;cover.add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 return true
func _watch():
 if not active():
  if g.world_clock.absence_active():stop("INTERRUPTED")
  return
 if get_tree().paused:stop("INTERRUPTED")
 elif Time.get_ticks_msec()-started>MAX_WALL_MSEC:stop("BUDGET")
func stop(why:="INTERRUPTED"):
 if not active() and not g.world_clock.absence_active():return
 g.world_clock.end_absence()
 if is_instance_valid(watchdog):watchdog.stop();watchdog.queue_free()
 watchdog=null
 if is_instance_valid(cover):cover.hide();cover.queue_free()
 cover=null
 end_seconds=g.world_clock.world_seconds;end_minute=g.world_clock.day_minute
 last_episode=episode if why=="COMPLETED" and episode=="SOLO_NAP" and g.luna_nap.asleep() else ""
 episodes_enabled=false;episode=""
 result=why;subject=null;goal=Vector3.INF;gate=false
 if is_instance_valid(w.player):w.jump_queued=false;w.last_input=Vector2.ZERO
 g.click_goal=Vector3.INF;g.click_run=false
 remaining=0.
func pre_tick():
 if g.world_clock.absence_active() and not _eligible():stop()
func _exit_tree():
 if is_instance_valid(g):g.world_clock.end_absence()
func _planar(a:Vector3,b:Vector3)->float:return Vector2(a.x-b.x,a.z-b.z).length()
func _screen_distance(stage:Node3D,a:Vector3,b:Vector3)->float:
 return stage.source_point(Vector3(a.x,0.,a.z)).distance_to(stage.source_point(Vector3(b.x,0.,b.z)))
func _support(stage:Node3D,at:Vector3,shape:CapsuleShape3D,excluded:Array[RID])->bool:
 for offset:Vector3 in [Vector3.ZERO,Vector3.RIGHT*shape.radius*.80,Vector3.LEFT*shape.radius*.80,Vector3.FORWARD*shape.radius*.80,Vector3.BACK*shape.radius*.80]:
  var p:=at+offset
  if not stage.is_walkable(p):return false
  var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.13,p-Vector3.UP*.17,1|2|8);ray.exclude=excluded
  var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(ray)
  if hit.is_empty() or not hit.collider is StaticBody3D or hit.collider.has_meta("temporary_alchemy_support") or hit.normal.y<cos(w.player.floor_max_angle) or stage.in_water(hit.position) or absf(float(hit.position.y)-at.y)>.15:return false
 return true
func _dry_path(at:Vector3)->bool:
 if not at.is_finite():return false
 var from:Vector3=subject.global_position;var shape:CapsuleShape3D=w.collider.shape
 var excluded:Array[RID]=[subject.get_rid()]
 var samples:=maxi(1,ceili(_screen_distance(region,from,at)/9.))
 for i in range(1,samples+1):
  var p:=from.lerp(at,float(i)/samples)
  if not _support(region,p,shape,excluded):return false
 return g.spatial_wand._space(shape,at,excluded) and g.spatial_wand._clear_path(shape,from,at,excluded)
func _choose_goal()->Vector3:
 if not subject.is_on_floor():return Vector3.INF
 var origin:Vector3=subject.global_position
 var angle:=rng.randf_range(0.,TAU)
 # Canonical modest 90/65/40 px walks, projected onto real ground.
 for distance:float in [90.,65.,40.]:
  for i in 12:
   var a:=angle+TAU*i/12.
   var at:=origin+Vector3(cos(a)*distance*Stage.UNIT,0.,sin(a)*distance*Stage.UNIT/Stage.S)
   if _dry_path(at):return at
 return Vector3.INF
func _choose_gate():
 if tried_gate or not subject.is_on_floor():return
 var p:Vector3=w.lake.gate_point()
 if _screen_distance(region,subject.global_position,p)>=220.:return
 p.y=subject.global_position.y
 if not _dry_path(p):return
 tried_gate=true;gate=true;goal=p;previous=subject.global_position;stuck=0.;rest=0.
func _cross_gate()->bool:
 if not gate or not subject.is_on_floor() or not w.lake.near_gate() or _screen_distance(region,subject.global_position,goal)>22. or not _dry_path(goal):return false
 var destination:Node3D=w.lake.meadow if w.lake.inside else w.lake.cave
 var landing:Vector3=Stage.ground_point(w.lake.MEADOW_RETURN) if w.lake.inside else destination.ground_point(destination.ENTRY)
 var excluded:Array[RID]=[subject.get_rid()]
 if not _support(destination,landing,w.collider.shape,excluded) or not g.spatial_wand._space(w.collider.shape,landing+Vector3.UP*.1,excluded):return false
 if not w.lake.travel():return false
 region=w.stage;reset_id=w.reset_count;previous=subject.global_position
 gate=false;goal=Vector3.INF;stuck=0.;rest=.35;gates_crossed+=1
 return true
func drive(dt:float)->Vector2:
 if not active():return Vector2.ZERO
 if not _eligible():stop();return Vector2.ZERO
 if episodes_enabled and episode.is_empty() and remaining<=2.5 and remaining>0.:
  # First slow to a genuine stop. Only an actually safe floor pose is
  # allowed; a failed check delegates back to ordinary movement if unsafe.
  if Vector2(subject.velocity.x,subject.velocity.z).length()>.15:return Vector2.ZERO
  var duration:float=remaining*g.world_clock.luna_scale()/maxf(.001,g.world_clock.simulation_scale())+3.0
  if g.luna_nap.begin(duration):episode="SOLO_NAP";return Vector2.ZERO
 if g.luna_nap.active():return Vector2.ZERO
 if subject.has_meta("alchemy_sink_active") or subject.has_meta("alchemy_ice_active") or subject.has_meta("alchemy_rooted") or w.window_slide.knockdown.active() or not subject.is_on_floor():return Vector2.ZERO
 if elapsed_world>1.6 and remaining>1.4 and not gate:_choose_gate()
 if gate and _cross_gate():return Vector2.ZERO
 if rest>0.:rest=maxf(0.,rest-dt);return Vector2.ZERO
 if goal.is_finite():
  if _planar(subject.global_position,previous)<.00015:stuck+=dt
  else:stuck=0.
  var arrived:=_screen_distance(region,subject.global_position,goal)<=7.
  if arrived or stuck>(.55 if gate else .32):
   if arrived and not gate and not hopped and remaining>1.5:
    hopped=true;w.jump_queued=true;goal=Vector3.INF;stuck=0.;rest=rng.randf_range(.18,.48);return Vector2.ZERO
   if gate and arrived and not _cross_gate():gate=false
   gate=false;goal=Vector3.INF;stuck=0.
 if not goal.is_finite():
  goal=_choose_goal()
  if not goal.is_finite():rest=.25;return Vector2.ZERO
 previous=subject.global_position
 return Vector2(goal.x-subject.global_position.x,goal.z-subject.global_position.z).normalized()
func finish_tick(dt:float,before:Vector3,before_region:Node3D):
 if not active():return
 steps+=1;max_delta=maxf(max_delta,dt)
 # The real shared clock advances at the beginning of each physics tick.
 elapsed_world=g.world_clock.world_seconds-start_seconds
 remaining=maxf(0.,DURATION-elapsed_world)
 if before_region==region:walked_distance+=_planar(before,subject.global_position)
 if not _eligible():stop();return
 if steps>MAX_STEPS or Time.get_ticks_msec()-started>MAX_WALL_MSEC:stop("BUDGET")
 elif remaining<=.00001:stop("COMPLETED")
