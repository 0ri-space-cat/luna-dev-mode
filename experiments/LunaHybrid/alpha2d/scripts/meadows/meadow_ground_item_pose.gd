extends RefCounted
## Angular presentation of a physical loose item. One supported world anchor
## drives both the rigid illustration and its independent soft ground contact.
## It never changes position, elevation, pick-up extent, inventory, or physics.
const Motion = preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const GROUND_ART = preload("res://alpha2d/assets/meadows_slice/fx/remote_pigment_sprite.gdshader")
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
var support_tip_px := Vector2.ZERO
var supported_tip := false
var contact_age := 0.0


func bind(art: Sprite2D, shadow: Sprite2D, rest_offset: Vector2, rest_rotation := 0.0,
		pivot_fraction := Vector2(.5,.5), spin := 1.0, contact_extent := Vector2(28,9),
		lying_flat := false, long_axis := 0.0, contact_bias := Vector2.ZERO, support_tip := Vector2.INF) -> void:
	sprite = art
	contact = shadow
	art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	if art.material == null:
		var draw_material := ShaderMaterial.new()
		draw_material.shader = GROUND_ART
		art.material = draw_material
	base_scale = art.scale
	base_offset = rest_offset
	rest_angle = rest_rotation
	pivot_px = (pivot_fraction-Vector2(.5,.5))*art.texture.get_size()
	sprite.offset = -pivot_px
	spin_strength = spin
	shadow_extent = contact_extent
	flat = lying_flat
	supported_tip = support_tip.is_finite()
	if supported_tip: support_tip_px=(support_tip-Vector2(.5,.5))*art.texture.get_size()-pivot_px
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
	contact_age = 0.0


## The held image is centered in the HUD. Compensate for our off-centre
## pivot on the first world frame, then gently remove that drag lag.
func begin(held_angle: float, lag: Vector2, ratio := 1.0) -> void:
	angle = held_angle
	angular_velocity=0.0
	release_offset = lag + (pivot_px*base_scale*ratio).rotated(angle)
	active = true
	touched = false
	was_grounded = false
	previous_speed = -8.0
	previous_contact = false
	settle_age = 0.0
	contact_age = 0.0


func step(dt: float, motion: Motion) -> void:
	if dt <= 0.0: return
	if not active and not motion.grounded:
		active = true
		touched = false
		settle_age = 0.0
		contact_age = 0.0
		previous_contact = motion.landing_contact.is_finite()
		angular_velocity = clampf(motion.vertical_speed/360.0,-.7,.7)*spin_strength
	if not active:
		was_grounded = motion.grounded
		return
	var current_contact := motion.landing_contact.is_finite()
	var impact := (motion.grounded and not was_grounded) or (current_contact and not previous_contact)
	if impact and not touched:
		touched = true
		contact_age = 0.0
		angular_velocity *= .30
	if motion.grounded and touched and not impact:
		contact_age += dt
		settle_age += dt
	else:
		settle_age = 0.0
	var remaining := clampf(dt,0.0,.10)
	while remaining > .00001:
		var step_dt := minf(remaining,STEP)
		var gap := wrapf(rest_angle-angle,-PI,PI)
		if not touched:
			angular_velocity *= exp(-step_dt*2.0)
		# Upright items start righting themselves at first contact, including
		# the short rebound. Flat tools still need support before tipping.
		elif not flat or (motion.grounded and not impact and contact_age >= .045):
			if flat and absf(gap)>.30:
				var upright := -PI*.5-shadow_axis
				var arm := absf(sin(angle-upright))
				var torque := signf(gap)*75.0*maxf(.08,arm)*spin_strength
				angular_velocity += (torque-angular_velocity*.8)*step_dt
			else:
				var stiffness := 200.0 if flat else 220.0
				var damping := 24.0 if flat else 28.0
				angular_velocity += (gap*stiffness-angular_velocity*damping)*step_dt
		else:
			angular_velocity *= exp(-step_dt*9.0)
		angle += angular_velocity*step_dt
		remaining -= step_dt
	release_offset *= exp(-dt*19.0)
	if motion.grounded and (absf(wrapf(rest_angle-angle,-PI,PI)) < REST_EPSILON and absf(angular_velocity)<.045 and release_offset.length()<.10):
		reset()
	was_grounded = motion.grounded
	previous_speed = motion.vertical_speed
	previous_contact = current_contact

static func support_height(point: Vector2, motion: Motion, surfaces: Array[Dictionary]) -> float:
	var best := -INF
	for surface in surfaces:
		# Both exact containment paths reject a point outside the same
		# bounds. Avoid evaluating a distant plane or polygon, including
		# offscreen supports; never cache a moving support's result.
		var bounds:Rect2=surface.bounds
		if not bounds.has_point(point):continue
		var height:=Motion.surface_height(surface,point)
		if height <= motion.elevation+.001 and (Motion.surface_contains(surface,point) or (surface.has("holes") and motion.grounded and is_equal_approx(height,motion.elevation) and motion._physical_contains(surface,point))):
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
	var tip := (support_tip_px*base_scale*ratio).rotated(sprite.rotation)
	var rest_tip := (support_tip_px*base_scale*ratio).rotated(rest_angle)
	var pivot_offset := base_offset*ratio
	var tip_support := 0.0
	if supported_tip:
		tip_support = clampf((tip.y-rest_tip.y)/(30.0*ratio),0.0,1.0)
		pivot_offset.y -= maxf(0.0,tip.y-rest_tip.y)
	sprite.position = local_point + pivot_offset - Vector2(0,motion.elevation-parent_elevation) + release_offset
	var support := support_height(world_point,motion,surfaces)
	contact.visible = sprite.visible and sprite.self_modulate.a > 0.0 and is_finite(support)
	if not contact.visible:
		return
	var clearance := maxf(0.0,motion.elevation-support)
	# Keep the soft shadow on the support, with a bias toward the silhouette's
	# real mass. A flat tool's ground contact follows its long axis.
	var bias := shadow_bias.rotated(sprite.rotation)*ratio
	if supported_tip: bias=bias.lerp(Vector2(tip.x,base_offset.y*ratio+rest_tip.y),tip_support)
	contact.position = local_point-Vector2(0,support-parent_elevation)+bias
	contact.rotation = clampf(wrapf(shadow_axis+sprite.rotation,-PI*.5,PI*.5),-.40,.40) if flat else 0.0
	var softness := 1.0+minf(clearance*.009,.35)
	var extent := shadow_extent.lerp(Vector2(15,9),tip_support)
	contact.scale = extent*ratio*softness/contact.texture.get_size()
	contact.modulate.a = clampf(1.0-clearance/62.0,.20,1.0)
