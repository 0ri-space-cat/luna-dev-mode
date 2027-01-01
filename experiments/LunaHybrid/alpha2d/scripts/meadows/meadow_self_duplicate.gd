extends RefCounted
## A defensive self-copy, not a lake birth, Catalog print or module copy.
## The finite lifetime seats are part of the shared world snapshot.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Contact=preload("res://alpha2d/scripts/meadows/meadow_ground_contact_pair.gd")
const Geometry=preload("res://alpha2d/scripts/meadows/meadow_fauna_spawn_geometry.gd")
const Fauna=preload("res://alpha2d/scripts/meadows/meadow_fox_visual.gd")
const ABILITY:="DUPLICATE"
const PREFIX:="SELF_COPY_"
const MAX_PER_SOURCE:=4
const MAX_GROUPS:=128
const MAX_COPIES:=32
const REST:=12.
const RADIUS:=170.
const FORMS:=["fox","turtle"]
var world:Node
var runtime:Node
var groups:Dictionary={}
signal duplicated(source_id:String,copy_id:String)

static func supports_species(kind:String)->bool:return kind in FORMS
static func is_copy(id:String)->bool:return id.begins_with(PREFIX)
static func copy_id(source:String,index:int)->String:return PREFIX+source.sha256_text().substr(0,24)+"_"+str(index)

func setup(owner:Node,modules:Node)->void:
	world=owner
	runtime=modules

func _eligible(source:Body)->bool:
	return is_instance_valid(source) and supports_species(source.record.category) and not is_copy(source.entity_id) and runtime.active(source,ABILITY) and Contact.eligible(world,runtime,source) and source._can_act() and source.world_motion_scale>0. and not runtime.hug.involved(source)

func _threat(source:Body,threat:Body)->bool:
	return is_instance_valid(threat) and threat!=source and runtime.living(threat) and not threat.stowed and not threat.ghost_phased and threat.location_id==source.location_id and threat.can_directly_harm(source.entity_id) and absf(source.motion.elevation-threat.motion.elevation)<48. and source.position.distance_to(threat.position)<=RADIUS and Body.segment_clears_walls(Vector3(source.position.x,source.position.y,source.motion.elevation+source.body_height()*.5),Vector3(threat.position.x,threat.position.y,threat.motion.elevation+threat.body_height()*.5),source.walls)

func _point(source:Body,threat:Body,size:float)->Vector2:
	var away:=threat.position.direction_to(source.position)
	if away.is_zero_approx():away=Vector2.RIGHT
	var separation:=source.foot_radius()+Body.FOOT_RADIUS*size+8.
	for radius:float in [separation,separation+20.,separation+48.]:
		for angle:float in [0.,.45,-.45,.9,-.9,PI*.5,-PI*.5,PI]:
			var p:=source.position+away.rotated(angle)*radius
			if Geometry.safe_spawn(world,source,p,size):return p
	return Vector2.INF

func _world_active()->bool:
	return world.pause_world.mode.is_empty() and not world.history_jump_pending and not world.world_clock.superposition_active() and not (is_instance_valid(world.white_void) and world.white_void.active) and not (is_instance_valid(world.superposition) and world.superposition.escaping())

func _copy(source:Body,threat:Body)->bool:
	if not _world_active() or not _eligible(source):return false
	var id:=source.entity_id
	var state:Dictionary=groups.get(id,{"kind":source.record.category,"count":0,"rest":0.})
	if state.kind!=source.record.category or state.count>=MAX_PER_SOURCE or state.rest>0. or (not groups.has(id) and groups.size()>=MAX_GROUPS):return false
	if not _threat(source,threat):return false
	var count:=0
	for candidate:String in world.entities.list_ids():
		if is_copy(candidate):count+=1
	if count>=MAX_COPIES or world.entities.count_live()>=world._entity_limit():return false
	var next:=int(state.count)+1
	var identity:=copy_id(id,next)
	if world.entities.get_entity(identity)!=null or world.entities.was_deleted(identity):return false
	# Copy durable bodily traits, not a currently enlarged potion form,
	# personal ownership, spell timers, unique tokens, or carried bodies.
	var size:=float(source.get_parameter("size"))
	var point:=_point(source,threat,size)
	if not point.is_finite():return false
	var path:Array=[point,point,point]
	var away:=source.position.direction_to(point)
	for i in [1,2]:
		var next_point:=point+away.rotated(.65 if i==1 else -.65)*42.
		if Geometry.safe_spawn(world,source,next_point,size):path[i]=next_point
	var body:Body=world.utility_artifacts.summons.create_ordinary(source.record.category,source.record.display_name,identity,path,source.motion.elevation,size,float(source.get_parameter("speed")),&"original")
	if not is_instance_valid(body):return false
	if not body.load_seat(source.seat_snapshot()) or not body.record.get_component("ABILITY_SET").get("instances",{}).is_empty():
		world.utility_artifacts.summons._discard(body)
		return false
	for field:String in ["mass","gravity_scale","bounciness","color","pickable","rideable","max_health","see_invisible","run_up_distance","pounce_power","follow_distance","sense_range"]:
		if body.can_edit_parameter(field) and source.can_edit_parameter(field):body.set_parameter(field,source.get_parameter(field))
	body.record.set_parameter("health",source.get_parameter("health"))
	body.set_parameter("control_source","NONE")
	body.set_parameter("ai_enabled",true)
	body.set_parameter("behavior_mode","WANDER")
	body.set_parameter("luna_relation","NEUTRAL")
	var old:Sprite2D=world._visual_for_target(id)
	var art:Sprite2D=world._visual_for_target(identity)
	if old is Fauna and art is Fauna:
		art.coat_palettes=old.coat_palettes.duplicate(true)
		art.coat_cooling=old.coat_cooling.duplicate()
		var palette=old.coat_palette
		if palette==&"blend":
			var material:=old.material as ShaderMaterial
			var swatches:Array[Color]=[]
			for i in (9 if old.coat_mask_has_trim else 6):swatches.append(material.get_shader_parameter(Fauna.COAT_SLOTS[i]))
			art.coat_palettes[palette]=swatches
			art.coat_cooling[palette]=material.get_shader_parameter(&"cream_cooling")
		art.set_coat_palette(palette)
	if is_instance_valid(world.remote):world.remote.copy_paint(source,body)
	state.count=next
	state.rest=REST
	groups[id]=state
	duplicated.emit(id,identity)
	return true

func observe_attack(attacker:Body,defender:Body)->void:
	if is_instance_valid(defender) and runtime.active(defender,ABILITY):_copy(defender,attacker)

# Shared clock already excludes stowed/stasis bodies and uses the actual
# personal/world time delta. A retired identity never starts another seat.
func tick_body(body:Body,elapsed:float)->void:
	if groups.is_empty() or not groups.has(body.entity_id) or not runtime.living(body):return
	var state:Dictionary=groups[body.entity_id]
	if state.rest>0.:state.rest=maxf(0.,float(state.rest)-elapsed)

func tick(pursuing:Array[Body])->void:
	if pursuing.is_empty() or not _world_active():return
	for threat:Body in pursuing:
		if not is_instance_valid(threat) or threat.brain.last_target_id.is_empty():continue
		var source:=world.entities.get_entity(threat.brain.last_target_id) as Body
		if not is_instance_valid(source) or not runtime.active(source,ABILITY):continue
		if threat.is_pursuing(source.entity_id):_copy(source,threat)

func snapshot()->Dictionary:return groups.duplicate(true)

static func valid_state(raw:Variant,ids:Dictionary)->bool:
	if not raw is Dictionary or raw.size()>MAX_GROUPS:return false
	var reserved:Dictionary={}
	var actual:=0
	for source:Variant in raw:
		if not source is String or not source.is_valid_identifier() or source.length()>96 or is_copy(source):return false
		var row:Variant=raw[source]
		if not row is Dictionary or not supports_species(str(row.get("kind"))) or not Contact.number(row.get("count"),1.,MAX_PER_SOURCE) or float(row.count)!=floorf(float(row.count)) or not Contact.number(row.get("rest"),0.,REST):return false
		if ids.has(source) and ids[source].get("category")!=row.kind:return false
		for i in range(1,int(row.count)+1):
			var id:=copy_id(source,i)
			if reserved.has(id):return false
			reserved[id]=row.kind
	for id:String in ids:
		if not is_copy(id):continue
		if not reserved.has(id) or ids[id].get("category")!=reserved[id]:return false
		actual+=1
	return actual<=MAX_COPIES

func restore(raw:Dictionary)->bool:
	var ids:Dictionary={}
	for id:String in world.entities.list_ids():ids[id]={"category":world.entities.get_entity(id).record.category}
	if not valid_state(raw,ids):return false
	groups=raw.duplicate(true)
	return true
