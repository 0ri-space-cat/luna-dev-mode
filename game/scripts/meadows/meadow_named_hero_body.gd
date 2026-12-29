extends "res://scripts/skeleton/entity_body_2d.gd"
## Independent, reproducible casual walking, not a synchronized fauna route.
## Ordinary forces, social/spatial overrides, walls and support remain real.
const WALK_MOD:=2147483647
var walk_rng:=0
var walk_remaining:=0.
var walk_heading:=Vector2.ZERO

func _ready()->void:
	if walk_rng==0:
		walk_rng=1+posmod(entity_id.hash(),WALK_MOD-1)
		walk_remaining=.2+_roll()*1.6
	super._ready()

func _roll()->float:
	walk_rng=posmod(walk_rng*48271,WALK_MOD)
	return float(walk_rng)/float(WALK_MOD)

func walk_snapshot()->Dictionary:
	return {"rng":walk_rng,"remaining":walk_remaining,"heading":[walk_heading.x,walk_heading.y]}

static func valid_walk(state:Variant)->bool:
	if not state is Dictionary or state.size()!=3:return false
	var r:Variant=state.get("rng")
	var t:Variant=state.get("remaining")
	var h:Variant=state.get("heading")
	if not (r is int or r is float) or not is_finite(float(r)) or float(r)!=floor(float(r)) or r<1 or r>=WALK_MOD:return false
	if not (t is int or t is float) or not is_finite(float(t)) or t<0. or t>4.:return false
	if not h is Array or h.size()!=2:return false
	for x:Variant in h:
		if not (x is int or x is float) or not is_finite(float(x)):return false
	var dir:=Vector2(h[0],h[1])
	return dir.is_zero_approx() or absf(dir.length()-1.)<.001

func load_walk(state:Variant)->bool:
	if not valid_walk(state):return false
	walk_rng=int(state.rng)
	walk_remaining=float(state.remaining)
	walk_heading=Vector2(state.heading[0],state.heading[1])
	return true

func _wander_on_support(delta:float)->Vector2:
	if not motion.grounded or is_attached():return Vector2.ZERO
	if get_parameter("behavior_mode")!="WANDER" or get_parameter("luna_relation")!="NEUTRAL" or magic_illusion_target.is_finite() or sensed_angel()!=null or _uses_alchemy_social_motion() or autonomous_destination.is_finite() or profile_interest.is_finite() or music_interest.is_finite() or ambient_destination.is_finite() or not _social_directive().is_empty():
		return super._wander_on_support(delta)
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
