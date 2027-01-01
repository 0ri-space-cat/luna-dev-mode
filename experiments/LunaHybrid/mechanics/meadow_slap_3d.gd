extends Node
## Comic nonlethal F6 physical nudge. A single contact at the strike
## frame, based on the actual articulated hand or carried solid tool.
const Fox=preload("res://mechanics/fox_body.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const WINDUP:=.105
const RECOVERY:=.30
const NORMAL_PUSH_SPEED:=95.*Stage.UNIT
const MAX_COMIC_SPEED:=1800.*Stage.UNIT
const MAX_COMIC_LIFT:=250.*Stage.UNIT
const WAND_REACH:=90.*Stage.UNIT
const PALM_REACH:=66.*Stage.UNIT
const TOOL_REACH:=80.*Stage.UNIT
const CONTACT_RADIUS:=8.*Stage.UNIT
var world:Node3D
var gameplay:Node
var age:=-1.
var heading:=Vector3.BACK
var tool:=""
var low_contact:=false
var contacts:=0
var last_target:=""
var last_impulse:=Vector3.ZERO
var last_pose:Dictionary={}
var previous_tip:=Vector3.INF
var initial_yaw:=0.

func setup(owner:Node3D,g:Node):
 world=owner;gameplay=g;name="ComicPhysicalNudge"

func busy()->bool:return age>=0.
func carried_tool()->String:
 return gameplay.active_tool if gameplay.tool_is_carried(gameplay.active_tool) else ""
func mode()->String:return "wand" if tool=="wand" else "palm" if tool in ["","luna-door"] else "tool"
func available()->bool:
 return not gameplay.modal() and gameplay.eyes_open() and not gameplay.magic_held and not Input.is_key_pressed(KEY_SHIFT) and not gameplay.cast_button and gameplay.pending_spell<0 and not gameplay.pull_held and gameplay.capsule_flight.is_empty() and not gameplay.portals.player_transit.active() and gameplay.inventory.dragging_id.is_empty() and not gameplay.hud._selected_pocket() and not gameplay.hud.hud.bag_open and carried_tool()!="portal-gun" and (not is_instance_valid(gameplay.hidden_hack) or gameplay.hidden_hack.windup<0.) and (not is_instance_valid(gameplay.spatial_wand) or gameplay.spatial_wand.request.is_empty())

func begin(screen:Vector2)->bool:
 if busy():return true
 if not available() or not screen.is_finite() or not get_viewport().get_visible_rect().has_point(screen) or gameplay.hud.is_pointer_over_ui(screen):return false
 var hit:Dictionary=gameplay.cursor_ray(screen)
 var pointed:Node3D=hit.get("collider") as Node3D
 var at:Vector3=pointed.global_position if _compatible(pointed) else gameplay.aim_point(screen)
 heading=at-world.player.global_position;heading.y=0.
 if heading.length_squared()<.001:heading=world.girl.global_basis.z;heading.y=0.
 heading=heading.normalized()
 tool=carried_tool()
 initial_yaw=world.girl.rotation.y
 low_contact=false
 # Match F6's locked low strike choice using a reachable body along the
 # initial heading, including a slightly off-silhouette aim. No homing.
 var nearby:=_initial_low_candidate()
 if is_instance_valid(nearby):
  var top:float=nearby.global_position.y+nearby.collider.shape.height-world.player.global_position.y
  low_contact=top<world.collider.shape.height*.57
 age=0.;last_target="";last_impulse=Vector3.ZERO;previous_tip=Vector3.INF;last_pose={}
 gameplay.click_goal=Vector3.INF;gameplay.click_run=false;gameplay.tool_show=0.
 return true

func cancel():
 age=-1.;tool="";previous_tip=Vector3.INF
 if is_instance_valid(gameplay.held_mesh):gameplay.held_mesh.hide()
 gameplay.tool_blend=0.
 gameplay.grip.restore(world.girl,true)

func _compatible(body:Node3D)->bool:
 return is_instance_valid(body) and body is Fox and gameplay.foxes.get(body.entity_id)==body and body.visible and not body.stored and not body.held and not body.portal_pending() and not body.is_queued_for_deletion() and not body.freeze and not body.in_stasis() and bool(body.get_parameter("alive")) and (body.global_position.x>20.)==(world.player.global_position.x>20.)

func _initial_low_candidate()->Node3D:
 var best:Node3D;var distance:=INF
 var at:Vector3=world.player.global_position
 var width:float=CONTACT_RADIUS*world.physical_size
 var tip:=at+heading*_reach()
 for body:Node3D in gameplay.foxes.values():
  if not _compatible(body):continue
  var gap:Vector3=body.global_position-at;gap.y=0.
  var p:=at+gap
  if gap.dot(heading)<=0. or gap.length()>_reach()+body.collider.shape.radius+width:continue
  if Geometry3D.get_closest_point_to_segment(p,at,tip).distance_to(p)>body.collider.shape.radius+width:continue
  var center:Vector3=body.global_position+Vector3.UP*(body.collider.shape.height*.44)
  if not _clear_line(at+Vector3.UP*world.collider.shape.height*.55,center,body):continue
  if gap.length()<distance:distance=gap.length();best=body
 return best

func _clear_line(a:Vector3,b:Vector3,target:Node3D)->bool:
 var q:=PhysicsRayQueryParameters3D.create(a,b,1|8);q.exclude=[world.player.get_rid(),target.get_rid()]
 return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func tick_pose(real_dt:float)->bool:
 if not busy():return false
 if not available() or carried_tool()!=tool:cancel();return false
 var before:=age;age+=gameplay.world_clock.luna_delta(real_dt)
 if age>=RECOVERY:cancel();return false
 var target_yaw:=atan2(heading.x,heading.z)
 world.girl.rotation.y=lerp_angle(initial_yaw,target_yaw,smoothstep(0.,WINDUP*.8,age))
 # Draw back, a decisive planted contact pose, then follow-through and
 # return. The active hand is the same rig and the selected true prop.
 var wind:=smoothstep(0.,.04,age)*(1.-smoothstep(.045,WINDUP,age))
 var follow:=smoothstep(.155,.205,age)*(1.-smoothstep(.22,RECOVERY,age))
 var swing:=deg_to_rad(68.*wind-39.*follow)
 var weight:=smoothstep(0.,.045,age)*(1.-smoothstep(.195,RECOVERY,age))
 if before<WINDUP and age>=WINDUP:swing=0.;weight=1.
 var show_tool:bool=mode()!="palm" and is_instance_valid(gameplay.held_mesh)
 if is_instance_valid(gameplay.held_mesh):gameplay.held_mesh.visible=show_tool and weight>.06
 last_pose=gameplay.grip.slap_pose(world.girl,heading,swing,weight,low_contact,show_tool)
 if before<WINDUP and age>=WINDUP:_contact(last_pose)
 previous_tip=last_pose.get("tip",Vector3.INF)
 return true

func _reach()->float:
 return (WAND_REACH if mode()=="wand" else PALM_REACH if mode()=="palm" else TOOL_REACH)*world.physical_size

func _capsule(a:Vector3,b:Vector3,radius:float)->Array:
 var d:=b-a
 var shape:=CapsuleShape3D.new();shape.radius=radius;shape.height=maxf(radius*2.,d.length()+radius*2.)
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape
 q.transform=Transform3D(Basis(Quaternion(Vector3.UP,d.normalized())) if d.length_squared()>.00001 else Basis.IDENTITY,(a+b)*.5)
 q.collision_mask=4;q.exclude=[world.player.get_rid()]
 return world.get_world_3d().direct_space_state.intersect_shape(q,24)

func _contact(pose:Dictionary):
 if pose.is_empty():return
 var from:Vector3=pose.get("shoulder",Vector3.INF)
 var wrist:Vector3=pose.get("wrist",Vector3.INF)
 var tip:Vector3=pose.get("tip",Vector3.INF)
 if not from.is_finite() or not wrist.is_finite() or not tip.is_finite():return
 var width:float=CONTACT_RADIUS*world.physical_size
 var hits:=_capsule(from,wrist,width)+_capsule(wrist,tip,width)
 if previous_tip.is_finite():hits.append_array(_capsule(previous_tip,tip,width))
 var best:RigidBody3D;var best_distance:=INF
 var at:Vector3=world.player.global_position
 for h:Dictionary in hits:
  var target:Node3D=h.collider
  if not _compatible(target):continue
  var gap:Vector3=target.global_position-at
  var planar:=Vector3(gap.x,0.,gap.z)
  if planar.dot(heading)<=0. or planar.length()>_reach()+target.collider.shape.radius+width:continue
  # The actual body is touched by the rig capsule, but an opaque wall
  # between the actor and that body's physical midpoint still wins.
  var center:Vector3=target.global_position+Vector3.UP*(target.collider.shape.height*.44)
  if not _clear_line(at+Vector3.UP*world.collider.shape.height*.55,center,target) or not _clear_line(from,center,target) or not _clear_line(wrist,center,target):continue
  if planar.length()<best_distance:best_distance=planar.length();best=target
 if not is_instance_valid(best):return
 var v:=push_velocity(world.physical_size,best.size_current,gameplay.luna_effective_mass(),best.mass)
 var dir:=best.global_position-at;dir.y=0.;dir=dir.normalized()
 var impulse:Vector3=(dir*v.x+Vector3.UP*v.y)*best.mass
 if not best.take_comic_nudge(impulse):return
 last_impulse=impulse;last_target=best.entity_id;contacts+=1

static func push_velocity(source_size:float,target_size:float,source_mass:float,target_mass:float)->Vector2:
 var ratio:=maxf(.05,source_size)/maxf(.05,target_size)
 var mass_factor:=sqrt(maxf(.001,source_mass)/maxf(.001,target_mass))
 var planar:=clampf(NORMAL_PUSH_SPEED*pow(ratio,2.)*mass_factor,Stage.UNIT,MAX_COMIC_SPEED)
 var lift:=MAX_COMIC_LIFT*smoothstep(1.05,4.,ratio)*clampf(mass_factor,.15,1.)
 return Vector2(planar,lift)
