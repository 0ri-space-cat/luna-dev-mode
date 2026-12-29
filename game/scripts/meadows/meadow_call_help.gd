extends RefCounted
## A finite local cohort of actual same-species bodies. It is not a
## repeated summon that clones a module, resets a pet or deletes a body.
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Contact=preload("res://scripts/meadows/meadow_ground_contact_pair.gd")
const Hue=preload("res://scripts/meadows/remote_fox_palette.gd")
const Turtle=preload("res://scripts/meadows/turtle_coat_profile.gd")
const ABILITY:="CALL_FOR_HELP"
const PREFIX:="HELP_"
const COUNT:=6
const SONG:=.60
const GRACE:=1.5
const REST:=3.
const RADIUS:=245.
const HEIGHT:=48.
const RETURN_GAP:=17.
const COLORS:=[0,1,2,4,6,8]
# Only these approved bodies currently have a complete ordinary Meadow
# factory and six native coat palettes. New authored forms extend this
# port; a self stamp must not clone Luna or invent a new species.
const FORMS:={"fox":{"label":"Лисичка","size":1.,"speed":.9},"turtle":{"label":"Черепашка","size":.8,"speed":.4}}
var world:Node
var runtime:Node
var groups:Dictionary={}
var running:Dictionary={}
var serial:=0
var bindings:Dictionary={}
var directives:Dictionary={}
var singers:Dictionary={}
signal started(source_id:String,ward_id:String)
signal assembled(source_id:String,helper_ids:Array)
signal dispersing(source_id:String)
signal finished(scope:String,kind:String)

static func supports_species(kind:String)->bool:return FORMS.has(kind)
func setup(owner:Node,modules:Node)->void:
	world=owner
	runtime=modules

func _key(scope:String,kind:String)->String:return scope+"|"+kind
func _body(id:String)->Body:return world.entities.get_entity(id) as Body
func _local(body:Body,scope:String)->bool:
	return runtime.living(body) and world.entities.get_entity(body.entity_id)==body and not body.stowed and not body.ghost_phased and not body.vortex_captured and not body.is_queued_for_deletion() and body.location_id==scope and world._entity_location(body.position)==scope

func _loyal(body:Body)->bool:
	return body.companion_owner==world.actor.entity_id or body.relation_to(world.actor)=="LOYAL"

func _eligible_source(source:Body,ward:Body)->bool:
	if not is_instance_valid(source) or not is_instance_valid(ward) or not supports_species(source.record.category) or not runtime.active(source,ABILITY):return false
	if not source.get_parameter("ai_enabled") and not source.accepts_player_input():return false
	if not Contact.eligible(world,runtime,source) or not source._can_act() or source.root_remaining>0. or source.world_motion_scale<=0. or runtime.hug.involved(source):return false
	if source.location_id not in world.route.locations or not _local(ward,source.location_id):return false
	return ward==source or (ward==world.actor and _loyal(source) and source.position.distance_to(ward.position)<=RADIUS)

func _close_threat(ward:Body,threat:Body)->bool:
	return is_instance_valid(ward) and is_instance_valid(threat) and threat!=ward and _local(threat,ward.location_id) and threat.can_directly_harm(ward.entity_id) and absf(ward.motion.elevation-threat.motion.elevation)<=HEIGHT and ward.position.distance_to(threat.position)<=RADIUS and Body.segment_clears_walls(Vector3(ward.position.x,ward.position.y,ward.motion.elevation+ward.body_height()*.5),Vector3(threat.position.x,threat.position.y,threat.motion.elevation+threat.body_height()*.5),ward.walls)

func _round()->Dictionary:
	return {"phase":"IDLE","source":"","ward":"","threat":"","song":0.,"lease":0.,"cooldown":0.,"participants":[]}

func _sing(source:Body)->void:
	singers[source.entity_id]=weakref(source)
	source.set_meta(&"help_call_singing",true)

func _silence(id:String)->void:
	if not singers.has(id):return
	var body:Body=singers[id].get_ref()
	if is_instance_valid(body):body.remove_meta(&"help_call_singing")
	singers.erase(id)

func _start(source:Body,ward:Body,threat:Body)->bool:
	if not is_instance_valid(source):return false
	var key:=_key(source.location_id,source.record.category)
	if running.has(key):return false
	if not _eligible_source(source,ward) or not _close_threat(ward,threat) or source==threat or not world.pause_world.mode.is_empty() or world.history_jump_pending or world.world_clock.superposition_active():return false
	# A participant with a separately installed card cannot recursively
	# call a second cohort during its current commitment.
	if bindings.has(source.entity_id) or singers.has(source.entity_id):return false
	var kind:String=source.record.category
	if not groups.has(key):
		groups[key]={"scope":source.location_id,"kind":kind,"members":[],"round":_round()}
	var group:Dictionary=groups[key]
	var row:Dictionary=group.round
	if row.phase!="IDLE" or row.cooldown>0.:return false
	# A deleted member reserves its slot. A captured/controlled member is
	# not recalled; but the ordinary available bodies may still answer.
	if group.members.size()>=COUNT:
		var usable:=false
		for member:Dictionary in group.members:
			if _helper_available(_body(member.id),group.scope) and member.id not in [source.entity_id,ward.entity_id,threat.entity_id]:
				usable=true
				break
		if not usable:return false
	group.round=_round()
	row=group.round
	row.phase="CALL"
	row.source=source.entity_id
	row.ward=ward.entity_id
	row.threat=threat.entity_id
	row.song=SONG
	row.lease=GRACE
	running[key]=true
	_sing(source)
	started.emit(row.source,row.ward)
	return true

# No arbitrary "danger nearby" bit. A confirmed ordinary directed hit
# may start one call, even if the enemy has no CHASE brain. A sustained
# actual pursuit renews the same local pressure in tick().
func observe_attack(attacker:Body,defender:Body)->void:
	if not is_instance_valid(defender):return
	if running.is_empty() and defender!=world.actor and not runtime.active(defender,ABILITY):return
	if not _close_threat(defender,attacker) or not _local(defender,defender.location_id):return
	for key:String in running:
		var row:Dictionary=groups[key].round
		if row.phase not in ["CALL","GUARD"]:continue
		var source:=_body(row.source)
		if not _local(source,groups[key].scope) or not runtime.active(source,ABILITY):continue
		if defender.entity_id==row.source or defender.entity_id==row.ward or (defender==world.actor and _loyal(source) and source.position.distance_to(defender.position)<=RADIUS):
			row.ward=defender.entity_id
			row.threat=attacker.entity_id
			row.lease=GRACE
	if runtime.active(defender,ABILITY):_start(defender,defender,attacker)
	if defender!=world.actor:return
	# Rare actual attack event, not an extra per-frame registry scan.
	for candidate:Node in world.entities.live_entities_in_order():
		var ally:=candidate as Body
		if is_instance_valid(ally) and ally!=defender and ally!=attacker and runtime.active(ally,ABILITY) and _loyal(ally):_start(ally,defender,attacker)

func _helper_available(body:Body,scope:String)->bool:
	return _local(body,scope) and body.get_parameter("ai_enabled") and body.get_parameter("control_source")=="NONE" and body.get_parameter("behavior_mode") in ["WANDER","AUTO"] and body.get_parameter("luna_relation")=="NEUTRAL" and body.companion_owner.is_empty() and not body.is_attached() and not body.has_passenger() and not body._personal_directed_relation() and not (body.ecological_social_provider.is_valid() and body.ecological_social_provider!=directive_for)

func _bind(body:Body)->void:
	bindings[body.entity_id]=weakref(body)
	body.ecological_social_provider=directive_for

func _unbind(id:String)->void:
	if bindings.has(id):
		var body:Body=bindings[id].get_ref()
		if is_instance_valid(body) and body.ecological_social_provider==directive_for:
			body.ecological_social_provider=Callable()
			body._ecological_social_directive()
		bindings.erase(id)
	directives.erase(id)

func directive_for(body:Body)->Dictionary:
	if not bindings.has(body.entity_id) or bindings[body.entity_id].get_ref()!=body:return {}
	return directives.get(body.entity_id,{})

func _set_point(body:Body,point:Vector2,target:String)->void:
	if not bindings.has(body.entity_id):_bind(body)
	directives[body.entity_id]={"mode":"GUARD","target":target,"point":point}
	# A registered ecological guard affects only the existing autonomous
	# movement law, never the saved relationships or AI controls.

func _safe_spawn(source:Body,point:Vector2,size:float)->bool:
	if not point.is_finite() or not world.spatial.contains(point) or world._entity_location(point)!=source.location_id:return false
	var height:=source.motion.elevation
	var radius:=Body.FOOT_RADIUS*size
	if not source.motion._has_support(point,height,world._decks,true) or not source._is_dry(point,height) or not world.native_perimeter_clear(point,height,radius,true) or not Body.clears_walls(point,height,radius,source.walls,Body.BODY_HEIGHT*size):return false
	# Real contiguous walking support and wall line, not merely a
	# playable endpoint across a water hole or remote level.
	var distance:=source.position.distance_to(point)
	var slices:=maxi(1,ceili(distance/16.))
	for i in range(1,slices+1):
		var p:=source.position.lerp(point,float(i)/float(slices))
		if world._entity_location(p)!=source.location_id or not source.motion._has_support(p,height,world._decks,true) or not source._is_dry(p,height) or not world.native_perimeter_clear(p,height,radius,true) or not Body.clears_walls(p,height,radius,source.walls,Body.BODY_HEIGHT*size):return false
	for candidate:Node in world.entities.live_entities_in_order():
		var other:=candidate as Body
		if other==null or other.stowed or other.location_id!=source.location_id or height>=other.motion.elevation+other.body_height() or other.motion.elevation>=height+Body.BODY_HEIGHT*size:continue
		if other.position.distance_to(point)<other.foot_radius()+radius+3.:return false
	return true

func _spawn_point(source:Body,slot:int,size:float,threat:Body)->Vector2:
	var toward:=source.position.direction_to(threat.position) if is_instance_valid(threat) else Vector2.RIGHT
	if toward.is_zero_approx():toward=Vector2.RIGHT
	var base:=toward.angle()+PI+TAU*slot/COUNT
	for radius:float in [145.,185.,220.,112.]:
		for offset:float in [0.,.26,-.26,.52,-.52,PI/2.,-PI/2.]:
			var point:=source.position+Vector2.from_angle(base+offset)*radius
			if _safe_spawn(source,point,size):return point
	return Vector2.INF

func _assemble(group:Dictionary,source:Body,ward:Body,threat:Body)->void:
	var row:Dictionary=group.round
	var form:Dictionary=FORMS[group.kind]
	# At most six lifetime seats per authored region/species. If a body
	# is caught, relocated, or removed, never create a replacement clone.
	for slot in range(group.members.size(),COUNT):
		if serial>=1000000 or world.entities.count_live()>=world._entity_limit():break
		var point:=_spawn_point(source,slot,float(form.size),threat)
		if not point.is_finite():break
		var id:=PREFIX+str(serial+1)
		if world.entities.get_entity(id)!=null:break
		var color_index:int=COLORS[slot]
		var coat:=Hue.palette_id(color_index) if group.kind=="fox" else Turtle.SPECTRUM[color_index]
		var path:Array=[point,point,point]
		for i in [1,2]:
			var candidate:=point+Vector2(40,0) if i==1 else point+Vector2(16,28)
			if _safe_spawn(source,candidate,float(form.size)):path[i]=candidate
		var body:Body=world.utility_artifacts.summons.create_ordinary(group.kind,form.label,id,path,source.motion.elevation,float(form.size),float(form.speed),coat)
		if not is_instance_valid(body):break
		# New arrivals are ordinary unowned bodies with no transferred
		# modules. Reject a future malformed factory before committing
		# the seat, rather than producing a bank-recursion exploit.
		if body.uses_module(ABILITY) or not body.record.get_component("ABILITY_SET").get("instances",{}).is_empty():
			world.utility_artifacts.summons._discard(body)
			break
		serial+=1
		group.members.append({"id":id,"home":[point.x,point.y],"height":body.motion.elevation})
	row.participants=[]
	for member:Dictionary in group.members:
		var body:=_body(member.id)
		if member.id not in [row.source,row.ward,row.threat] and _helper_available(body,group.scope):
			row.participants.append(member.id)
			_bind(body)
	_silence(row.source)
	row.song=0.
	if row.participants.is_empty():
		_end(group)
		return
	row.phase="GUARD"
	_guard(group,ward,threat)
	assembled.emit(row.source,row.participants.duplicate())

func _valid_guard_point(body:Body,ward:Body,point:Vector2)->bool:
	return world._entity_location(point)==ward.location_id and body.motion._has_support(point,ward.motion.elevation,world._decks,true) and body._is_dry(point,ward.motion.elevation) and world.native_perimeter_clear(point,ward.motion.elevation,body.foot_radius(),true) and body.fits_walls_at(point,ward.motion.elevation,body.foot_radius())

func _guard_point(body:Body,ward:Body,threat:Body,slot:int)->Vector2:
	var toward:=ward.position.direction_to(threat.position)
	if toward.is_zero_approx():toward=Vector2.RIGHT
	# Once the attacker is near, the ordinary guard drive brings kin
	# into its physical flanks. They really occupy the approach and
	# push through the existing native contact solver; no invented HP
	# hit or teleport. Avoid standing inside the protected body.
	if ward.position.distance_to(threat.position)<115.:
		var contact_radius:=maxf(2.,body.foot_radius()+threat.foot_radius()-9.)
		var side_angle:float=(float(slot)-2.5)*.81
		for offset:float in [0.,.36,-.36,.72,-.72]:
			var heading:=(-toward).rotated(side_angle+offset)
			var point:=threat.position+heading*contact_radius
			if point.distance_to(ward.position)>=ward.foot_radius()+body.foot_radius()+4. and _valid_guard_point(body,ward,point):return point
	var angle:float=(float(slot)-2.5)*.49
	var radius:=ward.foot_radius()+body.foot_radius()+24.+(float(slot%2)*18.)
	for offset:float in [0.,.40,-.40,.8,-.8,PI]:
		var point:=ward.position+toward.rotated(angle+offset)*radius
		if _valid_guard_point(body,ward,point):return point
	return body.position

func _guard(group:Dictionary,ward:Body,threat:Body)->void:
	var row:Dictionary=group.round
	for id:String in row.participants.duplicate():
		var body:=_body(id)
		if not _helper_available(body,group.scope) or id==ward.entity_id or id==threat.entity_id:
			_unbind(id)
			row.participants.erase(id)
			continue
		var index:int=group.members.find_custom(func(member):return member.id==id)
		_set_point(body,_guard_point(body,ward,threat,index),row.threat)

func _retreat(group:Dictionary)->void:
	var row:Dictionary=group.round
	_silence(row.source)
	row.phase="RETREAT"
	row.song=0.
	row.lease=0.
	row.ward=""
	row.threat=""
	dispersing.emit(row.source)
	_return(group)

func _return(group:Dictionary)->void:
	var row:Dictionary=group.round
	for id:String in row.participants.duplicate():
		var body:=_body(id)
		var index:int=group.members.find_custom(func(member):return member.id==id)
		var member:Dictionary=group.members[index]
		var point:=Vector2(member.home[0],member.home[1])
		if not _helper_available(body,group.scope) or (body.position.distance_to(point)<=RETURN_GAP and absf(body.motion.elevation-float(member.height))<=4.):
			_unbind(id)
			row.participants.erase(id)
			continue
		_set_point(body,point,id)
	if row.participants.is_empty():_end(group)

func _end(group:Dictionary)->void:
	var row:Dictionary=group.round
	_silence(row.source)
	for id:String in row.participants:_unbind(id)
	group.round=_round()
	group.round.cooldown=REST
	finished.emit(group.scope,group.kind)

func _best_threat(ward:Body,pursuing:Array[Body])->Body:
	var best:Body=null
	var distance:=INF
	for threat:Body in pursuing:
		if not is_instance_valid(threat) or threat.brain.last_target_id!=ward.entity_id or not threat.is_pursuing(ward.entity_id) or runtime.hug.blocks_attack(threat) or not _close_threat(ward,threat):continue
		var gap:=ward.position.distance_squared_to(threat.position)
		if gap<distance:
			distance=gap
			best=threat
	return best

func tick(dt:float,pursuing:Array[Body],ground:Array[Body])->void:
	if running.is_empty() and pursuing.is_empty():return
	if not world.pause_world.mode.is_empty() or world.history_jump_pending:return
	if world.world_clock.superposition_active() or (is_instance_valid(world.white_void) and world.white_void.active) or (is_instance_valid(world.superposition) and world.superposition.escaping()):return
	for key:String in running.keys():
		var group:Dictionary=groups[key]
		var row:Dictionary=group.round
		if row.phase=="IDLE":
			row.cooldown=maxf(0.,float(row.cooldown)-world.world_clock.sim_delta(dt))
			if row.cooldown<=0.:running.erase(key)
			continue
		if row.phase=="RETREAT":
			_return(group)
			continue
		var source:=_body(row.source)
		var ward:=_body(row.ward)
		if not _local(source,group.scope) or not runtime.active(source,ABILITY) or not _local(ward,group.scope) or (ward!=source and (ward!=world.actor or not _loyal(source) or source.position.distance_to(ward.position)>RADIUS)):
			_retreat(group)
			continue
		var step:=dt*source.motion_time_scale()
		if step<=0.:continue
		var target:=_best_threat(ward,pursuing)
		# Preserve an ongoing real encounter when the other protected
		# individual becomes the target; never start a second army.
		if not is_instance_valid(target):
			var alternate:Body=source if ward!=source else (world.actor if _loyal(source) and _local(world.actor,group.scope) and source.position.distance_to(world.actor.position)<=RADIUS else null)
			if is_instance_valid(alternate) and alternate!=ward:
				target=_best_threat(alternate,pursuing)
				if is_instance_valid(target):
					ward=alternate
					row.ward=ward.entity_id
		if is_instance_valid(target):
			row.threat=target.entity_id
			row.lease=GRACE
		else:
			row.lease=maxf(0.,float(row.lease)-step)
			target=_body(row.threat)
		if row.lease<=0. or not _close_threat(ward,target):
			_retreat(group)
			continue
		if row.phase=="CALL":
			if not _eligible_source(source,ward):
				_retreat(group)
				continue
			row.song=maxf(0.,float(row.song)-step)
			if row.song<=0.:_assemble(group,source,ward,target)
		else:
			_guard(group,ward,target)
			if row.participants.is_empty():_end(group)
	var allies_reviewed:=false
	var allies:Array[Body]=[]
	for threat:Body in pursuing:
		if not is_instance_valid(threat) or threat.brain.last_target_id.is_empty():continue
		var ward:=_body(threat.brain.last_target_id)
		if not is_instance_valid(ward):continue
		# A world with no CALL_FOR_HELP donor incurs no additional wall
		# traces or resolved-intent queries on unrelated ordinary chases.
		if ward!=world.actor:
			if not supports_species(ward.record.category) or not runtime.active(ward,ABILITY) or running.has(_key(ward.location_id,ward.record.category)):continue
			if not runtime.hug.blocks_attack(threat) and threat.is_pursuing(ward.entity_id):_start(ward,ward,threat)
			continue
		if not allies_reviewed:
			allies_reviewed=true
			for candidate:Body in ground:
				if candidate!=ward and supports_species(candidate.record.category) and runtime.active(candidate,ABILITY) and _loyal(candidate) and not running.has(_key(candidate.location_id,candidate.record.category)):allies.append(candidate)
		if allies.is_empty() or runtime.hug.blocks_attack(threat) or not threat.is_pursuing(ward.entity_id):continue
		for ally:Body in allies:
			if ally!=threat:_start(ally,ward,threat)

func snapshot()->Dictionary:
	if groups.is_empty():return {}
	var copy:Dictionary=groups.duplicate(true)
	for key:String in copy:
		var group:Dictionary=copy[key]
		var row:Dictionary=group.round
		if row.phase=="IDLE":continue
		row.participants=row.participants.filter(func(id):return id not in [row.source,row.ward,row.threat] and _helper_available(_body(id),group.scope))
		var source:=_body(row.source)
		var ward:=_body(row.ward)
		var threat:=_body(row.threat)
		if row.phase in ["CALL","GUARD"] and (not _local(source,group.scope) or not runtime.active(source,ABILITY) or not _local(ward,group.scope) or not _local(threat,group.scope) or row.lease<=0. or (ward!=source and (ward!=world.actor or not _loyal(source)))):
			row.phase="RETREAT"
			row.song=0.
			row.lease=0.
			row.ward=""
			row.threat=""
		if row.phase in ["RETREAT","GUARD"] and row.participants.is_empty():
			group.round=_round()
			group.round.cooldown=REST
	return {"serial":serial,"groups":copy}

static func _integer(value:Variant,lo:int,hi:int)->bool:
	return Contact.number(value,float(lo),float(hi)) and floorf(float(value))==float(value)

static func _member_id(id:Variant,limit:int)->bool:
	if not id is String or not id.begins_with(PREFIX):return false
	var suffix:String=id.trim_prefix(PREFIX)
	return suffix.is_valid_int() and suffix.to_int()>0 and suffix.to_int()<=limit and suffix==str(suffix.to_int())

static func _saved_local(ids:Dictionary,id:String,scope:String)->bool:
	return ids.has(id) and ids[id].get("location_id")==scope and ids[id].get("category") not in Contact.LIVING_EXCLUSIONS and not ids[id].get("stowed",true) and ids[id].get("life") is Dictionary and ids[id].life.get("alive")==true

static func valid_state(raw:Variant,ids:Dictionary,marks:Variant,w:Node,active_hero:String)->bool:
	if not raw is Dictionary or not marks is Dictionary:return false
	if raw.is_empty():
		for id in ids:
			if id.begins_with(PREFIX):return false
		return true
	if raw.size()!=2 or not _integer(raw.get("serial"),0,1000000) or not raw.get("groups") is Dictionary:return false
	if raw.groups.size()>w.route.locations.size()*FORMS.size():return false
	var known:Dictionary={}
	var committed:Dictionary={}
	for key in raw.groups:
		var group:Variant=raw.groups[key]
		if not key is String or not group is Dictionary or group.size()!=4 or not group.get("scope") is String or not w.route.locations.has(group.scope) or not group.get("kind") is String or not supports_species(group.kind) or key!=group.scope+"|"+group.kind or not group.get("members") is Array or group.members.size()>COUNT or not group.get("round") is Dictionary:return false
		var members:Dictionary={}
		for member:Variant in group.members:
			if not member is Dictionary or member.size()!=3 or not _member_id(member.get("id"),int(raw.serial)) or known.has(member.id) or not member.get("home") is Array or member.home.size()!=2 or not member.home.all(func(n):return Contact.number(n,-10000.,10000.)) or not Contact.number(member.get("height"),-1000.,1000.):return false
			var home:=Vector2(member.home[0],member.home[1])
			if not w.spatial.contains(home) or w._entity_location(home)!=group.scope:return false
			if ids.has(member.id) and ids[member.id].get("category")!=group.kind:return false
			members[member.id]=true
			known[member.id]=true
		var row:Dictionary=group.round
		if row.size()!=8 or not row.get("phase") is String or row.phase not in ["IDLE","CALL","GUARD","RETREAT"] or not row.get("source") is String or not row.get("ward") is String or not row.get("threat") is String or not Contact.number(row.get("song"),0.,SONG) or not Contact.number(row.get("lease"),0.,GRACE) or not Contact.number(row.get("cooldown"),0.,REST) or not row.get("participants") is Array or row.participants.size()>COUNT:return false
		if row.phase=="IDLE":
			if row.source!="" or row.ward!="" or row.threat!="" or row.song!=0. or row.lease!=0. or not row.participants.is_empty():return false
			continue
		if row.cooldown!=0. or row.source.is_empty() or row.source.length()>96 or not row.source.is_valid_identifier():return false
		if row.phase=="RETREAT":
			if row.ward!="" or row.threat!="" or row.song!=0. or row.lease!=0. or row.participants.is_empty():return false
		else:
			if committed.has(row.source) or not _saved_local(ids,row.source,group.scope) or ids[row.source].category!=group.kind or not Contact.saved_module(ids[row.source],marks,ABILITY) or not _saved_local(ids,row.ward,group.scope) or not _saved_local(ids,row.threat,group.scope) or row.threat in [row.source,row.ward] or (row.ward!=row.source and (row.ward!=active_hero or ids[row.ward].category!="player")) or row.lease<=0.:return false
			committed[row.source]=true
			if row.phase=="CALL" and (row.song<=0. or not row.participants.is_empty()):return false
			if row.phase=="GUARD" and (row.song!=0. or row.participants.is_empty()):return false
		for id:Variant in row.participants:
			if not id is String or not members.has(id) or committed.has(id) or not _saved_local(ids,id,group.scope) or id in [row.source,row.ward,row.threat]:return false
			committed[id]=true
	for id in ids:
		if id.begins_with(PREFIX) and not known.has(id):return false
	return true

func clear_runtime()->void:
	for id:String in singers.keys():_silence(id)
	for id:String in bindings.keys():_unbind(id)
	groups.clear()
	running.clear()
	serial=0

func restore(raw:Dictionary)->void:
	clear_runtime()
	serial=int(raw.get("serial",0))
	groups=raw.get("groups",{}).duplicate(true)
	for key:String in groups:
		var group:Dictionary=groups[key]
		var row:Dictionary=group.round
		if row.phase=="IDLE":
			if row.cooldown>0.:running[key]=true
			continue
		running[key]=true
		if row.phase=="CALL":
			var source:=_body(row.source)
			if _eligible_source(source,_body(row.ward)):_sing(source)
			else:_retreat(group)
		elif row.phase=="GUARD":
			var ward:=_body(row.ward)
			var threat:=_body(row.threat)
			if not _local(ward,group.scope) or not _local(threat,group.scope):_retreat(group)
			else:_guard(group,ward,threat)
		else:_return(group)
