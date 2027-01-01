extends RefCounted
## A rare continuous-observation trial, not a global property of darkness.
## Authoring owns the physical regions, thresholds, return and finish. The
## only persistent fact is whether the specific blind passage was completed.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://alpha2d/scripts/meadows/meadow_travel.gd")
const MAX_TRIALS:=8
var world:Node
var definitions:Dictionary={}
var completed_ids:Dictionary={}
var _interior:Dictionary={}
var _doors:Dictionary={}
var pending:Dictionary={}
signal returned(identity:String,passed:bool)
signal threshold_refused(identity:String,door:String)

func setup(owner:Node)->void:
	world=owner
	definitions=world.spatial.blind_trials
	for id:String in definitions:
		var trial:Dictionary=definitions[id]
		_interior[trial.interior]=id
		_doors[trial.entrance_door]={"id":id,"entry":true}
		_doors[trial.exit_door]={"id":id,"entry":false}


func completed(id:String)->bool:return completed_ids.has(id)
func busy()->bool:return not pending.is_empty()


# Real actor location, not the camera, minimap or an authoring toggle.
func current(body:Body=null)->String:
	if definitions.is_empty():return ""
	if body==null:body=world.actor
	if not is_instance_valid(body) or body.stowed or body.record.category!="player" or not body.get_parameter("alive"):return ""
	var id:String=_interior.get(body.get_world_location_id(),"")
	if id.is_empty() or completed(id):return ""
	if world._entity_location(body.position)!=definitions[id].interior and not world.spatial.is_abyss_at(definitions[id].interior,body.position) and not world.player_life.abyss_falling():return ""
	return id


func dark()->bool:return busy() or not current().is_empty()


func barrier_open(id:String,entry:bool,location:String)->bool:
	if not definitions.has(id):return false
	if completed(id):return true
	if not entry or busy() or not is_instance_valid(world.actor) or not world.player_is_present():return false
	var body:Body=world.actor
	return not body.stowed and body.get_parameter("alive") and body.get_world_location_id()==location and not world.observer.luna_eyes_open


func owns_door(door:String)->bool:return _doors.has(door)

func gate_allowed(door:String,notify:=true)->bool:
	if not _doors.has(door):return true
	var spec:Dictionary=_doors[door]
	var trial:Dictionary=definitions[spec.id]
	var barrier:String=trial.entry_barrier if spec.entry else trial.exit_barrier
	var permitted:bool=not busy() and (completed(spec.id) or (spec.entry and not world.observer.luna_eyes_open and world.player_is_present()))
	# An opening fade is still a wall until its actual collision clears.
	permitted=permitted and not world.observation_gates.is_solid(barrier)
	if not permitted and notify:threshold_refused.emit(spec.id,door)
	return permitted


func at_finish(body:Body,id:String)->bool:
	if not definitions.has(id) or not is_instance_valid(body) or current(body)!=id:return false
	var row:Dictionary=definitions[id]
	# The player must reach the actual floor in the authored approach zone.
	# A shadow projected from a high floor or a carried/mounted seat is not
	# contact with the door.
	return body.motion.grounded and not body.is_attached() and is_equal_approx(body.motion.elevation,float(row.finish_height)) and row.finish.has_point(body.position)


# The input edge is latched immediately, including a V release/repress in
# one physics frame. Only a genuine closed->open edge in the finish zone
# solves it. Restoring a saved observation state is not an input edge.
func eyes_opened()->void:
	if busy():return
	var id:=current()
	if not id.is_empty():
		_request(world.actor,id,at_finish(world.actor,id))


# A portal, script or restored scene may put Luna in the trial. Arriving
# with open eyes is a failed attempt, never a shortcut to completion.
func observe()->void:
	if busy():return
	var id:=current()
	if not id.is_empty() and world.observer.luna_eyes_open:
		_request(world.actor,id,false)


func intercept_fatal(body:Body)->bool:
	if busy():return pending.get("body")==body.entity_id
	var id:=current(body)
	if id.is_empty():return false
	_request(body,id,false)
	return true


func _request(body:Body,id:String,passed:bool)->void:
	if busy() or not is_instance_valid(body):return
	pending={"id":id,"body":body.entity_id,"passed":passed,"physics":body.is_physics_processing()}
	# A blocked exterior landing must not make Luna continue falling, or
	# let another input overwrite this attempt. The rest of the world lives.
	body.set_physics_process(false)
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	world._eyes_held=false
	_close_player_panels()
	if not world.pause_world.mode.is_empty():world.pause_world.finish()
	world.click_walk.cancel()
	world.bridge_hesitation.cancel()
	world.fire.cancel_windup()
	world._clear_self_hold()
	world._cancel_pointer_gesture()
	world.swim_control.clear()
	world.utility_artifacts.cancel_pull()
	world.utility_artifacts.time_forward.stop()
	if is_instance_valid(world.reflected_cast):world.reflected_cast.cancel_hold()
	if is_instance_valid(world.flute):world.flute.cancel()


func _close_player_panels()->void:
	# Return is a local scene change; leave no editor or stale click on the
	# old floor. Existing contents, projectiles and other real bodies stay.
	if not world._target.is_empty() or world.hud.surveying or world._tab_clock>=0.:world.close_target()
	if world.hud.map_large:world.hud.toggle_world_map()
	world.hud.bag_open=false
	world.hud.wheel_open=false
	world.hud.catalog_open=false
	world.tool_window.hide()
	if is_instance_valid(world.remote) and world.remote.has_focus_mode():world.remote.cancel()
	if is_instance_valid(world.notebook) and world.notebook.has_focus_mode():world.notebook._close()
	if is_instance_valid(world.ancient_console) and world.ancient_console.visible:world.ancient_console.close()
	if is_instance_valid(world.utility_artifacts) and world.utility_artifacts.has_window():
		var escape:=InputEventKey.new()
		escape.pressed=true
		escape.physical_keycode=KEY_ESCAPE
		world.utility_artifacts.route(escape)
	if is_instance_valid(world.diary):world.diary.close()


func tick()->void:
	observe()
	if not busy():return
	var body:=world.entities.get_entity(pending.body) as Body
	if not is_instance_valid(body) or body!=world.actor:
		if is_instance_valid(body):body.set_physics_process(bool(pending.physics))
		pending.clear()
		return
	var spec:Dictionary=definitions[pending.id]
	var start:Vector2=spec.return_point
	var location:String=spec.outside
	var permitted:=func(point:Vector2)->bool:
		# Never relocate to the other side of the entrance as a fallback.
		var wall:Rect2=world.observation_gates.entries[spec.entry_barrier].wall.bounds
		var center:=wall.get_center()
		var axis:=Vector2.RIGHT if wall.size.x<wall.size.y else Vector2.DOWN
		return (point-center).dot(axis)*(start-center).dot(axis)>0.0 and world.utility_artifacts.antimemetic.safe_recovery_point(point,location)
	var anchor:Vector3=world.utility_artifacts.portals._find_return(body,Vector3(start.x,start.y,spec.return_height),location,permitted,2.)
	if not anchor.is_finite():return
	if body.is_attached():body._detach_from_carrier()
	if body.has_passenger():body.release_passenger_after_loss("DREAM_RETURN")
	if body.has_passenger():return
	if not Travel._place(world,body,Vector2(anchor.x,anchor.y),anchor.z,location,body.is_squeezed()):return
	var passed:bool=pending.passed
	var id:String=pending.id
	body.set_physics_process(bool(pending.physics))
	pending.clear()
	if passed:completed_ids[id]=true
	_close_player_panels()
	world.set_luna_eyes(true,false)
	world.player_life.clear_abyss()
	world._sync_observation_surfaces()
	returned.emit(id,passed)


func snapshot()->Array[String]:
	var result:Array[String]=[]
	for id:String in completed_ids:result.append(id)
	result.sort()
	return result


static func valid_envelope(raw:Variant)->bool:
	if not raw is Array or raw.size()>MAX_TRIALS:return false
	var seen:Dictionary={}
	for id:Variant in raw:
		if not id is String or not id.is_valid_identifier() or id.length()>96 or seen.has(id):return false
		seen[id]=true
	return true


func valid_snapshot(raw:Variant)->bool:
	if not valid_envelope(raw):return false
	for id:String in raw:
		if not definitions.has(id):return false
	return true


func restore(raw:Variant)->bool:
	if not valid_snapshot(raw):return false
	completed_ids.clear()
	for id:String in raw:completed_ids[id]=true
	pending.clear()
	return true
