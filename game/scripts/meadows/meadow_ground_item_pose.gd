extends RefCounted
## Angular presentation of a physical loose item. One supported world anchor
## drives both the rigid illustration and its independent soft ground contact.
## It never changes position, elevation, pick-up extent, inventory, or physics.
const Motion = preload("res://scripts/skeleton/elevation_motion_2d.gd")
const STEP := 1.0 / 120.0
const REST_EPSILON := .006
var sprite: Sprite2D
var contact: Sprite2D
var base_scale := Vector2.ONE
var base_offset := Vector2.ZERO
var rest_angle := 0.0
var angle := 0.0
var angular_velocity := 0.0
var release_offset := Vector2.ZERO
var pivot_px := Vector2.ZERO
var spin_strength := 1.0
var shadow_extent := Vector2(28,9)
var shadow_axis := 0.0
var shadow_bias := Vector2.ZERO
var flat := false
var active := false
var touched := false
var was_grounded := true
var previous_speed := 0.0
var previous_contact := false
var settle_age := 0.0


func bind(art: Sprite2D, shadow: Sprite2D, rest_offset: Vector2, rest_rotation := 0.0,
		pivot_fraction := Vector2(.5,.5), spin := 1.0, contact_extent := Vector2(28,9),
		lying_flat := false, long_axis := 0.0, contact_bias := Vector2.ZERO) -> void:
	sprite = art
	contact = shadow
	base_scale = art.scale
	base_offset = rest_offset
	rest_angle = rest_rotation
	pivot_px = (pivot_fraction-Vector2(.5,.5))*art.texture.get_size()
	sprite.offset = -pivot_px
	spin_strength = spin
	shadow_extent = contact_extent
	flat = lying_flat
	shadow_axis = long_axis
	shadow_bias = contact_bias
	reset()


func reset() -> void:
	angle = rest_angle
	angular_velocity = 0.0
	release_offset = Vector2.ZERO
	active = false
	touched = false
	was_grounded = true
	previous_speed = 0.0
	previous_contact = false
	settle_age = 0.0


## The held image is centered in the HUD. Compensate for our off-centre
## pivot on the first world frame, then gently remove that drag lag.
func begin(held_angle: float, lag: Vector2, ratio := 1.0) -> void:
	angle = held_angle
	var gap := wrapf(rest_angle-angle,-PI,PI)
	angular_velocity = clampf(gap * 4.0,-5.0,5.0)*spin_strength
	release_offset = lag + (pivot_px*base_scale*ratio).rotated(angle)
	active = true
	touched = false
	was_grounded = false
	previous_speed = -8.0
	previous_contact = false
	settle_age = 0.0


func step(dt: float, motion: Motion) -> void:
	if dt <= 0.0:
		return
	if not active and not motion.grounded:
		# A support disappeared or a real force lifted this already resting item.
		# Reuse the same angular response, not an item-specific animation.
		active = true
		touched = false
		settle_age = 0.0
		angular_velocity = clampf(motion.vertical_speed/260.0,-1.2,1.2)*spin_strength
	if not active:
		was_grounded = motion.grounded
		return
	var current_contact := motion.landing_contact.is_finite()
	var impact := (motion.grounded and not was_grounded) or (current_contact and not previous_contact) \
		or (previous_speed < -1.0 and motion.vertical_speed >= 0.0)
	if impact:
		touched = true
		# The real vertical motion already supplies the rebound. Contact only
		# transfers part of its energy into a small, damped angular response.
		angular_velocity = angular_velocity*.38 + signf(wrapf(rest_angle-angle,-PI,PI))*.55*spin_strength
	if motion.grounded:
		touched = true
		settle_age += dt
	else:
		settle_age = 0.0
	var remaining := clampf(dt,0.0,.10)
	while remaining > .00001:
		var step_dt := minf(remaining,STEP)
		var gap := wrapf(rest_angle-angle,-PI,PI)
		var stiffness := (165.0 if flat else 220.0) if touched else (28.0 if flat else 45.0)*spin_strength
		var damping := (20.0 if flat else 28.0) if touched else 2.8
		angular_velocity += (gap*stiffness-angular_velocity*damping)*step_dt
		angle += angular_velocity*step_dt
		remaining -= step_dt
	release_offset *= exp(-dt*19.0)
	if motion.grounded and (settle_age >= .82 or (absf(wrapf(rest_angle-angle,-PI,PI)) < REST_EPSILON and absf(angular_velocity)<.045 and release_offset.length()<.10)):
		reset()
	was_grounded = motion.grounded
	previous_speed = motion.vertical_speed
	previous_contact = current_contact


static func support_height(point: Vector2, motion: Motion, surfaces: Array[Dictionary]) -> float:
	var best := -INF
	for surface in surfaces:
		var height: float = surface["height"]
		if height <= motion.elevation+.001 and Motion.surface_contains(surface,point):
			best = maxf(best,height)
	return best


## local_point is expressed in the sprite/contact's parent coordinate space.
## world_point is only used to find the support under the actual physical body.
func present(world_point: Vector2, local_point: Vector2, motion: Motion, surfaces: Array[Dictionary],
		ratio := 1.0, parent_elevation := 0.0, extra_lean := 0.0) -> void:
	if not is_instance_valid(sprite) or not is_instance_valid(contact):
		return
	sprite.scale = base_scale*ratio
	sprite.rotation = angle + extra_lean
	sprite.position = local_point + base_offset*ratio - Vector2(0,motion.elevation-parent_elevation) + release_offset
	var support := support_height(world_point,motion,surfaces)
	contact.visible = sprite.visible and sprite.self_modulate.a > 0.0 and is_finite(support)
	if not contact.visible:
		return
	var clearance := maxf(0.0,motion.elevation-support)
	# Keep the soft shadow on the support, with a bias toward the silhouette's
	# real mass. A flat tool's ground contact follows its long axis.
	var bias := shadow_bias.rotated(sprite.rotation)*ratio
	contact.position = local_point-Vector2(0,support-parent_elevation)+bias
	contact.rotation = clampf(wrapf(shadow_axis+sprite.rotation,-PI*.5,PI*.5),-.40,.40) if flat else 0.0
	var softness := 1.0+minf(clearance*.009,.35)
	contact.scale = shadow_extent*ratio*softness/contact.texture.get_size()
	contact.modulate.a = clampf(1.0-clearance/62.0,.20,1.0)
