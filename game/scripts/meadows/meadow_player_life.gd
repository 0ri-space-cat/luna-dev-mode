extends RefCounted
## F6 death policy for the currently observed Luna. This is separate from
## fauna respawn and from the nonlethal knock-down/impact law.
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Fall=preload("res://scripts/meadows/meadow_knockdown.gd")
const SETTLE:=.55
const MAX_WAIT:=4.0
var world:Node
var subject:Body
var elapsed:=0.0
var terminal:=false
signal died(identity:String)
signal recovered(identity:String)

func setup(owner:Node)->void:world=owner
func active()->bool:return is_instance_valid(subject)

# Called only by actual resolved damage, not editor changes or a UI slider.
func damage(body:Body,amount:int)->void:
	if amount<=0 or body!=world.actor or body.record.category!="player" or active() or not body.get_parameter("alive"):return
	var health:int=body.get_parameter("health")
	if body._size_scaled_damage(amount)<health:
		body.take_nonlethal_damage(amount)
		return
	fatal_contact(body)

# Authored hazards resolve a fatal contact independently of numerical damage
# and body scale. Same protection and life policy as lethal ordinary damage.
func fatal_contact(body:Body)->String:
	if not is_instance_valid(body) or body!=world.actor or world.entities.get_entity(body.entity_id)!=body or body.record.category!="player" or active() or body.stowed or not body.get_parameter("alive"):return "IGNORED"
	if world.module_runtime.ashes.try_rebirth(body):return "REBORN"
	if not body.record.set_parameter("health",0):return "IGNORED"
	body.record.parameters["alive"]=false
	body.thermal_state={}
	body.sleep_remaining=0.0
	body.paralysis_remaining=0.0
	body._stop_active_motion()
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	Fall.clear(body)
	world.apply_player_input(Vector2.ZERO)
	subject=body
	elapsed=0.
	terminal=false
	world.utility_artifacts.time_forward.stop()
	world.utility_artifacts.rewind_motion.discard_interval()
	world.game_mode.cancel_input()
	world.click_walk.cancel()
	world.fire.cancel_windup()
	world._clear_self_hold()
	world._cancel_pointer_gesture()
	died.emit(body.entity_id)
	return "DEATH"

func tick(dt:float)->void:
	if not active() or terminal:return
	elapsed+=maxf(0.,dt)
	if elapsed<SETTLE:return
	if world.game_mode.mode=="HARDCORE":
		_end_session()
		return
	# The death itself cannot be postponed by a pending transaction; only
	# recovery waits for the same physical and transactional safety checks.
	if subject==world.actor and world._profile_quiet(false,false,true):
		if subject.is_attached():subject._try_release()
		if subject.has_passenger():subject._rider._try_release()
		if not subject.is_attached() and not subject.has_passenger() and not subject.stowed and _recover():
			return
	if elapsed>=MAX_WAIT:_end_session()

func _recover()->bool:
	var location:=subject.get_world_location_id()
	var entry:Dictionary=world.spatial.resolve_entry(world.route,location,world.access.avatar_access_level)
	if not entry.get("ok",false):return false
	var start:Vector2=entry.position
	var safe:Callable=world.utility_artifacts.antimemetic.safe_recovery_point.bind(location)
	var anchor:Vector3=world.utility_artifacts.portals._find_return(subject,Vector3(start.x,start.y,entry.height),location,safe,8.0)
	if not anchor.is_finite():return false
	if not Travel._place(world,subject,Vector2(anchor.x,anchor.y),anchor.z,location):return false
	if not subject.record.set_parameter("health",subject.get_parameter("max_health")):return false
	subject.record.parameters["alive"]=true
	var id:=subject.entity_id
	subject=null
	elapsed=0.
	recovered.emit(id)
	return true

func _end_session()->void:
	terminal=true
	world._open_death_menu()
