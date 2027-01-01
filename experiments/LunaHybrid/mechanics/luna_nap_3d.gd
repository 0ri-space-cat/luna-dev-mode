extends RefCounted
## Voluntary sleep, not a cutscene, stun, or negative-vision effect.
## The same CharacterBody/RID and capsule change posture only along a
## checked physical path. All times are Luna's ordinary personal seconds.
const FALL:=1.80
const RISE:=1.20
const MAX_SLEEP:=30.
var game:Node
var world:Node
var actor:CharacterBody3D
var region:Node3D
var reset_id:=-1
var anchor:=Vector3.INF
var remaining:=0.
var amount:=0.
var waking:=false
var standing:Dictionary={}
var yaw:=0.
var last_reason:=""
func setup(g:Node):
 game=g;world=g.world
func active()->bool:return is_instance_valid(actor)
func asleep()->bool:return active() and not waking and remaining>0.
func _standing_row()->Dictionary:
 var shape:CapsuleShape3D=world.collider.shape
 return {"height":shape.height,"radius":shape.radius,"transform":world.collider.transform}
func _posture(t:float,source:Dictionary)->Dictionary:
 var tuck:=smoothstep(0.,.34,clampf(t,0.,1.))
 var eased:=smoothstep(.57,.98,clampf(t,0.,1.))
 var angle:=PI*.5*eased
 var radius:=lerpf(float(source.radius),float(source.radius)*1.12,eased)
 var height:=lerpf(float(source.height)*(1.-.24*tuck*(1.-eased)),float(source.height)*1.23,eased)
 # Axis follows the lateral direction of the actual curled rig.
 var center:=Vector3(0.,radius+maxf(0.,height*.5-radius)*cos(angle),0.)
 return {"height":height,"radius":radius,"transform":Transform3D(Basis(Vector3.BACK,angle),center)}
func _test_posture(row:Dictionary,at:Vector3)->bool:
 var shape:=CapsuleShape3D.new();shape.radius=row.radius;shape.height=row.height
 var query:=PhysicsShapeQueryParameters3D.new();query.shape=shape
 query.transform=Transform3D(row.transform.basis,at+row.transform.origin+Vector3.UP*.045)
 query.collision_mask=1|4|8;query.exclude=[world.player.get_rid()]
 return world.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
func _support(at:Vector3,source:Dictionary)->bool:
 var extent:float=source.height*.60
 # The body must lie entirely on permanent dry ground, rather than over
 # a ledge or on scenery merely drawn onto the background.
 for d:float in [-extent,-extent*.5,0.,extent*.5,extent]:
  var p:=at+Vector3(d,0.,0.)
  if not world.stage.is_walkable(p) or world.stage.in_water(p):return false
  var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.14,p-Vector3.UP*.16,1|2|8)
  ray.exclude=[world.player.get_rid()]
  var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(ray)
  if hit.is_empty() or not hit.collider is StaticBody3D or hit.collider.has_meta("temporary_alchemy_support") or hit.normal.y<cos(world.player.floor_max_angle) or absf(hit.position.y-at.y)>.045:return false
 return true
func _threat(at:Vector3)->bool:
 for b:Node3D in game.foxes.values():
  if not is_instance_valid(b) or b.stored or b.global_position.distance_to(at)>2.8 or absf(b.global_position.y-at.y)>.5 or not bool(b.get_parameter("alive")):continue
  if b.get_parameter("luna_relation")=="HOSTILE" or b.get_parameter("behavior_mode") in ["CHASE","ATTACK"] or b.get_meta("alchemy_social","")=="RAGE" or not b.pursuit.phase.is_empty():return true
 return false
func _eligible()->bool:
 var p:CharacterBody3D=world.player
 if not is_instance_valid(p) or world.player_outside or world.profile_staging or not p.is_on_floor() or game.health<=0. or game.modal() or game.eye_hold or world.window_slide.knockdown.active() or world.window_slide.transient_active() or world.magnetic_slide.active():return false
 if game.portals.player_transit.active() or game.door_runtime.busy() or game.ride.busy() or game.hand_carry.busy() or game.direct_hack.busy() or game.camera_runtime.released_luna or game.phantom_wand.active() or game.pockets.selected() or game.pockets.busy():return false
 if game.magic_held or game.cast_button or game.pending_spell>=0 or game.pull_held or not game.inventory.dragging_id.is_empty() or game.slap.age>=0. or world.portal_flight>0.:return false
 for key:String in ["alchemy_sink_active","alchemy_ghost_active","alchemy_rooted","alchemy_ice_active","alchemy_jet_thrust","alchemy_glide_lift","alchemy_ghost_flight","alchemy_size_active","alchemy_glide_active","alchemy_jet_active","alchemy_magnet_active"]:
  if p.has_meta(key):return false
 return true
func can_begin()->bool:
 if active() or not _eligible() or absf(world.physical_size-world.size_goal)>.001 or absf(world.size_velocity)>.005:return false
 if Vector2(world.player.velocity.x,world.player.velocity.z).length()>.15:return false
 var at:Vector3=world.player.global_position
 var row:=_standing_row()
 if not _support(at,row) or _threat(at):return false
 for mouth:Dictionary in game.portals.mouths:
  if not mouth.is_empty() and mouth.stage==world.stage and at.distance_to(mouth.center)<(mouth.radii as Vector2).length()+1.1*world.physical_size:return false
 for t:float in [.25,.5,.75,1.]:
  if not _test_posture(_posture(t,row),at):return false
 return true
func begin(seconds:float)->bool:
 if not is_finite(seconds) or seconds<=0. or seconds>MAX_SLEEP or not can_begin():return false
 actor=world.player;region=world.stage;reset_id=world.reset_count;anchor=actor.global_position;standing=_standing_row();yaw=world.girl.rotation.y
 amount=0.;remaining=seconds;waking=false;last_reason="SLEEP"
 game.cancel_pointer();game.click_goal=Vector3.INF;game.click_run=false;game.magic_held=false;game.tool_show=0.;world.jump_queued=false;world.magic_jump_kind=-1
 actor.velocity.x=0.;actor.velocity.z=0.
 return true
func request_wake():
 if active():remaining=0.
func route(event:InputEvent)->bool:
 if not active():return false
 # During the absence the player has no input authority. Waking input only
 # becomes available on real return, and is consumed rather than also casting.
 if is_instance_valid(game.time_forward) and game.time_forward.active():return true
 if event is InputEventKey and event.pressed and not event.echo:request_wake()
 elif event is InputEventMouseButton and event.pressed:request_wake()
 return true
func _apply(row:Dictionary):
 var shape:CapsuleShape3D=world.collider.shape
 shape.radius=row.radius;shape.height=row.height
 world.collider.transform=row.transform
func _restore():
 if not standing.is_empty() and is_instance_valid(world.collider):_apply(standing)
 if is_instance_valid(world.girl):
  world.girl.set_nap_eye_amount(0.);world.girl.reset_motion()
 actor=null;region=null;anchor=Vector3.INF;standing.clear();remaining=0.;amount=0.;waking=false
func interrupt(reason:="INTERRUPTED"):
 if active():
  last_reason=reason;_restore()
func pre_tick(dt:float):
 if not active():return
 if actor!=world.player or region!=world.stage or reset_id!=world.reset_count or world.player_outside or game.health<=0.:
  interrupt("MOVED");return
 if actor.global_position.distance_to(anchor)>.09 or not actor.is_on_floor():
  anchor=actor.global_position;request_wake()
 if world.window_slide.knockdown.active() or world.magnetic_slide.active() or game.portals.player_transit.active() or game.door_runtime.busy() or actor.has_meta("alchemy_sink_active") or actor.has_meta("alchemy_ghost_active") or actor.has_meta("alchemy_ice_active"):
  interrupt("DISTURBED");return
 if _threat(actor.global_position):request_wake()
 remaining=maxf(0.,remaining-dt)
 if remaining<=0.:
  # Never stand into a newly occupied overhead volume. Check the actual
  # successive poses, and wait prone if another object blocks the path.
  if not waking:
   var clear:=true
   for t:float in [0.,.25,.5,.75]:
    if not _test_posture(_posture(t,standing),actor.global_position):clear=false;break
   if clear:waking=true
  if waking:
   var next:=move_toward(amount,0.,dt/RISE)
   if not _test_posture(_posture(next,standing),actor.global_position):
    waking=false
   else:amount=next
   if amount<=.00001:
    last_reason="AWAKE";_restore();return
 else:amount=move_toward(amount,1.,dt/FALL)
 _apply(_posture(amount,standing))
 world.girl.rotation.y=lerp_angle(yaw,0.,smoothstep(0.,1.,amount))
 world.jump_queued=false;world.magic_jump_kind=-1;game.click_goal=Vector3.INF;game.click_run=false
