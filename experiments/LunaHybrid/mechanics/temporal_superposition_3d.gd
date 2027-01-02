extends Node3D
## F6 temporal superposition: three alternate poses of the real subject,
## no independent body, registry entry, AI, collision or duplicated loot.
const Stage=preload("res://world/hybrid_stage.gd")
const PoseProjection=preload("res://mechanics/temporal_pose_projection_3d.gd")
const Void=preload("res://mechanics/white_void_3d.gd")
const MAX_SUBJECTS:=28
const ECHOS_PER_SUBJECT:=3
const COLORS:=[Color("#a8e7ff"),Color("#e4c9ff"),Color("#ffe6b4")]
const ESCAPE_DURATION:=.82
const ESCAPE_ARRIVAL:=.50
var w:Node3D
var g:Node
var subjects:Dictionary={}
var echoes:Dictionary={}
var clock_age:=0.
var rng:=RandomNumberGenerator.new()
var escape_age:=-1.
var escape_finished:=false
var escape_direction:=Vector2.ZERO
var escape_visual:Node3D
var escape_trail:Array[Node3D]=[]
var escape_camera:Transform3D
var veil:ColorRect
var veil_layer:CanvasLayer
var realm:Node3D
func setup(world:Node3D):
 w=world;g=w.gameplay;name="TemporalSuperposition"
 rng.randomize()
 realm=Void.new();add_child(realm);realm.setup(w,self)
 veil_layer=CanvasLayer.new();veil_layer.layer=71;add_child(veil_layer)
 veil=ColorRect.new();veil.mouse_filter=Control.MOUSE_FILTER_IGNORE;veil.color=Color(1.,1.,1.,0.);veil_layer.add_child(veil);veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);veil.hide()
func escaping()->bool:return escape_age>=0.
func busy()->bool:return escaping() or (is_instance_valid(realm) and realm.active)
func _roster()->Array:
 var result:Array=g.foxes.values();result.append_array(w.lake.clones.values());return result
func _body(id:String)->Node3D:
 return g.foxes.get(id,w.lake.clones.get(id))
func _visual(body:Node3D)->Node3D:return body.model if body is RigidBody3D else body.girl
func _same_region(body:Node3D)->bool:return (body.global_position.x>20.)==w.lake.inside
func _eligible(body:Node3D)->bool:
 if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.is_visible_in_tree() or not _same_region(body) or not w.stage.is_walkable(body.global_position) or w.stage.in_water(body.global_position):return false
 if body is RigidBody3D:
  if body.stored or body.held or body.hand_carried or body.mounted or body.portal_in_transit or not body._portal_pending.is_empty() or body.freeze or body.in_stasis() or body.earth_encased or not body.grounded or body.frozen>0. or body.window_knockdown.active() or body.has_meta("alchemy_sink_active") or body.has_meta("water_bubble") or body.has_meta("flora_rooted") or body.has_meta("alchemy_rooted") or body.wind_spin_elapsed<body.WIND_SPIN_SECONDS:return false
  if not bool(body.get_parameter("alive")) or not bool(body.get_parameter("ai_enabled")) or bool(body.get_parameter("asleep")):return false
 else:
  if body.portal_in_transit or not body.ai_enabled or body.in_stasis() or body.action=="BIRTH" or body.window_slide.active() or body.has_meta("alchemy_rooted"):return false
  if not body.is_on_floor() and not body.has_meta(&"temporal_discrete"):return false
 var screen:Vector2=w.camera.unproject_position(body.global_position)
 return not w.camera.is_position_behind(body.global_position) and get_viewport().get_visible_rect().grow(60.).has_point(screen)
func _safe(body:Node3D,p:Vector3)->bool:
 if not p.is_finite() or (p.x>20.)!=w.lake.inside or not w.stage.is_walkable(p) or w.stage.in_water(p) or w.camera.is_position_behind(p) or not get_viewport().get_visible_rect().grow(-30.).has_point(w.camera.unproject_position(p)):return false
 var shape:CapsuleShape3D=body.collider.shape
 var excluded:Array[RID]=[body.get_rid()]
 if not g.spatial_wand._dry_support(shape,p,excluded) or not g.spatial_wand._space(shape,p+Vector3.UP*.025,excluded):return false
 var others:Array=_roster();others.append(w.player)
 for other:Node3D in others:
  if not is_instance_valid(other) or other==body or not other.visible or (other.global_position.x>20.)!=w.lake.inside:continue
  var other_shape:CapsuleShape3D=w.collider.shape if other==w.player else other.collider.shape
  var d:=Vector2(p.x-other.global_position.x,p.z-other.global_position.z).length()
  if d<shape.radius+other_shape.radius+10.*Stage.UNIT:return false
 return true
func _candidate(body:Node3D,origin:Vector3,others:Array)->Vector3:
 for attempt in 28:
  var ang:=rng.randf_range(0.,TAU);var distance:=rng.randf_range(115.,350.)*Stage.UNIT
  var p:=origin+Vector3(cos(ang),0.,sin(ang)/Stage.S)*distance
  p.y=w.stage.height_at(Vector2(p.x,p.z),-99.)
  if absf(p.y-origin.y)>.15 or not _safe(body,p):continue
  var spaced:=true
  for other:Vector3 in others:
   if w.camera.unproject_position(p).distance_to(w.camera.unproject_position(other))<85.:spaced=false;break
  if spaced:return p+Vector3.UP*.025
 return Vector3.INF
func _jump(body:Node3D,state:Dictionary):
 var previous:Vector3=body.global_position
 var positions:Array=[previous]
 for i in ECHOS_PER_SUBJECT:
  var p:=_candidate(body,previous,positions)
  if p.is_finite():positions.append(p)
 if positions.size()<2:return
 var chosen:Vector3=positions.pop_at(rng.randi_range(1,positions.size()-1))
 var old:float=float(state.get("side",0.));var side:float=-1. if rng.randf()<.5 else 1.
 if old==side and int(state.get("same_side",0))>=1:side=-side
 state.same_side=int(state.get("same_side",0))+1 if old==side else 0;state.side=side
 var yaw:=side*PI*.5
 if not body is RigidBody3D:yaw=atan2(side,float(rng.randi_range(-1,1)))
 body.set_meta(&"temporal_facing",yaw)
 if body is RigidBody3D:body.relocate_local(chosen);body.model.rotation.y=yaw
 else:
  body.global_position=chosen;body.velocity=Vector3.ZERO;body.portal_flight=0.;body.roaming_goal=Vector3.INF;body.girl.reset_motion();body.girl.rotation.y=yaw;body.reset_physics_interpolation()
 var alternatives:Array=[]
 for i in positions.size():alternatives.append((-1. if rng.randf()<.5 else 1.)*PI*.5)
 state.positions=positions;state.alternative_yaw=alternatives;state.jumps=int(state.jumps)+1
func _release(id:String):
 var body:Node3D=_body(id)
 if is_instance_valid(body):body.remove_meta(&"temporal_discrete");body.remove_meta(&"temporal_facing")
 subjects.erase(id)
func _remove_echo(id:String):
 for ghost:Node3D in echoes.get(id,[]):
  if is_instance_valid(ghost):ghost.hide();ghost.queue_free()
 echoes.erase(id)
func clear():
 for id:String in subjects.keys():_release(id)
 for id:String in echoes.keys():_remove_echo(id)
func sample(dt:float):
 if not g.world_clock.superposition_active() or busy() or w.player_outside:
  clear();return
 var keep:Dictionary={}
 for body:Node3D in _roster():
  if keep.size()>=MAX_SUBJECTS:break
  if not _eligible(body):continue
  var id:String=body.entity_id;keep[id]=true
  if not subjects.has(id):subjects[id]={"left":0.,"positions":[],"jumps":0};body.set_meta(&"temporal_discrete",true)
  var state:Dictionary=subjects[id];state.left=float(state.left)-dt
  if float(state.left)<=0.:
   _jump(body,state);state.left=rng.randf_range(.13,.25)
 for id:String in subjects.keys():
  if not keep.has(id):_release(id)
func _process(dt:float):
 if not is_instance_valid(g):return
 if not g.world_clock.superposition_active() or busy() or w.player_outside or not g.eyes_open() or w.stage.underlayer_visible:
  for id:String in echoes.keys():_remove_echo(id)
  return
 clock_age+=dt
 var keep:Dictionary={}
 for id:String in subjects:
  var body:Node3D=_body(id)
  if not _eligible(body):continue
  var source:Node3D=_visual(body)
  if not is_instance_valid(source) or not source.visible:continue
  keep[id]=true
  if not echoes.has(id):
   var group:Array=[]
   for i in ECHOS_PER_SUBJECT:
    var ghost:=PoseProjection.make(source,self);ghost.hide();group.append(ghost)
   echoes[id]=group
  var group:Array=echoes[id];var state:Dictionary=subjects[id]
  var positions:Array=state.positions;var yaw:Array=state.get("alternative_yaw",[])
  var seed:=float(absi(id.hash())%71)/71.
  for i in ECHOS_PER_SUBJECT:
   var ghost:Node3D=group[i];var phase:=fposmod(clock_age*1.35+float(i)/3.+seed,1.)
   var alpha:=pow(sin(phase*PI),1.4)*.43
   var show:bool=i<positions.size() and w.camera.unproject_position(positions[i]).distance_to(w.camera.unproject_position(body.global_position))>35. and alpha>.025
   ghost.visible=show
   if not show:continue
   PoseProjection.sync(source,ghost);ghost.global_transform=source.global_transform;ghost.global_position+=(positions[i] as Vector3)-body.global_position
   if i<yaw.size():ghost.global_basis=Basis(Vector3.UP,float(yaw[i])).scaled(source.global_basis.get_scale())
   PoseProjection.tint(ghost,Color(COLORS[i],alpha))
 for id:String in echoes.keys():
  if not keep.has(id):_remove_echo(id)
func _escape_allowed()->bool:
 return not busy() and g.world_clock.superposition_active() and g.world_clock.affects_luna and not w.player_outside and not g.modal() and g.health>0. and not g.portals.player_transit.active() and not g.door_runtime.busy() and not g.ride.busy() and not g.hand_carry.busy() and not g.camera_runtime.released_luna and not g.direct_hack.dragging_player() and not g.luna_nap.active() and not w.window_slide.knockdown.active() and not w.player.has_meta("alchemy_sink_active") and not w.player.has_meta("alchemy_ice_active")
func try_escape(movement:Vector2)->bool:
 if movement.length_squared()<.04 or not _escape_allowed():return false
 clear();g.cancel_pointer();g.click_goal=Vector3.INF;g.click_run=false
 escape_finished=false;escape_age=0.;escape_direction=movement.normalized();escape_camera=w.camera.global_transform
 var dir:=Vector3(escape_direction.x,0.,escape_direction.y)
 w.girl.rotation.y=atan2(dir.x,dir.z);w.girl.motion_pose(.30,1.,w.clock,1.,0.,0.,0.,dir*w.RUN,true)
 escape_visual=PoseProjection.make(w.girl,self,false)
 # F6 escape is a foreground presentation, not an actual second body.
 # Orthographic depth translation preserves its exact projected pose while
 # avoiding a visually false occlusion by the old world during departure.
 escape_visual.global_position+=w.camera.global_basis.z*20.
 for i in ECHOS_PER_SUBJECT:
  var echo:=PoseProjection.make(w.girl,self);PoseProjection.tint(echo,Color(COLORS[i],.26-.06*i));echo.hide();escape_trail.append(echo)
 w.girl.hide();w.shadow.hide();w.player.velocity=Vector3.ZERO;w.jump_queued=false
 # Remove the hidden real subject from the geometry pass immediately;
 # the foreground escape presentation itself never casts a world shadow.
 if is_instance_valid(w.contact_shadow_renderer) and w.contact_shadow_renderer.physical_profile>0:w.contact_shadow_renderer.update()
 g.hud.hud.hide();veil.color=Color(1.,1.,1.,0.);veil.show()
 return true
func tick_escape(dt:float):
 if not escaping():return
 escape_age+=dt
 if not escape_finished:
  w.camera.global_transform=escape_camera
  # Original UI-space speed projected onto the native camera plane.
  var ux:Vector3=w.camera.global_basis.x;var uy:Vector3=-w.camera.global_basis.y
  var units_per_pixel:float=w.camera.size/get_viewport().get_visible_rect().size.y
  var direction:=ux*escape_direction.x+uy*escape_direction.y
  escape_visual.global_position+=direction*dt*(2200.+escape_age*2500.)*units_per_pixel
  for i in escape_trail.size():
   var echo:Node3D=escape_trail[i]
   echo.global_position=escape_visual.global_position-direction*minf(escape_age*900.,(i+1)*82.)*units_per_pixel
   echo.visible=escape_age>.04*(i+1)
  veil.color=Color(1.,1.,1.,smoothstep(.24,ESCAPE_ARRIVAL,escape_age))
 if escape_age>=ESCAPE_ARRIVAL and not escape_finished:
  escape_finished=true;realm.enter();escape_visual.hide()
  for echo:Node3D in escape_trail:echo.hide()
 if escape_finished:veil.color.a=1.-smoothstep(ESCAPE_ARRIVAL,ESCAPE_DURATION,escape_age)
 if escape_age>=ESCAPE_DURATION:
  veil.hide();escape_visual.queue_free();escape_visual=null
  for echo:Node3D in escape_trail:echo.queue_free()
  escape_trail.clear();escape_age=-1.
func route_input(event:InputEvent)->bool:
 if escaping():return true
 return is_instance_valid(realm) and realm.active and realm.route(event)
