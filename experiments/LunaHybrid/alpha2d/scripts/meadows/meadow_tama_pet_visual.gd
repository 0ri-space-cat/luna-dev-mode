extends Sprite2D
## Same composite as the editor and portrait, with a foot-anchored gait.
var shadow: Sprite2D
var _phase := 0.0
var _facing := 1.0


func _ready() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_physics_process(0.0)


func _physics_process(dt: float) -> void:
	var body := get_parent() as AlphaSkeletonElevationBody2D
	var size_ratio := body.body_size
	var p := size_ratio * 74.0 / float(texture.get_height())
	var moving := body.motion.grounded and body.velocity.length_squared() > 25.0
	if absf(body.velocity.x) > 4.0:
		_facing = signf(body.velocity.x)
	_phase = fmod(_phase + dt * (17.0 if moving else 2.5),TAU)
	var stretch := 1.0 + sin(_phase) * (.034 if moving else .012)
	scale = Vector2(p * _facing,p * stretch)
	position = Vector2(-texture.get_width() * .5 * scale.x,-texture.get_height() * scale.y-body.motion.elevation)
	if is_instance_valid(shadow):
		shadow.position.y = 1.0
		shadow.modulate.a = clampf(1.0-body.motion.elevation * .012,.25,1.0)
