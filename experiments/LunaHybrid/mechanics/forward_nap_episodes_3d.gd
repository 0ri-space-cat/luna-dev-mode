extends RefCounted
## F6 FOX_NAP / SOLO_NAP / GIANT_DONUT episode bank. Candidate selection and every step
## use real 3D geometry, the current authoritative live fox roster and
## the normal absence controller. No animals are created or repositioned.
const Stage=preload("res://world/hybrid_stage.gd")
const PACK:=125.
const SEARCH:=320.
var f:Node
var game:Node
var world:Node
var mode:=""
var outcome:=""
var last_episode:=""
var goal:=Vector3.INF
var next_scan:=.15
var next_refresh:=0.
var previous:=Vector3.INF
var stuck:=0.
var friends:Array[Node3D]=[]
var donut_id:=""
var donut_instance:=0
var donut_before:=1.
var donut_requested:=false
var donut_failed:=false
var donut_return_goal:=Vector3.INF
func setup(controller:Node):
 f=controller;game=f.g;world=f.w
func begin():
 mode="";outcome="";last_episode="";goal=Vector3.INF;next_scan=.15;next_refresh=0.;previous=Vector3.INF;stuck=0.;friends.clear();donut_id="";donut_instance=0;donut_before=1.;donut_requested=false;donut_failed=false;donut_return_goal=Vector3.INF
func _distance(a:Vector3,b:Vector3)->float:return f._screen_distance(f.region if is_instance_valid(f.region) else world.stage,a,b)
func _eligible_fox(b:Node3D,center:Vector3,radius:float)->bool:
 if not is_instance_valid(b) or b.species!="fox" or game.foxes.get(b.entity_id)!=b or b.stored or b.held or b.hand_carried or b.mounted or b.portal_pending() or b.freeze or b.in_stasis() or b.earth_encased or b.frozen>0. or b.burned>0. or not b.grounded or b.hp<=0 or not bool(b.get_parameter("alive")) or not bool(b.get_parameter("ai_enabled")):return false
 if b.get_parameter("control_source")!="NONE" or b.get_parameter("luna_relation") not in ["NEUTRAL","FRIEND","LOVE"] or b.get_parameter("behavior_mode") in ["CHASE","ATTACK"] or not b.pursuit.phase.is_empty() or b.get_meta("alchemy_social","")=="RAGE":return false
 if (b.global_position.x>20.)!=(center.x>20.) or absf(b.global_position.y-center.y)>.10 or _distance(b.global_position,center)>radius:return false
 if world.stage.in_water(b.global_position) or b.has_meta("alchemy_sink_active") or b.has_meta("alchemy_ghost_active") or b.has_meta("alchemy_rooted") or b.has_meta("flora_rooted") or b.has_meta("water_bubble"):return false
 return bool(b.get_parameter("asleep")) or b.can_voluntary_nap()
func _foxes(center:Vector3,radius:float)->Array[Node3D]:
 var result:Array[Node3D]=[]
 for b:Node3D in game.foxes.values():
  if _eligible_fox(b,center,radius):result.append(b)
 return result
func _spot_valid(at:Vector3)->bool:
 if not at.is_finite():return false
 var n:RefCounted=game.luna_nap
 var row:Dictionary=n._standing_row()
 if not n._support(at,row) or n._threat(at):return false
 for t:float in [.25,.5,.75,1.]:
  if not n._test_posture(n._posture(t,row),at):return false
 if not f._dry_path(at):return false
 return true
func _fox_plan()->Vector3:
 var at:Vector3=f.subject.global_position
 var nearby:=_foxes(at,SEARCH)
 if nearby.size()<2:return Vector3.INF
 if _foxes(at,100.).size()>=2 and _spot_valid(at):return at
 nearby.sort_custom(func(a,b):return a.global_position.distance_squared_to(at)<b.global_position.distance_squared_to(at))
 if nearby.size()>8:nearby.resize(8)
 var best:=Vector3.INF;var score:=INF
 for i in nearby.size():
  for j in range(i+1,nearby.size()):
   var a:Vector3=nearby[i].global_position;var b:Vector3=nearby[j].global_position
   if _distance(a,b)>PACK*1.6:continue
   var center:=a.lerp(b,.5)
   for offset:Vector2 in [Vector2.ZERO,Vector2(45,0),Vector2(-45,0),Vector2(0,40),Vector2(0,-40),Vector2(55,40),Vector2(-55,40)]:
    var p:=center+Vector3(offset.x*Stage.UNIT,0.,offset.y*Stage.UNIT/Stage.S)
    p.y=world.stage.height_at(Vector2(p.x,p.z),-4.)
    var distance:=_distance(at,p);var spread:=maxf(_distance(a,p),_distance(b,p));var candidate:=distance+spread*2.
    if distance>SEARCH or spread>PACK or candidate>=score:continue
    if not _spot_valid(p):continue
    best=p;score=candidate
 return best
func _valid_donut(r:Dictionary,center:Vector3,minimum:=false)->bool:
 if r.is_empty() or r.kind!="food" or game.pockets.records.get(r.id,{})!=r or game.pockets.ui.hud.instance_item_art.get(r.id,"")!="donut" or int(r.slot)>=0 or not is_instance_valid(r.body):return false
 var b:RigidBody3D=r.body
 if int(b.get_instance_id())!=donut_instance and minimum or b.freeze or not b.visible or b.has_meta("alchemy_rooted") or r.model.get_parent()!=b or (b.global_position.x>20.)!=(center.x>20.) or world.stage.in_water(b.global_position):return false
 if minimum:return float(r.size_current)>=1.4
 if float(r.size)>=1.4 or game.pockets.size_busy(r) or Vector2(b.linear_velocity.x,b.linear_velocity.z).length()>.3 or absf(b.linear_velocity.y)>.25:return false
 # Canonical F6 grounded food, not a row in the bag or a floating prop.
 var pose:Transform3D=game.pockets._resize_pose(r,float(r.size),true)
 return pose.origin.is_finite()
func _donut_plan()->Dictionary:
 if donut_failed or not game.wands.hack_wand_developer() or game.pockets.selected() or game.pockets.busy():return {}
 var at:Vector3=f.subject.global_position
 var selected:Dictionary={};var best:=INF
 for r:Dictionary in game.pockets.records.values():
  if not _valid_donut(r,at) or _distance(r.body.global_position,at)>SEARCH:continue
  # The F6 plan stands outside the enlarged food. Use its actual footprint,
  # capsule/ray geometry and dry path in 3D instead of copying pixel radii.
  var origin:Vector3=r.body.global_position
  var minimum:=maxf(1.02,world.collider.shape.radius+maxf(r.base_box.x,r.base_box.z)+.18)
  for radius:float in [minimum,minimum+.14,minimum+.28]:
   if radius>game.pockets.REACH-.10:continue
   for i in 12:
    var angle:=TAU*float(i)/12.
    var p:=origin+Vector3(cos(angle)*radius,0.,sin(angle)*radius)
    p.y=world.stage.height_at(Vector2(p.x,p.z),-4.)
    var distance:=_distance(at,p)
    if distance>=best or distance>SEARCH or absf(p.y-origin.y)>.30 or not f._dry_path(p):continue
    best=distance;selected={"id":r.id,"instance":r.body.get_instance_id(),"point":p,"before":r.size}
 return selected
# Return Luna next to the enlarged actual food, not with her capsule
# interleaved into the donut's conservative rewind envelope. She walks
# out of the volume using the ordinary dry-path solver.
func _safe_donut_return(r:Dictionary,at:Vector3)->bool:
 var size:Vector3=r.collider.shape.size
 var bounds: AABB=r.body.global_transform*AABB(-size*.5,size)
 var radius:float=world.collider.shape.radius+.045
 return at.x+radius<bounds.position.x or at.x-radius>bounds.end.x or at.z+radius<bounds.position.z or at.z-radius>bounds.end.z
func _pick_donut_return(r:Dictionary)->Vector3:
 var here:Vector3=f.subject.global_position
 var origin:Vector3=r.body.global_position
 if _safe_donut_return(r,here):return here
 var best:=Vector3.INF;var distance:=INF
 for radius:float in [1.05,1.25,1.45]:
  for i in 12:
   var a:=TAU*float(i)/12.
   var p:=origin+Vector3(cos(a)*radius,0.,sin(a)*radius)
   p.y=world.stage.height_at(Vector2(p.x,p.z),-4.)
   if not _safe_donut_return(r,p) or not f._dry_path(p):continue
   var gap:=_distance(here,p)
   if gap<distance:distance=gap;best=p
 return best
func _try_enlarge()->bool:
 var r:Dictionary=game.pockets.records.get(donut_id,{})
 if not game.wands.hack_wand_developer() or r.is_empty() or r.body.get_instance_id()!=donut_instance or not _valid_donut(r,f.subject.global_position) or not game.pockets._reachable(r):return false
 var offset:Vector3=r.body.global_position-f.subject.global_position
 world.girl.rotation.y=atan2(offset.x,offset.z)
 # Actual facing/contact and unobstructed physical food. The same
 # authorised size request used by the editor performs the mutation.
 if not game.direct_hack._facing(r.body.global_position) or not game.direct_hack._artifact_at(r.body).is_finite():return false
 var contact:Vector3=game.direct_hack.bonk.contact({"kind":"food","body":r.body})
 var shoulder:Vector3=world.girl.to_global(world.girl.rig.get_bone_global_pose(world.girl.joints.ShoulderR).origin)
 # The normal physical bonk crouches toward a low object. Test the
 # actual planar hand/wand reach rather than the standing shoulder height.
 if not contact.is_finite() or Vector2(shoulder.x-contact.x,shoulder.z-contact.z).length()>.94*world.physical_size:return false
 for size:float in [2.,1.8,1.6]:
  if size<donut_before*1.5:continue
  if game.pockets.request_food_size(r,size):donut_requested=true;donut_return_goal=Vector3.INF;return true
 return false
func _try_nap(with_foxes:bool)->bool:
 var n:RefCounted=game.luna_nap
 var at:Vector3=f.subject.global_position
 var list:Array[Node3D]=[]
 if with_foxes:list=_foxes(at,PACK)
 if with_foxes and list.size()<2:return false
 var duration:float=f.remaining*game.world_clock.luna_scale()/maxf(.001,game.world_clock.simulation_scale())+3.0
 if not n.begin(duration):return false
 friends.clear()
 for b:Node3D in list:
  var personal:float=f.remaining*b.time_pace/maxf(.001,game.world_clock.simulation_scale())+6.0
  if bool(b.get_parameter("asleep")) or b.try_voluntary_nap(personal):friends.append(b)
 outcome="FOX_NAP" if friends.size()>=2 else "SOLO_NAP"
 return true
func drive(dt:float)->Variant:
 # Null delegates to the ordinary real-time mover/gate. A nap is an
 # exclusive voluntary action, not a simultaneous autonomous walk.
 if game.luna_nap.active():return Vector2.ZERO
 if outcome=="GIANT_DONUT":return Vector2.ZERO
 if not outcome.is_empty():return Vector2.ZERO if game.luna_nap.asleep() else null
 if not f.subject.is_on_floor():return null
 if mode.is_empty() and f.elapsed_world>=next_scan and f.remaining>9.:
  next_scan=f.elapsed_world+1.5
  goal=_fox_plan()
  if goal.is_finite():mode="FOX_NAP";next_refresh=f.elapsed_world+.5;previous=f.subject.global_position;stuck=0.
  else:
   var plan:=_donut_plan()
   if not plan.is_empty():mode="GIANT_DONUT";goal=plan.point;donut_id=plan.id;donut_instance=int(plan.instance);donut_before=float(plan.before);next_refresh=f.elapsed_world+.5;previous=f.subject.global_position;stuck=0.
 if mode=="FOX_NAP":
  if f.elapsed_world>=next_refresh:
   next_refresh=f.elapsed_world+.5
   var p:=_fox_plan()
   if p.is_finite():goal=p
   else:mode="";goal=Vector3.INF
  if mode=="FOX_NAP":
   if f.remaining<=5.:
    # Brake before committing the checked prone collision.
    if Vector2(f.subject.velocity.x,f.subject.velocity.z).length()>.15:return Vector2.ZERO
    if _try_nap(true):return Vector2.ZERO
    if f.remaining<=2.5:mode="";goal=Vector3.INF
   if mode=="FOX_NAP":
    var at:Vector3=f.subject.global_position
    if goal.is_finite() and _distance(at,goal)<=7. and _spot_valid(at):return Vector2.ZERO
    if previous.is_finite() and f._planar(at,previous)<.00015:stuck+=dt
    else:stuck=0.
    previous=at
    if stuck>.8 or not f._dry_path(goal):mode="";goal=Vector3.INF
    else:return Vector2(goal.x-at.x,goal.z-at.z).normalized()
 if mode=="GIANT_DONUT":
  var r:Dictionary=game.pockets.records.get(donut_id,{})
  if donut_requested:
   if r.is_empty() or r.body.get_instance_id()!=donut_instance or int(r.slot)>=0:mode="";donut_failed=true
   elif not game.pockets.size_busy(r):
    if float(r.size_current)>=1.4 and float(r.size_current)>=donut_before*1.5-.02:
     var here:Vector3=f.subject.global_position
     if _safe_donut_return(r,here):
      if Vector2(f.subject.velocity.x,f.subject.velocity.z).length()>.15:return Vector2.ZERO
      outcome="GIANT_DONUT";return Vector2.ZERO
     if not donut_return_goal.is_finite():donut_return_goal=_pick_donut_return(r)
     if donut_return_goal.is_finite() and f._dry_path(donut_return_goal):
      return Vector2(donut_return_goal.x-here.x,donut_return_goal.z-here.z).normalized()
    mode="";donut_failed=true
   else:return Vector2.ZERO
  elif r.is_empty() or r.body.get_instance_id()!=donut_instance or not _valid_donut(r,f.subject.global_position) or not game.wands.hack_wand_developer() or f.remaining<2.8:
   mode="";donut_failed=true
  else:
   var at:Vector3=f.subject.global_position
   if goal.is_finite() and f._planar(at,goal)<=.075:
    if Vector2(f.subject.velocity.x,f.subject.velocity.z).length()>.15:return Vector2.ZERO
    if _try_enlarge():return Vector2.ZERO
    mode="";donut_failed=true
   else:
    if previous.is_finite() and f._planar(at,previous)<.00015:stuck+=dt
    else:stuck=0.
    previous=at
    if stuck>.8 or not f._dry_path(goal):mode="";donut_failed=true
    else:return Vector2(goal.x-at.x,goal.z-at.z).normalized()
  goal=Vector3.INF;donut_requested=false
 if f.remaining<=2.5 and f.remaining>0.:
  if Vector2(f.subject.velocity.x,f.subject.velocity.z).length()>.15:return Vector2.ZERO
  if _try_nap(false):return Vector2.ZERO
 return null
func complete():
 last_episode=""
 if outcome=="GIANT_DONUT":
  var r:Dictionary=game.pockets.records.get(donut_id,{})
  if not r.is_empty() and _valid_donut(r,f.subject.global_position,true) and not game.pockets.size_busy(r) and _distance(r.body.global_position,f.subject.global_position)<=240.:last_episode="GIANT_DONUT"
  return
 if not game.luna_nap.asleep():return
 if outcome=="FOX_NAP":
  var count:=0
  var at:Vector3=f.subject.global_position
  for b:Node3D in friends:
   if _eligible_fox(b,at,PACK) and bool(b.get_parameter("asleep")):count+=1
  last_episode="FOX_NAP" if count>=2 else "SOLO_NAP"
 elif outcome=="SOLO_NAP":last_episode="SOLO_NAP"
