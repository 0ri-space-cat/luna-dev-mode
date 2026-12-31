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
var grip_offset:=Vector3.ZERO
var last_target:=Vector3.INF
var last_safe:=Vector3.INF
var original_gravity:=1.
func setup(owner:Node):game=owner;world=owner.world
func busy()->bool:return is_instance_valid(body)
func _player_radius()->float:return world.collider.shape.radius
func _body_radius(b:RigidBody3D)->float:return b.collider.shape.radius
func _body_height(b:RigidBody3D)->float:return b.collider.shape.height
func _allowed()->bool:
 if game.modal() or not game.eyes_open() or game.portals.player_transit.active() or game.door_runtime.busy() or game.flute.playing or game.camera_runtime.released_luna or game.slap.busy() or game.pull_held or game.cast_button or game.pending_spell>=0 or game.magic_held or not game.capsule_flight.is_empty() or game.phantom_wand.active() or not game.inventory.dragging_id.is_empty() or not game.inventory.candidate_id.is_empty():return false
 if "pockets" in game and is_instance_valid(game.pockets) and (game.pockets.busy() or not game.pockets.active_id().is_empty() or not game.pockets.candidate.is_empty() or not game.pockets.drag.is_empty()):return false
 return true
func _eligible(b:RigidBody3D)->bool:
 if not is_instance_valid(b) or b.stored or b.held or b.freeze or b.portal_pending() or b.in_stasis() or b.frozen>0. or not b.grounded or not b.visible or not bool(b.get_parameter("alive")) or not bool(b.get_parameter("pickable")):return false
 if b.mass>MASS_LIMIT or _body_radius(b)>_player_radius() or absf(b.size_goal-b.size_current)>.01:return false
 var d:Vector3=b.global_position-world.player.global_position
 if Vector2(d.x,d.z).length()>REACH or absf(d.y)>HEIGHT:return false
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
func _target(b:RigidBody3D)->Vector3:
 var radius:=_body_radius(b)
 var distance:=_player_radius()+radius+.095
 var forward:Vector3=world.girl.global_basis.z.normalized()
 return world.player.global_position+forward*distance+Vector3.UP*(.83*world.physical_size-_body_height(b)*.44)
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
  if not _clear(b,target) or not _path(b,b.global_position+Vector3.UP*.035,target):continue
  body=b;age=0.;last_target=target;last_safe=b.global_position
  b.held=true;b.hand_carried=true;b.local_history_epoch+=1
  b.add_collision_exception_with(world.player);world.player.add_collision_exception_with(b)
  b.sleeping=false
  world.girl.rotation.y=atan2((b.global_position-world.player.global_position).x,(b.global_position-world.player.global_position).z)
  game.cancel_pointer();game.click_goal=Vector3.INF;game.click_run=false
  game.magic_held=false;game.tool_show=0.;game.tool_blend=0.
  return true
 return false
func _detach():
 if not busy():return
 var b:=body;body=null;b.held=false;b.hand_carried=false;b.local_history_epoch+=1
 b.remove_collision_exception_with(world.player);world.player.remove_collision_exception_with(b)
 b.sleeping=false;b.reset_physics_interpolation();b.model.reset_motion()
func drop()->bool:
 if not busy() or not world.player.is_on_floor() or not _dry_release(body,body.global_position):return false
 _detach();return true
func force_detach():_detach()
func blocks_action()->bool:return busy()
func advance(dt:float):
 if not busy():return
 var b:=body
 if b.stored or b.portal_pending() or b.is_queued_for_deletion():_detach();return
 age+=dt
 var target:=_target(b)
 var requested:=target
 # Preserve real contact. If a solid obstruction prevents movement, retain
 # the actual body and relax the spring rather than tunneling through it.
 if _clear(b,target) and _path(b,b.global_position+Vector3.UP*(.025 if b.grounded else 0.),target):last_target=target
 else:target=b.global_position
 if _dry_release(b,b.global_position):last_safe=b.global_position
 var delta:=target-b.global_position
 var velocity:Vector3=b.sim_velocity()
 var desired:Vector3=world.player.velocity
 desired.y=world.player.velocity.y
 var g:float=float(ProjectSettings.get_setting("physics/3d/default_gravity",9.8))*float(b.get_parameter("gravity_scale"))*b.gravity_multiplier
 var acceleration:Vector3=delta*115.+(desired-velocity)*20.+Vector3.UP*g
 b.sim_force(acceleration.limit_length(75.)*b.mass)
 if age>.45 and ((requested-b.global_position).length()>1.1 or not bool(b.get_parameter("alive")) or not bool(b.get_parameter("pickable")) or b.mass>MASS_LIMIT or _body_radius(b)>_player_radius()):
  # Forced invalidation leaves the actual creature at its current pose and
  # releases its ordinary momentum; the body never disappears into a pocket.
  _detach()
func pose(girl:Node3D,dt:float)->bool:
 if not busy():return false
 var b:=body
 var center:Vector3=b.global_position+Vector3.UP*(_body_height(b)*.52)
 var right:=girl.global_basis.x.normalized()
 var grip_blend:=smoothstep(0.,.32,age)
 for side in ["L","R"]:
  var s:float=-1. if side=="L" else 1.
  var contact:=center+right*s*(_body_radius(b)*.75)-girl.global_basis.z.normalized()*.07
  var local:Vector3=girl.rig.to_local(contact)
  game.grip._arm(girl,side,local,grip_blend)
  for part in ["OpenPalm","OpenThumb"]:
   var mesh:Node3D=girl.rig.get_node_or_null(part+side)
   if mesh:mesh.visible=true
 return true
