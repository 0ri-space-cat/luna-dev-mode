extends RefCounted
## Physical long-E interaction at a rare authored edit seam. The gesture
## opens the existing Black Void at that seam's fragment, never a new
## address, unlock flag, or use of the noisy corruption rift.

const HOLD_SECONDS:=2.8
const REACH:=48.0
const STAND_TOLERANCE:=10.0
var world:Node
var definitions:Dictionary={}
var held:=""
var elapsed:=0.0
var origin:=Vector2.INF
signal pull_started(identity:String)
signal pull_cancelled(identity:String)
signal entered(identity:String)

func setup(owner:Node)->void:
	world=owner
	definitions=world.spatial.montage_seams

func busy()->bool:return not held.is_empty()
func progress()->float:return clampf(elapsed/HOLD_SECONDS,0.,1.) if busy() else 0.

func _at_seam(row:Dictionary)->bool:
	var body:Node=world.actor
	if not is_instance_valid(body) or body.stowed or not body.get_parameter("alive") or not body.accepts_player_input() or body.is_attached() or body.has_passenger() or not body.motion.grounded:return false
	if body.location_id!=row.location or not is_equal_approx(body.motion.elevation,float(row.height)):return false
	var offset:Vector2=body.position-row.point
	return offset.length()<=REACH and offset.dot(row.normal)<=STAND_TOLERANCE and body._clear_step(row.point,body.motion.elevation)

func candidate(screen:Vector2)->Dictionary:
	if definitions.is_empty() or busy() or not world._can_use_scene_controls() or world.hud.bag_open:return {}
	for row:Dictionary in definitions.values():
		if not _at_seam(row):continue
		# No artifact is required. With another equipped tool, deliberate
		# aim at the seam distinguishes the hands from applying that tool.
		var tool:String=world.hud.active_tool()
		if world._aim_near(screen,row.point,row.height):return row
		if (tool=="wand" or not world.tool_is_carried(tool)) and world.hud.hit(screen).is_empty() and world.world_hit(screen).is_empty() and not is_instance_valid(world._body_at_screen(screen)):return row
	return {}

func begin(screen:Vector2)->bool:
	var row:=candidate(screen)
	if row.is_empty() or not world._profile_quiet():return false
	world.click_walk.cancel()
	world.fire.cancel_windup()
	world._clear_self_hold()
	held=row.id
	elapsed=0.
	origin=world.actor.position
	pull_started.emit(held)
	return true

func cancel()->void:
	if not busy():return
	var id:=held
	held=""
	elapsed=0.
	origin=Vector2.INF
	pull_cancelled.emit(id)

func tick(dt:float)->void:
	if not busy():return
	var row:Dictionary=definitions.get(held,{})
	var manual:Vector2=world._route_input if world._driven else world._keyboard_movement()
	if row.is_empty() or not world._can_use_scene_controls() or not _at_seam(row) or not manual.is_zero_approx() or world.actor.position.distance_to(origin)>STAND_TOLERANCE or world.click_walk.active or not world._drag_id.is_empty() or world.hud.bag_open:
		cancel()
		return
	elapsed+=maxf(0.,dt)
	if elapsed<HOLD_SECONDS:return
	var id:=held
	held=""
	elapsed=0.
	origin=Vector2.INF
	world._release_eye_hold(true)
	world._cancel_pointer_gesture()
	if world.black_void.enter(id):entered.emit(id)
	else:pull_cancelled.emit(id)
