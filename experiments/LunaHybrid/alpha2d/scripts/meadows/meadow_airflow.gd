extends RefCounted
## Physical authored air, one mass-dependent force shared by all eligible
## F6 entities. No dynamic copies, fake animation or extra saved clock.
const Motion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const BreathField=preload("res://alpha2d/scripts/meadows/meadow_breath_field.gd")
const Effect=preload("res://alpha2d/scripts/meadows/element_vfx.gd")
const MAX_FORCE:=1200.
const JET_HEIGHT:=145.
var world:Node
var jets:Dictionary={}
var effects:Array[Effect]=[]
var by_location:Dictionary={}
# Shared, derived per-frame index. Bits: declared fields / current jet.
# The same dictionary is referenced by stationary bodies, never persisted.
const FIELD_SCOPE:=1
const JET_SCOPE:=2
var scope_index:Dictionary={}
# Cache only the exact physical wall references intersecting an ordinary
# region. Invalidation shares the world's native geometry mutation hook;
# count changes also catch add/remove before the next tick.
var _wall_regions:Dictionary={}
var _wall_revision:=-1
var _wall_count:=-1

func setup(owner:Node)->void:
	world=owner
	for spec:Dictionary in world.spatial.air_fields.values():
		if not by_location.has(spec.location):by_location[spec.location]=[]
		by_location[spec.location].append(spec)
		scope_index[spec.location]=FIELD_SCOPE
	if by_location.is_empty():return
	for i in 2:
		var fx:=Effect.new()
		fx.z_index=1
		world.layer.add_child(fx)
		effects.append(fx)

static func _xy(p:Vector3)->Vector2:return Vector2(p.x,p.y)

func _walls_near(corridor:Rect2,scope:String)->Array[Dictionary]:
	var region:Dictionary=world.spatial.regions.get(scope,{})
	var area:Rect2=region.get("bounds",Rect2())
	# Any cross-region/missing/border ray keeps the authoritative full list.
	if not area.has_area() or not area.encloses(corridor):return world._walls
	if _wall_revision!=world.physical_wall_revision or _wall_count!=world._walls.size():
		_wall_regions.clear()
		_wall_revision=world.physical_wall_revision
		_wall_count=world._walls.size()
	if not _wall_regions.has(scope):
		var candidates:Array[Dictionary]=[]
		for wall:Dictionary in world._walls:
			if area.intersects(wall.bounds):candidates.append(wall)
		_wall_regions[scope]=candidates
	return _wall_regions[scope]

func _clear_line(a:Vector3,b:Vector3,scope:String)->bool:
	var corridor:=Rect2(_xy(a),Vector2.ZERO).expand(_xy(b)).grow(.2)
	var walls:Array[Dictionary]=[]
	for wall:Dictionary in _walls_near(corridor,scope):
		if corridor.intersects(wall.bounds):walls.append(wall)
	return Body.segment_clears_walls(a,b,walls)


func _in_water(p:Vector3)->bool:
	for volume in world._water_volumes:
		if volume.bounds.has_point(_xy(p)) and p.z>=volume.bottom and p.z<volume.surface:return true
	return false

func _air_line(a:Vector3,b:Vector3,scope:String)->bool:
	if not _clear_line(a,b,scope):return false
	for volume in world._water_volumes:
		var interval:=Motion.rect_interval(_xy(a),_xy(b-a),volume.bounds)
		if interval.x>interval.y:continue
		var lo:=lerpf(a.z,b.z,interval.x)
		var hi:=lerpf(a.z,b.z,interval.y)
		if minf(lo,hi)<volume.surface and maxf(lo,hi)>=volume.bottom:return false
	return true


# Trace upstream to the physical face of the authored volume. Solid
# geometry casts a wind shadow; the same path cannot be a shortcut
# through a wall/ceiling. This query never samples a derived portal jet.
func sample_field(spec:Dictionary,p:Vector3,scope:String,exclude_source:String="")->Vector3:
	if spec.location!=scope or not spec.bounds.has_point(_xy(p)) or p.z<spec.bottom or p.z>spec.top or _in_water(p):return Vector3.ZERO
	var strength:=1.
	var mouth:=Vector3.INF
	if spec.has("breath"):
		mouth=BreathField.source_mouth(world,spec,exclude_source)
		if not mouth.is_finite():return Vector3.ZERO
		strength=BreathField.strength(spec.breath,world.world_clock.precise_minute_of_day())
		if strength<.000001:return Vector3.ZERO
	var ray:Vector3=spec.force.normalized()
	var b:Rect2=spec.bounds
	var distance:=INF
	if ray.x>.0001:distance=minf(distance,(p.x-b.position.x)/ray.x)
	elif ray.x<-.0001:distance=minf(distance,(b.end.x-p.x)/-ray.x)
	if ray.y>.0001:distance=minf(distance,(p.y-b.position.y)/ray.y)
	elif ray.y<-.0001:distance=minf(distance,(b.end.y-p.y)/-ray.y)
	if ray.z>.0001:distance=minf(distance,(p.z-spec.bottom)/ray.z)
	elif ray.z<-.0001:distance=minf(distance,(spec.top-p.z)/-ray.z)
	if not is_finite(distance):return Vector3.ZERO
	var source:=p-ray*maxf(0.,distance-.02)
	if not _air_line(source,p,scope):return Vector3.ZERO
	if mouth.is_finite() and not _air_line(mouth,source,scope):return Vector3.ZERO
	return spec.force*strength

func sample_at(p:Vector3,scope:String,exclude_source:String="")->Vector3:
	if not by_location.has(scope):return Vector3.ZERO
	var force:=Vector3.ZERO
	for spec:Dictionary in by_location[scope]:
		force+=sample_field(spec,p,scope,exclude_source)
	return force.limit_length(MAX_FORCE)

# First floor-pair contract: descending real air enters the actual aperture,
# then exits upwards. The captured area is bounded by the two mouths; no
# recursive sampling of output and no increased force above the source.
func _refresh_jets()->void:
	jets.clear()
	scope_index.clear()
	for scope:String in by_location:scope_index[scope]=FIELD_SCOPE
	var pair=world.utility_artifacts.portals
	if pair.pair_mask()!=3:return
	for i in 2:
		var j:=1-i
		if pair._wall_ends[i] or pair._wall_ends[j]:continue
		var point:Vector3=pair._points[i]
		var out:Vector3=pair._points[j]
		var scope:String=pair.endpoint_location(i)
		var dest:String=pair.endpoint_location(j)
		if scope.is_empty() or dest.is_empty():continue
		if not pair.flow._outlet_supported(i) or not pair.flow._outlet_supported(j):continue
		var radius:float=pair.MOUTH*pair._sizes[i]
		var pressure:=0.
		for offset:Vector2 in [Vector2.ZERO,Vector2.RIGHT*radius*.65,Vector2.LEFT*radius*.65,Vector2.UP*radius*.65,Vector2.DOWN*radius*.65]:
			var sample:=point+Vector3(offset.x,offset.y,1.0)
			var force:=sample_at(sample,scope)
			if force.z<0.:pressure+=-force.z/5.
		if pressure<1. or _in_water(out+Vector3(0,0,1.)):continue
		var ratio:float=pair._sizes[i]/maxf(pair.MIN_SCALE,pair._sizes[j])
		var strength:=minf(MAX_FORCE,pressure*minf(1.,ratio*ratio))
		var from:=out+Vector3(0,0,1.)
		var end:=from+Vector3(0,0,JET_HEIGHT)
		# Truncate at a genuine ceiling (including raised solid slabs).
		if not _air_line(from,end,dest):
			var lo:=0.
			var hi:=1.
			for n in 12:
				var probe:=(lo+hi)*.5
				if _air_line(from,from.lerp(end,probe),dest):lo=probe
				else:hi=probe
			end=from.lerp(end,lo)
		if end.z-from.z<2.:continue
		jets[i]={"source":scope,"location":dest,"point":from,"end":end,"radius":pair.MOUTH*pair._sizes[j],"force":strength}
		scope_index[dest]=int(scope_index.get(dest,0))|JET_SCOPE

func _jet_force(p:Vector3,scope:String)->Vector3:
	if (int(scope_index.get(scope,0))&JET_SCOPE)==0:return Vector3.ZERO
	var up:=0.
	for spec:Dictionary in jets.values():
		if spec.location!=scope or p.z<spec.point.z-1. or p.z>spec.end.z or _in_water(p):continue
		var gap:=_xy(p).distance_to(_xy(spec.point))
		if gap>=spec.radius or not _air_line(spec.point,p,scope):continue
		up+=float(spec.force)*(1.-.6*gap/spec.radius)
	return Vector3(0,0,minf(MAX_FORCE,up))

# Sample per existing body physics substep. High world pace must not
# carry the previous force across an authored boundary for a whole frame.
# Only regions with an actual authored field or current derived exit can
# possibly have nonzero wind. Query the body's CURRENT region on every
# native step; keeping its provider is essential for physical crossings.
func has_air_context(scope:String)->bool:
	return scope_index.has(scope)

func force_for(body:Body)->Vector3:
	if not is_instance_valid(body) or not has_air_context(body.location_id):return Vector3.ZERO
	if body.stowed or body.ghost_phased or body.vortex_captured or body.is_attached() or body.has_meta(&"antimemetic_fixed") or body.has_meta(&"temporal_discrete"):return Vector3.ZERO
	if body==world.actor and (world.bag_traveler.active() or world.white_void.active or world.black_void.active):return Vector3.ZERO
	var point:=Vector3(body.position.x,body.position.y,body.motion.elevation+minf(body.body_height()*.45,12.))
	var force:=sample_at(point,body.location_id,body.entity_id)+_jet_force(point,body.location_id)
	# Even within a windy location most bodies are not inside its actual
	# volume. Only an applicable nonzero sample needs body/water queries.
	if force==Vector3.ZERO or not (body.get_parameter("alive") or body.get_parameter("pickable")) or body._current_water()!=null:return Vector3.ZERO
	return force.limit_length(MAX_FORCE)

func tick()->void:
	if world.spatial.air_fields.is_empty():return
	_refresh_jets()
	for candidate:Node in world.entities.live_entities_in_order():
		var body:=candidate as Body
		if not is_instance_valid(body):continue
		if not body.environmental_wind_provider.is_valid():
			body.environmental_wind_provider=Callable(self,"force_for").bind(body)
			body.environmental_wind_scope_index=scope_index
		if has_air_context(body.location_id):
			body.environmental_wind=force_for(body)
		elif body.environmental_wind!=Vector3.ZERO:
			body.environmental_wind=Vector3.ZERO

	for fx in effects:
		if fx.drawable:fx.clear()
	for i:int in jets:
		var spec:Dictionary=jets[i]
		var fx:Effect=effects[i]
		fx.position=_xy(spec.point)-Vector2(0,spec.point.z)
		fx.emitter_scale=clampf(float(spec.force)/620.,.5,1.5)
		fx.present(Effect.Element.WIND,Vector2.ZERO,Vector2(0,spec.point.z-spec.end.z),0.,1.,-1.)
