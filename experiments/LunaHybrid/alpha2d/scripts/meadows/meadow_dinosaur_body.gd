extends "res://alpha2d/scripts/skeleton/entity_body_2d.gd"
## F6 neutral physical carrier for the authored antimemetic pursuit law.
## The final dinosaur artwork and city placement are content, not this AI.
const Perception = preload("res://alpha2d/scripts/runtime2d/antimemetic_perception_2d.gd")
var attention := Perception.DinosaurAttention.new()
var pursuit_gap := 0.0
const CONTACT_RECOVERY:=2.0
var catch_cooldown := 0.0

func sample_attention(seen: bool, target: Vector2, gap: float, dt: float) -> void:
	catch_cooldown = maxf(0.,catch_cooldown-dt)
	attention.sample(seen and _can_act() and get_parameter("ai_enabled") and get_parameter("control_source")=="NONE" and not is_attached() and not has_passenger() and not ghost_phased and not has_meta(&"temporal_discrete"),target)
	pursuit_gap=gap

func _wander_on_support(delta:float)->Vector2:
	# Only current awareness supplies the target. No remembered player path
	# after losing the channel; normal roaming, acceleration and walls remain.
	if attention.pursuing:
		return _approach_on_support(attention.last_known,pursuit_gap,true)
	return super._wander_on_support(delta)

func lose_attention()->void:
	attention.sample(false,Vector2.INF)
