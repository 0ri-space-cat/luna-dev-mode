extends RefCounted
## Ordinary Hourglass law. A separate world clock; no Engine.time_scale
## change except the separately owned player-absence lease. Short steps are maintained
## by increasing solver frequency, not by feeding a scaled timestep globally.
const MAX_PACE_SCALE:=8.0
const MIN_PACE_SCALE:=.10
const MINUTES_PER_SIM_SECOND:=1.0
const SUPERPOSITION_IDLE_RATE:=3.0
const SUPERPOSITION_MINUTES_PER_SECOND:=300.0 # Original F6 calendar: one cycle in 4.8 real seconds
const START_MINUTE:=720.0 # Existing hybrid begins at noon.
var affects_luna:=true
var _rate:=1.0
var _superposition:=false
var _effective_rate:=1.0
var _luna_base_rate:=1.0
var _world_haste:=1.0
var _luna_local:=1.0
var _fauna_local_max:=1.0
var day_minute:=START_MINUTE
var world_seconds:=0.0
var _base_ticks:=60
var _base_steps:=8
var _owned_ticks:=60
var _owned_steps:=8
var _active:=false
var _owns_solver:=true
var _absence_factor:=1
var _absence_saved_scale:=0.
const ABSENCE_MAX_HZ:=960
const ABSENCE_MAX_FACTOR:=16
const ABSENCE_TARGET_RATE:=12.
const ABSENCE_MAX_STEPS:=18000
static var _absence_owner:WeakRef

func install(owns_solver:=true):
	if _active:return
	_owns_solver=owns_solver
	_base_ticks=Engine.physics_ticks_per_second
	_base_steps=Engine.max_physics_steps_per_frame
	_owned_ticks=_base_ticks
	_owned_steps=_base_steps
	_active=true

func dispose():
	if not _active:return
	end_absence()
	# Don't overwrite another owner's later configuration.
	if _owns_solver and Engine.physics_ticks_per_second==_owned_ticks:Engine.physics_ticks_per_second=_base_ticks
	if _owns_solver and Engine.max_physics_steps_per_frame==_owned_steps:Engine.max_physics_steps_per_frame=_base_steps
	_active=false

func scale()->float:return _rate
func simulation_scale()->float:return _effective_rate
func luna_base_scale()->float:return _luna_base_rate
func luna_scale()->float:return _luna_base_rate*_luna_local
func set_alchemy_rates(world_factor:float,luna_factor:float,fauna_factor:float):
	_world_haste=clampf(world_factor,1.,2.)
	_luna_local=clampf(luna_factor,.55,1.7)
	_fauna_local_max=clampf(fauna_factor,1.,1.7)
func superposition_active()->bool:return _superposition
func enter_superposition():
	if _superposition:return
	set_pace_scale(MAX_PACE_SCALE);_superposition=true
func idle_visual_delta(real_dt:float,player_dt:float)->float:
	return real_dt*SUPERPOSITION_IDLE_RATE if _superposition else player_dt
func set_pace_scale(value:float)->bool:
	if not is_finite(value) or value<0. or (value>0. and value<MIN_PACE_SCALE) or value>MAX_PACE_SCALE:return false
	_rate=value;_superposition=false
	return true

# Private absence accelerator. The public Hourglass remains unchanged.
# Multiply both native tick frequency and Engine scale, retaining the
# normal native delta; staging instances cannot acquire this lease.
func _gear_ticks()->int:
	var requested_world:=_rate*_world_haste
	var requested_luna:=_rate if affects_luna else 1.
	var needed:=maxi(_base_ticks,ceili(maxf(requested_world*_fauna_local_max,requested_luna*_luna_local)*30.))
	return _base_ticks*ceili(float(needed)/_base_ticks)
func _set_solver(ticks:int,steps:int):
	if _owns_solver and ticks!=_owned_ticks:
		Engine.physics_ticks_per_second=ticks
		_owned_ticks=ticks
	if _owns_solver and steps!=_owned_steps:
		Engine.max_physics_steps_per_frame=steps
		_owned_steps=steps
func _ordinary_steps(ticks:int)->int:return maxi(_base_steps,ceili(float(ticks)/30.)+4)
func absence_active()->bool:return _absence_saved_scale>0.
func absence_factor()->int:return _absence_factor
func begin_absence(duration:float)->bool:
	if not _active or not _owns_solver or absence_active() or not is_finite(duration) or duration<=0. or _superposition or not is_finite(Engine.time_scale) or Engine.time_scale<=0.:return false
	if _absence_owner!=null and _absence_owner.get_ref()!=null:return false
	var gear:=_gear_ticks()
	var pace:=_rate*_world_haste
	if pace<=0. or duration*float(gear)/(pace*Engine.time_scale)>ABSENCE_MAX_STEPS:return false
	var factor:=mini(ABSENCE_MAX_FACTOR,mini(floori(float(ABSENCE_MAX_HZ)/gear),ceili(ABSENCE_TARGET_RATE/pace)))
	if factor<1:return false
	_absence_saved_scale=Engine.time_scale
	_absence_factor=factor
	_absence_owner=weakref(self)
	Engine.time_scale=_absence_saved_scale*factor
	_set_solver(gear*factor,maxi(_ordinary_steps(gear*factor),factor*2))
	return true
func end_absence():
	if not absence_active():return
	# Only the owning lease may release process-global solver state.
	if _absence_owner!=null and _absence_owner.get_ref()==self:
		Engine.time_scale=_absence_saved_scale
		_absence_owner=null
		var gear:=_gear_ticks()
		_set_solver(gear,_ordinary_steps(gear))
	_absence_saved_scale=0.;_absence_factor=1
func begin_tick(real_dt:float):
	if not _active:install(_owns_solver)
	# Ordinary world timing and local rate policy remain authoritative.
	var requested_world:=_rate*_world_haste
	var requested_luna:=_rate if affects_luna else 1.
	var ticks:=_gear_ticks()*_absence_factor
	if absence_active():ticks=mini(ticks,ABSENCE_MAX_HZ)
	var steps:=maxi(_ordinary_steps(ticks),_absence_factor*2)
	_set_solver(ticks,steps)
	# The next solver step may still be using the old frequency during a
	# gear change. Never feed an oversized sim timestep to that step.
	var limit:float=(1./30.)/maxf(real_dt,.00001)
	_effective_rate=minf(requested_world,limit/_fauna_local_max)
	_luna_base_rate=minf(requested_luna,limit/_luna_local)
	if is_finite(real_dt) and real_dt>=0.0:
		var elapsed:=sim_delta(real_dt)
		world_seconds+=elapsed
		day_minute=fposmod(day_minute+(real_dt*SUPERPOSITION_MINUTES_PER_SECOND if _superposition else elapsed*MINUTES_PER_SIM_SECOND),1440.)

func sim_delta(real_dt:float)->float:return maxf(0.,real_dt)*_effective_rate
func luna_base_delta(real_dt:float)->float:return maxf(0.,real_dt)*luna_base_scale()
func luna_delta(real_dt:float)->float:return maxf(0.,real_dt)*luna_scale()
func minute_of_day()->int:return int(day_minute)

func precise_minute_of_day()->float:return day_minute
func set_time_of_day(minute:float)->bool:
	if not is_finite(minute) or minute<0. or minute>=1440.:return false
	day_minute=minute;return true

# Exact original F6 HUD clock syntax. This changes the calendar phase only.
static func exact_time(value:Variant)->int:
	if not value is String:return -1
	var parts:PackedStringArray=value.split(":",true)
	if parts.size()!=2 or parts[0].length()!=2 or parts[1].length()!=2:return -1
	for part:String in parts:
		for character:String in part:
			if character not in "0123456789":return -1
	var hour:=int(parts[0]);var minute:=int(parts[1])
	return hour*60+minute if hour<24 and minute<60 else -1
