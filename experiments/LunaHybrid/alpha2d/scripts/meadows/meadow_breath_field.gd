extends RefCounted
## A natural wind volume can have one real sleeping source. Its strength is
## determined by existing world time and actual body state, never by vision.
## No second timer, force registry, phantom animal, or independent save.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const REACH:=48.
const PERIODS:=[2,3,4,5,6,8,10,12] # integral divisors of one 1440-minute day

static func prepare(raw:Variant)->Dictionary:
	if not raw is Dictionary or not raw.keys().all(func(k):return k in ["entity","period_minutes","offset_minutes"]):return {}
	var identity:Variant=raw.get("entity")
	var period:Variant=raw.get("period_minutes")
	var offset:Variant=raw.get("offset_minutes",0.)
	if not identity is String or not identity.begins_with("LEVEL_") or not identity.is_valid_identifier() or identity.length()>96:return {}
	if not (period is int or period is float) or not is_finite(float(period)) or int(period)!=float(period) or int(period) not in PERIODS:return {}
	if not (offset is int or offset is float) or not is_finite(float(offset)) or float(offset)<0. or float(offset)>=float(period):return {}
	return {"entity":identity,"period_minutes":float(period),"offset_minutes":float(offset)}

# The source is in reach of the actual upstream face of its authored volume,
# not an arbitrary entity anywhere in the region. All three axes still obey
# the normal wind ray and solid/water occlusion in MeadowAirflow.
static func near_inlet(spec:Dictionary,mouth:Vector3)->bool:
	var rect:Rect2=spec.bounds
	var close:=Vector3(clampf(mouth.x,rect.position.x,rect.end.x),clampf(mouth.y,rect.position.y,rect.end.y),clampf(mouth.z,spec.bottom,spec.top))
	var direction:Vector3=spec.force.normalized()
	if absf(direction.z)>=maxf(absf(direction.x),absf(direction.y)):
		close.z=spec.bottom if direction.z>0. else spec.top
	elif absf(direction.x)>=absf(direction.y):
		close.x=rect.position.x if direction.x>0. else rect.end.x
	else:
		close.y=rect.position.y if direction.y>0. else rect.end.y
	return mouth.distance_to(close)<=REACH

static func validate_catalog(fields:Dictionary,residents:Dictionary)->bool:
	var used:Dictionary={}
	for field:Dictionary in fields.values():
		if not field.has("breath"):continue
		var breath:Dictionary=field.breath
		var resident:Dictionary=residents.get(breath.entity,{})
		if resident.get("form")!="emot" or resident.get("location")!=field.location or used.has(breath.entity):return false
		var anchor:=Vector3(resident.point.x,resident.point.y,resident.height)
		if not near_inlet(field,anchor+Vector3(0,0,12.)):return false
		breath.anchor=anchor
		used[breath.entity]=true
	return true

static func source_mouth(world:Node,spec:Dictionary,exclude:String="")->Vector3:
	var breath:Dictionary=spec.breath
	if breath.entity==exclude:return Vector3.INF
	var body:=world.entities.get_entity(breath.entity) as Body
	if not is_instance_valid(body) or body.is_queued_for_deletion() or body.record.category!="emot" or not body.has_meta(&"antimemetic_physical") or body.stowed or not body.get_parameter("alive") or not body.get_parameter("asleep"):return Vector3.INF
	if not body.motion.grounded or body.location_id!=spec.location or body.is_attached() or body.has_passenger() or body.ghost_phased or body.vortex_captured or body.magic_stasis_remaining>0. or body.sink_remaining>0. or body.is_alchemically_frozen():return Vector3.INF
	var at:=Vector3(body.position.x,body.position.y,body.motion.elevation)
	var mouth:=at+Vector3(0,0,minf(body.body_height()*.45,12.))
	if at.distance_to(breath.anchor)>REACH or not near_inlet(spec,mouth):return Vector3.INF
	return mouth

# One half-cycle is a smooth exhale, the other a genuine lull.
# Calendar fractions are restored already and all supported cycles divide
# the day, so the exact phase is stable at midnight and during rewind.
static func strength(breath:Dictionary,minute:float)->float:
	var phase:=fposmod(minute+float(breath.offset_minutes),float(breath.period_minutes))/float(breath.period_minutes)
	var pulse:=maxf(0.,sin(TAU*phase))
	return pulse*pulse
