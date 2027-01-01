extends RefCounted
## F6 attack phases, resolved on actual 3D ground and collision. The
## ordinary pursuit stops outside the compound physical footprints.
const UNIT=.010625
const DURATIONS={"WINDUP":.32,"LUNGE":.20,"RETREAT":.52,"RECOVER":.36}
var phase:=""
var remaining:=0.
var angry:=false
var heading:=Vector3.ZERO
var b:RigidBody3D
func setup(owner:RigidBody3D):b=owner
func snapshot()->Dictionary:return {"phase":phase,"remaining":remaining}
static func valid_state(raw:Variant)->bool:
	return raw is Dictionary and raw.has_all(["phase","remaining"]) and raw.phase is String and (raw.remaining is float or raw.remaining is int) and is_finite(float(raw.remaining)) and ((raw.phase=="" and raw.remaining==0.) or (DURATIONS.has(raw.phase) and raw.remaining>0. and raw.remaining<=DURATIONS[raw.phase]+.0001))
func restore(raw:Dictionary):
	phase=raw.phase;remaining=raw.remaining;angry=false;heading=Vector3.ZERO
func clear():
	phase="";remaining=0.;angry=false;heading=Vector3.ZERO;social_target_id=""
func _enter(next:String):phase=next;remaining=DURATIONS[next]
func _world()->Node:return b.brain.get_parent() if is_instance_valid(b.brain) else null
func _valid()->bool:
	var w:=_world()
	if not is_instance_valid(w) or not is_instance_valid(w.gameplay) or b.brain!=w.player or w.player_outside or w.gameplay.health<=0. or w.gameplay.portals.player_transit.active():return false
	if "ride_runtime" in w.gameplay and is_instance_valid(w.gameplay.ride_runtime) and w.gameplay.ride_runtime.has_method("is_riding") and w.gameplay.ride_runtime.is_riding():return false
	if b.get_parameter("target_group") not in ["LUNA","ANY"] or b.get_parameter("control_source")!="NONE" or b.stored or b.held or b.portal_pending() or b.freeze or b.in_stasis() or b.frozen>0. or not b.grounded:return false
	if (b.global_position.x>20.)!=(b.brain.global_position.x>20.):return false
	if is_instance_valid(w.gameplay.alchemy) and w.gameplay.alchemy.mist.obscures(b,w.player):return false
	return b.global_position.distance_to(b.brain.global_position)<=float(b.record.get_parameter("sense_range"))*80.*UNIT
func _attack_target()->bool:return _valid() and not b.brain.has_meta("alchemy_sink_active") and not b.brain.has_meta("alchemy_ghost_active") and b.record.get_parameter("luna_relation") not in ["FRIEND","LOVE"] and not b.illusion_goal.is_finite() and not b.music_goal.is_finite()
func _offset()->Vector3:
	var d:Vector3=b.brain.global_position-b.global_position;d.y=0.;return d
func _radius()->float:
	var w:=_world();return b.collider.shape.radius+w.collider.shape.radius
func _clear_line()->bool:
	var w:=_world()
	var q:=PhysicsRayQueryParameters3D.create(b.global_position+Vector3.UP*.1,b.brain.global_position+Vector3.UP*.1,1|8|4)
	q.exclude=[b.get_rid(),w.player.get_rid()]
	return b.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _in_reach(contact:=false)->bool:
	if not _attack_target() or not b.brain.is_on_floor() or absf(b.brain.global_position.y-b.global_position.y)>5.*UNIT or _offset().length()>_radius()+(9. if contact else 18.)*UNIT:return false
	return _clear_line()
func _safe(direction:Vector3,distance:=.25)->bool:
	if direction.length_squared()<.001:return false
	var w:=_world()
	if not is_instance_valid(w) or not is_instance_valid(w.lake):return false
	var stage:Node3D=w.lake.cave if b.global_position.x>20. else w.lake.meadow
	var point:Vector3=b.global_position+direction.normalized()*distance
	if not stage.is_walkable(point) or absf(stage.height_at(Vector2(point.x,point.z),-4.)-b.global_position.y)>.20:return false
	# Real wall/body capsule, plus edge footprint. Never steer off support.
	for i in 4:
		var angle:=i*PI*.5
		if not stage.is_walkable(point+Vector3(cos(angle),0,sin(angle))*b.collider.shape.radius):return false
	return b.can_place(point,b.size_current)
func steer(direction:Vector3,wide:=false,distance:=.25)->Vector3:
	if direction.length_squared()<.001:return Vector3.ZERO
	var angles:Array=[0.,.65,-.65,PI*.5,-PI*.5] if wide else [0.,.65,-.65]
	# Per-body memory/rng sign avoids synchronized lockstep.
	if b.entity_id.hash()%2==0:angles=[0.,-.65,.65,-PI*.5,PI*.5] if wide else [0.,-.65,.65]
	for angle:float in angles:
		var d:=direction.normalized().rotated(Vector3.UP,angle)
		if _safe(d,distance):return d
	return Vector3.ZERO
func garden_calm()->bool:
	var w:=_world()
	return is_instance_valid(w) and is_instance_valid(w.gameplay) and is_instance_valid(w.gameplay.alchemy) and w.gameplay.alchemy.garden.calm(b)
func angel_target()->Node3D:
	var w:=_world()
	if not is_instance_valid(w) or not is_instance_valid(w.gameplay) or not is_instance_valid(w.gameplay.alchemy):return null
	return w.gameplay.alchemy.angel_target(b)
func angel_follow(target:Node3D,speed:float)->Vector3:
	clear()
	var w:=_world()
	var d:Vector3=target.global_position-b.global_position;d.y=0.
	var other_radius:float=w.collider.shape.radius if target==w.player else target.collider.shape.radius
	return _approach(d.normalized(),d.length(),b.collider.shape.radius+other_radius+12.*UNIT,speed*.78)
func pursuit(mode:String,dt:float,speed:float)->Vector3:
	if not _valid():clear();return Vector3.ZERO
	var diff:=_offset();var distance:=diff.length()
	if distance<.001:diff=Vector3.RIGHT
	var forward:=diff.normalized()
	if mode=="ATTACK":
		if not _attack_target():clear();return Vector3.ZERO
		angry=true;heading=forward
		if phase=="":
			if _in_reach():_enter("WINDUP")
			else:return _approach(forward,distance,_radius()+7.*UNIT,speed)
		if dt<=0.:return Vector3.ZERO
		remaining=maxf(0.,remaining-dt)
		match phase:
			"WINDUP":
				if not _in_reach():clear();return _approach(forward,distance,_radius()+7.*UNIT,speed)
				if remaining<=0.:_enter("LUNGE")
				return Vector3.ZERO
			"LUNGE":
				if remaining<=0.:
					_enter("RETREAT")
					if _in_reach(true):_strike()
					return Vector3.ZERO
				if not _in_reach():_enter("RETREAT");return Vector3.ZERO
				var gap:=maxf(0.,distance-_radius()-3.*UNIT)
				return steer(forward,false,minf(.18,maxf(.035,gap)))*minf(speed,maxf(0.,gap/maxf(dt,.001)))
			"RETREAT":
				if remaining<=0.:_enter("RECOVER");return Vector3.ZERO
				return steer(-forward,true)*speed
			"RECOVER":
				if remaining<=0.:clear()
				return Vector3.ZERO
		return Vector3.ZERO
	clear()
	if mode=="FLEE":return steer(-forward,true)*speed*.78 if distance<float(b.record.get_parameter("sense_range"))*80.*UNIT*.9 else Vector3.ZERO
	var gap:=maxf(_radius()+.22,.85 if mode=="FOLLOW" else _radius()+.29)
	# If the target walks into our own footprint, step aside/back instead of
	# applying a constant pursuit force. No attack or damage in CHASE.
	if distance<gap-.13:return steer(-forward,true)*speed*.54
	return _approach(forward,distance,gap,speed*(.78 if mode=="FOLLOW" else 1.))
func _approach(direction:Vector3,distance:float,gap:float,speed:float)->Vector3:
	var left:=distance-gap
	if left<=.025:return Vector3.ZERO
	var rate:=clampf(left/.32,.52,1.)
	return steer(direction,false,minf(.23,maxf(.045,left)))*speed*rate
func _strike():
	var w:=_world()
	if w.gameplay.health<=0.:return
	w.gameplay.health=maxf(0.,w.gameplay.health-1.)
	var ratio:=clampf(b.size_current/maxf(.05,w.physical_size),.15,3.)
	b.brain.velocity+=_offset().normalized()*clampf(52.*ratio,10.,145.)*UNIT


# F6 Amora/Odio are local social dispositions, not a permanent rewrite
# of a creature's relation, and anger can choose another actual animal.
const SOCIAL_REACH:=200.*UNIT
const SOCIAL_HEIGHT:=16.*UNIT
const SOCIAL_SHOVE_INTERVAL:=1.5
var social_shove_cooldown:=0.
var social_target_id:=""
func _social_clear(target:Node3D)->bool:
	var q:=PhysicsRayQueryParameters3D.create(b.global_position+Vector3.UP*.13,target.global_position+Vector3.UP*.13,1|4|8)
	q.exclude=[b.get_rid(),target.get_rid()]
	return b.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _social_target_valid(target:Node3D,w:Node)->bool:
	if not is_instance_valid(target) or target==b or target.is_queued_for_deletion() or not target.is_visible_in_tree() or absf(target.global_position.y-b.global_position.y)>SOCIAL_HEIGHT or (target.global_position.x>20.)!=(b.global_position.x>20.) or b.global_position.distance_to(target.global_position)>SOCIAL_REACH:return false
	if target==w.player:
		if is_instance_valid(w.gameplay.alchemy) and w.gameplay.alchemy.mist.obscures(b,w.player):return false
		if w.player_outside or w.gameplay.health<=0. or not w.gameplay.eyes_open() or w.gameplay.portals.player_transit.active() or w.gameplay.ride.busy() or w.gameplay.hand_carry.busy():return false
	else:
		if not bool(target.get_parameter("alive")) or target.stored or target.held or target.hand_carried or target.mounted or target.portal_pending() or target.in_stasis() or target.earth_encased or target.freeze:return false
	return _social_clear(target)
func alchemy_social(mode:String,dt:float,speed:float)->Vector3:
	clear()
	var w:=_world()
	if not is_instance_valid(w) or not is_instance_valid(w.gameplay) or b.get_parameter("control_source")!="NONE" or b.frozen>0. or b.in_stasis() or not b.grounded:return Vector3.ZERO
	var stage:Node3D=w.lake.cave if b.global_position.x>20. else w.lake.meadow
	var target:Node3D
	if mode=="CHARM":
		if _social_target_valid(w.player,w):target=w.player
	elif mode=="RAGE" and not stage.in_water(b.global_position):
		var candidates:Array=[w.player]
		candidates.append_array(w.gameplay.foxes.values())
		var best:=INF
		for other:Node3D in candidates:
			if not _social_target_valid(other,w):continue
			# Personal loyalty blocks outgoing harm. The current 3D slice
			# has a Luna relation and a persistent cared-pet marker, not a
			# complete inter-species relation graph.
			if other==w.player and (b.get_parameter("luna_relation") in ["FRIEND","LOVE"] or bool(b.get_meta("handheld_cared_pet",false))):continue
			var distance:=other.global_position.distance_squared_to(b.global_position)
			if distance<best:best=distance;target=other
	if not is_instance_valid(target):return Vector3.ZERO
	social_target_id="LUNA" if target==w.player else target.entity_id
	var offset:Vector3=target.global_position-b.global_position;offset.y=0.
	var gap:float=b.collider.shape.radius+(w.collider.shape.radius if target==w.player else target.collider.shape.radius)
	var distance:=offset.length()
	if distance<.001:return Vector3.ZERO
	var dir:=offset.normalized()
	if mode=="CHARM":return _approach(dir,distance,gap+12.*UNIT,speed*.78)
	angry=true;heading=dir
	if distance>gap+7.*UNIT+.025:return _approach(dir,distance,gap+7.*UNIT,speed)
	if social_shove_cooldown>0. or not _social_clear(target):return Vector3.ZERO
	if target==w.player:
		if not target.is_on_floor():return Vector3.ZERO
	else:
		if not target.grounded:return Vector3.ZERO
	var landing:Vector3=target.global_position+dir*22.*UNIT
	if not stage.is_walkable(landing) or absf(stage.height_at(Vector2(landing.x,landing.z),-4.)-target.global_position.y)>.20:return Vector3.ZERO
	var q:=PhysicsRayQueryParameters3D.create(target.global_position+Vector3.UP*.15,landing+Vector3.UP*.15,1|4|8)
	q.exclude=[b.get_rid(),target.get_rid()]
	if not b.get_world_3d().direct_space_state.intersect_ray(q).is_empty():return Vector3.ZERO
	if target==w.player:target.velocity+=dir*45.*UNIT
	elif target.can_place(landing,target.size_current):target.sim_impulse(dir*45.*UNIT*minf(target.mass,1.))
	else:return Vector3.ZERO
	social_shove_cooldown=SOCIAL_SHOVE_INTERVAL
	return Vector3.ZERO
