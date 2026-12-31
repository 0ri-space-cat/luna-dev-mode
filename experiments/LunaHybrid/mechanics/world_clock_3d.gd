extends RefCounted
## Ordinary Hourglass law. A separate world clock; OS/process time and
## Engine.time_scale are never modified. Short simulation steps are maintained
## by increasing solver frequency, not by feeding a scaled timestep globally.
const MAX_PACE_SCALE:=8.0
const MIN_PACE_SCALE:=.10
const MINUTES_PER_SIM_SECOND:=1.0
const START_MINUTE:=720.0 # Existing hybrid begins at noon.
var affects_luna:=true
var _rate:=1.0
var _effective_rate:=1.0
var day_minute:=START_MINUTE
var world_seconds:=0.0
var _base_ticks:=60
var _base_steps:=8
var _owned_ticks:=60
var _owned_steps:=8
var _active:=false

func install():
	if _active:return
	_base_ticks=Engine.physics_ticks_per_second
	_base_steps=Engine.max_physics_steps_per_frame
	_owned_ticks=_base_ticks
	_owned_steps=_base_steps
	_active=true

func dispose():
	if not _active:return
	# Don't overwrite another owner's later configuration.
	if Engine.physics_ticks_per_second==_owned_ticks:Engine.physics_ticks_per_second=_base_ticks
	if Engine.max_physics_steps_per_frame==_owned_steps:Engine.max_physics_steps_per_frame=_base_steps
	_active=false

func scale()->float:return _rate
func simulation_scale()->float:return _effective_rate
func luna_scale()->float:return _effective_rate if affects_luna else 1.0
func superposition_active()->bool:return false # Secret modes need their own real implementation.
func set_pace_scale(value:float)->bool:
	if not is_finite(value) or value<MIN_PACE_SCALE or value>MAX_PACE_SCALE:return false
	_rate=value
	return true

func begin_tick(real_dt:float):
	if not _active:install()
	# Max effective simulation dt ~1/30s, at the authored 8x endpoint.
	# Higher physics frequency keeps springs, collision sweeps and steering
	# stable; each tick still consumes its real, unscaled amount of time.
	var needed:=maxi(_base_ticks,ceili(_rate*30.0))
	# Three coarse bands avoid reconfiguring the solver on every mouse pixel.
	var ticks:=_base_ticks*ceili(float(needed)/_base_ticks)
	var steps:=maxi(_base_steps,ceili(float(ticks)/30.0)+4)
	if ticks!=_owned_ticks:
		Engine.physics_ticks_per_second=ticks
		_owned_ticks=ticks
	if steps!=_owned_steps:
		Engine.max_physics_steps_per_frame=steps
		_owned_steps=steps
	# The next solver step may still be using the old frequency during a
	# gear change. Never feed an oversized sim timestep to that step.
	_effective_rate=minf(_rate,(1./30.)/maxf(real_dt,.00001))
	if is_finite(real_dt) and real_dt>=0.0:
		var elapsed:=sim_delta(real_dt)
		world_seconds+=elapsed
		day_minute=fposmod(day_minute+elapsed*MINUTES_PER_SIM_SECOND,1440.)

func sim_delta(real_dt:float)->float:return maxf(0.,real_dt)*_effective_rate
func luna_delta(real_dt:float)->float:return maxf(0.,real_dt)*luna_scale()
func minute_of_day()->int:return int(day_minute)

func precise_minute_of_day()->float:return day_minute
func set_time_of_day(minute:float)->bool:
	if not is_finite(minute) or minute<0. or minute>=1440.:return false
	day_minute=minute;return true
