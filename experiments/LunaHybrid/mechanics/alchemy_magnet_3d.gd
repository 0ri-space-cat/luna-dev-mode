extends Node3D
## Native F6 magnet law: bounded continuous impulses toward another
## actual body, not teleports, pointers, changed ownership or fake copies.
const Stage=preload("res://world/hybrid_stage.gd")
const REACH:=150.*Stage.UNIT
const HEIGHT:=28.*Stage.UNIT*2.65
const EXTRA_GAP:=8.*Stage.UNIT
const SPEED_LIMIT:=115.*Stage.UNIT
const FORCE:=180.*Stage.UNIT
var game:Node
var w:Node
var projected:Dictionary={}
var contacts:Array[String]=[]
func setup(g:Node):game=g;w=g.world;name="AlchemyMagneticField"
func begin_tick():projected.clear();contacts.clear()
func _line(a:Vector3,b:Vector3,ids:Array[RID])->bool:
 var q:=PhysicsRayQueryParameters3D.create(a,b,1|8);q.exclude=ids
 return w.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _target_region(source:Node3D,target:Node3D)->bool:return (source.global_position.x>20.)==(target.global_position.x>20.)
func _free_luna()->bool:
 return not w.player.has_meta("alchemy_sink_active") and not w.player_outside and not game.ride.busy() and not game.hand_carry.busy() and not game.portals.player_transit.active() and not game.door_runtime.busy() and not game.camera_runtime.released_luna and not game.direct_hack.dragging_player() and not w.player.has_meta("alchemy_rooted") and not w.player.has_meta("alchemy_ice_active") and game.health>0.
func _free_fauna(b:RigidBody3D)->bool:
 return is_instance_valid(b) and b.visible and not b.stored and not b.held and not b.hand_carried and not b.mounted and not b.freeze and not b.portal_pending() and not b.in_stasis() and not b.earth_encased and b.frozen<=0. and not b.has_meta("flora_rooted") and not b.has_meta("alchemy_rooted") and not b.has_meta("water_bubble")
func _box_extents(r:Dictionary)->Vector3:
 var half:Vector3=r.collider.shape.size*.5;var basis:Basis=r.body.global_basis
 return Vector3(absf(basis.x.x)*half.x+absf(basis.y.x)*half.y+absf(basis.z.x)*half.z,absf(basis.x.y)*half.x+absf(basis.y.y)*half.y+absf(basis.z.y)*half.z,absf(basis.x.z)*half.x+absf(basis.y.z)*half.y+absf(basis.z.z)*half.z)
func _impulse(source:Node3D,target:Node3D,source_radius:float,target_radius:float,source_height:float,target_y:float,target_center:Vector3,mass:float,current:Vector3,normal_load:float,dt:float,id:String)->Vector3:
 if target==source or mass>4. or mass<=0. or not _target_region(source,target):return Vector3.ZERO
 var offset:Vector3=source.global_position-target.global_position;offset.y=0.
 var distance:=offset.length()
 if distance<=source_radius+target_radius+EXTRA_GAP or distance>REACH or absf(target_y-source.global_position.y)>HEIGHT:return Vector3.ZERO
 if not _line(source.global_position+Vector3.UP*source_height*.5,target_center,[source.get_rid(),target.get_rid()]):return Vector3.ZERO
 var axis:=offset/distance;var key:=target.get_instance_id()
 var velocity:Vector3=current+projected.get(key,Vector3.ZERO)
 var amount:=minf(FORCE*dt,maxf(0.,SPEED_LIMIT-velocity.dot(axis))*mass)
 if amount<=.000001:return Vector3.ZERO
 projected[key]=projected.get(key,Vector3.ZERO)+axis*amount/mass
 contacts.append(id)
 # The source F6 uses a separate planar impulse with drag. Offset only
 # the real static Coulomb load of an eligible grounded 3D rigid body so
 # the same small force is not swallowed by friction at rest.
 return axis*(amount+maxf(0.,normal_load)*dt)
func pull(source:Node3D,dt:float):
 if dt<=0. or not is_instance_valid(source):return
 var is_luna:bool=source==w.player
 if (not _free_luna() if is_luna else not _free_fauna(source)):return
 var shape:CapsuleShape3D=w.collider.shape if is_luna else source.collider.shape
 if not is_luna and _free_luna():
  var mass:float=game.luna_effective_mass();var target:CharacterBody3D=w.player
  var j:=_impulse(source,target,shape.radius,w.collider.shape.radius,shape.height,target.global_position.y,target.global_position+Vector3.UP*w.collider.shape.height*.5,mass,w.magnetic_slide.velocity,0.,dt,"LUNA")
  if not j.is_zero_approx():w.magnetic_slide.add(j/mass)
 for id:String in game.foxes:
  var b:RigidBody3D=game.foxes[id]
  if b==source or not _free_fauna(b) or b.mass>4.:continue
  var load:=0.
  # Combined terrain/capsule contact load: the native solver needs the
  # measured 1.5 factor to preserve the same pull at 30 and 60 Hz.
  if b.grounded:load=b.mass*float(ProjectSettings.get_setting("physics/3d/default_gravity",19.))*absf(float(b.record.get_parameter("gravity_scale"))*b.gravity_multiplier)*b.physics_material_override.friction*1.5
  var j:=_impulse(source,b,shape.radius,b.collider.shape.radius,shape.height,b.global_position.y,b.global_position+Vector3.UP*b.collider.shape.height*.5,b.mass,b.sim_velocity(),load,dt,id)
  if not j.is_zero_approx():b.sim_impulse(j)
 for id:String in game.inventory.records:
  var r:Dictionary=game.inventory.records[id]
  if id=="luna-door" or r.carried or game.inventory.dragging_id==id or game.inventory.candidate_id==id:continue
  _item(source,shape,r,dt,id)
 for id:String in game.pockets.records:
  var r:Dictionary=game.pockets.records[id]
  if r.slot>=0 or game.pockets.drag.get("id","")==id or game.pockets.pickup_flight.get("id","")==id or game.pockets.eating.get("id","")==id:continue
  _item(source,shape,r,dt,id)
func _item(source:Node3D,shape:CapsuleShape3D,r:Dictionary,dt:float,id:String):
 var b:RigidBody3D=r.body
 if not is_instance_valid(b) or not b.visible or b.freeze or b.mass>4. or b.collision_layer!=4 or r.model.get_parent()!=b:return
 var extent:=_box_extents(r);var pace:float=maxf(.1,float(r.pace));var load:=0.
 if game.inventory._grounded(r):load=b.mass*float(ProjectSettings.get_setting("physics/3d/default_gravity",19.))*absf(b.gravity_scale/(pace*pace))*b.physics_material_override.friction
 var j:=_impulse(source,b,shape.radius,maxf(extent.x,extent.z),shape.height,b.global_position.y-extent.y,b.global_position,b.mass,b.linear_velocity/pace,load,dt,id)
 if not j.is_zero_approx():b.sleeping=false;b.apply_central_impulse(j*pace)
