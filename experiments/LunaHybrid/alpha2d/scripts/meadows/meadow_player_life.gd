extends RefCounted
## F6 death policy for the currently observed Luna. This is separate from
## fauna respawn and from the nonlethal knock-down/impact law.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://alpha2d/scripts/meadows/meadow_travel.gd")
const Fall=preload("res://alpha2d/scripts/meadows/meadow_knockdown.gd")
const SETTLE:=.55
const MAX_WAIT:=4.0
var world:Node
var subject:Body
var elapsed:=0.0
var terminal:=false
var _abyss_id:=""
var _abyss_paused:=false
signal died(identity:String)
signal recovered(identity:String)

func setup(owner:Node)->void:world=owner
func active()->bool:return is_instance_valid(subject)
func abyss_falling()->bool:return not _abyss_id.is_empty() and not active()

func clear_abyss()->void:
	_abyss_id=""

# The physical root owns the group's elevation and support, not the
# passenger's permanently airborne seat projection.
func _physical_root(body:Body)->Body:
	if not is_instance_valid(body):return null
	if not body.is_attached():return body
	var root:Body=body._carrier
	if not is_instance_valid(root) or not root.has_passenger() or root._rider!=body or root.is_attached() or root.location_id!=body.location_id:return null
	if world.entities.get_entity(root.entity_id)!=root:return null
	return root

# Record only genuine unsupported travel into explicitly authored void.
# Passing above a live bridge, or landing on a lower floor, is not fatal.
func observe_abyss(body:Body)->void:
	if not is_instance_valid(body) or body.record.category!="player" or body.stowed or not body.get_parameter("alive"):
		clear_abyss()
		return
	var root:=_physical_root(body)
	if root==null or root.motion.grounded:
		clear_abyss()
		return
	if not world.spatial.is_abyss_at(root.location_id,root.position):return
	for surface:Dictionary in root.surfaces:
		if Body.ElevationMotion.surface_height(surface,root.position)<=root.motion.elevation+.01 and Body.ElevationMotion.surface_contains(surface,root.position):return
	_abyss_id=body.entity_id

func terminal_fall(body:Body)->bool:
	var player:Body=world.actor
	if not is_instance_valid(player) or player.record.category!="player" or _physical_root(player)!=body:return false
	if active():return subject==body
	if _abyss_id!=player.entity_id and not world.spatial.is_abyss_at(body.location_id,body.position):return false
	# The root reached the real terminal threshold before its regular seat
	# update. Resolve the player's death at the actual current seat pose.
	if body!=player:body._update_rider_position()
	var result:=fatal_contact(player,"ABYSS")
	clear_abyss()
	# Only the dead observed player pauses below the cliff. An ordinary
	# carrier still follows its own recovery policy. FROM_ASHES keeps a
	# living pair together and that same recovery is the rescue.
	return result in ["DEATH","DREAM_RETURN"] and body==player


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
func fatal_contact(body:Body,cause:="HIT")->String:
	if not is_instance_valid(body) or body!=world.actor or world.entities.get_entity(body.entity_id)!=body or body.record.category!="player" or active() or body.stowed or not body.get_parameter("alive"):return "IGNORED"
	if world.module_runtime.ashes.try_rebirth(body):return "REBORN"
	if world.blind_passages.intercept_fatal(body):return "DREAM_RETURN"
	if not world.passenger_routes.abort_before_death(body):return "IGNORED"
	if not body.record.set_parameter("health",0):return "IGNORED"
	body.record.parameters["alive"]=false
	# A terminal physical group fall must not drag its dead player back
	# to the carrier's reserve. A successful Phoenix interception above
	# does not alter the living attachment.
	if cause=="ABYSS" and body.is_attached():body._detach_from_carrier()
	# A dead Luna cannot hold another real body hostage until a dry
	# dismount becomes available. The same loss policy releases it here.
	if body.has_passenger():body.release_passenger_after_loss("DEATH")
	body.thermal_state={}
	body.sleep_remaining=0.0
	body.voluntary_rest=false
	body.paralysis_remaining=0.0
	body._stop_active_motion()
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	Fall.clear(body)
	world.apply_player_input(Vector2.ZERO)
	subject=body
	_abyss_paused=cause=="ABYSS" and body.is_physics_processing()
	if _abyss_paused:body.set_physics_process(false)
	world.bridge_hesitation.cancel()
	elapsed=0.
	terminal=false
	world.utility_artifacts.time_forward.stop()
	world.utility_artifacts.rewind_motion.discard_interval()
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
	# The death itself cannot be postponed by a pending transaction; only
	# recovery waits for the same physical and transactional safety checks.
	if subject==world.actor and world._profile_quiet(false,false,true):
		if subject.is_attached():subject._try_release()
		if subject.has_passenger():subject._rider._try_release()
		if (not subject.is_attached() or subject.is_riding()) and not subject.has_passenger() and not subject.stowed and _recover():
			return
	if elapsed>=MAX_WAIT:_end_session()

func _recover()->bool:
	var origin:=subject.get_world_location_id()
	var destination:Dictionary=world.spatial.biome_start(origin)
	if destination.is_empty():return false
	var location:String=destination.address
	var entry:Dictionary=world.spatial.resolve_entry(world.route,location,world.access.avatar_access_level,destination.entry)
	if not entry.get("ok",false):return false
	var start:Vector2=entry.position
	var safe:Callable=world.utility_artifacts.antimemetic.safe_recovery_point.bind(location)
	var anchor:Vector3=world.utility_artifacts.portals._find_return(subject,Vector3(start.x,start.y,entry.height),location,safe,8.0)
	if not anchor.is_finite():return false
	# Death is a real biome recovery, not an ordinary dismount. A rider
	# submerged or airborne cannot be held hostage by a dry-exit check.
	if subject.is_riding():subject._detach_from_carrier()
	if not Travel._place(world,subject,Vector2(anchor.x,anchor.y),anchor.z,location):return false
	if not subject.record.set_parameter("health",subject.get_parameter("max_health")):return false
	subject.record.parameters["alive"]=true
	if _abyss_paused:subject.set_physics_process(true)
	_abyss_paused=false
	clear_abyss()
	var id:=subject.entity_id
	subject=null
	elapsed=0.
	recovered.emit(id)
	return true

func _end_session()->void:
	terminal=true
	world._open_death_menu()
