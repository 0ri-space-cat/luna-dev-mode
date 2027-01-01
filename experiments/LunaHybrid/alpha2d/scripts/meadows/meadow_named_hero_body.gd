extends "res://alpha2d/scripts/skeleton/entity_body_2d.gd"
## Independent, reproducible casual walking, not a synchronized fauna route.
## Ordinary forces, social/spatial overrides, walls and support remain real.
const WALK_MOD:=2147483647
const WARNING_SECONDS:=1.65
const SAFE_REACTION_SECONDS:=1.20
const SWAT_LIMITS:={"APPROACH":1.15,"RAISE":.25,"TOUCH":.10,"FOLLOW":.38}
var walk_rng:=0
var walk_remaining:=0.
var walk_heading:=Vector2.ZERO
var hack_warning_remaining:=0.
var hack_warning_face:=Vector2.ZERO
var miya_swat:Dictionary={}
var miya_swat_goal:=Vector2.INF
# Derived from the world encounter reservation, never a saved AI parameter.
var meeting_goal:=Vector2.INF
var meeting_face:=Vector2.ZERO
var meeting_hold:=false
var meeting_reaction:=""
var meeting_pose:=""
var meeting_eye_mode:=0
var meeting_eye_clock:=0.
var meeting_hop_direction:=Vector2.ZERO
var meeting_run:=false
var meeting_run_pace:=1.0
var echo_active:=false
var echo_heading:=Vector2.ZERO
var echo_run:=false

func set_echo_drive(heading:Vector2,running:bool)->void:
	if not echo_active:clear_meeting_drive()
	echo_active=true
	echo_heading=heading.limit_length()
	echo_run=running and not echo_heading.is_zero_approx()

func clear_echo_drive()->void:
	echo_active=false
	echo_heading=Vector2.ZERO
	echo_run=false

func clear_meeting_drive()->void:
	meeting_goal=Vector2.INF
	meeting_face=Vector2.ZERO
	meeting_hold=false
	meeting_reaction=""
	meeting_pose=""
	meeting_eye_mode=0
	meeting_eye_clock=0.
	meeting_hop_direction=Vector2.ZERO
	meeting_run=false
	meeting_run_pace=1.0

func _ordinary_wander_available()->bool:
	return get_parameter("behavior_mode")=="WANDER" and get_parameter("luna_relation")=="NEUTRAL" and not magic_illusion_target.is_finite() and sensed_angel()==null and not _uses_alchemy_social_motion() and not autonomous_destination.is_finite() and not profile_interest.is_finite() and not music_interest.is_finite() and not ambient_destination.is_finite() and _social_directive().is_empty()

func meeting_available(ground_required:=true)->bool:
	return not echo_active and hack_warning_remaining<=0. and miya_swat.is_empty() and _can_act() and (motion.grounded or not ground_required) and not is_attached() and not has_passenger() and not ghost_phased and not squeeze_jammed() and root_remaining<=0. and sink_remaining<=0. and not has_meta(&"temporal_discrete") and not has_meta(&"strong_hug_calm") and companion_owner.is_empty() and get_parameter("ai_enabled") and get_parameter("control_source")=="NONE" and movement_multiplier()>0. and _is_dry(position,motion.elevation) and not (voluntary_motion_block_provider.is_valid() and voluntary_motion_block_provider.call(self)) and _ordinary_wander_available()


func _ready()->void:
	if walk_rng==0:
		walk_rng=1+posmod(entity_id.hash(),WALK_MOD-1)
		walk_remaining=.2+_roll()*1.6
	super._ready()

func _roll()->float:
	walk_rng=posmod(walk_rng*48271,WALK_MOD)
	return float(walk_rng)/float(WALK_MOD)

func walk_snapshot()->Dictionary:
	var state:Dictionary={"rng":walk_rng,"remaining":walk_remaining,"heading":[walk_heading.x,walk_heading.y]}
	if hack_warning_remaining>0.:
		state.warning={"remaining":hack_warning_remaining,"face":[hack_warning_face.x,hack_warning_face.y]}
	elif not miya_swat.is_empty():state.swat=miya_swat.duplicate(true)
	return state

static func valid_walk(state:Variant)->bool:
	if not state is Dictionary or state.size() not in [3,4]:return false
	if state.size()==4 and not (state.has("warning") or state.has("swat")):return false
	var r:Variant=state.get("rng")
	var t:Variant=state.get("remaining")
	var h:Variant=state.get("heading")
	if not (r is int or r is float) or not is_finite(float(r)) or float(r)!=floor(float(r)) or r<1 or r>=WALK_MOD:return false
	if not (t is int or t is float) or not is_finite(float(t)) or t<0. or t>4.:return false
	if not h is Array or h.size()!=2:return false
	for x:Variant in h:
		if not (x is int or x is float) or not is_finite(float(x)):return false
	var dir:=Vector2(h[0],h[1])
	if not dir.is_zero_approx() and absf(dir.length()-1.)>=.001:return false
	if state.has("warning"):
		var warning:Variant=state.warning
		if not warning is Dictionary or warning.size()!=2:return false
		var timer:Variant=warning.get("remaining")
		var face:Variant=warning.get("face")
		if not (timer is int or timer is float) or not is_finite(float(timer)) or timer<=0. or timer>WARNING_SECONDS:return false
		if not face is Array or face.size()!=2:return false
		for x:Variant in face:
			if not (x is int or x is float) or not is_finite(float(x)):return false
		if absf(Vector2(face[0],face[1]).length()-1.)>=.001:return false
	if state.has("swat"):
		var swat:Variant=state.swat
		if not swat is Dictionary or swat.size()!=4 or swat.get("phase") not in SWAT_LIMITS or swat.get("heading") not in ["east","south","west"]:return false
		var side:Variant=swat.get("face")
		if not (side is int or side is float) or float(side) not in [-1.,1.]:return false
		var timer:Variant=swat.get("remaining")
		if not (timer is int or timer is float) or not is_finite(float(timer)) or timer<=0. or timer>SWAT_LIMITS[swat.phase]:return false
	return true

func load_walk(state:Variant)->bool:
	if not valid_walk(state):return false
	walk_rng=int(state.rng)
	walk_remaining=float(state.remaining)
	walk_heading=Vector2(state.heading[0],state.heading[1])
	hack_warning_remaining=0.
	hack_warning_face=Vector2.ZERO
	miya_swat.clear()
	miya_swat_goal=Vector2.INF
	if state.has("warning"):
		if record.category not in ["hero_yuki","hero_oni","hero_miya","hero_ori","hero_toffi","hero_leya"]:return false
		if record.category in ["hero_toffi","hero_leya"] and float(state.warning.remaining)>SAFE_REACTION_SECONDS:return false
		hack_warning_remaining=float(state.warning.remaining)
		hack_warning_face=Vector2(state.warning.face[0],state.warning.face[1])
	elif state.has("swat"):
		if record.category!="hero_miya":return false
		miya_swat=state.swat.duplicate(true)
		miya_swat.face=int(miya_swat.face)
		miya_swat.remaining=float(miya_swat.remaining)
	return true

func begin_hack_warning(source:Vector2)->bool:
	if record.category not in ["hero_yuki","hero_oni","hero_miya","hero_ori"]:return false
	return _begin_hack_reaction(source,WARNING_SECONDS)

func begin_safe_hack_reaction(source:Vector2)->bool:
	if record.category not in ["hero_toffi","hero_leya"]:return false
	return _begin_hack_reaction(source,SAFE_REACTION_SECONDS)

func _begin_hack_reaction(source:Vector2,seconds:float)->bool:
	if not _can_act() or not motion.grounded or is_attached() or not _ordinary_wander_available() or not get_parameter("ai_enabled") or get_parameter("control_source")!="NONE":return false
	var toward:=source-position
	hack_warning_face=toward.normalized() if not toward.is_zero_approx() else Vector2.DOWN
	hack_warning_remaining=seconds
	miya_swat.clear()
	miya_swat_goal=Vector2.INF
	clear_meeting_drive()
	return true

func _step_world_motion(delta:float)->void:
	if hack_warning_remaining>0.:
		if not _can_act() or not motion.grounded or is_attached() or not get_parameter("ai_enabled") or get_parameter("control_source")!="NONE" or not _ordinary_wander_available():
			hack_warning_remaining=0.
		else:
			hack_warning_remaining=maxf(0.,hack_warning_remaining-delta)
		if hack_warning_remaining<=0.:hack_warning_face=Vector2.ZERO
	super._step_world_motion(delta)

# Same 1.45 sprint ratio already used by the ordinary entity integrator.
# Only this temporary autonomous meeting drive is boosted; hacked attributes
# and persistent sprinting/control state stay unchanged.
func movement_multiplier()->float:
	return super.movement_multiplier()*(1.45 if meeting_run or echo_run else 1.0)

func _wander_on_support(delta:float)->Vector2:
	if meeting_pose=="hop" and not is_attached() and _ordinary_wander_available():
		if meeting_hop_direction.is_zero_approx():return Vector2.ZERO
		# Do not aim a celebratory hop off the safe floor. Collision and the
		# vertical arc remain in the ordinary body integrator.
		var probe:=position+meeting_hop_direction*24.
		var floor:=motion._safe_elevation
		if motion._has_support(probe,floor,surfaces,true) and _is_dry(probe,floor) and _clear_step(probe,motion.elevation):
			return meeting_hop_direction*.52
		return Vector2.ZERO
	if not motion.grounded or is_attached():return Vector2.ZERO
	if not _ordinary_wander_available():
		return super._wander_on_support(delta)
	if hack_warning_remaining>0. or meeting_hold:return Vector2.ZERO
	if echo_active:
		return echo_heading if not echo_heading.is_zero_approx() and _can_steer_on_support(echo_heading) else Vector2.ZERO
	if not miya_swat.is_empty():
		if miya_swat.phase!="APPROACH" or not miya_swat_goal.is_finite():return Vector2.ZERO
		var offset:=miya_swat_goal-position
		if offset.length()<=.5:return Vector2.ZERO
		var heading:=offset.normalized()
		if not can_walk_probe(position+heading*minf(20.,offset.length())):return Vector2.ZERO
		var move_step:=WALK_SPEED*delta*movement_multiplier()
		return heading*minf(.75,offset.length()/maxf(move_step,.001))
	if meeting_goal.is_finite():
		var offset:=meeting_goal-position
		if offset.length()<=.5:return Vector2.ZERO
		var heading:=offset.normalized()
		if not can_walk_probe(position+heading*minf(22.,offset.length())):return Vector2.ZERO
		var step:=WALK_SPEED*delta*movement_multiplier()
		return heading*minf(meeting_run_pace if meeting_run else .65,offset.length()/maxf(step,.001))
	walk_remaining=maxf(0.,walk_remaining-delta)
	if walk_remaining<=0.:
		if not walk_heading.is_zero_approx():
			walk_heading=Vector2.ZERO
			walk_remaining=.45+1.40*_roll()
		else:
			var start:=_roll()*TAU
			for i in 8:
				var candidate:=Vector2.from_angle(start+i*PI/4.)
				if _can_steer_on_support(candidate):
					walk_heading=candidate
					break
			walk_remaining=.8+1.7*_roll()
	if not walk_heading.is_zero_approx() and not _can_steer_on_support(walk_heading):
		walk_heading=Vector2.ZERO
		walk_remaining=.35+.75*_roll()
	return walk_heading
