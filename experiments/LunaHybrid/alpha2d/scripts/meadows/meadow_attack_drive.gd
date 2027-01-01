extends RefCounted
## Opt-in creature attack choreography. A grounded, reachable target is
## required at contact time; the next cycle cannot start until retreat ends.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const KEY:=&"meadow_attack_cycle"
const WINDUP:=.32
const LUNGE:=.20
const RETREAT:=.52
const RECOVER:=.36
const PHASES:={"WINDUP":WINDUP,"LUNGE":LUNGE,"RETREAT":RETREAT,"RECOVER":RECOVER}

static func _clear(b:Body)->void:
	if b.has_meta(KEY):b.remove_meta(KEY)

static func _active(b:Body)->bool:
	return is_instance_valid(b) and b.get_parameter("behavior_mode")=="ATTACK" and b.get_parameter("ai_enabled") and b.get_parameter("control_source")=="NONE" and b._can_act() and not b.is_attached() and not b.has_passenger() and b.companion_owner.is_empty() and not b._uses_alchemy_social_motion() and not b.magic_illusion_target.is_finite() and not b.has_meta(&"strong_hug_held") and not b.has_meta(&"strong_hug_calm")

# Shared read-only presentation predicate, not a second AI state.
# An expression belongs to a genuine hostile target and active controller;
# approaching before the windup is already visibly intentional.
static func expression_active(b:Body)->bool:
	if not _active(b) or not b.motion.grounded or b.root_remaining>0. or b.brain.last_resolved_mode!="ATTACK" or b.brain.last_target_id.is_empty() or b.stowed:return false
	if b.world_registry==null:return false
	var target:=b.world_registry.get_entity(b.brain.last_target_id) as Body
	return b.can_attack_target(target) and target.location_id==b.location_id

static func state(b:Body)->Dictionary:
	if not _active(b):return {}
	return b.get_meta(KEY,{}).duplicate(true)

static func restore(b:Body,raw:Variant)->bool:
	if not raw is Dictionary:return false
	if raw.is_empty():return true
	if raw.size()!=3 or not raw.get("target") is String or not raw.target.is_valid_identifier() or raw.target==b.entity_id or not PHASES.has(raw.get("phase")) or not (raw.get("remaining") is float or raw.get("remaining") is int) or not is_finite(float(raw.remaining)) or raw.remaining<=0. or raw.remaining>PHASES[raw.phase]+.0001:return false
	if b.get_parameter("behavior_mode")!="ATTACK" or not b.get_parameter("ai_enabled"):return false
	b.set_meta(KEY,raw.duplicate(true))
	return true

static func _enter(b:Body,target:Body,phase:String)->Dictionary:
	var row:Dictionary={"target":target.entity_id,"phase":phase,"remaining":PHASES[phase]}
	b.set_meta(KEY,row)
	return row

static func _reach(b:Body,t:Body)->float:
	return b.foot_radius()+t.foot_radius()+18.

static func _in_reach(b:Body,t:Body,contact:=false)->bool:
	if not b.can_attack_target(t) or t.location_id!=b.location_id or not b.motion.grounded or not t.motion.grounded or absf(b.motion.elevation-t.motion.elevation)>5. or b.position.distance_to(t.position)>_reach(b,t)-(9. if contact else 0.):return false
	var z:=minf(b.motion.elevation,t.motion.elevation)
	return b._clear_step(t.position,z,t) and Body.segment_clears_walls(Vector3(b.position.x,b.position.y,z+10.),Vector3(t.position.x,t.position.y,z+10.),b.walls)

static func _strike(b:Body,t:Body,world:Node)->void:
	if not _in_reach(b,t,true):return
	if t==world.actor and t.record.category=="player":
		world.player_life.damage(t,1)
	elif t.has_method("take_resolved_damage"):
		t.take_resolved_damage(1)
	else:
		t.take_nonlethal_damage(1)
	if not is_instance_valid(t) or not t.get_parameter("alive"):return
	# A physical shove, not a change to the target's transform.
	var ratio:=clampf(b.body_size/maxf(.05,t.body_size),.15,3.)
	t.apply_impulse(b.position.direction_to(t.position)*clampf(52.*ratio,10.,145.)*t._total_mass())
	if is_instance_valid(world.module_runtime):world.module_runtime.respond_to_attack(b,t)

static func drive(b:Body,raw:Node,dt:float,world:Node)->Variant:
	var t:=raw as Body
	if not _active(b) or not b.can_attack_target(t) or t.location_id!=b.location_id or not b.motion.grounded:
		_clear(b)
		return Vector2.ZERO
	var row:Dictionary=b.get_meta(KEY,{})
	if row.get("target")!=t.entity_id:
		_clear(b)
		row={}
	if row.is_empty():
		if not _in_reach(b,t):return null
		row=_enter(b,t,"WINDUP")
	if dt<=0.:return Vector2.ZERO
	row.remaining=maxf(0.,float(row.remaining)-dt)
	match row.phase:
		"WINDUP":
			if not _in_reach(b,t):
				_clear(b)
				return null
			if row.remaining<=0.:
				_enter(b,t,"LUNGE")
			return Vector2.ZERO
		"LUNGE":
			if row.remaining<=0.:
				# Only actual close contact after the approach can hurt.
				_enter(b,t,"RETREAT")
				_strike(b,t,world)
				return Vector2.ZERO
			if not _in_reach(b,t):
				_enter(b,t,"RETREAT")
				return Vector2.ZERO
			var offset:=t.position-b.position
			var remaining:=offset.length()-b.foot_radius()-t.foot_radius()-3.
			if remaining<=0.:return Vector2.ZERO
			var stride:=b.WALK_SPEED*maxf(0.,b.movement_multiplier())*dt*b._load_factor()
			if stride<=.001:return Vector2.ZERO
			return offset.normalized()*minf(1.,remaining/stride)
		"RETREAT":
			if row.remaining<=0.:
				_enter(b,t,"RECOVER")
				return Vector2.ZERO
			var away:=t.position.direction_to(b.position)
			if away.is_zero_approx():away=Vector2.RIGHT
			for angle:float in [0.,PI/4.,-PI/4.,PI/2.,-PI/2.]:
				var heading:=away.rotated(angle)
				if b._can_steer_on_support(heading):return heading
			return Vector2.ZERO
		"RECOVER":
			if row.remaining<=0.:_clear(b)
			return Vector2.ZERO
	return Vector2.ZERO
