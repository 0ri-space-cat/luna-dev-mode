extends RefCounted
## Luna's initial caution, not a physical gate or a discovery flag. Only
## normal deliberate walking from solid visible ground toward a continuous
## invisible support receives this beat. Other bodies, jumps and actual
## autonomous movement use the exact same permanent geometry without it.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Motion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const LOOK_AT:=1.8
const STEP_AT:=2.5
const STEP_SPEED:=.45
var phase:=""
var elapsed:=0.0
var _heading:=Vector2.ZERO
var _tracked:Body
var _prior_grounded:=false
var _prior_hidden:=false
signal phase_changed(phase:String)

func busy()->bool:return not phase.is_empty()
func waiting()->bool:return phase in ["WAIT","LOOK"]

func _set_phase(value:String)->void:
	if phase==value:return
	phase=value
	phase_changed.emit(value)

func cancel()->void:
	elapsed=0.0
	_heading=Vector2.ZERO
	_set_phase("")

func reset_trace()->void:
	cancel()
	_tracked=null
	_prior_grounded=false
	_prior_hidden=false

# Hidden only means actual continuous support with no ordinary visible
# surface at the same elevation, NOT an arbitrary hidden UI marker.
func hidden_only(body:Body,point:Vector2)->bool:
	var found:=false
	for surface:Dictionary in body.surfaces:
		if not is_equal_approx(Motion.surface_height(surface,point),body.motion.elevation) or not Motion.surface_contains(surface,point):continue
		if not surface.get("hidden_bridge",false):return false
		found=true
	return found

func observe(body:Body,autonomous:bool)->void:
	if not is_instance_valid(body):reset_trace();return
	if body!=_tracked:
		reset_trace()
		_tracked=body
	var hidden:=body.motion.grounded and hidden_only(body,body.position)
	# Count the actual first foot crossing, not seeing the underside or
	# jumping onto a floating island. A genuine autonomous walk also counts.
	if hidden and not body.hidden_bridge_confident and body.record.category=="player" and (phase=="STEP" or (autonomous and _prior_grounded and not _prior_hidden)):
		body.hidden_bridge_confident=true
		cancel()
	_prior_hidden=hidden
	_prior_grounded=body.motion.grounded

func filter(body:Body,requested:Vector2,dt:float)->Vector2:
	if not is_instance_valid(body) or body.record.category!="player" or body.hidden_bridge_confident \
		or not body.accepts_player_input() or not body.motion.grounded or body.stowed or body.is_attached() or hidden_only(body,body.position):
		cancel()
		return requested
	if requested.length_squared()<.004 or not requested.is_finite():
		cancel()
		return requested
	var heading:=Vector2(requested.x,requested.y*.72).normalized()
	var ahead:=false
	# Stop close to the ordinary deck edge, not at every possible nearby
	# pixel. The proposed route must already be continuously supported.
	for distance:float in [4.0,8.0,12.0,16.0]:
		var point:=body.position+heading*distance
		if hidden_only(body,point) and body.motion._support_exit(body.position,point,body.surfaces)>=1.0:
			ahead=true
			break
	if not ahead:
		cancel()
		return requested
	if not busy() or _heading.dot(heading)<.7:
		cancel()
		_heading=heading
		_set_phase("WAIT")
	elapsed+=maxf(0.0,dt)
	if elapsed<LOOK_AT:return Vector2.ZERO
	if elapsed<STEP_AT:
		_set_phase("LOOK")
		return Vector2.ZERO
	_set_phase("STEP")
	return requested*STEP_SPEED
