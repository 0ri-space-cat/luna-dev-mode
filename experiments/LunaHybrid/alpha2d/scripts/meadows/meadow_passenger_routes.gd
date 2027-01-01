extends RefCounted
## A loading journey is a temporary player-only transaction. The native
## body crosses authored regions, while all other bodies and time continue.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://alpha2d/scripts/meadows/meadow_travel.gd")
const OUTWARD_SECONDS:=.44
const CRACK_SECONDS:=.63
const BOARD_RADIUS:=48.0
const FALL_HEIGHT:=180.0
const FALL_LIMIT:=5.0
const FrameArt=preload("res://alpha2d/scripts/meadows/meadow_passenger_frame.gd")

signal boarded(identity:String)
signal frame_broken(identity:String)
signal arrived(identity:String,escaped:bool)

var world:Node
var definitions:Dictionary={}
var route:Dictionary={}
var phase:=""
var elapsed:=0.0
var outward:=0.0
var clock:=0.0
var current_body:=""
var source_point:=Vector3.INF
var frame_art:Node2D
var hud_hidden:=false
var previous_hud_visible:=true

func setup(owner:Node)->void:
	world=owner
	definitions=world.spatial.passenger_routes
	if not definitions.is_empty():
		frame_art=FrameArt.new()
		frame_art.z_index=35
		frame_art.hide()
		world.add_child(frame_art)

func active()->bool:return not phase.is_empty()

func is_internal(address:String)->bool:
	for row:Dictionary in definitions.values():
		if address in [row.buffer,row.fall]:return true
	return false

func station()->Dictionary:
	if active() or definitions.is_empty() or not is_instance_valid(world.actor):return {}
	var body:Body=world.actor
	if not body.motion.grounded or body.stowed or body.is_attached() or body.has_passenger():return {}
	for spec:Dictionary in definitions.values():
		if body.location_id==spec.station and is_equal_approx(body.motion.elevation,float(spec.station_height)) and body.position.distance_to(spec.station_point)<=BOARD_RADIUS and body._clear_step(spec.station_point,body.motion.elevation):return spec
	return {}

func _arrive(body:Body,address:String,point:Vector2,height:float)->bool:
	var safe:Vector3=world.utility_artifacts.portals._find_return(body,Vector3(point.x,point.y,height),address,Callable(),2.0)
	return safe.is_finite() and Travel._place(world,body,Vector2(safe.x,safe.y),safe.z,address,body.is_squeezed())

func board()->bool:
	var spec:=station()
	if spec.is_empty() or not world._can_use_scene_controls() or not world._profile_quiet() or not Travel.available(world,world.actor):return false
	var body:Body=world.actor
	if not world.utility_artifacts.portals._arrival_safe(body,spec.buffer_point,spec.buffer_height,1.0,2.0,spec.buffer,true):return false
	source_point=Vector3(body.position.x,body.position.y,body.motion.elevation)
	route=spec
	current_body=body.entity_id
	phase="RUN"
	elapsed=0.
	outward=0.
	clock=0.
	world.click_walk.cancel()
	world.fire.cancel_windup()
	world._clear_self_hold()
	world._cancel_pointer_gesture()
	world.swim_control.clear()
	world.utility_artifacts.cancel_pull()
	if is_instance_valid(world.flute):world.flute.cancel()
	for identity:String in world.entities.list_ids():
		var other:Body=world.entities.get_entity(identity)
		if other!=body and other.accepts_player_input():other.direction=Vector2.ZERO
	world._release_eye_hold(true)
	if not Travel._place(world,body,spec.buffer_point,spec.buffer_height,spec.buffer,true):
		_clear()
		return false
	previous_hud_visible=world.hud.visible
	hud_hidden=true
	world.hud.hide()
	boarded.emit(spec.id)
	return true

func _clear()->void:
	if is_instance_valid(frame_art):frame_art.hide()
	if hud_hidden and is_instance_valid(world.hud):world.hud.visible=previous_hud_visible
	hud_hidden=false
	route={}
	current_body=""
	phase=""
	clock=0.
	elapsed=0.
	outward=0.
	source_point=Vector3.INF

func present()->void:
	if not is_instance_valid(frame_art):return
	if phase in ["RUN","CRACK"]:frame_art.present(route.frame,clock/CRACK_SECONDS if phase=="CRACK" else 0.)
	else:frame_art.hide()

# An unrelated genuine fatal effect must return to ordinary geography
# before the regular death/recovery policy runs, never recover into an
# isolated loading buffer. If every safe arrival is occupied, retry the
# next fatal contact instead of destroying the only valid checkpoint.
func abort_before_death(body:Body)->bool:
	if not active():return true
	if body.entity_id!=current_body:return false
	if not _arrive(body,route.station,Vector2(source_point.x,source_point.y),source_point.z) and not _arrive(body,route.destination,route.destination_point,route.destination_height):return false
	_clear()
	return true

func _finish(body:Body,escaped:bool)->bool:
	var target:String=route.edge if escaped else route.destination
	var point:Vector2=route.edge_point if escaped else route.destination_point
	var height:float=route.edge_height if escaped else route.destination_height
	if not _arrive(body,target,point,height):return false
	var id:String=route.id
	_clear()
	arrived.emit(id,escaped)
	return true

# Raw input is sampled before overrides. A held horizontal direction,
# taps, and ordinary laps never count toward breaking the frame.
func tick(dt:float,manual:Vector2)->Vector2:
	if not active():return manual
	var body:Body=world.actor
	if not is_instance_valid(body) or body.entity_id!=current_body or body.stowed or not body.get_parameter("alive"):
		_clear()
		return Vector2.ZERO
	if body.location_id not in [route.buffer,route.fall]:
		_clear()
		return Vector2.ZERO
	dt=maxf(0.,dt)
	if phase=="CRACK":
		clock+=dt
		if clock>=CRACK_SECONDS and _arrive(body,route.fall,route.fall_point,route.fall_height):
			phase="FALL"
			clock=0.
			body.motion.grounded=false
			body.motion.elevation=float(route.fall_height)+FALL_HEIGHT
			body.motion.vertical_speed=-65.
			body._sync_projection()
		return Vector2.ZERO
	if phase=="FALL":
		clock+=dt
		if body.motion.grounded or clock>=FALL_LIMIT:
			_finish(body,true)
		return Vector2.ZERO
	if phase=="ARRIVE":
		_finish(body,false)
		return Vector2.ZERO
	var frame:Rect2=route.frame
	# Real runner cannot pass the horizontal decorative boundaries. The
	# vertical edge must be crossed by actual movement and held outward.
	body.position.x=clampf(body.position.x,frame.position.x+25.,frame.end.x-25.)
	var beyond:bool=(body.position.y<frame.position.y and manual.y<-.59) or (body.position.y>frame.end.y and manual.y>.59)
	if beyond:
		outward=minf(outward+dt,OUTWARD_SECONDS)
		if outward>=OUTWARD_SECONDS:
			phase="CRACK"
			clock=0.
			body.direction=Vector2.ZERO
			body.velocity=Vector2.ZERO
			frame_broken.emit(route.id)
			return Vector2.ZERO
	else:
		outward=0.
		body.position.y=clampf(body.position.y,frame.position.y+1.,frame.end.y-1.)
	elapsed=minf(elapsed+dt,float(route.duration))
	if elapsed>=float(route.duration):
		phase="ARRIVE"
		_finish(body,false)
		return Vector2.ZERO
	return Vector2(manual.x if absf(manual.x)>.05 else .52,manual.y).limit_length()
