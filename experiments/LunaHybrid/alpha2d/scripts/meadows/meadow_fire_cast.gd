extends Node2D
## One release pipeline for the Meadows wand. Adventure owns spell tuning and reactions.
signal creature_harmed(body: Node)
signal hostile_hit(attacker: Node, defender: Node)

const Portion = preload("res://alpha2d/scripts/skeleton/flask_portion_2d.gd")
const Magic = preload("res://alpha2d/scripts/skeleton/wand_magic_2d.gd")
const Thermal = preload("res://alpha2d/scripts/skeleton/thermal_reactions_2d.gd")
const Effect = preload("res://alpha2d/scripts/meadows/element_vfx.gd")
const AlphaRim = preload("res://alpha2d/scripts/meadows/meadow_target_preview.gd")
const WOOD := &"MEADOW_FIREWOOD_TEST"
const STONE := &"MEADOW_STONE_TEST"
# Local animation/flight tuning. Mana, cooldowns and powers stay in WandMagic.
const RELEASE_TIMES := [.226, .250, .196, .218]
const FLIGHT_SPEEDS := [1020.0, 885.0, 2120.0, 0.0]
const RECOVER := .18
const WIND_VISIBLE := .40
const MAX_FLIGHT := .42
const MIN_FLOOR_REACH := 228.0
const AIM_EPSILON := 0.05
const FLOOR_FLIGHT_HEIGHT := 26.0
const MEADOW_GUST_REACH := 228.0
const MEADOW_GUST_PUSH := 1.75
const SCORCH_HP := 2
const Fauna = preload("res://alpha2d/scripts/skeleton/fauna_body_2d.gd")
const Gust = preload("res://alpha2d/scripts/skeleton/alchemy_gust_2d.gd")
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const ElementRay=preload("res://alpha2d/scripts/meadows/meadow_element_module.gd")
const CHANNEL_REACH:=228.0
const CHANNEL_MANA_PER_SECOND:=[21.0,18.0,24.0,16.0]
const CHANNEL_PULSE:=.32
const IMPLEMENTED := [Effect.Element.FIRE, Effect.Element.ICE, Effect.Element.BOLT, Effect.Element.WIND,Effect.Element.LOVE]
const LOVE_RELEASE:=.205
const LOVE_SPEED:=875.
const LOVE_MANA_PER_SECOND:=18.
func release_time(spell:int)->float:return LOVE_RELEASE if spell==Effect.Element.LOVE else RELEASE_TIMES[spell]
func flight_speed(spell:int)->float:return LOVE_SPEED if spell==Effect.Element.LOVE else FLIGHT_SPEEDS[spell]
func channel_mana(spell:int)->float:return LOVE_MANA_PER_SECOND if spell==Effect.Element.LOVE else CHANNEL_MANA_PER_SECOND[spell]

class BurnCue extends Node2D:
	# Layered flames live behind the actual animated creature.
	var phase := 0.0
	var strength := 0.0
	var target_bounds := Rect2()
	var rim := PackedVector2Array()
	var legacy_rim_alpha := 1.0

	func _curve(points: PackedVector2Array, a: Vector2, b: Vector2, c: Vector2, steps: int) -> void:
		var from := points[-1]
		for i in range(1, steps + 1):
			points.append(from.bezier_interpolate(a,b,c,float(i)/steps))

	func _flame(base: Vector2, width: float, height: float, sway: float, tint: Color) -> void:
		var p := PackedVector2Array([base + Vector2(-width*.33,0)])
		var steps := clampi(ceili(height / 23.0), 7, 30)
		_curve(p,base+Vector2(-width*.60,-height*.20),base+Vector2(-width*.47,-height*.43),base+Vector2(-width*.29,-height*.59),steps)
		_curve(p,base+Vector2(-width*.17,-height*.72),base+Vector2(-width*.13,-height*.79),base+Vector2(-width*.25+sway,-height),steps)
		_curve(p,base+Vector2(width*.16+sway,-height*.88),base+Vector2(width*.34,-height*.76),base+Vector2(width*.29,-height*.50),steps)
		_curve(p,base+Vector2(width*.43,-height*.57),base+Vector2(width*.31,-height*.66),base+Vector2(width*.40,-height*.69),steps)
		_curve(p,base+Vector2(width*.58,-height*.44),base+Vector2(width*.64,-height*.13),base+Vector2(width*.36,0),steps)
		_curve(p,base+Vector2(width*.16,height*.06),base+Vector2(-width*.17,height*.06),p[0],steps)
		draw_colored_polygon(p,tint)

	func backdrop_flame_width() -> float:
		return target_bounds.size.x * lerpf(.53, .89, strength)

	func _draw() -> void:
		if strength < 0.025 or not target_bounds.has_area():
			return
		var shimmer := sin(phase * 9.0)
		var width := backdrop_flame_width()
		var crown := lerpf(1.14, 1.075, smoothstep(190.0, 325.0, target_bounds.size.x))
		var height := target_bounds.size.y * (crown + shimmer * .065) * lerpf(.52, 1.0, strength)
		var base := Vector2(target_bounds.get_center().x,target_bounds.end.y-target_bounds.size.y*.05)
		var sway := sin(phase * 7.0) * width * .13
		# One continuous stack sits behind the creature at every size.
		# Camera zoom only affects the rim sampling, not the flame layout.
		_flame(base,width,height,sway,Color("#d64a41",.89*strength))
		_flame(base,width*.84,height*.92,sway*.76,Color("#ff9249",strength))
		_flame(base,width*.57,height*.72,sway*.53,Color("#ffdd78",strength))
		# Soft outer amber and one fine highlight; artwork remains in front.
		if rim.size() > 2 and legacy_rim_alpha > 0.0:
			draw_polyline(rim,Color("#ff9853",.39*strength*legacy_rim_alpha),8.0,true)
			draw_polyline(rim,Color("#ffce83",.80*strength*legacy_rim_alpha),3.0,true)
		for i in 3:
			var drift := fposmod(phase * .81 + i * .31,1.0)
			var p := base + Vector2((i-1)*width*.28 + sin(phase*4.0+i)*4.0,-height*(.73+.61*drift))
			draw_circle(p,(2.7-i*.36)*(1.0-drift),Color("#ffe98a",.8*strength*sin(drift*PI)),true,-1.0,true)


var bodies: Array[Node] = []
var shot: Portion
var fx := Effect.new()
var channel_fx:=Effect.new()
var _channel_element:=-1
var _channel_age:=0.0
var _channel_pulse:=0.0
var clock := -1.0
var element := Effect.Element.FIRE
var _reacted := false
var _receiver: Node2D
var _attack_source: Node
var _protection:Callable
var _chamber_contact:Callable
var electric := preload("res://alpha2d/scripts/skeleton/electric_discharge_2d.gd").new()
var gust := Gust.new()
var supernova_gust:=Gust.new()
var _gust_origin := Vector2.ZERO
var _gust_end := Vector2.ZERO
var aim := Vector2.ZERO
var aim_height := 0.0
var impact_clock := -1.0
var impact_pos := Vector2.ZERO
var terminal: StringName = &""
var last_receiver: StringName = &""
var releases := 0
var _love_next:=0
var love_variant:=-1
var _head := Vector2.ZERO
var _travel := Vector2.ZERO
var _start := Vector2.ZERO
var _visual_muzzle := Vector2.ZERO
var _air_age := 0.0
var _body_contact := Vector3.INF
var _cast_facing: StringName = &"east"
var _cast_visual_slot:=1
var _cast_heading := Vector2.RIGHT
var _projected_aim := Vector2.INF
var _channel_ray_origin:=Vector3.INF
var _channel_ray_destination:=Vector3.INF
var _channel_visual_axis:=Vector2.ZERO
var _extended_floor := false
var _water_contact:=Vector3.INF
var _recovery_age := -1.0
var _sprites := {}
var _outlines := {} # Cached by cel texture, so an animated fox keeps its outline.
var _moving_sprites := {}
var _frozen_cues := {}
var _cues := {}
var _alpha_rims := {}

func _ready() -> void:
	fx.z_index = 3
	add_child(fx)
	fx.preload_short_projectiles()
	fx.preload_wind_cels()
	fx.preload_love_art()
	channel_fx.z_index=3
	add_child(channel_fx)
	channel_fx.preload_wind_cels()
	channel_fx.preload_ice_storm()
	channel_fx.preload_held_art(Effect.Element.ICE,Effect.ICE_CHANNEL_BANK)
	channel_fx.preload_held_art(Effect.Element.FIRE,Effect.FIRE_ROUND_BANK)
	channel_fx.preload_held_art(Effect.Element.FIRE,Effect.FIRE_CHANNEL_BANK) # original preserved as fallback
	channel_fx.preload_held_art(Effect.Element.BOLT,Effect.BOLT_CHANNEL_BANK)
	channel_fx.preload_held_art(Effect.Element.LOVE,Effect.LOVE_CHANNEL_BANK)
	channel_fx.preload_fire_smoke()
	add_child(electric)
	electric.pulse_damage.connect(func(body: Node): creature_harmed.emit(body))
	gust.hide()
	add_child(gust)
	supernova_gust.z_index=4
	add_child(supernova_gust)

func add_target(body: Node2D, art: Texture2D) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = art
	sprite.position.y = -art.get_height() * 0.5 + 6.0
	body.add_child(sprite)
	body._marker.hide()
	track_body(body, sprite, false)


func track_body(body: Node2D, sprite: Sprite2D, moving_sprite: bool = true) -> void:
	if not is_instance_valid(body) or not is_instance_valid(sprite) or bodies.has(body):
		return
	bodies.append(body)
	_sprites[body] = sprite
	_moving_sprites[body] = moving_sprite
	var burn := BurnCue.new()
	# Under the creature, still above the backdrop and water.
	burn.z_index = -1
	body.add_child(burn)
	_cues[body] = burn
	var frozen := Effect.new()
	frozen.z_index = 4
	add_child(frozen)
	_frozen_cues[body] = frozen


func untrack_body(body: Node2D) -> void:
	bodies.erase(body)
	_sprites.erase(body)
	_moving_sprites.erase(body)
	var cue: Node2D = _cues.get(body)
	if is_instance_valid(cue):
		cue.queue_free()
	_cues.erase(body)
	var alpha_rim: Node2D = _alpha_rims.get(body)
	if is_instance_valid(alpha_rim):
		alpha_rim.queue_free()
	_alpha_rims.erase(body)
	var frozen: Node2D = _frozen_cues.get(body)
	if is_instance_valid(frozen):
		frozen.queue_free()
	_frozen_cues.erase(body)


# Called only after a validated world swap has committed. The previous
# bodies may already be freed, so clear the tracking tables and detached
# effect nodes without dereferencing their invalid keys. Rejected saves
# keep the original targets and their live fire/freeze presentation.
func clear_tracked_bodies()->void:
	_channel_element=-1
	channel_fx.clear()
	supernova_gust.clear()
	for table:Dictionary in [_cues,_alpha_rims,_frozen_cues]:
		for cue:Variant in table.values():
			if is_instance_valid(cue):cue.queue_free()
		table.clear()
	bodies.clear()
	_sprites.clear()
	_moving_sprites.clear()


func point_for_click(projected: Vector2) -> Vector3:
	# Depth comes from the visible body, not the minimap or HUD. This
	# only chooses an aim plane; the projectile can still be blocked or miss.
	for body in bodies:
		if not is_instance_valid(body) or not body.visible or body.stowed:
			continue
		var art: Sprite2D = _sprites[body]
		if art.get_rect().has_point(art.to_local(projected)):
			if _moving_sprites[body]:
				return Vector3(body.position.x,body.position.y,body.motion.elevation + body.body_height() * .48)
			var h: float = body.motion.elevation + body.body_height() * 0.42
			return Vector3(projected.x, projected.y + h, h) if absf(projected.y + h - body.position.y) <= body.foot_radius() \
				else Vector3(projected.x, body.position.y, clampf(body.position.y - projected.y, body.motion.elevation, body.motion.elevation + body.body_height() - 3.0))
	return Vector3(projected.x, projected.y, 0.0)

func can_start(magic: RefCounted, mana: float) -> bool:
	return not channel_active() and clock < 0.0 and not is_instance_valid(shot) and _has_budget(magic, mana, magic.selected)

func _has_budget(magic: RefCounted, mana: float, spell_index: int) -> bool:
	return spell_index in IMPLEMENTED and magic.selected == spell_index \
		and magic.cooldowns[spell_index] <= 0.0 and mana >= float(magic.catalogue()[spell_index]["mana"])

func begin(target: Vector3, origin: Vector2, spell_index: int, fallback_heading: Vector2 = Vector2.RIGHT, water_target:=false, airborne:=false, projected_pointer:=Vector2.INF) -> bool:
	if not target.is_finite():
		return false
	var ray := Vector2(target.x, target.y) - origin
	var overlap := ray.length_squared() < AIM_EPSILON * AIM_EPSILON
	_cast_heading = fallback_heading.normalized() if overlap else ray.normalized()
	if _cast_heading.is_zero_approx():
		_cast_heading = Vector2.RIGHT
	element = spell_index
	_cast_facing=&""
	_projected_aim=projected_pointer if projected_pointer.is_finite() else ElementRay.project(target)
	aim = Vector2(target.x, target.y)
	aim_height = target.z
	# A bare-floor pointer sets the heading, not a short fuse. Real creature
	# clicks keep their resolved depth so that elevated and near bodies work.
	_extended_floor = not airborne and not water_target and (overlap or (is_zero_approx(aim_height) and ray.length() < MIN_FLOOR_REACH))
	if _extended_floor:
		aim = origin + _cast_heading * MIN_FLOOR_REACH
		if overlap:
			aim_height = 0.0
	clock = 0.0
	_recovery_age = -1.0
	impact_clock = -1.0
	fx.clear()
	return true

func channel_active()->bool:return _channel_element>=0

# Long casts replace the pending short release, never emit a second free shot.
func begin_channel(world:Node,spell:int)->bool:
	if not spell in IMPLEMENTED or clock<0.0 or clock>=release_time(spell) or not _has_budget(world.magic,world.mana,spell):return false
	# If the remaining mana only buys a short spell, keep that legitimate
	# release instead of swallowing all mana for an invisible channel.
	if world.mana<float(world.magic.catalogue()[spell]["mana"])+float(channel_mana(spell))*.12:return false
	cancel_windup()
	_channel_element=spell
	world.mana=maxf(0.0,world.mana-float(world.magic.catalogue()[spell]["mana"]))
	_channel_age=0.0
	_channel_pulse=0.0
	_attack_source=world.actor
	_chamber_contact=Callable()
	electric.home=world
	releases+=1
	return true

func finish_channel(world:Node)->void:
	if not channel_active():return
	world.magic.cooldowns[_channel_element]=float(world.magic.catalogue()[_channel_element]["cooldown"])
	_channel_element=-1
	channel_fx.clear()

func tick_channel(world:Node,screen:Vector2,dt:float)->float:
	if not channel_active() or dt<=0.0 or world.mana<=0.0:return 0.0
	var caster:Body=world.actor
	var spell:int=_channel_element
	var spent:=minf(world.mana,dt*float(channel_mana(spell)))
	var time:=spent/float(channel_mana(spell))
	_channel_age+=time
	_channel_pulse-=time
	# The pointer specifies a direction, never a fuse/end position.
	var pointed:Vector2=world.get_viewport().get_canvas_transform().affine_inverse()*screen
	var target:=point_for_click(pointed)
	var local_pointer:=pointed-caster.position+Vector2(0.,caster.motion.elevation)
	var target_delta:=Vector2(target.x,target.y)-caster.position
	# Use this frame’s resolved planar aim, not the last held ray. Preserve
	# heading on overlap rather than flipping when the cursor crosses the rod.
	if target_delta.length_squared()>AIM_EPSILON*AIM_EPSILON:
		_cast_heading=target_delta.normalized()
	var intent:Vector2=world.moon.cast_screen_intent(local_pointer,_cast_heading)
	_projected_aim=pointed
	var tip:=_show_cast_pose(world,world.moon.CAST_LEVEL)
	var muzzle:=caster.position+tip-Vector2(0,caster.motion.elevation)
	var visual_axis:Vector2=world.moon.cast_screen_axis(local_pointer,tip,intent)
	var low:=caster.motion.elevation+(10.0 if spell==Effect.Element.WIND and caster.motion.grounded else FLOOR_FLIGHT_HEIGHT)
	var origin:=Vector3(caster.position.x,caster.position.y,low)
	# Preserve the existing real low combat volume and depth-resolving
	# creature clicks. On bare floor the real planar aim is preserved,
	# with fixed inclination in the air; changing pointer distance
	# alone cannot shorten the painted stream.
	var body_target:=absf(target.z)>.001 or Vector2(target.x,target.y).distance_squared_to(pointed)>.01
	var direction3:Vector3
	var projected_axis:Vector2
	if body_target and ElementRay.project(target-origin).length_squared()>.01:
		var projected_delta:=ElementRay.project(target-origin)
		direction3=(target-origin)/projected_delta.length()
		projected_axis=projected_delta.normalized()
		visual_axis=world.moon.cast_screen_axis(ElementRay.project(target)-caster.position+Vector2(0.,caster.motion.elevation),tip,intent)
		if visual_axis.dot(projected_axis)<.35:visual_axis=projected_axis
	else:
		# A floor pointer still resolves to its real XY direction in
		# this oblique scene. In particular, turning a sideward wand down
		# in screen-space must not secretly redirect its ground force
		# into the southern wall. The painted stream uses the actual
		# projected wand-to-cursor direction and the same stop-plane.
		var planar_axis:=caster.position.direction_to(Vector2(target.x,target.y))
		if planar_axis.length_squared()<.01:planar_axis=_cast_heading
		if planar_axis.length_squared()<.01:planar_axis=intent
		var pitch:=0.0
		if not caster.motion.grounded:
			pitch=-minf(.50,low/CHANNEL_REACH)*clampf(.45+.55*planar_axis.y,.12,1.)
		var raw:=Vector3(planar_axis.x,planar_axis.y,pitch)
		direction3=raw/maxf(.001,ElementRay.project(raw).length())
		projected_axis=ElementRay.project(direction3).normalized()
		if visual_axis.dot(projected_axis)<.35:visual_axis=projected_axis
	# The designed length is measured from the wand's projected tip
	# to the unobstructed stop plane, not from the caster's feet to
	# the pointer. Ground/wall/body intersections still clip it.
	var extent:=maxf(8.,(muzzle-ElementRay.project(origin)).dot(projected_axis)+CHANNEL_REACH*maxf(.35,visual_axis.dot(projected_axis)))
	if direction3.z<0.0:
		if body_target:
			# Only an actual resolved target can lead the cast into the
			# real floor. A bare pointer doesn't create an early fuse.
			extent=minf(extent,maxf(8.,low/(-direction3.z)))
		else:
			var z:=maxf(direction3.z,-low/extent*.995)
			direction3=Vector3(projected_axis.x,projected_axis.y+z,z)
	var dest:=origin+direction3*extent
	var planar:=Vector2(dest.x-origin.x,dest.y-origin.y)
	var reach:=planar.length()
	var heading:=planar.normalized() if reach>.001 else intent
	var slope:=float(dest.z-origin.z)/maxf(reach,.001)
	_cast_heading=heading
	_channel_ray_origin=origin
	_channel_ray_destination=dest
	_channel_visual_axis=visual_axis
	var eligible:=func(body:Body)->bool:return spell!=Effect.Element.WIND and world._hack_body_visible(body)
	var result:=ElementRay.sweep(world,caster,caster.get_world_location_id(),origin,dest,eligible)
	var endpoint:Vector3=result.point
	if spell==Effect.Element.WIND:
		channel_fx.present_wand_wind(muzzle,ElementRay.project(endpoint),ElementRay.project(origin),1.0,_channel_age,true,visual_axis)
	elif spell==Effect.Element.ICE:
		channel_fx.present_wand_ice_storm(muzzle,ElementRay.project(endpoint),ElementRay.project(origin),_channel_age,visual_axis)
	elif spell in [Effect.Element.FIRE,Effect.Element.BOLT,Effect.Element.LOVE]:
		channel_fx.present_wand_held_art(spell,muzzle,ElementRay.project(endpoint),ElementRay.project(origin),_channel_age,visual_axis)
	else:channel_fx.present_channel(spell,muzzle,ElementRay.project(endpoint),_channel_age)
	# Love visuals observe the same physical stop plane, but have no yet
	# authored damage, reaction, or permanent world effect.
	if spell==Effect.Element.LOVE:return spent
	if _channel_pulse>0.0:return spent
	_channel_pulse=CHANNEL_PULSE
	var power:int=world.magic.power(spell)
	if spell==Effect.Element.WIND:
		# The standard gust checks every recipient's physical wall path.
		gust.home=world
		for body in gust.release_at(origin,heading,caster,power,reach,MEADOW_GUST_PUSH*.42,true,Callable(),slope):
			_notify_spell_hit(body,"WIND",heading)
			hostile_hit.emit(caster,body)
		return spent
	var effect:String=world.magic.catalogue()[spell]["effect"]
	var contacts:Dictionary={}
	for angle:float in ([0.0] if spell==Effect.Element.BOLT else [0.0,-.15,.15]):
		var axis:=heading.rotated(angle)
		var end:=origin+Vector3(axis.x,axis.y,slope)*reach
		var hit:=result if is_zero_approx(angle) else ElementRay.sweep(world,caster,caster.get_world_location_id(),origin,end,eligible)
		var other:Body=hit.body
		if is_instance_valid(other) and not contacts.has(other):
			contacts[other]=true
			_apply_contact([{"id":effect,"value":power}],other,other.position,null,hit.point.z,axis)
		elif not is_instance_valid(other) and spell in [Effect.Element.FIRE,Effect.Element.ICE]:
			element=spell
			_contact_water([],origin,hit.point,world,caster.get_world_location_id())
	return spent

# An intentional quick release in the air must not inherit a ground
# windup that outlasts the short jump. Use the same real release transaction,
# projectile, cost, recovery and cooldown; advancing the clock prevents a
# second release when the physics step crosses the old threshold.
func release_airborne_tap(world:Node,may_cast:bool)->float:
	if not may_cast or world.actor.motion.grounded or channel_active() or clock<0.0 or clock>=release_time(element) or not _has_budget(world.magic,world.mana,element):return 0.0
	clock=release_time(element)
	var tip:=_show_cast_pose(world,world.moon.CAST_LEVEL)
	return _release(world,tip)


func cancel_windup() -> void:
	if clock >= 0.0 and clock < release_time(element):
		clock = -1.0
		fx.clear()

func advance(active_time: float, world: Node, may_cast: bool, environment_time := -1.0) -> float:
	# The caster has its own time; released projectiles, impacts and thermal
	# effects belong to the world. The ordinary rate remains unchanged.
	var world_dt := active_time if environment_time < 0.0 else environment_time
	var spent := 0.0
	if clock >= 0.0:
		if clock < release_time(element) and (not may_cast or not _has_budget(world.magic, world.mana, element)):
			cancel_windup()
		else:
			var before := clock
			clock += active_time
			if before < release_time(element) and clock >= release_time(element):
				var tip: Vector2 = _show_cast_pose(world,world.moon.CAST_LEVEL)
				spent = _release(world, tip)
			if clock < release_time(element):
				var charge := clock / float(release_time(element))
				var pose: int = world.moon.CAST_LEVEL
				if charge < .43:
					pose = world.moon.CAST_READY if charge < .215 else world.moon.CAST_MIDDLE
				var tip := _show_cast_pose(world,pose)
				if charge >= .43:
					var p: Vector2 = world.actor.position + tip - Vector2(0, world.actor.motion.elevation)
					if element==Effect.Element.LOVE:fx.present_love_charge(p,(charge-.43)/.57)
					else:fx.present(element, p, p + _cast_heading, (charge-.43)/.57, 0.0, -1.0)
			elif _hold_wand():
				# Hold the authored extended-hand cel until confirmed contact or
				# the final visible portion of wind, not an arbitrary cast clock.
				_recovery_age = -1.0
				_show_cast_pose(world,world.moon.CAST_LEVEL)
			else:
				_recovery_age = maxf(0.0,_recovery_age + active_time)
				if _recovery_age >= RECOVER:
					clock = -1.0
				else:
					_show_cast_pose(world,world.moon.CAST_MIDDLE if _recovery_age < RECOVER * .5 else world.moon.CAST_LOWER)
	if not world.bag_traveler.active():electric.tick(world_dt)
	if is_instance_valid(shot):
		shot.world_motion_scale = world.world_clock.scale()
	_update_effect(world_dt)
	supernova_gust.tick(world_dt)
	return spent

func _show_cast_pose(world: Node, slot: int) -> Vector2:
	if world.actor.has_meta("knockdown_age"): return Vector2.ZERO
	# Short casts keep the chosen illustrated direction through recovery;
	# held casts select the rod that actually points toward the live aim.
	if _cast_facing.is_empty() or channel_active():
		var local:Vector2=_projected_aim-world.actor.position+Vector2(0.,world.actor.motion.elevation)
		var illustrated:Dictionary=world.moon.aim_cast_pose(local,_cast_heading,_cast_facing,_cast_visual_slot)
		_cast_facing=illustrated.heading
		_cast_visual_slot=illustrated.slot
	var visual_slot:int=_cast_visual_slot if slot==world.moon.CAST_LEVEL else slot
	return world.moon.show_cast(_cast_facing,visual_slot,world.actor.motion.elevation,true)


func _hold_wand() -> bool:
	if element == Effect.Element.WIND:
		return impact_clock >= 0.0 and impact_clock < WIND_VISIBLE
	return terminal.is_empty() and is_instance_valid(shot) and not shot.is_queued_for_deletion()


func _release(world: Node, tip: Vector2) -> float:
	var caster: AlphaSkeletonElevationBody2D = world.actor
	_attack_source = caster
	_chamber_contact=world.bag_traveler.spell_impact if world.bag_traveler.active() else Callable()
	_visual_muzzle = caster.position + tip - Vector2(0,caster.motion.elevation)
	var depth: float = world.moon.cast_reach(_cast_facing) * signf(_cast_heading.y)
	var muzzle := Vector2(tip.x,depth)
	var origin := caster.position + muzzle
	# Perspective is planar Y minus height: whatever the facing, the launch
	# projects back to the authored mark inside the wand's star.
	var height := caster.motion.elevation + depth - tip.y
	# A nearby aimed body must not disappear behind the wand's spawn point.
	# Short casts start inside the reach of the wand and still use the real ray.
	var intended := aim
	var intended_height := aim_height
	if _extended_floor:
		# Keep the shallow directional ray below small creatures' tops.
		# The VFX still starts at the same authored star and blends into it.
		origin = caster.position + _cast_heading * 8.0
		height = caster.motion.elevation + FLOOR_FLIGHT_HEIGHT
		intended = caster.position + _cast_heading * MIN_FLOOR_REACH
		intended_height = caster.motion.elevation
	elif (aim - caster.position).dot(_cast_heading) < maxf(0.0,muzzle.dot(_cast_heading)) + 44.0:
		origin = caster.position.lerp(aim,.18)
		if aim_height > 0.0:
			height = lerpf(caster.motion.elevation + caster.body_height() * .74,aim_height,.22)
	var planar := intended - origin
	var speed: float = flight_speed(element) if element != Effect.Element.WIND else 960.0
	var min_duration := .043 if element == Effect.Element.BOLT else .075
	var duration := clampf(planar.length() / speed, min_duration, MAX_FLIGHT)
	var drag := AlphaSkeletonElevationBody2D.AIR_DRAG
	var time_with_drag := (1.0 - exp(-drag * duration)) / drag
	var shot_velocity := (planar / time_with_drag).limit_length(speed)
	var vertical := (intended_height - height) / duration + AlphaSkeletonElevationBody2D.GRAVITY * duration * 0.5
	var spell: Dictionary = world.magic.catalogue()[element]
	world.magic.cooldowns[element] = float(spell["cooldown"])
	releases += 1
	if element==Effect.Element.LOVE:
		love_variant=_love_next
		_love_next=posmod(_love_next+1,4)
	terminal = &""
	last_receiver = &""
	_reacted = false
	_receiver = null
	_body_contact = Vector3.INF
	_water_contact=Vector3.INF
	electric.home = world
	_air_age = 0.0
	_head = origin - Vector2(0, height)
	_start = _head
	_travel = Vector2(shot_velocity.x, shot_velocity.y - vertical)
	# Wind travels along the floor; an upward hand pose must not make it
	# ignore ground obstacles or stop at a ledge above a clear floor.
	if element == Effect.Element.WIND:
		_release_gust(world, caster, _cast_heading)
		return float(spell["mana"])
	# Don't teleport the portion past a thin wall between shoulder and tip.
	var launch_distance := caster.position.distance_to(origin)
	var steps := maxi(1, ceili(launch_distance / 3.0))
	for step in range(1, steps + 1):
		var check := caster.position.lerp(origin, float(step) / steps)
		if not caster.fits_walls_at(check, height, 2.5):
			# Report the entry from its clear side. A different authored wand length
			# must not shift a flash through the wall by one coarse sample.
			var clear := caster.position.lerp(origin, float(step - 1) / steps)
			var blocked := check
			for i in 7:
				var probe := clear.lerp(blocked,0.5)
				if caster.fits_walls_at(probe,height,2.5):
					clear = probe
				else:
					blocked = probe
			_finished(&"wall", Vector3(clear.x, clear.y, height), null)
			_gust_origin = _start
			_gust_end = impact_pos
			return float(spell["mana"])
	shot = Portion.new()
	shot.reflects = false
	shot.process_physics_priority = -1
	shot.surfaces = caster.surfaces if _chamber_contact.is_valid() else world._surfaces
	shot.walls = caster.walls if _chamber_contact.is_valid() else world._walls
	shot.hit_body = _find_body
	shot.landed = _apply_contact
	shot.effects = [{"id": spell["effect"], "value": world.magic.power(element)}]
	# Same physical ice law as a natural emitter, activated only by actual
	# water contact (never by clicking an arbitrary decorative water plate).
	if not _chamber_contact.is_valid() and element in [Effect.Element.ICE,Effect.Element.FIRE]:
		shot.reacts_with_water=true
		shot.hit_water=_contact_water.bind(world,caster.get_world_location_id())
	shot.flight_ended.connect(_finished)
	add_child(shot)
	shot._marker.hide()
	if element==Effect.Element.LOVE:
		# The critter is painted light, not a physical animal. The generic
		# tiny flask shadow would look like a black pixel on the grass.
		shot.hide()
	shot.launch_velocity(origin, height, shot_velocity, vertical, caster.motion.snapshot()["anchor"])
	return float(spell["mana"])

func release_supernova(world:Node,caster:Body,power:int)->Array[Body]:
	# Same bounded radial impulse as Adventure. Real world registry, no
	# projectile clone, no HP effect beyond the established shockwave law.
	supernova_gust.home=world
	var origin:=Vector3(caster.position.x,caster.position.y,caster.motion.elevation+10.)
	var allowed:=func(body:Body)->bool:return Gust.eligible(body) and world._hack_body_visible(body) and not body.has_meta(&"temporal_discrete")
	var struck:=supernova_gust.release_radial(origin,caster,power,world._entity_location,allowed)
	for body:Body in struck:
		_notify_spell_hit(body,"WIND",(body.position-caster.position).normalized())
		hostile_hit.emit(caster,body)
	return struck


func _release_gust(world: Node, caster: AlphaSkeletonElevationBody2D, heading: Vector2) -> void:
	var ground_origin := caster.position
	var force_height := caster.motion.elevation + 10.0
	var slope:=0.0
	var distance:=MEADOW_GUST_REACH
	# Existing ground spells remain floor-level even when aimed at an
	# elevated body. An airborne caster may deliberately aim down/up.
	if not caster.motion.grounded and not _extended_floor and not _chamber_contact.is_valid():
		force_height=caster.motion.elevation+FLOOR_FLIGHT_HEIGHT
		slope=(aim_height-force_height)/maxf(aim.distance_to(caster.position),16.0)
		if slope<0.0:distance=minf(distance,maxf(8.0,force_height/(-slope)))
	gust.home = world
	var source := Vector3(ground_origin.x, ground_origin.y, force_height)
	if not _chamber_contact.is_valid():
		var struck := gust.release_at(source,
			heading, caster, world.magic.power(element), distance, MEADOW_GUST_PUSH, true,Callable(),slope)
		for body in struck:
			_notify_spell_hit(body, "WIND", heading)
			hostile_hit.emit(caster,body)
	# Test the whole physical ray, including thin walls and elevation.
	var ray := Vector3(heading.x, heading.y, slope) * distance
	var reach := 1.0
	var walls:Array[Dictionary]=caster.walls if _chamber_contact.is_valid() else world._walls
	if not AlphaSkeletonElevationBody2D.segment_clears_walls(source, source + ray, walls):
		reach = 0.0
		var blocked := 1.0
		for i in 12:
			var probe := (reach + blocked) * 0.5
			if AlphaSkeletonElevationBody2D.segment_clears_walls(source, source + ray * probe, walls):
				reach = probe
			else:
				blocked = probe
	# Visual front and gameplay impulse use the same world direction.
	_gust_origin = ground_origin - Vector2(0, force_height)
	_gust_end = ElementRay.project(source+ray*reach)
	terminal = &"gust"
	impact_clock = 0.0
	if reach<1.0 and _chamber_contact.is_valid():_chamber_contact.call(element)


func _contact_water(_effects:Array,from:Vector3,finish:Vector3,world:Node,scope:String)->bool:
	var nearest:=INF
	var point:=Vector3.INF
	for water in world._water_volumes:
		var entry:float=water.segment_entry(from,finish)
		if not is_finite(entry) or entry>=nearest:continue
		var p:=from.lerp(finish,entry)
		# Nudge the numerical boundary toward the actual water interior;
		# use the real free surface, even when the bolt lands slightly below.
		var flat:=Vector2(p.x,p.y).clamp(water.bounds.position+Vector2(.01,.01),water.bounds.end-Vector2(.01,.01))
		if world._entity_location(flat)!=scope:continue
		if element==Effect.Element.FIRE and not world.ice_support.frozen_at(flat):continue
		nearest=entry
		point=Vector3(flat.x,flat.y,water.surface)
	if not point.is_finite():return false
	var result:bool=world.ice_support.freeze(point,scope) if element==Effect.Element.ICE else world.ice_support.melt(point,scope)
	if result:_water_contact=point
	return result

func _find_body(from: Vector3, finish: Vector3, _reflected: bool, _effects: Array) -> Node:
	var found: Node
	var best := INF
	for body in bodies:
		if not is_instance_valid(body) or body == _attack_source or not body.visible or body.stowed:
			continue
		# Use the same exact swept cylinder interval as sustained magic.
		# The older closest-XY center sample missed descending shots that
		# entered a creature's upper edge, and put the flash inside bodies.
		var fraction := ElementRay.body_contact_fraction(body,from,finish)
		if fraction < best:
			best = fraction
			found = body
	_body_contact = Vector3.INF
	if is_instance_valid(found):
		_body_contact = from.lerp(finish,clampf(best,0.0,1.0))
	return found

func _emit_hostile_hit(body: Node) -> void:
	if is_instance_valid(_attack_source) and is_instance_valid(body):
		hostile_hit.emit(_attack_source,body)


func _notify_spell_hit(body: Node, effect: String, heading: Vector2) -> void:
	if body.has_method("react_to_spell"):
		body.react_to_spell(effect, heading)


func _apply_contact(effects: Array, body: Node, _contact: Vector2, _water: Node, _height: float, heading: Vector2) -> bool:
	if not is_instance_valid(body):
		return false
	var effect: String = effects[0]["id"]
	if effect=="LOVE_VISUAL":return false
	if effect == "ELECTRO":
		_reacted = electric.can_start(body, null)
		if _reacted:
			var shield:Callable=_protection.bind(_attack_source,effect) if _protection.is_valid() and is_instance_valid(_attack_source) else Callable()
			electric.pulse(body, body.position, null, int(effects[0]["value"]),null,Callable(),shield)
			_notify_spell_hit(body, effect, heading)
			_emit_hostile_hit(body)
		return _reacted
	if effect == "ICE" and not Thermal.can_chill(body):
		return false
	if not body.get_parameter("alive") and not Thermal.accepts_inactive(body, effect):
		return false
	if _protection.is_valid() and is_instance_valid(_attack_source) and _protection.call(body,_attack_source,effect):
		_reacted=true
		_emit_hostile_hit(body)
		return true
	var previous: Dictionary = body.thermal_state.duplicate()
	Thermal.apply(body, effect, int(effects[0]["value"]))
	# A live creature registers the singe on the hit, then standard burn ticks
	# continue. Fire that thaws ice instead never inflicts this burn damage.
	var scorched := false
	if effect == "PYRO" and body is Fauna and body.thermal_state.get("mode") == "burn":
		var before := int(body.get_parameter("health"))
		(body as Fauna).take_fire_damage(SCORCH_HP)
		scorched = int(body.get_parameter("health")) < before
		if scorched:
			creature_harmed.emit(body)
	_reacted = scorched or previous != body.thermal_state
	_notify_spell_hit(body, effect, heading)
	if scorched or (effect=="ICE" and _reacted and body.thermal_state.get("mode")=="frozen"):
		_emit_hostile_hit(body)
	return _reacted

func _finished(reason: StringName, p: Vector3, body: Node) -> void:
	terminal = reason
	if reason==&"wall" and _chamber_contact.is_valid():_chamber_contact.call(element)
	_receiver = body
	last_receiver = StringName(body.entity_id) if is_instance_valid(body) else &""
	var point := _body_contact if reason == &"body" and _body_contact.is_finite() else (_water_contact if reason==&"water" and _water_contact.is_finite() else p)
	impact_pos = Vector2(point.x, point.y - point.z)
	if reason in [&"body", &"wall", &"ground", &"water"]:
		impact_clock = 0.0
	else:
		fx.clear()

func _update_effect(delta: float) -> void:
	if impact_clock >= 0.0:
		var burning := false
		var trapped: bool = element == Effect.Element.ICE and is_instance_valid(_receiver) and _receiver.thermal_state.get("mode") == "frozen"
		for body in bodies:
			if is_instance_valid(body) and body.entity_id == last_receiver:
				burning = body.thermal_state.get("mode") == "burn"
		if element == Effect.Element.FIRE:
			fx.present_fire_contact(impact_pos, impact_clock, burning)
		elif element == Effect.Element.WIND:
			var progress := lerpf(.20,1.0,smoothstep(0.0,.136,impact_clock))
			fx.present_wand_wind(_visual_muzzle,_gust_end,_gust_origin,progress,impact_clock)
		elif element==Effect.Element.LOVE:
			fx.present_love_impact(impact_pos,impact_clock,_travel,terminal==&"wall")
		elif element == Effect.Element.BOLT:
			fx.target_outline = _outline(_receiver) if _reacted else PackedVector2Array()
			fx.present(element, _visual_muzzle, impact_pos, 0.0, 1.0, impact_clock)
		else:
			fx.present(element, impact_pos - _travel.normalized() * 40.0, impact_pos, 0.0, 1.0, impact_clock, not trapped)
		impact_clock += delta
		var duration := .48
		if element == Effect.Element.ICE:
			duration = .20 if trapped else 1.34
		elif element == Effect.Element.BOLT:
			duration = .60
		elif element==Effect.Element.LOVE:duration=.55
		if impact_clock > duration:
			impact_clock = -1.0
			fx.clear()
	elif is_instance_valid(shot) and not shot.is_queued_for_deletion():
		var p := shot.projected_position()
		if p.distance_squared_to(_head) > 0.2:
			_travel = p - _head
		_head = p
		_air_age += delta
		fx.target_outline.clear()
		# For a near target the collision ray may be backed up to avoid
		# spanning an entity; the short art still emerges from the same
		# registered star. Fast electrical travel uses its compact dart,
		# while the long cast has a separate live branching beam.
		var visible_head := (_visual_muzzle + p - _start).lerp(p,smoothstep(0.0,.078,_air_age))
		if element==Effect.Element.BOLT:visible_head=p
		if element==Effect.Element.LOVE:fx.present_love_projectile(_visual_muzzle,visible_head,_travel,_air_age,love_variant)
		else:fx.present_projectile(element,_visual_muzzle,visible_head,_travel,_air_age/.32,true)

	for body in bodies:
		sync_body_effect(body, delta)


func sync_body_effect(body: Node2D, delta := 0.0) -> void:
	if not is_instance_valid(body) or not _sprites.has(body):
		return
	var sprite: Sprite2D = _sprites[body]
	var cue: BurnCue = _cues[body]
	var burning: bool = body.thermal_state.get("mode") == "burn"
	cue.strength = clampf(float(body.thermal_state.get("remaining", 0.0)) * 2.8, 0.0, 1.0) if burning else 0.0
	cue.phase = cue.phase + delta if burning else 0.0
	_refresh_burn_rim(body, sprite, cue, burning)
	if burning:
		var art_outline := _outline(body)
		if not art_outline.is_empty():
			var bounds := Rect2(cue.to_local(to_global(art_outline[0])), Vector2.ZERO)
			var rim := PackedVector2Array()
			for point in art_outline:
				var local := cue.to_local(to_global(point))
				bounds = bounds.expand(local)
				rim.append(local)
			rim.append(rim[0])
			cue.target_bounds = bounds
			cue.rim = rim
	var frozen: bool = body.thermal_state.get("mode") == "frozen"
	var shell: Node2D = _frozen_cues[body]
	if frozen:
		var shell_age: float = shell.impact + delta if shell.drawable else 0.0
		shell.present_frozen_shell(to_local(body.global_position - Vector2(0,body.motion.elevation)),
			_outline(body), maxf(34.0,sprite.get_rect().size.x * absf(sprite.scale.x)),
			shell_age,float(body.thermal_state.get("remaining",0.0)))
	elif shell.drawable:
		shell.clear()
	if not _moving_sprites[body]:
		var tint := Color("#a3e6ff").lightened(.28) if frozen else Color.WHITE
		sprite.modulate = tint.lerp(Color("#ffc68e"), cue.strength * 0.52)
	cue.queue_redraw()
	body.queue_redraw()


func _refresh_burn_rim(body: Node2D, sprite: Sprite2D, cue: BurnCue, burning: bool) -> void:
	var rim: AlphaRim = _alpha_rims.get(body)
	if not burning or cue.strength < .025:
		if is_instance_valid(rim):
			rim.hide()
		return
	var pose_to_screen := sprite.get_global_transform_with_canvas()
	var screen_px_per_texel := maxf(pose_to_screen.x.length(), pose_to_screen.y.length())
	var blend := smoothstep(1.05, 1.65, screen_px_per_texel)
	cue.legacy_rim_alpha = 1.0 - blend
	if blend <= .001:
		if is_instance_valid(rim):
			rim.hide()
		return
	if not is_instance_valid(rim):
		rim = AlphaRim.new()
		sprite.add_child(rim)
		_alpha_rims[body] = rim
	# Don't magnify the coarse collision-style polygon. Trace the same
	# animated texture coverage, in screen pixels, that the viewer sees.
	rim.present_fixed(sprite, Color("#ffce83", .86 * cue.strength * blend), 4.2, .37)


func _outline(body: Node2D) -> PackedVector2Array:
	var outline := PackedVector2Array()
	if not is_instance_valid(body) or not _sprites.has(body):
		return outline
	var sprite: Sprite2D = _sprites[body]
	if sprite.texture == null:
		return outline
	if not _outlines.has(sprite.texture):
		var pixels := sprite.texture.get_image()
		if pixels == null:
			return outline
		var bitmap := BitMap.new()
		bitmap.create_from_image_alpha(pixels, .48)
		var largest := PackedVector2Array()
		for polygon in bitmap.opaque_to_polygons(Rect2i(Vector2i.ZERO,pixels.get_size()), 3.2):
			if polygon.size() > largest.size():
				largest = polygon
		_outlines[sprite.texture] = largest
	var bounds := sprite.get_rect()
	for source: Vector2 in _outlines[sprite.texture]:
		var pixel := Vector2(bounds.size.x - source.x,source.y) if sprite.flip_h else source
		outline.append(to_local(sprite.to_global(bounds.position + pixel)))
	return outline
