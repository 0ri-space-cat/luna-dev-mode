extends RefCounted
## Rare local social influence from a real invisible resident. It supplies
## ordinary AI intent without rewriting relationship cards, control or
## the identity/position of either the source or its neighbors.

const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const MAX_FIELDS:=8
const MAX_MEMBERS:=16
const HEIGHT_RANGE:=48.0
const EXCLUDED_CATEGORIES:=["player","emot","emot_giant","prop","food","drink","plant","fridge","administrator","wand"]
var world:Node
var by_member:Dictionary={}
var nearby_sources:Array[Dictionary]=[]

static func prepare(raw:Variant)->Dictionary:
	if not raw is Dictionary or not raw.keys().all(func(k):return k in ["radius","members"]):return {}
	var radius:Variant=raw.get("radius")
	if not (radius is int or radius is float) or not is_finite(float(radius)) or float(radius)<64. or float(radius)>360.:return {}
	var members:Variant=raw.get("members",[])
	if not members is Array or (raw.has("members") and members.is_empty()) or members.size()>MAX_MEMBERS:return {}
	var seen:Dictionary={}
	for id:Variant in members:
		if not id is String or not id.begins_with("LEVEL_") or not id.is_valid_identifier() or id.length()>96 or seen.has(id):return {}
		seen[id]=true
	return {"radius":float(radius),"members":members.duplicate()}

static func validate_catalog(population:Dictionary)->bool:
	var count:=0
	var links:=0
	for spec:Dictionary in population.values():
		if not spec.has("hostility_field"):continue
		count+=1
		var field:Dictionary=spec.hostility_field
		links+=field.members.size()
		if count>MAX_FIELDS or links>64 or spec.form!="emot":return false
		for member:String in field.members:
			if not population.has(member) or member==spec.id:return false
			var target:Dictionary=population[member]
			if target.category in EXCLUDED_CATEGORIES or target.location!=spec.location or absf(float(target.height)-float(spec.height))>HEIGHT_RANGE or Vector2(target.point).distance_to(spec.point)>float(field.radius):return false
	return true

func setup(owner:Node)->void:
	world=owner
	by_member.clear()
	nearby_sources.clear()
	var identities:Array=world.spatial.population.keys()
	identities.sort()
	for id:String in identities:
		var spec:Dictionary=world.spatial.population[id]
		if not spec.has("hostility_field"):continue
		if spec.hostility_field.members.is_empty():nearby_sources.append({"id":id,"radius":spec.hostility_field.radius})
		for member:String in spec.hostility_field.members:
			var sources:Array=by_member.get(member,[])
			sources.append({"id":id,"radius":spec.hostility_field.radius})
			by_member[member]=sources
	# The initial ordinary bodies pre-date setup. Summons, copies and
	# restored bodies receive the same provider from _configure_body.
	for id:String in world.entities.list_ids():
		var body:=world.entities.get_entity(id) as Body
		if wants_provider(body):body.ecological_social_provider=directive_for

func wants_identity(identity:String)->bool:return by_member.has(identity) or not nearby_sources.is_empty()

func wants_provider(body:Body)->bool:
	return is_instance_valid(body) and body.record!=null and body.record.category not in EXCLUDED_CATEGORIES and wants_identity(body.entity_id)

# Pure derived query: the emitter can be invisible, moved, asleep,
# captured, deleted, or reprogrammed. None of those operations writes
# to the neighboring creature's saved relationship.
func source_for(member:Body)->String:
	if not wants_provider(member) or member.stowed or not member.get_parameter("alive") or member.ghost_phased:return ""
	for field_list:Array in [by_member.get(member.entity_id,[]),nearby_sources]:
		for field:Dictionary in field_list:
			var source:=world.entities.get_entity(field.id) as Body
			if not is_instance_valid(source) or source.record.category!="emot" or source.stowed or source.ghost_phased or not source._can_act():continue
			if source.get_parameter("luna_relation")!="HOSTILE" or source.location_id!=member.location_id:continue
			if source.position.distance_to(member.position)>float(field.radius) or absf(source.motion.elevation-member.motion.elevation)>HEIGHT_RANGE:continue
			var ray_from:=Vector3(source.position.x,source.position.y,source.motion.elevation+source.body_height()*.5)
			var ray_to:=Vector3(member.position.x,member.position.y,member.motion.elevation+member.body_height()*.5)
			if not Body.segment_clears_walls(ray_from,ray_to,world._walls):continue
			return source.entity_id
	return ""

# The field is a cause of ordinary voluntary hostility, not an arbitrary
# damage event. Higher-priority personal/alchemical/control intent and
# the recipient's normal perception, collision, and navigation remain.
func directive_for(member:Body)->Dictionary:
	if not wants_provider(member) or not member._can_act() or member.is_attached() or member.has_passenger():return {}
	if member.get_parameter("control_source")!="NONE" or not member.get_parameter("ai_enabled") or member.get_parameter("behavior_mode") not in ["WANDER","AUTO"] or member.get_parameter("luna_relation")!="NEUTRAL" or not member.companion_owner.is_empty() or member.alchemy_pauses_pursuit():return {}
	var hero:=world.actor as Body
	if not is_instance_valid(hero) or not member._can_sense_directed_target(hero) or hero.stowed or member.position.distance_to(hero.position)>float(member.get_parameter("sense_range"))*member.brain.PIXELS_PER_UNIT:return {}
	if source_for(member).is_empty():return {}
	return {"mode":"CHASE","target":hero.entity_id}
