extends RefCounted
## A separate rule layer. The player's physical parameters and modules are
## not rewritten; only the currently observed Luna receives mode flight.
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const ADVENTURE:="ADVENTURE"
const CREATIVE:="CREATIVE"
const SPECTATOR:="SPECTATOR"
const HARDCORE:="HARDCORE"
const MODES:=[ADVENTURE,CREATIVE,SPECTATOR,HARDCORE]
const CREATIVE_HEIGHT:=220.0
const HOVER_HEIGHT:=16.0
const TOOLS:=["catalog","laptop"]
var world:Node
var mode:=ADVENTURE
var _subject:Body
var _pressed:=false
var _owns_thrust:=false
var _dimmed:=false
var _previous_alpha:=1.0

func setup(view:Node)->void:
	world=view

func _luna()->Body:
	var body:Body=world.actor
	return body if is_instance_valid(body) and body.record!=null and body.record.category=="player" and body.get_parameter("alive") and body.get_parameter("control_source")=="PLAYER" and not body.get_parameter("ai_enabled") else null

func _clear_thrust()->void:
	if is_instance_valid(_subject) and _owns_thrust:_subject.thrust_requested=false
	_owns_thrust=false

func cancel_input()->void:
	_pressed=false
	_clear_thrust()

func _release_subject()->void:
	cancel_input()
	if is_instance_valid(_subject):
		_subject.remove_meta(&"meadow_mode_flight")
	_subject=null

func reconcile()->void:
	var next:=_luna() if mode in [CREATIVE,SPECTATOR] else null
	if next!=_subject:
		_release_subject()
		_subject=next
	if is_instance_valid(_subject):_subject.set_meta(&"meadow_mode_flight",true)
	# The existing sprite and shadow remain; no ghost collision/perception.
	var dim:=mode==SPECTATOR and is_instance_valid(_subject)
	if dim and not _dimmed:
		_previous_alpha=world.moon.modulate.a
		world.moon.set_mode_opacity(_previous_alpha*.48)
		_dimmed=true
	elif not dim and _dimmed:
		world.moon.set_mode_opacity(_previous_alpha)
		_dimmed=false

func present()->void:
	reconcile()
	if (_pressed or _owns_thrust) and not _eligible():cancel_input()

func set_mode(value:String)->bool:
	if value=="SURVIVAL":value=ADVENTURE
	if value not in MODES or not is_instance_valid(_luna()) or not world._profile_quiet():return false
	if not _luna().accepts_player_input() or _luna().stowed:return false
	if value==CREATIVE:
		# F6's physical tool bank holds one instance per ID. Validate the
		# available real implementations first, then retrieve existing ones.
		if not is_instance_valid(world.notebook) or not world.tool_showcase_enabled:return false
		for id in TOOLS:
			if id not in world.hud.available_tools:return false
		for id in TOOLS:
			if world._showcase_ground.has(id):
				var item:Dictionary=world._showcase_ground[id]
				world._showcase_ground.erase(id)
				item.node.queue_free()
	mode=value
	cancel_input()
	reconcile()
	return true

func restore(value:Variant)->bool:
	if not value is String or value not in MODES:return false
	mode=value
	# Loading preserves the actual ground/carried tools from the snapshot;
	# it is not another CREATIVE grant.
	cancel_input()
	reconcile()
	return true

func _eligible()->bool:
	return is_instance_valid(_subject) and _subject==world.actor and _subject._can_act() \
		and not _subject.stowed and not _subject.is_attached() and not _subject.has_passenger() \
		and world._can_use_scene_controls(true) and not world.hud.catalog_open \
		and (not is_instance_valid(world.notebook) or not world.notebook.has_focus_mode()) \
		and (not is_instance_valid(world.remote) or not world.remote.has_focus_mode()) \
		and (not is_instance_valid(world.flute) or not world.flute.playing) \
		and not world.utility_artifacts.portals.has_pending_routes()

func flight_key(event:InputEventKey)->bool:
	if world._event_key(event)!=KEY_SPACE:return false
	if not event.pressed:
		var was_pressed:=_pressed
		cancel_input()
		return was_pressed
	if event.echo:return _pressed
	reconcile()
	if mode not in [CREATIVE,SPECTATOR] or not _eligible():return false
	_pressed=true
	return true

func tick(movement:Vector2)->void:
	reconcile()
	if mode not in [CREATIVE,SPECTATOR] or not _eligible():
		cancel_input()
		return
	# Spectator glides slightly off the ground while moving or holding
	# Space; at rest it lands, so real devices remain reachable.
	var wants:=_pressed or (mode==SPECTATOR and not movement.is_zero_approx())
	if not wants or _subject._current_water()!=null:
		_clear_thrust()
		return
	var above:float=_subject.motion.elevation-_subject.motion._safe_elevation
	var gravity:=maxf(1.0,_subject.GRAVITY*_subject.gravity_scale*_subject.world_gravity_multiplier)
	var predicted:float=above+pow(maxf(_subject.motion.vertical_speed,0.0),2.0)/(2.0*gravity)
	_subject.thrust_requested=predicted<(CREATIVE_HEIGHT if mode==CREATIVE else HOVER_HEIGHT)
	_owns_thrust=true
