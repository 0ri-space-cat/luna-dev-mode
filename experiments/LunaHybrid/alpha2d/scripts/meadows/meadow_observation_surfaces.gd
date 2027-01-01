extends RefCounted
## Authored physical top surfaces. A single law controls the very same
## world support used by Luna, wildlife, loose items and the underside.
## No extra collision body, teleport, quest flag or second copy of terrain.
signal changed(identity:String,solid:bool)
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Eyes=preload("res://alpha2d/scripts/runtime2d/observer_query_2d.gd")
const LooseTools=preload("res://alpha2d/scripts/meadows/meadow_loose_tools.gd")
const CarrierPresentation=preload("res://alpha2d/scripts/meadows/meadow_carrier_presentation.gd")
const RULES=["ALWAYS","EYES_OBSERVED","EYES_UNOBSERVED","CAMERA_OBSERVED","CAMERA_UNOBSERVED","UNDERSIDE","JUMP_FRAGILE","CARRIER","DAILY_WINDOW"]
const LIMIT:=128
const REFORM_DEFAULT:=4.0
const REFORM_MAX:=30.0
var world:Node
var definitions:Dictionary={}
var active:Dictionary={}
var fragile_remaining:Dictionary={}
var carrier_presentations:Dictionary={}

func setup(owner:Node)->void:
	world=owner

# Exact same polygon contract for the visible underside and physical support.
# Reject malformed, self-intersecting or degenerate authoring geometry.
static func valid_outline(bounds:Rect2,points:PackedVector2Array)->bool:
	if points.size()<3 or points.size()>64 or not bounds.has_area():return false
	var seen:Dictionary={}
	for i in points.size():
		var p:Vector2=points[i]
		if not p.is_finite() or not bounds.grow(.001).has_point(p) or seen.has(p):return false
		if p.distance_to(points[(i+1)%points.size()])<.01:return false
		seen[p]=true
	for i in points.size():
		for j in range(i+2,points.size()):
			if i==0 and j==points.size()-1:continue
			if Geometry2D.segment_intersects_segment(points[i],points[(i+1)%points.size()],points[j],points[(j+1)%points.size()])!=null:return false
	return Geometry2D.triangulate_polygon(points).size()==3*(points.size()-2)


func register_spec(spec:Dictionary)->bool:
	var id:Variant=spec.get("id")
	var scope:Variant=spec.get("location")
	var bounds:Variant=spec.get("bounds")
	var height:Variant=spec.get("height")
	var rule:Variant=spec.get("rule")
	if definitions.size()>=LIMIT or not id is String or not id.is_valid_identifier() or id.length()>96 or definitions.has(id):return false
	if not scope is String or scope.is_empty() or not rule is String or rule not in RULES:return false
	if not bounds is Rect2 or not bounds.position.is_finite() or not bounds.end.is_finite() or not bounds.has_area() or bounds.size.x<=0.0 or bounds.size.y<=0.0:return false
	if not (height is int or height is float) or not is_finite(float(height)) or height<0.0 or height>1000.0:return false
	for point:Vector2 in [bounds.position,bounds.position+Vector2(bounds.size.x-.001,0),bounds.end-Vector2(.001,.001),bounds.position+Vector2(0,bounds.size.y-.001)]:
		if world._entity_location(point)!=scope:return false
	var outline:Variant=spec.get("outline",PackedVector2Array([bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)]))
	if not outline is PackedVector2Array or not valid_outline(bounds,outline):return false
	outline=outline.duplicate()
	var surface:Dictionary={"bounds":bounds,"height":float(height),"safe":rule=="ALWAYS","outline":outline,"observation_surface":id}
	var hidden:Variant=spec.get("hidden_bridge",false)
	if not hidden is bool or (hidden and rule!="ALWAYS"):return false
	if hidden:surface.hidden_bridge=true
	var reform:Variant=spec.get("reform_seconds",REFORM_DEFAULT)
	if rule=="JUMP_FRAGILE":
		if not (reform is int or reform is float) or not is_finite(float(reform)) or float(reform)<.5 or float(reform)>REFORM_MAX:return false
	elif spec.has("reform_seconds"):return false
	var appearance:Dictionary={}
	if rule=="CARRIER":
		if hidden:return false
		for key:String in ["minimum","capacity","speed"]:
			var v:Variant=spec.get(key)
			if not (v is int or v is float) or not is_finite(float(v)):return false
		if spec.minimum<4.0 or spec.minimum>float(height)-6.0 or spec.capacity<.1 or spec.capacity>100.0 or spec.speed<1.0 or spec.speed>60.0:return false
		if spec.has("appearance"):
			appearance=CarrierPresentation.parse(spec.appearance,bounds,float(spec.minimum))
			if appearance.is_empty():return false
	elif spec.has("appearance"):return false
	if rule=="DAILY_WINDOW":
		var event:Variant=spec.get("event")
		if not event is String or world.spatial.phenomena.get(event,{}).get("location")!=scope:return false
	definitions[id]={"location":scope,"rule":rule,"surface":surface}
	if rule=="DAILY_WINDOW":definitions[id].event=spec.event
	if rule=="CARRIER":definitions[id].carrier={"high":float(height),"low":float(spec.minimum),"capacity":float(spec.capacity),"speed":float(spec.speed)}
	if rule=="JUMP_FRAGILE":definitions[id].reform_seconds=float(reform)
	if rule in ["ALWAYS","JUMP_FRAGILE","CARRIER"]:_set_solid(id,true,false)
	if not appearance.is_empty():
		var art:=CarrierPresentation.new()
		art.name="CarrierPresentation_"+id
		art.mount(definitions[id],appearance)
		world.layer.add_child(art)
		carrier_presentations[id]=art
	return true

func present_carriers(ecology:Node,enabled:bool,age:float)->void:
	for art in carrier_presentations.values():
		art.present(ecology,enabled,age)

func eyes_observe(scope:String,point:Vector2,height:float)->bool:
	var actor:Body=world.actor
	if not is_instance_valid(actor) or actor.stowed or not actor.get_parameter("alive") or not world.observer.luna_eyes_open or actor.get_world_location_id()!=scope:return false
	var delta:=point-actor.position
	if delta.length_squared()>=Eyes.EYE_RANGE*Eyes.EYE_RANGE:return false
	var facing:Vector2=world.observer.facing.normalized()
	if delta.length_squared()>.001 and facing.dot(delta.normalized())<Eyes.GAZE_DOT_LIMIT:return false
	var head:=Vector3(actor.position.x,actor.position.y,actor.motion.elevation+actor.body_height()*.8)
	return Body.segment_clears_walls(head,Vector3(point.x,point.y,height+.05),actor.walls)

func _required(row:Dictionary)->bool:
	var surface:Dictionary=row.surface
	var rule:String=row.rule
	if rule in ["ALWAYS","CARRIER"]:return true
	if rule=="DAILY_WINDOW":return world.natural_event_active(row.event)
	if rule=="JUMP_FRAGILE":
		return not fragile_remaining.has(surface.observation_surface)
	if rule.begins_with("EYES_"):
		var seen:=eyes_observe(row.location,surface.bounds.get_center(),surface.height)
		return seen if rule=="EYES_OBSERVED" else not seen
	if rule.begins_with("CAMERA_"):
		# An occluded or closed personal eye is not the outside camera.
		var seen:bool=world.external_camera_observes(surface.bounds,surface.height)
		return seen if rule=="CAMERA_OBSERVED" else not seen
	if rule=="UNDERSIDE":
		var actor:Body=world.actor
		return is_instance_valid(actor) and not actor.stowed and actor.get_world_location_id()==row.location \
			and world.wand_pair.outside_all_on_plane(actor.position) and world.wand_pair.clear_rectangle_on_plane(surface.bounds)
	return false

func sync(notify:=true,calendar_only:=false)->void:
	if definitions.is_empty():return
	var removed:Array[Dictionary]=[]
	var local_change:=false
	var local_removed:=false
	for id:String in definitions:
		var row:Dictionary=definitions[id]
		if calendar_only and row.rule!="DAILY_WINDOW":continue
		var solid:=_required(row)
		if active.has(id)==solid:continue
		var affects_local:bool=row.rule!="DAILY_WINDOW" or (is_instance_valid(world.actor) and row.location==world.actor.get_world_location_id())
		if not solid:
			removed.append(row.surface)
			local_removed=local_removed or affects_local
		_set_solid(id,solid,notify)
		local_change=local_change or affects_local
	# A disappearing support is not a coyote-time platform. Leave the body
	# at its exact world point and let its existing vertical integrator fall.
	if not removed.is_empty():_release_unsupported(removed)
	if local_change and notify and is_instance_valid(world.utility_artifacts):
		world.utility_artifacts.rewind_motion.discard_interval()
		if local_removed and is_instance_valid(world.click_walk):world.click_walk.cancel()

func _set_solid(id:String,solid:bool,notify:bool)->void:
	if active.has(id)==solid:return
	var surface:Dictionary=definitions[id].surface
	if solid:
		active[id]=true
		world._surfaces.append(surface)
	else:
		active.erase(id)
		world._surfaces.erase(surface)
	if notify:changed.emit(id,solid)

func _release_unsupported(removed:Array[Dictionary])->void:
	for id:String in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if not is_instance_valid(body) or body.stowed or not body.motion.grounded or body.is_attached():continue
		if not removed.any(func(s):return is_equal_approx(float(s.height),body.motion.elevation) and s.bounds.has_point(body.position)):continue
		if not body.motion._has_support(body.position,body.motion.elevation,body.surfaces,false):
			body.motion.grounded=false
			body.motion.landing_contact=Vector3.INF
	world.loose_tools.release_unsupported(world,removed)

# Emitted only by a real grounded takeoff (ordinary jump or another
# creature's actual leap). A body passing over it in the air or simply
# walking on it does not dissolve the support. Every occupant shares it.
func jumped_from(body:Body)->void:
	if not is_instance_valid(world) or not is_instance_valid(body) or body.stowed or not body.get_parameter("alive"):return
	var changed_shape:=false
	for id:String in active:
		var row:Dictionary=definitions[id]
		if row.rule!="JUMP_FRAGILE" or row.location!=body.location_id:continue
		if not is_equal_approx(float(row.surface.height),body.motion.elevation) or not Body.ElevationMotion.surface_contains(row.surface,body.position):continue
		fragile_remaining[id]=float(row.reform_seconds)
		changed_shape=true
	if changed_shape:sync()

func tick_fragile(sim_dt:float)->void:
	if sim_dt<=0.0:return
	for id in fragile_remaining.keys():
		var left:=float(fragile_remaining[id])-sim_dt
		if left<=.00001:fragile_remaining.erase(id)
		else:fragile_remaining[id]=left

func fragile_snapshot()->Dictionary:return fragile_remaining.duplicate(true)

func restore_fragile(data:Variant)->bool:
	if not data is Dictionary or data.size()>LIMIT:return false
	for id in data:
		if not id is String or not definitions.has(id) or definitions[id].rule!="JUMP_FRAGILE":return false
		var left:Variant=data[id]
		if not (left is int or left is float) or not is_finite(float(left)) or float(left)<=0.0 or float(left)>float(definitions[id].reform_seconds):return false
	fragile_remaining=data.duplicate(true)
	for id:String in definitions:
		if definitions[id].rule=="JUMP_FRAGILE":_set_solid(id,not fragile_remaining.has(id),false)
	return true


func snapshot()->Array[String]:
	# Serialize only the finite authored IDs, not geometry or new state
	# gates. Permanent surfaces are always built by their scene.
	var ids:Array[String]=[]
	for id:String in active:
		if definitions[id].rule not in ["ALWAYS","JUMP_FRAGILE","CARRIER","DAILY_WINDOW"]:ids.append(id)
	ids.sort()
	return ids

func stage(value:Variant)->bool:
	# Temporary saved geometry validates a grounded snapshot at its old
	# view. After restoration sync() immediately evaluates today's camera,
	# eyes and wand field again (e.g. a changed aspect ratio can remove it).
	if not value is Array or value.size()>LIMIT:return false
	var ids:Dictionary={}
	for id in value:
		if not id is String or not definitions.has(id) or definitions[id].rule in ["ALWAYS","JUMP_FRAGILE","CARRIER","DAILY_WINDOW"] or ids.has(id):return false
		ids[id]=true
	for id:String in definitions:
		if definitions[id].rule=="DAILY_WINDOW":continue
		_set_solid(id,definitions[id].rule in ["ALWAYS","JUMP_FRAGILE","CARRIER"] or ids.has(id),false)
	return true

# Calendar support is derived solely from the saved time. No second clock
# or independent saved switch can contradict its physical existence.
func stage_calendar(minute:float)->void:
	for id:String in definitions:
		var row:Dictionary=definitions[id]
		if row.rule=="DAILY_WINDOW":_set_solid(id,world.spatial.phenomenon_active(row.event,minute),false)

# Only actual grounded bodies at this height contribute, including a real
# carried item or seated rider. Vision never appears in the physical law.
func tick_carriers(dt:float)->void:
	if dt<=0.0:return
	# Physical floor tools are separate stable identities, not Entity
	# records. Collect only once, and only if a real carrier exists.
	var artifacts:Dictionary={}
	var loaded_artifacts:=false
	for id:String in active:
		var row:Dictionary=definitions[id]
		if row.rule!="CARRIER":continue
		if not loaded_artifacts:
			artifacts=world.loose_tools.physical(world)
			loaded_artifacts=true
		var surface:Dictionary=row.surface
		var old:float=surface.height
		var config:Dictionary=row.carrier
		var riders:Array[Body]=[]
		var group:Array[Body]=[]
		var bodies:Array[Body]=[]
		var load_mass:=0.0
		for identity:String in world.entities.list_ids():
			var body:=world.entities.get_entity(identity) as Body
			if not is_instance_valid(body) or body.is_queued_for_deletion() or body.stowed or body.location_id!=row.location or body.ghost_phased:continue
			bodies.append(body)
			if body.is_attached() or body.sink_remaining>0.0 or not body.motion.grounded or not is_equal_approx(body.motion.elevation,old) or not Body.ElevationMotion.surface_contains(surface,body.position):continue
			riders.append(body)
			for member in body.map_travelers():
				group.append(member as Body)
				load_mass+=member._effective_mass()
		var local_tools:Array[Dictionary]=[]
		var tool_riders:Array[Dictionary]=[]
		for artifact_id:String in artifacts:
			var artifact:Dictionary=artifacts[artifact_id]
			if world._entity_location(artifact.point)!=row.location:continue
			local_tools.append(artifact)
			if artifact.motion.grounded and is_equal_approx(float(artifact.height),old) and Body.ElevationMotion.surface_contains(surface,artifact.point):
				tool_riders.append(artifact)
				load_mass+=LooseTools.MASS
		var target:=lerpf(config.high,config.low,clampf(load_mass/config.capacity-1.0,0.0,1.0))
		var next:=move_toward(old,target,config.speed*dt)
		var delta:=next-old
		if delta==0.0:continue
		var blocked:=false
		for body:Body in group:
			var feet:=body.motion.elevation+delta
			var sweep_bottom:=minf(body.motion.elevation,feet)
			var sweep_top:=maxf(body.motion.elevation,feet)+body.body_height()
			if not Body.clears_walls(body.position,sweep_bottom,body.foot_radius(),body.walls,sweep_top-sweep_bottom):
				blocked=true
				break
			for other:Body in bodies:
				if group.has(other) or body.position.distance_to(other.position)>=body.foot_radius()+other.foot_radius():continue
				if sweep_bottom<other.motion.elevation+other.body_height() and other.motion.elevation<sweep_top:
					blocked=true
					break
			if not blocked:
				for artifact:Dictionary in local_tools:
					if tool_riders.has(artifact) or body.position.distance_to(artifact.point)>=body.foot_radius()+LooseTools.FOOT:continue
					if sweep_bottom<artifact.height+LooseTools.HEAD and artifact.height<sweep_top:
						blocked=true
						break
			if blocked:break
		if blocked:continue
		# Don't sweep through a body standing or falling at another height.
		for body:Body in bodies:
			if group.has(body) or not Body.ElevationMotion.surface_contains(surface,body.position):continue
			if delta>0.0 and body.motion.elevation>old and body.motion.elevation<next:
				blocked=true
			elif delta<0.0 and body.motion.elevation<old and body.motion.elevation+body.body_height()>next:
				blocked=true
			if blocked:break
		if blocked:continue
		if not tool_riders.is_empty():
			var walls:Array[Dictionary]=world.loose_tools._real_walls(world)
			for artifact:Dictionary in tool_riders:
				if not world.loose_tools.carrier_sweep_clear(world,artifact,next,walls):
					blocked=true
					break
				# Same vertical swept volume as an Entity rider. Other
				# bodies already riding this support move together.
				var bottom:=minf(float(artifact.height),next)
				var top:=maxf(float(artifact.height),next)+LooseTools.HEAD
				for body:Body in bodies:
					if group.has(body) or artifact.point.distance_to(body.position)>=LooseTools.FOOT+body.foot_radius():continue
					if bottom<body.motion.elevation+body.body_height() and body.motion.elevation<top:
						blocked=true
						break
				if blocked:break
		if blocked:continue
		for artifact:Dictionary in local_tools:
			if tool_riders.has(artifact) or not Body.ElevationMotion.surface_contains(surface,artifact.point):continue
			if (delta>0.0 and artifact.height>old and artifact.height<next) or (delta<0.0 and artifact.height<old and artifact.height+LooseTools.HEAD>next):
				blocked=true
				break
		if blocked:continue
		surface.height=next
		if carrier_presentations.has(id):carrier_presentations[id].sync_height()
		for artifact:Dictionary in tool_riders:world.loose_tools.carry_on_surface(artifact,next)
		for body:Body in riders:
			body.motion.elevation=next
			body._update_rider_position()
			body._sync_projection()
		# Local pose-only rewind cannot restore moving geometry; preserve the
		# ordinary interval when only a different screen is affected.
		if is_instance_valid(world.utility_artifacts) and world.actor.get_world_location_id()==row.location:
			world.utility_artifacts.rewind_motion.discard_interval()

func carrier_snapshot()->Dictionary:
	var state:Dictionary={}
	for id:String in definitions:
		if definitions[id].rule=="CARRIER":state[id]=definitions[id].surface.height
	return state

func stage_carriers(data:Variant)->bool:
	if not data is Dictionary or data.size()>LIMIT:return false
	for id in data:
		if not id is String or not definitions.has(id) or definitions[id].rule!="CARRIER":return false
		var height:Variant=data[id]
		var row:Dictionary=definitions[id]
		if not (height is int or height is float) or not is_finite(float(height)) or height<row.carrier.low or height>row.carrier.high:return false
	for id:String in definitions:
		var row:Dictionary=definitions[id]
		if row.rule=="CARRIER":
			row.surface.height=float(data.get(id,row.carrier.high))
			if carrier_presentations.has(id):carrier_presentations[id].sync_height()
	return true
