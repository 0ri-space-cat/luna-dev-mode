extends RefCounted
## Authored physical top surfaces. A single law controls the very same
## world support used by Luna, wildlife, loose items and the underside.
## No extra collision body, teleport, quest flag or second copy of terrain.
signal changed(identity:String,solid:bool)
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Eyes=preload("res://scripts/runtime2d/observer_query_2d.gd")
const RULES=["ALWAYS","EYES_OBSERVED","EYES_UNOBSERVED","CAMERA_OBSERVED","CAMERA_UNOBSERVED","UNDERSIDE"]
const LIMIT:=128
var world:Node
var definitions:Dictionary={}
var active:Dictionary={}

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
	definitions[id]={"location":scope,"rule":rule,"surface":surface}
	if rule=="ALWAYS":_set_solid(id,true,false)
	return true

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
	if rule=="ALWAYS":return true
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

func sync(notify:=true)->void:
	if definitions.is_empty():return
	var removed:Array[Dictionary]=[]
	var any_change:=false
	for id:String in definitions:
		var solid:=_required(definitions[id])
		if active.has(id)==solid:continue
		if not solid:removed.append(definitions[id].surface)
		_set_solid(id,solid,notify)
		any_change=true
	# A disappearing support is not a coyote-time platform. Leave the body
	# at its exact world point and let its existing vertical integrator fall.
	if not removed.is_empty():_release_unsupported(removed)
	if any_change and notify and is_instance_valid(world.utility_artifacts):
		world.utility_artifacts.rewind_motion.discard_interval()
		if not removed.is_empty() and is_instance_valid(world.click_walk):world.click_walk.cancel()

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

func snapshot()->Array[String]:
	# Serialize only the finite authored IDs, not geometry or new state
	# gates. Permanent surfaces are always built by their scene.
	var ids:Array[String]=[]
	for id:String in active:
		if definitions[id].rule!="ALWAYS":ids.append(id)
	ids.sort()
	return ids

func stage(value:Variant)->bool:
	# Temporary saved geometry validates a grounded snapshot at its old
	# view. After restoration sync() immediately evaluates today's camera,
	# eyes and wand field again (e.g. a changed aspect ratio can remove it).
	if not value is Array or value.size()>LIMIT:return false
	var ids:Dictionary={}
	for id in value:
		if not id is String or not definitions.has(id) or definitions[id].rule=="ALWAYS" or ids.has(id):return false
		ids[id]=true
	for id:String in definitions:
		_set_solid(id,definitions[id].rule=="ALWAYS" or ids.has(id),false)
	return true
