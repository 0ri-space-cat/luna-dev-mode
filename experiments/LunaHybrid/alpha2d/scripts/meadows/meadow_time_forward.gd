extends RefCounted
## Temporary autonomous drive of the very same controlled Luna. Reuses
## normal support, wall and walking rules; does not rewrite AI parameters,
## replace the body, change the Hourglass, or replay a fabricated cutscene.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://alpha2d/scripts/meadows/meadow_travel.gd")
const History=preload("res://alpha2d/scripts/meadows/meadow_world_history.gd")
const ForwardClock=preload("res://alpha2d/scripts/meadows/meadow_forward_clock.gd")
const Episodes=preload("res://alpha2d/scripts/meadows/meadow_forward_episodes.gd")
const DURATION:=History.HOUR
const INVALID:=Vector2.INF
var view:Node
var subject:Body
var location:=""
var remaining:=0.0
var _duration:=DURATION
var elapsed_world:=0.0
var last_result:="NONE"
var clock:=ForwardClock.new()
var episodes:=Episodes.new()
var qa_disable_episodes:=false
# Isolated historical six-second controller fixtures only; never exported or
# used in the ordinary Q/HUD route.
var qa_short_interval:=false
var _absent:=false
var _ground_activation:=false
var _corrupted:=false
var _corrupt_calendar:=-1.
var _corrupt_departure_phase:=-1
var _gate:Dictionary={}
var _tried_gate:=false
var goal:=INVALID
var _rest:=0.0
var _stuck:=0.0
var _previous:=INVALID
var _hopped:=false
var _rng:=RandomNumberGenerator.new()

func setup(owner:Node)->void:
	view=owner
	episodes.setup(owner)
	_rng.randomize()

func active()->bool:return _absent

func _eligible()->bool:
	return is_instance_valid(subject) and subject==view.actor and subject.record.category=="player" and subject.get_parameter("alive") and not subject.get_parameter("ai_enabled") and subject.get_parameter("control_source")=="PLAYER" \
		and not subject.stowed and not subject.is_attached() and not subject.has_passenger() and not subject.vortex_captured \
		and subject.get_world_location_id()==location and view._entity_location(subject.position)==location \
		and (_ground_activation or (view.tool_is_carried("time-button") and view.hud.active_tool()=="time-button")) \
		and view.world_clock.scale()>0.0 and not view.world_clock.superposition_active() \
		and view.pause_world.mode.is_empty() and not view.bag_traveler.active() and not view.luna_door.running() \
		and not view.white_void.active and not view.utility_artifacts.portals.takes_input() \
		and (not is_instance_valid(view.meta_host) or not view.meta_host.outside) \
		and not view.hud.map_large and not view.hud.bag_open and not view.hud.wheel_open and not view.hud.catalog_open \
		and not view.tool_window.visible and (not is_instance_valid(view.notebook) or not view.notebook.has_focus_mode())

func begin(ground:=false,span:=DURATION,corrupted:=false,calendar:=-1.)->bool:
	if active() or not view._profile_quiet() or not view._can_use_scene_controls():return false
	if not is_finite(span) or span<8. or span>DURATION or (not corrupted and not is_equal_approx(span,DURATION)):return false
	if not is_finite(calendar) or calendar< -1. or calendar>=1440. or (not corrupted and calendar!=-1.):return false
	if ground and view.rift.ground_source("time-button").is_empty():return false
	if corrupted and not ground and view.rift.held_source("time-button").is_empty():return false
	_ground_activation=ground
	subject=view.actor
	location=subject.get_world_location_id()
	if not _eligible() or not subject._can_act() or not subject.motion.grounded \
		or (not qa_short_interval and is_instance_valid(view.meta_host) and not view.meta_host.history_jump_allowed()) \
		or (not qa_short_interval and not clock.begin(view,view.world_clock.scale(),span,stop,corrupted)):
		stop()
		last_result="REFUSED"
		return false
	view.click_walk.cancel()
	view.fire.cancel_windup()
	view.apply_player_input(Vector2.ZERO)
	goal=INVALID
	_rest=0.0
	_stuck=0.0
	_previous=subject.position
	_hopped=false
	_duration=6.0 if qa_short_interval else span
	_corrupted=corrupted
	_corrupt_calendar=calendar
	_corrupt_departure_phase=view.world_clock.phase()
	remaining=_duration
	elapsed_world=0.0
	last_result="RUNNING"
	_gate={}
	_tried_gate=false
	_absent=true
	if not qa_short_interval and not qa_disable_episodes:episodes.begin(_rng)
	view.player_presence_changed.emit(false)
	return true

func stop(result:="INTERRUPTED")->void:
	var was_absent:=_absent
	clock.release()
	if was_absent:
		last_result=result
		if result=="COMPLETED" and not qa_short_interval and not qa_disable_episodes:episodes.complete(self)
		if _corrupted:
			# Only after the real simulation completes, the authored corrupted
			# calendar may stutter into another daylight phase. Never pretend
			# an interrupted absence actually ran to completion.
			if result=="COMPLETED" and _corrupt_calendar>=0. and view.world_clock.phase()==_corrupt_departure_phase:
				view.world_clock.set_time_of_day(_corrupt_calendar)
			var row:Dictionary=view.rift.states.get(view.rift.tool_key("time-button"),{})
			if not row.is_empty():row.delay=5.
	_corrupted=false
	_corrupt_calendar=-1.
	_corrupt_departure_phase=-1
	_absent=false
	_ground_activation=false
	if is_instance_valid(subject):
		subject.direction=Vector2.ZERO
	remaining=0.0
	subject=null
	location=""
	goal=INVALID
	_rest=0.0
	_gate={}
	if was_absent and is_instance_valid(view):view.player_presence_changed.emit(true)

func reconcile()->void:
	if active():
		if clock.expired():stop("BUDGET")
		elif not _eligible() or view.get_tree().paused:stop()

# Count the exact world delta only after the actual common world tick.
# Pacing, time-of-day, script timers, effects and physics all use their usual
# adapters; the button cannot just set the calendar to the desired minute.
func finish_tick(dt:float,world_dt:float)->void:
	if not active():return
	clock.record_tick(dt)
	elapsed_world+=world_dt
	remaining=maxf(0.0,_duration-elapsed_world)
	if remaining<=.00001:stop("COMPLETED")

# Authored travel uses a reachable threshold, not a fabricated position
# change. A single near gate can become a real autonomous action.
func _route_height(point:Vector2)->float:
	var incline:=subject.motion._ramp_trace(subject.position,point,subject.surfaces)
	if incline.is_empty():return subject.motion.elevation
	return float(incline.height) if float(incline.fraction)>=1.-Body.ElevationMotion.EPSILON else INF

func _dry_path(point:Vector2,required_height:float=INF)->bool:
	var base:=subject.motion.elevation
	var samples:=maxi(1,ceili(subject.position.distance_to(point)/9.0))
	for i in range(1,samples+1):
		var step:=subject.position.lerp(point,float(i)/samples)
		var h:=_route_height(step)
		if not is_finite(h) or not subject.motion._has_support(step,h,subject.surfaces,true) or not subject._is_dry(step,h) or not subject.fits_walls_at(step,h,subject.foot_radius()):return false
		if i==samples and is_finite(required_height) and not is_equal_approx(h,required_height):return false
	return subject._clear_step(point,base)

func _select_gate()->void:
	if _tried_gate or not subject.motion.grounded:return
	var best:=220.0
	for candidate:Dictionary in view.spatial.gates_for(location):
		if candidate.forward!="PUBLIC":continue
		var distance:=subject.position.distance_to(candidate.point)
		if distance>=best or not _dry_path(candidate.point,float(candidate.height)):continue
		if not view.route.resolve_door(candidate.door,view.access.avatar_access_level,candidate.entry).get("ok",false):continue
		best=distance
		_gate=candidate
	if _gate.is_empty():return
	_tried_gate=true
	goal=_gate.point
	_stuck=0.0
	_previous=subject.position
	_rest=0.0

func can_cross_gate(door:String)->bool:
	return active() and not _gate.is_empty() and _eligible() and subject.motion.grounded and _gate.get("door")==door and _gate.get("forward") in ["PUBLIC","LIGHT_SECRET"] \
		and subject.position.distance_to(_gate.point)<22.0 and _dry_path(_gate.point,float(_gate.height))

func _cross_gate()->bool:
	if not can_cross_gate(_gate.get("door","")):return false
	if not Travel.cross_autonomous_gate(view,subject,_gate.door):return false
	if not qa_short_interval and not qa_disable_episodes:episodes.gate_arrived(_gate.forward)
	location=subject.get_world_location_id()
	goal=INVALID
	_previous=subject.position
	_stuck=0.0
	_rest=.35
	_gate={}
	return true

func _choose_goal()->Vector2:
	if not subject.motion.grounded:return INVALID
	var angle:=_rng.randf_range(0.0,TAU)
	# Prefer modest, physical walks to reachable dry spots. This is a
	# generic neutral activity; specific funny encounters remain level data.
	for distance:float in [90.,65.,40.]:
		for i in 12:
			var p:=subject.position+Vector2.from_angle(angle+TAU*i/12.)*distance
			var candidate_h:=_route_height(p)
			if not is_finite(candidate_h) or not view.utility_artifacts.portals._arrival_safe(subject,p,candidate_h,1.0,3.0,location):continue
			var clear:=true
			for j in range(1,7):
				var step:=subject.position.lerp(p,j/6.0)
				var h:=_route_height(step)
				if not is_finite(h) or not subject.motion._has_support(step,h,subject.surfaces,true) or not subject._is_dry(step,h) or not subject.fits_walls_at(step,h,subject.foot_radius()):
					clear=false
					break
			if clear:return p
	return INVALID

func drive(dt:float)->Vector2:
	if not active():return Vector2.ZERO
	if not _eligible():
		stop()
		return Vector2.ZERO
	# Incapacitation is an actual event inside the hour, not a reason to
	# bring the player back. Let the common status clock resolve it first.
	if not subject._can_act():
		_stuck=0.0
		_previous=subject.position
		return Vector2.ZERO
	if not qa_short_interval and not qa_disable_episodes:
		var scripted:=episodes.drive(self,dt)
		if not scripted.is_empty():return scripted.drive
	if not subject.motion.grounded:return Vector2.ZERO
	# Wait for ordinary movement and gate opening first; avoid chaining
	# a return journey on the tick of arrival. The episode planner can
	# reuse this physical traversal without new address APIs.
	if _duration-remaining>1.6 and remaining>1.4 and _gate.is_empty():_select_gate()
	if not _gate.is_empty():
		if _cross_gate():return Vector2.ZERO
		if subject.position.distance_to(_previous)<.015:_stuck+=dt
		else:_stuck=0.0
		_previous=subject.position
		if _stuck>.55 or remaining<.6:
			if not qa_short_interval and not qa_disable_episodes:episodes.gate_failed()
			_gate={}
			goal=INVALID
			_stuck=0.0
		else:
			return subject._approach_on_support(goal,5.0,true)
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
