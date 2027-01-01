extends Node3D
## F6 ordinary saddle: authored fox, one real rider/collider, load and
## clearance, physical carrier force. Neither body is reparented or frozen.
const Model=preload("res://luna/build.gd")
const CAPACITY:=2.0
const RATIO:=1.5
const RIDER_MASS:=1.0
const BOARD_RATIO:=30./11.
const HEIGHT_RATIO:=26./27.
const RELEASE_RATIO:=28./11.
const START_SECONDS:=.25
var game:Node
var w:Node3D
var mount:RigidBody3D
var pending:RigidBody3D
var pending_age:=0.
var age:=0.
var standing_height:=0.
var standing_radius:=0.
var saddle_local:=Vector3.ZERO
var saddle_width:=.1
var entry:=Vector3.ZERO
var last_seat:=Vector3.INF
var last_velocity:=Vector3.ZERO
var heading:=0.
func setup(owner:Node):game=owner;w=owner.world
func busy()->bool:return is_instance_valid(mount)
func _allowed()->bool:
 return not w.player.has_meta("alchemy_sink_active") and not w.player.has_meta("alchemy_ghost_active") and not w.player.has_meta("alchemy_rooted") and not game.modal() and game.eyes_open() and not game.hand_carry.busy() and not game.pockets.selected() and not game.pockets.busy() and game.pockets.drag.is_empty() and game.pockets.candidate.is_empty() and not game.portals.player_transit.active() and not game.door_runtime.busy() and not game.camera_runtime.released_luna and not game.flute.playing and not game.phantom_wand.active() and not game.prism.held() and not game.slap.busy() and not game.pull_held and not game.cast_button and game.pending_spell<0 and not game.magic_held and game.capsule_flight.is_empty() and game.inventory.dragging_id.is_empty() and game.inventory.candidate_id.is_empty() and game.self_hack.elapsed<0. and game.self_hack.windup<0. and absf(w.size_goal-w.physical_size)<.01
func _saddle(b:RigidBody3D)->Dictionary:
 # The chosen fox is a genuine sculpted torso: sample its longitudinal
 # cross-section behind the shoulders, rather than balancing on its head.
 if b.species!="fox" or not is_instance_valid(b.model.torso):return {}
 var mesh:MeshInstance3D=b.model.torso
 var a:=mesh.get_aabb();var z:=lerpf(a.position.z,a.end.z,.40)
 var top:=-INF;var wide:=0.
 for surface in mesh.mesh.get_surface_count():
  var points:PackedVector3Array=mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
  for p:Vector3 in points:
   if absf(p.z-z)>a.size.z*.055:continue
   wide=maxf(wide,absf(p.x))
   if absf(p.x)<a.size.x*.13:top=maxf(top,p.y)
 if not is_finite(top) or wide<=0.:return {}
 var world_seat:=mesh.to_global(Vector3(0.,top,z))
 return {"seat":b.model.to_local(world_seat),"width":wide*absf(mesh.global_basis.x.length())}
func _seat(b:RigidBody3D,local:Vector3)->Vector3:return b.model.to_global(local)
func _radius()->float:return w.collider.shape.radius
func _height()->float:return w.collider.shape.height
func _gap(b:RigidBody3D)->float:return Vector2(w.player.global_position.x-b.global_position.x,w.player.global_position.z-b.global_position.z).length()
func _candidate(b:RigidBody3D)->bool:
 if not is_instance_valid(b) or b.species!="fox" or b.stored or b.held or b.freeze or b.portal_pending() or b.in_stasis() or b.frozen>0. or b.earth_encased or b.window_knockdown.active() or b.has_meta("alchemy_ghost_active") or b.has_meta("flora_rooted") or b.has_meta("alchemy_rooted") or b.has_meta("alchemy_titan_active") or b.has_meta("water_bubble") or not b.grounded or not b.visible or not bool(b.get_parameter("alive")) or bool(b.get_parameter("asleep")) or not bool(b.get_parameter("rideable")):return false
 if absf(b.size_goal-b.size_current)>.01 or game.luna_effective_mass()>CAPACITY or _radius()>b.collider.shape.radius*RATIO:return false
 var s:=_saddle(b)
 if s.is_empty() or float(s.width)<Model.HALF_WIDTH*w.girl.scale.x*.88:return false
 return absf(_seat(b,s.seat).y-w.player.global_position.y)<=_height()*HEIGHT_RATIO and game._near(b) and not w.stage.in_water(b.global_position) and not w.stage.in_water(w.player.global_position)
func _pose_origin(seat:Vector3)->Vector3:
 # Real seat contact is at the pelvis, with thighs wrapping around the
 # carrier. The player's collision starts at the seated lower body.
 return seat-Vector3.UP*(.60*w.girl.scale.y)
func _shape_query(b:RigidBody3D,foot:Vector3,height:float,radius:float)->PhysicsShapeQueryParameters3D:
 var shape:=CapsuleShape3D.new();shape.radius=radius;shape.height=maxf(height,2.*radius+.01)
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,foot+Vector3.UP*(shape.height*.5+.018))
 q.collision_mask=1|4|8;q.exclude=[w.player.get_rid(),b.get_rid()];q.margin=.004
 return q
func _clear(b:RigidBody3D,foot:Vector3,height:float,radius:float)->bool:
 return get_world_3d().direct_space_state.intersect_shape(_shape_query(b,foot,height,radius),1).is_empty()
func _sweep(b:RigidBody3D,from:Vector3,to:Vector3,height:float,radius:float)->bool:
 var q:=_shape_query(b,from,height,radius);q.motion=to-from
 var sweep:=get_world_3d().direct_space_state.cast_motion(q)
 return sweep.size()==2 and sweep[0]>.98 and _clear(b,to,height,radius)
func interact(pointed:RigidBody3D=null)->bool:
 if busy():return dismount()
 if not _allowed() or not w.player.is_on_floor():return false
 var list:Array=[pointed] if is_instance_valid(pointed) else game.foxes.values()
 list=list.filter(func(b):return _candidate(b) and _gap(b)<=_radius()*80./11.)
 list.sort_custom(func(a,b):return _gap(a)<_gap(b))
 for b:RigidBody3D in list:
  var reach:=maxf(_radius()*BOARD_RATIO,_radius()+b.collider.shape.radius+.12)
  if _gap(b)<=reach:
   if _board(b):return true
  else:
   var direction:Vector3=w.player.global_position-b.global_position;direction.y=0.
   var p:Vector3=b.global_position+direction.normalized()*(maxf(_radius()+b.collider.shape.radius+.006,reach-.075))
   var floor:Vector3=game.floor_point(p)
   if floor.is_finite() and not w.stage.in_water(floor):pending=b;pending_age=0.;game.click_goal=floor;game.click_run=false;return true
 return false
func _board(b:RigidBody3D)->bool:
 if not _candidate(b):return false
 var s:=_saddle(b);var seat:=_seat(b,s.seat);var target:=_pose_origin(seat)
 var full:=_height();var radius:=_radius();var seated:=maxf(2.*radius+.02,full*.78)
 if not _clear(b,target,seated,radius) or not _sweep(b,w.player.global_position+Vector3.UP*.025,target,seated,radius):return false
 mount=b;pending=null;age=0.;entry=w.player.global_position;standing_height=full;standing_radius=radius
 saddle_local=s.seat;saddle_width=s.width;heading=b.model.rotation.y;last_seat=target
 b.held=true;b.mounted=true;b.local_history_epoch+=1;b.rider_load=game.luna_effective_mass();b.sync_effective_mass()
 b.add_collision_exception_with(w.player);w.player.add_collision_exception_with(b)
 w.collider.shape.height=seated;w.collider.position.y=seated*.5
 game.cancel_pointer();game.click_goal=Vector3.INF;game.click_run=false;game.magic_held=false;game.tool_show=0.;game.tool_blend=0.;w.jump_queued=false;w.magic_jump_kind=-1
 return true
func cancel_pending():
 if not is_instance_valid(pending):return
 pending=null;game.click_goal=Vector3.INF;game.click_run=false
func tick_pending(dt:float):
 if not is_instance_valid(pending):return
 pending_age+=dt
 if not _allowed() or pending_age>2. or Input.get_vector("walk_left","walk_right","walk_forward","walk_back").length_squared()>.01 or not _candidate(pending):cancel_pending();return
 var reach:=maxf(_radius()*BOARD_RATIO,_radius()+pending.collider.shape.radius+.12)
 if w.player.is_on_floor() and _gap(pending)<=reach:_board(pending);pending=null
func _restore():
 if not busy():return
 var b:=mount;mount=null;b.held=false;b.mounted=false;b.local_history_epoch+=1
 if b.has_meta("alchemy_jet_thrust"):b.remove_meta("alchemy_jet_thrust")
 b.rider_load=0.;b.sync_effective_mass();b.remove_collision_exception_with(w.player);w.player.remove_collision_exception_with(b)
 w.collider.shape.height=standing_height;w.collider.position.y=standing_height*.5
 w.girl.reset_motion();game.click_goal=Vector3.INF;game.click_run=false
func force_detach():
 pending=null
 if busy():_restore()
func dismount()->bool:
 if not busy() or not mount.grounded:return false
 var b:=mount;var side:Vector3=b.model.global_basis.x.normalized();var front:Vector3=b.model.global_basis.z.normalized()
 var distance:=maxf(standing_radius*RELEASE_RATIO,standing_radius+b.collider.shape.radius+.075)
 for axis:Vector3 in [side,-side,-front,front]:
  var at:=b.global_position+axis*distance
  var p:Vector3=game.floor_point(at)
  if not p.is_finite() or w.stage.in_water(p) or absf(p.y-b.global_position.y)>standing_height*HEIGHT_RATIO:continue
  var target:=p+Vector3.UP*.025
  # Clear the real full standing capsule and sweep the seated rider across
  # the release route. Never teleport into the opposite side of a wall.
  if not _clear(b,target,standing_height,standing_radius) or not _sweep(b,w.player.global_position,target,_height(),standing_radius):continue
  var motion:Vector3=target-w.player.global_position
  var hit:KinematicCollision3D=w.player.move_and_collide(motion)
  if hit!=null and w.player.global_position.distance_to(target)>.06:continue
  var v:Vector3=b.sim_velocity();_restore();w.player.velocity=v;return true
 return false
func advance(dt:float,real_dt:float):
 if not busy():return
 var b:=mount
 if b.is_queued_for_deletion() or b.stored or b.portal_pending() or b.global_position.y< -3.:force_detach();w.reset_player();return
 if not bool(b.get_parameter("alive")) or not bool(b.get_parameter("rideable")) or b.earth_encased or b.has_meta("flora_rooted") or b.has_meta("alchemy_rooted") or b.has_meta("alchemy_titan_active") or b.has_meta("water_bubble") or b.in_stasis() or b.frozen>0.:
  b.linear_velocity=Vector3.ZERO;dismount();return
 age+=dt
 var raw:=Input.get_vector("walk_left","walk_right","walk_forward","walk_back")
 var input:Vector2=game.input_direction(raw,dt)
 if game.modal() or not game.eyes_open():input=Vector2.ZERO
 var dir:=Vector3(input.x,0.,input.y)
 var load_factor:float=b.own_mass()/b.mass
 var run:bool=Input.is_action_pressed("sprint") or game.click_run
 var speed:float=b.drive_speed()*load_factor*(1.55 if run else 1.)
 var desired:=dir*speed
 var v:Vector3=b.sim_velocity();last_velocity=v
 var seat:=_seat(b,saddle_local);var target:=_pose_origin(seat)
 var intended:=target+desired*maxf(real_dt,.10)
 # Predict the real mounted rider capsule over the same carrier sweep.
 # The mount cannot slip underneath an obstacle that blocks its rider.
 var carrier_floor:Vector3=game.floor_point(b.global_position+desired*.12)
 if not carrier_floor.is_finite() or w.stage.in_water(carrier_floor) or not _sweep(b,w.player.global_position,intended+Vector3(v.x,0.,v.z)*.08,_height(),standing_radius):
  desired=Vector3.ZERO
  b.linear_velocity=Vector3(0.,b.linear_velocity.y,0.)
 if b.grounded and age>=START_SECONDS:
  var error:=desired-Vector3(v.x,0.,v.z)
  b.sim_force(error.limit_length(3.)*b.mass*26.)
  if w.jump_queued:
   var higher:=target+Vector3.UP*.40
   if _clear(b,higher,_height(),standing_radius):b.sim_impulse(Vector3.UP*b.mass*w.JUMP*load_factor)
 var jet:bool=b.has_meta("alchemy_jet_active") and Input.is_action_pressed("jump") and not w.profile_staging and not game.modal() and game.eyes_open() and not w.stage.liquid_contact(b.global_position) and age>=START_SECONDS
 if jet:
  var upward:Vector3=target+Vector3.UP*.12
  if _clear(b,upward,_height(),standing_radius):
   var base_gravity:float=w.GRAVITY*float(b.get_parameter("gravity_scale"))*b.gravity_multiplier
   var body_dt:=maxf(.00001,real_dt*b.time_pace)
   var cap_speed:=maxf(0.,(w.HYBRID_ASCENT_LIMIT-target.y)/body_dt)
   var thrust:=clampf(base_gravity+(cap_speed-v.y)/body_dt,0.,w.JET_THRUST*load_factor)
   b.sim_force(Vector3.UP*b.mass*thrust);b.set_meta("alchemy_jet_thrust",true)
  else:jet=false
 if not jet and b.has_meta("alchemy_jet_thrust"):b.remove_meta("alchemy_jet_thrust")
 w.jump_queued=false;w.magic_jump_kind=-1
 var t:=smoothstep(0.,START_SECONDS,age)
 if age<START_SECONDS:target=entry.lerp(target,t)
 var move:Vector3=target-w.player.global_position
 var hit:KinematicCollision3D=w.player.move_and_collide(move)
 if hit!=null and w.player.global_position.distance_to(target)>.08:
  b.linear_velocity=Vector3(0.,minf(0.,b.linear_velocity.y),0.)
  if w.player.global_position.distance_to(target)>.45:dismount()
 if not busy():return
 w.player.velocity=v;w.last_input=input
 w.girl.rotation.y=lerp_angle(w.girl.rotation.y,b.model.rotation.y,1.-exp(-dt*11.))
 var strength:=clampf(Vector2(v.x,v.z).length()/maxf(speed,.1),0.,1.)
 w.amount=move_toward(w.amount,strength,dt*8.)
 w.girl.motion_pose(w.phase,0.,w.clock,0.,0.,0.,dt,v,b.grounded)
 _pose(w.girl,b,t,strength)
 if w.player.global_position.y< -3.:force_detach();w.reset_player()
func _pose(girl:Node3D,b:RigidBody3D,blend:float,strength:float):
 var rig:Skeleton3D=girl.rig
 var pelvis:=Vector3(0.,.60,0.)
 var old:Vector3=rig.get_bone_pose_position(girl.joints.Pelvis)
 pelvis=old.lerp(pelvis,blend)
 rig.set_bone_pose_position(girl.joints.Pelvis,pelvis)
 girl.rot("Spine",-.12*strength+.025,0.,.025*sin(w.clock*4.)*strength)
 var width:=saddle_width/maxf(.05,girl.scale.x)
 for s in [-1,1]:
  var side:String="L" if s<0 else "R"
  var hip:Vector3=pelvis+Vector3.RIGHT*Model.HALF_WIDTH*s
  var foot:=Vector3(s*(width+.085),.25,.13)
  var ordinary:=Vector3(s*(Model.HALF_WIDTH+.047),Model.ANKLE,.028*s)
  girl.solve(side,hip,ordinary.lerp(foot,blend),0.)
  var spine:=rig.get_bone_global_pose(girl.joints.Spine).origin
  var wrist:=Vector3(s*minf(width*.70,.24),spine.y-.21,.28)
  game.grip._arm(girl,side,wrist,blend)
