extends Node3D
## R06: ground-relative local root leases. Shared Flora's cel material and
## closed procedural vine geometry; no changes to the approved spell art,
## no replacement body, persistent property edits or kinematic teleport.
const Stage=preload("res://world/hybrid_stage.gd")
const META:=&"alchemy_rooted"
const RADIUS:=72.*Stage.UNIT
const HEIGHT:=12.*Stage.UNIT
const MASS_LIMIT:=4.
const GREEN:=[Color("#246a48"),Color("#3a9e51"),Color("#84c760"),Color("#b9e88a")]
var g:Node
var w:Node
var leases:Dictionary={}
var last_contacts:Array[String]=[]

func setup(game:Node):
 g=game;w=g.world;name="AlchemyRootLeases"
func active()->bool:return not leases.is_empty()
func rooted(b:Node)->bool:return is_instance_valid(b) and leases.has(b.get_instance_id())
func _record(b:Node)->Dictionary:
 if not is_instance_valid(b):return {}
 if b.has_meta("artifact_id"):
  var r:Dictionary=g.inventory.records.get(b.get_meta("artifact_id"),{})
  if not r.is_empty() and r.body==b and not r.carried and b.get_meta("artifact_id")!="luna-door":return r
 if b.has_meta("pocket_id"):
  var r:Dictionary=g.pockets.records.get(b.get_meta("pocket_id"),{})
  if not r.is_empty() and r.body==b and r.slot<0:return r
 return {}
func _foot(b:Node3D)->Vector3:
 var r:=_record(b)
 if r.is_empty():return b.global_position
 var half:Vector3=r.collider.shape.size*.5;var basis:Basis=b.global_basis
 return b.global_position-Vector3.UP*(absf(basis.x.y)*half.x+absf(basis.y.y)*half.y+absf(basis.z.y)*half.z)
func _dry_support(foot:Vector3,b:Node3D=null)->Dictionary:
 var scene:Node=w.lake.cave if foot.x>20. else w.lake.meadow
 if not foot.is_finite() or not is_instance_valid(scene) or scene.in_water(foot):return {}
 var q:=PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.13,foot-Vector3.UP*.13,1)
 if is_instance_valid(b):q.exclude=[b.get_rid()]
 var h:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(q)
 if h.is_empty() or not h.collider is StaticBody3D or h.normal.y<.65:return {}
 return h
func _info(b:Node3D,retain:=false)->Dictionary:
 if not is_instance_valid(b) or b.is_queued_for_deletion() or not b.is_visible_in_tree() or g.direct_hack.dragging_subject(b):return {}
 var foot:=_foot(b)
 var support:=_dry_support(foot,b)
 if support.is_empty():return {}
 var kind:=""
 var shape:Shape3D
 var pace:float=1.
 if b==w.player:
  if b.has_meta("alchemy_sink_active") or g.health<=0. or w.player_outside or not b.is_on_floor() or b.velocity.y>.1 or w.portal_flight>0. or g.portals.player_transit.active() or g.door_runtime.busy() or g.ride.busy() or g.hand_carry.busy() or g.camera_runtime.released_luna:return {}
  kind="luna";shape=w.collider.shape;pace=g.world_clock.luna_scale()
 elif g.registered_hack_clone(b):
  if not b.is_on_floor() or b.velocity.y>.1 or b.action=="BIRTH" or b.portal_in_transit or b.portal_flight>0. or b.in_stasis():return {}
  kind="clone";shape=b.collider.shape;pace=g.world_clock.simulation_scale()
 elif b is RigidBody3D and "entity_id" in b and g.foxes.get(b.entity_id)==b:
  if not b.grounded or b.stored or b.held or b.hand_carried or b.mounted or b.portal_pending() or b.in_stasis() or b.freeze or b.earth_encased or (b.mass>MASS_LIMIT and not retain) or not bool(b.get_parameter("alive")):return {}
  kind="fauna";shape=b.collider.shape;pace=b.time_pace
 else:
  var r:=_record(b)
  if r.is_empty() or not b is RigidBody3D or b.freeze or (b.mass>MASS_LIMIT and not retain) or b.collision_layer!=4 or g.pull_target==b or absf(b.linear_velocity.y)>.75 or not g.inventory._grounded(r):return {}
  kind="item";shape=r.collider.shape;pace=g.world_clock.simulation_scale()
 var radius:=.12
 var height:=.25
 if shape is CapsuleShape3D:radius=maxf(.12,shape.radius);height=shape.height
 elif shape is BoxShape3D:radius=maxf(.12,Vector2(shape.size.x,shape.size.z).length()*.5);height=shape.size.y
 return {"kind":kind,"foot":foot,"support":support,"radius":radius,"height":height,"pace":pace}
func point_for(b:Node3D,at:Vector3)->Vector3:
 # F6 body impact is centered at the real foot even if the body is
 # airborne/heavy. Ground impacts are handled only on real dry support.
 if b==w.player or g.registered_hack_clone(b) or ("entity_id" in b and g.foxes.get(b.entity_id)==b) or not _record(b).is_empty():return _foot(b)
 return at
func apply_ground(at:Vector3,seconds:float)->bool:
 if _dry_support(at).is_empty():return false
 apply_at(at,seconds);return true
func _body_id(b:Node3D)->String:
 if b==w.player:return "LUNA"
 if "entity_id" in b:return b.entity_id
 return str(b.get_meta("artifact_id",b.get_meta("pocket_id","")))
func apply_at(center:Vector3,seconds:float):
 if not center.is_finite() or not is_finite(seconds) or seconds<=0.:return
 last_contacts.clear()
 var candidates:Array=[w.player]
 candidates.append_array(g.foxes.values());candidates.append_array(w.lake.clones.values())
 for id in g.inventory.records:candidates.append(g.inventory.records[id].body)
 for id in g.pockets.records:candidates.append(g.pockets.records[id].body)
 for b:Node3D in candidates:
  if not is_instance_valid(b):continue
  var info:=_info(b)
  if info.is_empty():continue
  var foot:Vector3=info.foot
  if (center.x>20.)!=(foot.x>20.) or absf(center.y-foot.y)>HEIGHT or Vector2(center.x-foot.x,center.z-foot.z).length()>RADIUS:continue
  var begin:=center+Vector3.UP*(6.*Stage.UNIT)
  var finish:=foot+Vector3.UP*(6.*Stage.UNIT)
  if begin.distance_squared_to(finish)>.000001:
   var ray:=PhysicsRayQueryParameters3D.create(begin,finish,1|8);ray.exclude=[b.get_rid(),w.player.get_rid()]
   if not w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():continue
  _bind(b,info,seconds);last_contacts.append(_body_id(b))
func _bind(b:Node3D,info:Dictionary,seconds:float):
 var id:=b.get_instance_id()
 if leases.has(id):
  leases[id].remaining=maxf(float(leases[id].remaining),seconds)
  return
 var mesh:MeshInstance3D=g.flora_spell._mesh(self,"PotionGroundRoots")
 leases[id]={"body":b,"mesh":mesh,"remaining":seconds,"age":0.,"refresh":0.,"anchor":info.foot,"floor":info.support.position,"radius":info.radius,"height":info.height,"support_id":info.support.collider_id,"kind":info.kind}
 b.set_meta(META,true)
 # Stop horizontal motion immediately; gravity/collision are preserved.
 _stop(b)
 if b==w.player:
  g.click_goal=Vector3.INF;g.click_run=false;w.jump_queued=false;g.release_pull()
func _stop(b:Node3D):
 if b is CharacterBody3D:
  b.velocity.x=0.;b.velocity.z=0.
 elif b is RigidBody3D:
  b.linear_velocity.x=0.;b.linear_velocity.z=0.
  if b.has_meta("artifact_id") or b.has_meta("pocket_id"):b.angular_velocity=Vector3.ZERO
func release_body(b:Node3D)->bool:
 if not is_instance_valid(b) or not rooted(b):return false
 _release(b.get_instance_id());return true
func _release(id:int):
 var row:Dictionary=leases[id]
 if is_instance_valid(row.body):row.body.remove_meta(META)
 if is_instance_valid(row.mesh):row.mesh.hide();row.mesh.queue_free()
 leases.erase(id)
func _draw(row:Dictionary,info:Dictionary):
 var mesh:MeshInstance3D=row.mesh;mesh.global_position=row.floor
 var m:ImmediateMesh=mesh.mesh;m.clear_surfaces()
 var grown:=smoothstep(0.,.48,float(row.age))*smoothstep(0.,.26,float(row.remaining))
 if grown<.008:return
 var r:float=maxf(.14,float(info.radius))
 var h:float=minf(float(info.height)*.40,r*.72+.10)
 var face:Vector3=w.camera.global_basis.z
 var width:=clampf(r*.17,.025,.065)
 m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 # Three botanical rooted shoots. Each grows from a wide ground anchor
 # and bends over the feet/grounded object, with a second low lateral root.
 for strand in 3:
  var phase:=TAU*float(strand)/3.+.15
  var line:=PackedVector3Array()
  for i in range(ceili(24.*grown)+1):
   var t:=minf(grown,float(i)/24.)
   var a:=phase+1.85*t
   var radius:=r*lerpf(1.95,.80,smoothstep(0.,.67,t))
   line.append(Vector3(cos(a)*radius,.014+h*sin(PI*t*.84)*smoothstep(.10,.52,t),sin(a)*radius))
  if line.size()<2:continue
  g.flora_spell._tube(m,line,width,GREEN[strand%2],true)
  var branch:=PackedVector3Array()
  var tangent:=phase-.55
  for i in range(ceili(10.*grown)+1):
   var t:=minf(grown,float(i)/10.)
   var a:=lerpf(phase,tangent,t)
   branch.append(Vector3(cos(a)*r*(1.9+.68*t),.012+.023*sin(PI*t),sin(a)*r*(1.9+.68*t)))
  g.flora_spell._tube(m,branch,width*.62,GREEN[0])
  for f:float in [.35,.72]:
   var idx:=roundi(f*24.)
   if idx>=line.size():continue
   var at:=line[idx];var out:=Vector3(at.x,0.,at.z).normalized()
   var len:=clampf(r*.68,.095,.23)*smoothstep(f,f+.08,grown)
   var direction:=out*.9+Vector3.UP*.72
   g.flora_spell._leaf(m,at,direction,direction.cross(face),len,GREEN[2])
 m.surface_end()
func tick(dt:float):
 if dt<=0.:return
 for id:int in leases.keys():
  var row:Dictionary=leases[id]
  if not is_instance_valid(row.body):_release(id);continue
  var b:Node3D=row.body
  # A real local stasis suspends the lease on that grounded identity.
  # No timer replay or global clock change.
  if b.has_method("in_stasis") and b.in_stasis():continue
  var info:=_info(b,true)
  if info.is_empty() or info.support.collider_id!=row.support_id or (info.foot as Vector3).distance_to(row.anchor)>maxf(.23,float(info.radius)*.7):
   _release(id);continue
  var elapsed:float=dt*float(info.pace)
  row.remaining-=elapsed;row.age+=elapsed;row.refresh+=dt
  if row.remaining<=.00001:_release(id);continue
  _stop(b)
  if row.refresh>=1./24.:
   row.refresh=0.;_draw(row,info)
