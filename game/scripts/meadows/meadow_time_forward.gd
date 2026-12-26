extends RefCounted
## Temporary autonomous drive of the very same controlled Luna. Reuses
## normal support, wall and walking rules; does not rewrite AI parameters,
## replace the body, accelerate the clock or replay a fabricated cutscene.
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const DURATION:=6.0
const INVALID:=Vector2.INF
var view:Node
var subject:Body
var location:=""
var remaining:=0.0
var goal:=INVALID
var _rest:=0.0
var _stuck:=0.0
var _previous:=INVALID
var _hopped:=false
var _rng:=RandomNumberGenerator.new()

func setup(owner:Node)->void:
	view=owner
	_rng.randomize()

func active()->bool:return remaining>0.0

func _eligible()->bool:
	return is_instance_valid(subject) and subject==view.actor and subject.record.category=="player" and subject.accepts_player_input() and subject._can_act() \
		and not subject.stowed and not subject.is_attached() and not subject.has_passenger() and not subject.vortex_captured \
		and subject.get_world_location_id()==location and view._entity_location(subject.position)==location \
		and view.tool_is_carried("time-button") and view.hud.active_tool()=="time-button" \
		and view.world_clock.scale()>0.0 and not view.world_clock.superposition_active() \
		and view.pause_world.mode.is_empty() and not view.bag_traveler.active() and not view.luna_door.running() \
		and not view.white_void.active and not view.utility_artifacts.portals.takes_input() \
		and (not is_instance_valid(view.meta_host) or not view.meta_host.outside) \
		and not view.hud.map_large and not view.hud.bag_open and not view.hud.wheel_open and not view.hud.catalog_open \
		and not view.tool_window.visible and (not is_instance_valid(view.notebook) or not view.notebook.has_focus_mode())

func begin()->bool:
	if active() or not view._profile_quiet() or not view._can_use_scene_controls():return false
	subject=view.actor
	location=subject.get_world_location_id()
	if not _eligible() or not subject.motion.grounded:
		stop()
		return false
	view.click_walk.cancel()
	view.fire.cancel_windup()
	view.game_mode.cancel_input()
	view.apply_player_input(Vector2.ZERO)
	goal=INVALID
	_rest=0.0
	_stuck=0.0
	_previous=subject.position
	_hopped=false
	remaining=DURATION
	return true

func stop()->void:
	if is_instance_valid(subject):
		subject.direction=Vector2.ZERO
	remaining=0.0
	subject=null
	location=""
	goal=INVALID
	_rest=0.0

func reconcile()->void:
	if active() and not _eligible():stop()

func _choose_goal()->Vector2:
	if not subject.motion.grounded:return INVALID
	var height:=subject.motion.elevation
	var angle:=_rng.randf_range(0.0,TAU)
	# Prefer modest, physical walks to reachable dry spots. This is a
	# generic neutral activity; specific funny encounters remain level data.
	for distance:float in [90.,65.,40.]:
		for i in 12:
			var p:=subject.position+Vector2.from_angle(angle+TAU*i/12.)*distance
			if not view.utility_artifacts.portals._arrival_safe(subject,p,height,1.0,3.0,location):continue
			var clear:=true
			for j in range(1,7):
				var step:=subject.position.lerp(p,j/6.0)
				if not subject.motion._has_support(step,height,subject.surfaces,true) or not subject._is_dry(step,height) or not subject.fits_walls_at(step,height,subject.foot_radius()):
					clear=false
					break
			if clear:return p
	return INVALID

func drive(dt:float)->Vector2:
	if not active():return Vector2.ZERO
	if not _eligible():
		stop()
		return Vector2.ZERO
	remaining=maxf(0.0,remaining-dt)
	if remaining<=0.0:
		stop()
		return Vector2.ZERO
	if not subject.motion.grounded:return Vector2.ZERO
	if _rest>0.0:
		_rest=maxf(0.0,_rest-dt)
		return Vector2.ZERO
	if goal.is_finite():
		if subject.position.distance_to(_previous)<.015:_stuck+=dt
		else:_stuck=0.0
		var arrived:=subject.position.distance_to(goal)<=7.0
		if arrived or _stuck>.32:
			# One ordinary physical hop is a second autonomous action, not
			# an animation-only gag. The landing and any consequence stay real.
			if arrived and not _hopped and remaining>1.5:
				_hopped=true
				subject.jump()
			goal=INVALID
			_stuck=0.0
			_rest=_rng.randf_range(.18,.48)
			return Vector2.ZERO
	if not goal.is_finite():
		goal=_choose_goal()
		if not goal.is_finite():
			_rest=.25
			return Vector2.ZERO
	_previous=subject.position
	# The same approach/locomotion path used by real bodies. The stroll
	# entry applies the ordinary acceleration, gait, animation and collision.
	return subject._approach_on_support(goal,5.0,true)
