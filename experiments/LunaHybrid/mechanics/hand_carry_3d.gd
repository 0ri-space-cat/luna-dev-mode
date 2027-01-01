extends Node3D
## The F6 ordinary hand interaction: conserved creature identity, real rigid
## spring restraint, dry support and one passenger. No phantom mesh or parenting.
const Stage=preload("res://world/hybrid_stage.gd")
const REACH:=30.*Stage.UNIT
const HEIGHT:=26.*Stage.UNIT
const MAX_DROP:=30.*Stage.UNIT
const MASS_LIMIT:=3.
var game:Node
var world:Node3D
var body:RigidBody3D
var age:=0.
var last_target:=Vector3.INF
var last_safe:=Vector3.INF
var release_goal:=Vector3.INF
var release_age:=0.
var lifting_overhead:=false
func setup(owner:Node):game=owner;world=owner.world
func busy()->bool:return is_instance_valid(body)
func _player_radius()->float:return world.collider.shape.radius
func _body_radius(b:RigidBody3D)->float:return b.collider.shape.radius
func _body_height(b:RigidBody3D)->float:return b.collider.shape.height
func _allowed()->bool:
 if world.player.has_meta("alchemy_sink_active") or world.player.has_meta("alchemy_ghost_active") or world.player.has_meta("alchemy_rooted") or world.player.has_meta("alchemy_titan_active") or game.modal() or not game.eyes_open() or game.portals.player_transit.active() or game.door_runtime.busy() or game.flute.playing or game.camera_runtime.released_luna or game.slap.busy() or game.pull_held or game.cast_button or game.pending_spell>=0 or game.magic_held or not game.capsule_flight.is_empty() or game.phantom_wand.active() or not game.inventory.dragging_id.is_empty() or not game.inventory.candidate_id.is_empty():return false
 if "pockets" in game and is_instance_valid(game.pockets) and (game.pockets.busy() or not game.pockets.active_id().is_empty() or not game.pockets.candidate.is_empty() or not game.pockets.drag.is_empty()):return false
 return true
func _relative_size(b:RigidBody3D)->float:
 # The saved size dial is relative to each species; combine it with the
 # actual current collision proportions, not the sprite's pixel count.
 return maxf(b.size_current/maxf(.05,world.physical_size),_body_height(b)/maxf(.05,world.collider.shape.height))
func _fits_hands(b:RigidBody3D)->bool:
 return _relative_size(b)<1.9 and b.mass<=MASS_LIMIT
func _cradle(b:RigidBody3D)->float:return smoothstep(.60,1.08,_relative_size(b))
func _heavy(b:RigidBody3D)->float:return smoothstep(1.05,1.48,_relative_size(b))
func _overhead(b:RigidBody3D)->bool:return _relative_size(b)>=1.20
func _eligible(b:RigidBody3D)->bool:
 if not is_instance_valid(b) or b.has_meta("alchemy_ghost_active") or b.has_meta("alchemy_rooted") or b.has_meta("alchemy_titan_active") or b.stored or b.held or b.freeze or b.portal_pending() or b.in_stasis() or b.frozen>0. or not b.grounded or not b.visible or not bool(b.get_parameter("alive")) or not bool(b.get_parameter("pickable")):return false
 if not _fits_hands(b) or absf(b.size_goal-b.size_current)>.01:return false
 var d:Vector3=b.global_position-world.player.global_position
 var reach:=maxf(REACH,_player_radius()+_body_radius(b)+.16*world.physical_size)
 if Vector2(d.x,d.z).length()>reach or absf(d.y)>HEIGHT:return false
 var forward:Vector3=world.girl.global_basis.z.normalized()
 d.y=0.
 return d.dot(forward)>-.04 and game._near(b)
func _shape_query(b:RigidBody3D,foot:Vector3)->PhysicsShapeQueryParameters3D:
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=b.collider.shape
 q.transform=Transform3D(Basis.IDENTITY,foot+Vector3.UP*(_body_height(b)*.5+.018))
 q.collision_mask=1|4|8;q.exclude=[b.get_rid(),world.player.get_rid()];q.margin=.004
 return q
func _clear(b:RigidBody3D,foot:Vector3)->bool:
 return get_world_3d().direct_space_state.intersect_shape(_shape_query(b,foot),1).is_empty()
func _path(b:RigidBody3D,from:Vector3,to:Vector3)->bool:
 var q:=_shape_query(b,from);q.motion=to-from
 var sweep:=get_world_3d().direct_space_state.cast_motion(q)
 return sweep.size()==2 and sweep[0]>.98 and _clear(b,to)
func _dry_release(b:RigidBody3D,at:Vector3)->bool:
 var p:Vector3=game.floor_point(at)
 if not p.is_finite() or not world.stage.is_walkable(p) or world.stage.in_water(p) or p.y>at.y+.04 or absf(p.y-world.player.global_position.y)>MAX_DROP:return false
 if Vector2(at.x-world.player.global_position.x,at.z-world.player.global_position.z).length()<_player_radius()+_body_radius(b)+.03:return false
 return _clear(b,p+Vector3.UP*.04) and _path(b,at,p+Vector3.UP*.04)
func _lift_at(b:RigidBody3D,forward:Vector3,player_position:Vector3)->Vector3:
 # First raise in front of Luna, then swing just over her crown. Never
 # pull a ground-level animal directly through the player torso.
 return player_position+forward*(_player_radius()+_body_radius(b)+.055)+Vector3.UP*(1.245*world.physical_size)
func _target(b:RigidBody3D)->Vector3:
 var forward:Vector3=world.girl.global_basis.z.normalized()
 return _lift_at(b,forward,world.player.global_position) if lifting_overhead else _target_at(b,forward,world.player.global_position)
func _target_at(b:RigidBody3D,forward:Vector3,player_position:Vector3)->Vector3:
 if _overhead(b):
  # The belly meets raised palms near the crown of the head, not above
  # the elongated wizard hat. Existing bone reach determines this height.
  return player_position+forward*.07*world.physical_size+Vector3.UP*(1.245*world.physical_size)
 var radius:=_body_radius(b)
 var cradle:=_cradle(b)
 var heavy:=_heavy(b)
 # A tiny creature sits high in two palms. The normal fox lies sideways
 # across supported bent forearms; the large-body case is handled above.
 var distance:=lerpf(_player_radius()+radius+.095,_player_radius()+radius*.68+.055,cradle)
 distance-=heavy*.028*world.physical_size
 var hold_height:float=lerpf(.83*world.physical_size-_body_height(b)*.44,.80*world.physical_size-_body_height(b)*.46,cradle)-heavy*.035*world.physical_size
 return player_position+forward*distance+Vector3.UP*maxf(.10,hold_height)
func filter_direction(raw:Vector2,dt:float)->Vector2:
 if not busy() or raw.length_squared()<.001:return raw
 if release_goal.is_finite():return Vector2.ZERO
 var forward:=Vector3(raw.x,0.,raw.y).normalized()
 var predicted:Vector3=world.player.global_position+forward*maxf(.08,dt*game.luna_speed*2.)
 var destination:=_lift_at(body,forward,predicted) if lifting_overhead else _target_at(body,forward,predicted)
 if _clear(body,destination) and _path(body,body.global_position,destination):return raw
 # The real body cannot squeeze through a bush/wall by overlapping Luna.
 # Stop planar locomotion before the creature is pressed into her torso.
 world.window_slide.clear(world.player,true)
 world.player.velocity.x=0.;world.player.velocity.z=0.
 return Vector2.ZERO
func interact(pointed:RigidBody3D=null)->bool:
 if not _allowed():return false
 if busy():return drop()
 if not world.player.is_on_floor():return false
 var list:Array=[]
 if is_instance_valid(pointed):list=[pointed]
 else:list=game.foxes.values()
 list=list.filter(func(candidate):return _eligible(candidate))
 list.sort_custom(func(a,b):return a.global_position.distance_squared_to(world.player.global_position)<b.global_position.distance_squared_to(world.player.global_position))
 for b:RigidBody3D in list:
  var target:=_target(b)
  var forward:Vector3=b.global_position-world.player.global_position;forward.y=0.;forward=forward.normalized()
  var overhead:=_overhead(b)
  if overhead:
   var upper:=_target_at(b,forward,world.player.global_position)
   target=_lift_at(b,forward,world.player.global_position)
   if not _clear(b,upper) or not _path(b,target,upper):continue
  if not _clear(b,target) or not _path(b,b.global_position+Vector3.UP*.035,target):continue
  body=b;age=0.;lifting_overhead=overhead;last_target=target;last_safe=b.global_position;release_goal=Vector3.INF;release_age=0.
  b.held=true;b.window_knockdown.clear();b.hand_carried=true;b.local_history_epoch+=1
  b.add_collision_exception_with(world.player);world.player.add_collision_exception_with(b)
  b.sleeping=false
  world.girl.rotation.y=atan2((b.global_position-world.player.global_position).x,(b.global_position-world.player.global_position).z)
  b.hand_yaw=world.girl.rotation.y+PI*.5*_cradle(b)
  game.cancel_pointer();game.click_goal=Vector3.INF;game.click_run=false
  game.magic_held=false;game.tool_show=0.;game.tool_blend=0.
  return true
 return false
func _detach():
 if not busy():return
 var b:=body;body=null;lifting_overhead=false;release_goal=Vector3.INF;b.held=false;b.hand_carried=false;b.local_history_epoch+=1
 b.remove_collision_exception_with(world.player);world.player.remove_collision_exception_with(b)
 b.sleeping=false;b.reset_physics_interpolation();b.model.reset_motion()
func drop()->bool:
 if not busy() or not world.player.is_on_floor() or release_goal.is_finite():return false
 if _dry_release(body,body.global_position):_detach();return true
 if lifting_overhead:return false
 # Larger bodies are nestled close. Ease them out into a real clear floor
 # position on the same spring before letting the rigid body fall.
 var b:=body
 var front:Vector3=world.girl.global_basis.z.normalized()
 for angle:float in [0.,.40,-.40,.75,-.75,1.10,-1.10]:
  var at:Vector3=world.player.global_position+front.rotated(Vector3.UP,angle)*(_player_radius()+_body_radius(b)+.09)
  at.y=b.global_position.y
  if not _dry_release(b,at) or not _path(b,b.global_position,at):continue
  release_goal=at;release_age=0.;game.click_goal=Vector3.INF;game.click_run=false
  return true
 return false
func force_detach():_detach()
func blocks_action()->bool:return busy()
func advance(dt:float):
 if not busy():return
 var b:=body
 if b.stored or b.portal_pending() or b.is_queued_for_deletion():_detach();return
 age+=dt
 if lifting_overhead and b.global_position.distance_to(_target(b))<.17:lifting_overhead=false
 var target:=_target(b)
 b.hand_yaw=world.girl.rotation.y+PI*.5*_cradle(b)
 if release_goal.is_finite():
  release_age+=dt;target=release_goal
  if _dry_release(b,b.global_position) and b.global_position.distance_to(target)<.09:_detach();return
  if release_age>.65 or not _dry_release(b,target):release_goal=Vector3.INF;target=_target(b)
 var requested:=target
 # Preserve real contact. If a solid obstruction prevents movement, retain
 # the actual body and relax the spring rather than tunneling through it.
 if _clear(b,target) and _path(b,b.global_position+Vector3.UP*(.025 if b.grounded else 0.),target):last_target=target
 else:target=b.global_position
 if _dry_release(b,b.global_position):last_safe=b.global_position
 var delta:=target-b.global_position
 var velocity:Vector3=b.sim_velocity()
 var desired:Vector3=Vector3.ZERO if release_goal.is_finite() else world.player.velocity
 var g:float=float(ProjectSettings.get_setting("physics/3d/default_gravity",9.8))*float(b.get_parameter("gravity_scale"))*b.gravity_multiplier
 var acceleration:Vector3=delta*115.+(desired-velocity)*20.+Vector3.UP*g
 b.sim_force(acceleration.limit_length(75.)*b.mass)
 if age>.45 and ((requested-b.global_position).length()>1.1 or not bool(b.get_parameter("alive")) or not bool(b.get_parameter("pickable")) or not _fits_hands(b)):
  # Forced invalidation leaves the actual creature at its current pose and
  # releases its ordinary momentum; the body never disappears into a pocket.
  _detach()
# Separate overhead elbow pole, using exactly the original two bone lengths.
# The shared grip solver uses a downwards elbow pole for tools in front;
# raised arms need a small outward bend while preserving that same anatomy.
func _overhead_arm(girl:Node3D,side:String,wrist_goal:Vector3,blend:float,raised:float):
 var rig:Skeleton3D=girl.rig
 var s:float=-1. if side=="L" else 1.
 var shoulder_i:int=girl.joints["Shoulder"+side]
 var elbow_i:int=girl.joints["Elbow"+side]
 var wrist_i:int=girl.joints["Wrist"+side]
 var parent:=rig.get_bone_global_pose(girl.joints.Spine)
 var shoulder:=rig.get_bone_global_pose(shoulder_i).origin
 var a:Vector3=rig.get_bone_rest(elbow_i).origin
 var b:Vector3=rig.get_bone_rest(wrist_i).origin
 var dir:=wrist_goal-shoulder
 if dir.length()<.001:return
 var distance:=clampf(dir.length(),absf(a.length()-b.length())+.001,a.length()+b.length()-.003)
 dir=dir.normalized()
 var pole:=Vector3(s*.82,0.,.57)
 pole=(pole-dir*dir.dot(pole)).normalized()
 var along:float=(a.length_squared()-b.length_squared()+distance*distance)/(2.*distance)
 var hinge:=dir*along+pole*sqrt(maxf(0.,a.length_squared()-along*along))
 var rot_a:=Quaternion(a.normalized(),(parent.basis.inverse()*hinge).normalized())
 var rot_b:=Quaternion(b.normalized(),(Basis(rot_a).inverse()*parent.basis.inverse()*(dir*distance-hinge)).normalized())
 rig.set_bone_pose_rotation(shoulder_i,rig.get_bone_pose_rotation(shoulder_i).slerp(rot_a,blend))
 rig.set_bone_pose_rotation(elbow_i,rig.get_bone_pose_rotation(elbow_i).slerp(rot_b,blend))
 rig.force_update_all_bone_transforms()
 # Original open mitten: rotate its existing wrist so the fingers face
 # upwards and slightly inwards under the belly, no extra hand geometry.
 var finger_direction:=Vector3(-s*.22,lerpf(-.72,.96,raised),lerpf(.45,.13,raised)).normalized()
 var wrist_basis:=Basis(Quaternion(Vector3.DOWN,finger_direction))
 var elbow_basis:=rig.get_bone_global_pose(elbow_i).basis
 var wrist_rotation:Quaternion=(elbow_basis.inverse()*wrist_basis).orthonormalized().get_rotation_quaternion()
 rig.set_bone_pose_rotation(wrist_i,rig.get_bone_pose_rotation(wrist_i).slerp(wrist_rotation,blend))
func pose(girl:Node3D,dt:float)->bool:
 if not busy():return false
 var b:=body
 var cradle:=_cradle(b);var heavy:=_heavy(b)
 var center:Vector3=b.global_position+Vector3.UP*(_body_height(b)*lerpf(.52,.23,cradle))
 var forward:=girl.global_basis.z.normalized()
 var right:=girl.global_basis.x.normalized()
 var grip_blend:=smoothstep(0.,.32,age)
 for side in ["L","R"]:
  var s:float=-1. if side=="L" else 1.
  var spread:=lerpf(_body_radius(b)*.75,minf(.25*world.physical_size,_body_radius(b)*.80),cradle)
  var contact:=center+right*s*spread-forward*lerpf(.07,_body_radius(b)*.43,cradle)
  var raised:=smoothstep(.65,1.15,(b.global_position.y-world.player.global_position.y)/maxf(.05,world.physical_size))
  if _overhead(b):
   var support_width:=minf(.19*world.physical_size,_body_radius(b)*.50)
   # Position palms just under the actual rigid body. As the spring
   # raises the animal from the ground, the IK follows it naturally.
   contact=b.global_position+right*s*support_width-forward*lerpf(_body_radius(b)*.64,.035*world.physical_size,raised)+Vector3.UP*lerpf(_body_height(b)*.18,-.026*world.physical_size,raised)
  # The two elbows articulate under the belly in the heavier pose rather
  # than stretching fingertips to the animal's far side.
  if not _overhead(b):contact.y-=heavy*.035*world.physical_size
  var local:Vector3=girl.rig.to_local(contact)
  if _overhead(b):_overhead_arm(girl,side,local,grip_blend,raised)
  else:game.grip._arm(girl,side,local,grip_blend)
  for part in ["OpenPalm","OpenThumb"]:
   var mesh:Node3D=girl.rig.get_node_or_null(part+side)
   if mesh:mesh.visible=true
 return true
