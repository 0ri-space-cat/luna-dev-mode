extends RefCounted
## An authored door is a real height-aware wall with one gradual opening
## state. Its authored presentation can read openness(); collision never
## appears inside a body, and it never grants a quest flag or teleport.
signal solidity_changed(identity:String,solid:bool)
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Lake=preload("res://alpha2d/scripts/meadows/meadow_lake_geometry.gd")
const LooseTools=preload("res://alpha2d/scripts/meadows/meadow_loose_tools.gd")
const RULES=["EYES_CLOSED","EYES_OPEN","UNDERSIDE","PLAYER_ABSENT","DAILY_WINDOW","BLIND_ENTRY","BLIND_EXIT"]
const TIME:=.24
const LIMIT:=128
var world:Node
var entries:Dictionary={}

func setup(owner:Node)->void:
	world=owner

func register_spec(spec:Dictionary)->bool:
	var id:Variant=spec.get("id")
	var scope:Variant=spec.get("location")
	var bounds:Variant=spec.get("bounds")
	var height:Variant=spec.get("height")
	var rule:Variant=spec.get("open_when")
	if entries.size()>=LIMIT or not id is String or not id.is_valid_identifier() or id.length()>96 or entries.has(id) or world.observation_surfaces.definitions.has(id):return false
	if not scope is String or scope.is_empty() or not rule is String or rule not in RULES:return false
	if not bounds is Rect2 or not bounds.position.is_finite() or not bounds.end.is_finite() or bounds.size.x<=0.0 or bounds.size.y<=0.0:return false
	if not (height is int or height is float) or not is_finite(float(height)) or height<=0.0 or height>1000.0:return false
	for p:Vector2 in [bounds.position,bounds.end-Vector2(.001,.001),Vector2(bounds.end.x-.001,bounds.position.y),Vector2(bounds.position.x,bounds.end.y-.001)]:
		if world._entity_location(p)!=scope:return false
	# A permanent session arrival/emergency anchor must never turn into a
	# conditional obstruction. Designers can put their door beside it.
	for anchor:Vector2 in [world._entrance,Lake.ENTRY,Lake.MEADOW_RETURN]:
		if world._entity_location(anchor)==scope and anchor.distance_to(anchor.clamp(bounds.position,bounds.end))<Body.FOOT_RADIUS+.5:return false
	for wall:Dictionary in world._walls:
		if bounds.intersects(wall.bounds):return false
	for row:Dictionary in entries.values():
		if bounds.intersects(row.wall.bounds):return false
	if rule=="DAILY_WINDOW":
		var event:Variant=spec.get("event")
		if not event is String or world.spatial.phenomena.get(event,{}).get("location")!=scope:return false
	if rule in ["BLIND_ENTRY","BLIND_EXIT"]:
		var trial:Dictionary=world.blind_passages.definitions.get(spec.get("trial",""),{})
		if trial.is_empty() or (rule=="BLIND_ENTRY" and (trial.entry_barrier!=id or trial.outside!=scope)) or (rule=="BLIND_EXIT" and (trial.exit_barrier!=id or trial.interior!=scope)):return false
	var layer:=_height_layer(float(height))
	if layer==0:return false
	var wall:Dictionary={"bounds":bounds,"height":float(height),"layer":layer,"observation_gate":id}
	# The native wall constructor contributes exactly one top-support record.
	var collider:StaticBody2D=world._build_wall(wall)
	var top:Dictionary=world._surfaces.back()
	var footprint:Rect2=top.bounds
	top.outline=PackedVector2Array([footprint.position,Vector2(footprint.end.x,footprint.position.y),footprint.end,Vector2(footprint.position.x,footprint.end.y)])
	world._surfaces.pop_back()
	collider.collision_layer=0
	var row:Dictionary={"location":scope,"rule":rule,"wall":wall,"top":top,"collider":collider,"solid":false,"openness":1.0}
	if rule=="DAILY_WINDOW":row.event=spec.event
	if rule in ["BLIND_ENTRY","BLIND_EXIT"]:row.trial=spec.trial
	entries[id]=row
	if not _wants_open(row) and not _blocked(row):
		row.openness=0.0
		_set_solid(id,true,false)
	return true

func _height_layer(height:float)->int:
	# A layer may be shared ONLY by equal heights, otherwise a high wall
	# accidentally makes a lower door impossible to fly over. F6 reserves
	# 10..19 for authored gate height groups, excluding existing geometry.
	for row:Dictionary in entries.values():
		if is_equal_approx(float(row.wall.height),height):return row.wall.layer
	var used:=0
	for wall:Dictionary in world._walls:used|=int(wall.layer)
	for row:Dictionary in entries.values():used|=int(row.wall.layer)
	for i in range(10,20):
		var band:=1<<i
		if (used&band)==0:return band
	return 0

func _wants_open(row:Dictionary)->bool:
	# The external player's departure is a global event, including authored
	# puzzles in other loaded regions. Local Luna gaze and the external camera
	# retain their own rules; neither absence from a screen nor a menu counts.
	if row.rule=="PLAYER_ABSENT":return not world.player_is_present()
	if row.rule=="DAILY_WINDOW":return world.natural_event_active(row.event)
	if row.rule in ["BLIND_ENTRY","BLIND_EXIT"]:return world.blind_passages.barrier_open(row.trial,row.rule=="BLIND_ENTRY",row.location)
	var actor:Body=world.actor
	if not is_instance_valid(actor) or actor.stowed or not actor.get_parameter("alive") or actor.get_world_location_id()!=row.location:return false
	# Canon: the DOOR requires actually closed eyes. Turning away, losing
	# line of sight, closing a notebook or moving the camera cannot open it.
	if row.rule=="EYES_CLOSED":return not world.observer.luna_eyes_open
	if row.rule=="EYES_OPEN":return world.observer.luna_eyes_open
	if row.rule=="UNDERSIDE":
		return world.observation_surfaces._required({"location":row.location,"rule":"UNDERSIDE","surface":row.wall})
	return false

func _overlap(wall:Dictionary,point:Vector2,height:float,radius:float)->bool:
	if height>=float(wall.height):return false
	var rect:Rect2=wall.bounds
	return point.distance_to(point.clamp(rect.position,rect.end))<radius+.5

# The installed Luna Door is deliberately not a gravity-sensitive
# loose artifact, but its actual anchored threshold must stay usable.
# Reserve its authored horizontal span, not the sprite's full rectangle.
func _installed_door_conflict(row:Dictionary)->bool:
	var door:Dictionary=world._showcase_ground.get(world.LunaDoor.ID,{})
	if door.is_empty() or world._entity_location(door.point)!=row.location or float(door.height)>=float(row.wall.height):return false
	var half:float=world.LunaDoor.HALF_THRESHOLD
	var extent:=Vector2(half+7.,7.)
	var footprint:=Rect2(Vector2(door.point)-extent,extent*2.)
	return footprint.intersects(row.wall.bounds.grow(.5))

func installed_door_clear()->bool:
	for row:Dictionary in entries.values():
		if row.solid and _installed_door_conflict(row):return false
	return true

func _blocked(row:Dictionary,physical_tools:Variant=null)->bool:
	for id:String in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if not is_instance_valid(body) or body.stowed:continue
		if body.get_world_location_id()==row.location and _overlap(row.wall,body.position,body.motion.elevation,body.foot_radius()):return true
		# Never invalidate an airborne body's last real recovery point.
		# On landing it will advance its own safe anchor normally.
		if _overlap(row.wall,body.motion._safe_position,body.motion._safe_elevation,body.foot_radius()):return true
	# Physical floor artifacts and both real wands share the closure law.
	# An airborne tool can be above the door while its reserved dry
	# recovery anchor is still in the throat. Carried tools are absent
	# from this mobile-artifact identity set; the installed door is
	# checked separately with its existing static threshold.
	var artifacts:Dictionary=world.loose_tools.physical(world) if physical_tools==null else physical_tools
	for artifact:Dictionary in artifacts.values():
		var motion=artifact.motion
		if world._entity_location(artifact.point)==row.location and _overlap(row.wall,artifact.point,artifact.height,LooseTools.FOOT):return true
		if _overlap(row.wall,motion._safe_position,motion._safe_elevation,LooseTools.FOOT):return true
	return _installed_door_conflict(row)

func openness(id:String)->float:return float(entries.get(id,{}).get("openness",0.0))
func is_solid(id:String)->bool:return bool(entries.get(id,{}).get("solid",false))

func tick(sim_dt:float)->void:
	if sim_dt<=0.0:return
	# All gates share the same actual artifact positions for this
	# geometry tick; do not rebuild their identity set for every gate.
	var artifacts:Variant=null
	for id:String in entries:
		var row:Dictionary=entries[id]
		var open:=_wants_open(row)
		# The closing fade can reverse if a large creature enters it;
		# the wall is enabled only after everybody and their recovery
		# points have actually cleared the vertical footprint.
		if not row.solid and not open:
			if artifacts==null:artifacts=world.loose_tools.physical(world)
			if _blocked(row,artifacts):open=true
		row.openness=move_toward(float(row.openness),1.0 if open else 0.0,sim_dt/TIME)
		if row.solid and row.openness>=1.0:
			_set_solid(id,false,true)
		elif not row.solid and row.openness<=0.0:
			if artifacts==null:artifacts=world.loose_tools.physical(world)
			if _blocked(row,artifacts):row.openness=1.0
			else:_set_solid(id,true,true)

func _set_solid(id:String,solid:bool,notify:bool)->void:
	var row:Dictionary=entries[id]
	if row.solid==solid:return
	row.solid=solid
	if solid:
		world._walls.append(row.wall)
		world.invalidate_native_mask_rules()
		world._surfaces.append(row.top)
		row.collider.collision_layer=row.wall.layer
	else:
		world._walls.erase(row.wall)
		world.invalidate_native_mask_rules()
		world._surfaces.erase(row.top)
		row.collider.collision_layer=0
		if notify:
			var removed:Array[Dictionary]=[row.top]
			world.observation_surfaces._release_unsupported(removed)
	if notify:
		# Current history/routes cannot cross a state change by replaying an
		# invalid old trajectory. The next ordinary step uses new geometry.
		var affects_local:bool=row.rule!="DAILY_WINDOW" or (is_instance_valid(world.actor) and world.actor.get_world_location_id()==row.location)
		if affects_local and is_instance_valid(world.utility_artifacts):world.utility_artifacts.rewind_motion.discard_interval()
		if affects_local and is_instance_valid(world.click_walk):world.click_walk.cancel()
		solidity_changed.emit(id,solid)

func snapshot()->Dictionary:
	var result:Dictionary={}
	for id:String in entries:
		var row:Dictionary=entries[id]
		if row.rule=="DAILY_WINDOW" or not row.solid or row.openness>0.0:result[id]={"solid":row.solid,"openness":row.openness}
	return result

func stage(value:Variant,calendar_minute:float=-1.0)->bool:
	if not value is Dictionary or value.size()>LIMIT:return false
	for id in value:
		if not id is String or not entries.has(id):return false
		var row:Variant=value[id]
		if not row is Dictionary or row.size()!=2 or not row.get("solid") is bool:return false
		var phase:Variant=row.get("openness")
		if not (phase is int or phase is float) or not is_finite(float(phase)) or phase<0.0 or phase>1.0:return false
		if (row.solid and phase>=1.0) or (not row.solid and phase<=0.0):return false
	for id:String in entries:
		var current:Dictionary=entries[id]
		var default_state:={"solid":true,"openness":0.0}
		# Current saves always include even a completely closed natural
		# barrier. A missing row is a pre-calendar save/new authored gate.
		if current.rule=="DAILY_WINDOW" and not value.has(id):
			var minute:=calendar_minute if calendar_minute>=0.0 else float(world.world_clock.precise_minute_of_day())
			if world.spatial.phenomenon_active(current.event,minute):default_state={"solid":false,"openness":1.0}
		var next:Dictionary=value.get(id,default_state)
		entries[id].openness=float(next.openness)
		_set_solid(id,next.solid,false)
	return true

func parked_checkpoint(body:Body)->Vector3:
	# A captured pet has no physical footprint. Do not hold a world door
	# forever on its account. If its archived coordinates now intersect a
	# closed door, serialize the same stored body at a legal parking point;
	# the real capsule release always searches the current hero's vicinity.
	if not body.stowed:return Vector3.INF
	var anchor:Array=body.motion.snapshot().anchor
	var current:=Vector3(body.position.x,body.position.y,body.motion.elevation)
	var previous:=Vector3(anchor[0],anchor[1],anchor[2])
	var conflicts:=false
	for row:Dictionary in entries.values():
		if not row.solid:continue
		if _overlap(row.wall,Vector2(current.x,current.y),current.z,body.foot_radius()) or _overlap(row.wall,Vector2(previous.x,previous.y),previous.z,body.foot_radius()):
			conflicts=true
			break
	if not conflicts:return Vector3.INF
	var candidates:Array[Vector3]=[previous,body.emergency_anchor,Vector3(world._entrance.x,world._entrance.y,0)]
	for radius:float in [30.0,60.0,120.0,240.0]:
		for i in 8:
			var probe:=Vector2(previous.x,previous.y)+Vector2.from_angle(i*TAU/8.0)*radius
			candidates.append(Vector3(probe.x,probe.y,previous.z))
	for candidate:Vector3 in candidates:
		var point:=Vector2(candidate.x,candidate.y)
		if candidate.is_finite() and body.motion._has_support(point,candidate.z,body.surfaces,true) and body._is_dry(point,candidate.z) and body.fits_walls_at(point,candidate.z,body.foot_radius()):
			return candidate
	return Vector3.INF
