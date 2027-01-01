extends RefCounted
## A non-damaging contact hold, not a second paralysis or a ride. The
## surrender phase only lasts through actual local combat pressure.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Contact=preload("res://alpha2d/scripts/meadows/meadow_ground_contact_pair.gd")
const Fall=preload("res://alpha2d/scripts/meadows/meadow_knockdown.gd")
const ABILITY:="STRONG_HUG"
const STRUGGLE:=1.2
const SETTLE:=.35
const STRUGGLE_INTERVAL:=.3
const PRESSURE_GRACE:=.6
const PRESSURE_RADIUS:=250.
const PRESSURE_HEIGHT:=64.
const REST:=4.
const AFTER_CALM:=REST
const RECOVERY:=1.5
var world:Node
var runtime:Node
var states:Dictionary={}
var calms:Dictionary={}
signal caught(source_id:String,target_id:String)
signal struggled(target_id:String)
signal surrendered(target_id:String)
signal released(source_id:String,target_id:String,reason:String)

func setup(owner:Node,modules:Node)->void:
	world=owner
	runtime=modules

func _row(source:Body)->Dictionary:
	if not is_instance_valid(source):return {}
	var row:Dictionary=states.get(source.entity_id,{})
	return row if not row.is_empty() and row.body.get_ref()==source else {}

func active(source:Body)->bool:return not _row(source).get("link",{}).is_empty()

func incoming(target:Body)->Body:
	if not is_instance_valid(target):return null
	for id:String in states:
		var row:Dictionary=states[id]
		if not row.link.is_empty() and row.target_ref.get_ref()==target:
			var source:Body=row.body.get_ref()
			if is_instance_valid(source) and world.entities.get_entity(id)==source:return source
	return null

func involved(body:Body)->bool:
	return not states.is_empty() and is_instance_valid(body) and (active(body) or is_instance_valid(incoming(body)))

func calm(body:Body)->bool:
	if calms.is_empty() or not is_instance_valid(body):return false
	var row:Dictionary=calms.get(body.entity_id,{})
	return not row.is_empty() and row.body.get_ref()==body and row.remaining>0.

func blocks_attack(body:Body)->bool:
	return involved(body) or (calm(body) and body.get_parameter("ai_enabled") and body.get_parameter("control_source")=="NONE")

func _luna_ally(source:Body)->bool:
	return source==world.actor or source.companion_owner==world.actor.entity_id or source.relation_to(world.actor) in ["FRIEND","LOYAL","LOVE"]

func _opponent(source:Body,target:Body)->bool:
	return source.relation_to(target)=="HOSTILE" or target.relation_to(source)=="HOSTILE" or source.is_pursuing(target.entity_id) or target.is_pursuing(source.entity_id) or (_luna_ally(source) and target.is_pursuing(world.actor.entity_id))

func _pair_ok(source:Body,target:Body)->bool:
	if not Contact.eligible(world,runtime,source) or not Contact.eligible(world,runtime,target) or source==target or not runtime.active(source,ABILITY) or not source._can_act() or source.root_remaining>0. or Fall.active(source) or not source.can_directly_harm(target.entity_id):return false
	return Contact.clear_pair(source,target)

func can_request(source:Body,target:Body)->bool:
	if not _pair_ok(source,target) or not target._can_act() or not _opponent(source,target) or calm(target) or blocks_attack(source):return false
	if source.world_motion_scale<=0. or target.world_motion_scale<=0. or not world.pause_world.mode.is_empty() or world.history_jump_pending or world.world_clock.superposition_active():return false
	if involved(target) or runtime.grip.active(source) or runtime.grip.active(target) or is_instance_valid(runtime.grip.incoming(source)) or is_instance_valid(runtime.grip.incoming(target)) or runtime.directed.actions.has(source.entity_id) or float(_row(source).get("recovery",0.))>0.:return false
	return source.position.distance_squared_to(target.position)>.0001 and source.position.distance_to(target.position)<=Contact.distance(source,target)+Contact.REACH

func request(source:Body,target:Body)->bool:
	if not can_request(source,target):return false
	if calm(source):_clear_calm(source.entity_id) # an explicitly controlled new action
	var row:=_row(source)
	if row.is_empty():
		row={"body":weakref(source),"recovery":0.,"link":{}}
		states[source.entity_id]=row
	var axis:=target.position.direction_to(source.position)
	row.link={"target":target.entity_id,"scope":source.location_id,"axis":[axis.x,axis.y],"struggle":STRUGGLE,"shake_wait":0.,"settle":SETTLE,"pressure":0.}
	# Suppress only not-yet-released voluntary actions. Actual projectiles
	# already flying and external forces remain real.
	if runtime.directed.actions.has(target.entity_id):runtime.directed._end(target.entity_id)
	_bind(source,target,row)
	if source==world.actor or target==world.actor:
		world.fire.cancel_windup()
		world.reflected_cast.cancel_hold()
		world.click_walk.cancel()
	caught.emit(source.entity_id,target.entity_id)
	return true

func _witness(source:Body,target:Body,row:Dictionary)->void:
	row.target_ref=weakref(target)
	row.source_epoch=source.local_history_epoch
	row.target_epoch=target.local_history_epoch

func _bind(source:Body,target:Body,row:Dictionary)->void:
	_witness(source,target,row)
	for member:Body in [source,target]:
		member.voluntary_motion_block_provider=world._module_holds_motion
		member.set_meta(&"strong_hug_held",true)
		member._stop_active_motion()
	source.set_meta(&"module_aim",source.position.direction_to(target.position))
	target.set_meta(&"module_aim",target.position.direction_to(source.position))

func _unbind(source:Body,target:Body)->void:
	for member:Body in [source,target]:
		if not is_instance_valid(member):continue
		member.remove_meta(&"strong_hug_held")
		member.remove_meta(&"module_aim")
		member.voluntary_motion_block_provider=world._module_holds_motion if not world.spatial.burrow_routes.is_empty() else Callable()

func _clear_link(row:Dictionary)->void:
	row.link={}
	row.erase("target_ref")
	row.erase("source_epoch")
	row.erase("target_epoch")
	row.recovery=RECOVERY

func _set_calm(target:Body,remaining:float)->void:
	if not is_instance_valid(target):return
	calms[target.entity_id]={"body":weakref(target),"remaining":remaining}
	target.set_meta(&"strong_hug_calm",true)

func _clear_calm(id:String)->void:
	if not calms.has(id):return
	var body:Body=calms[id].body.get_ref()
	if is_instance_valid(body):body.remove_meta(&"strong_hug_calm")
	calms.erase(id)

func _release(id:String,reason:String)->void:
	if not states.has(id):return
	var row:Dictionary=states[id]
	if row.link.is_empty():return
	var target_id:String=row.link.target
	var source:Body=row.body.get_ref()
	var target:Body=row.target_ref.get_ref()
	var surrendered_now:bool=row.link.struggle<=0.
	_unbind(source,target)
	_clear_link(row)
	# Exhaustion follows a completed or intentionally released embrace,
	# not an invalid request or an interruption by a portal/death/stasis.
	if reason in ["FIGHT_ENDED","LET_GO"]:
		if surrendered_now and is_instance_valid(target) and target.get_parameter("alive") and target.get_parameter("ai_enabled") and target.get_parameter("control_source")=="NONE":_set_calm(target,AFTER_CALM)
		if is_instance_valid(source) and source.get_parameter("alive"):source.try_fall_asleep(REST,false)
	released.emit(id,target_id,reason)

func release_body(body:Body,reason:String)->void:
	if not is_instance_valid(body):return
	if active(body):_release(body.entity_id,reason)
	var source:=incoming(body)
	if is_instance_valid(source):_release(source.entity_id,reason)

func cancel_all(reason:String)->void:
	for id:String in states.keys():_release(id,reason)

func release_candidate(source:Body,screen:Vector2)->bool:
	var row:=_row(source)
	if row.get("link",{}).is_empty() or not screen.is_finite() or not world.hud.hit(screen).is_empty():return false
	var target:Body=row.target_ref.get_ref()
	return is_instance_valid(target) and world._hack_body_visible(target) and world._hack_pick_rect(target).has_point(screen)

func let_go(source:Body)->bool:
	if not active(source) or not source.accepts_player_input() or source.world_motion_scale<=0. or not world.pause_world.mode.is_empty():return false
	_release(source.entity_id,"LET_GO")
	return true

func _link_ok(source:Body,target:Body,row:Dictionary)->bool:
	return _pair_ok(source,target) and source.location_id==row.link.scope and source.local_history_epoch==row.source_epoch and target.local_history_epoch==row.target_epoch and source.position.distance_to(target.position)<=Contact.distance(source,target)+Contact.REACH+14.

func _close_to(source:Body,other:Body)->bool:
	return is_instance_valid(other) and runtime.living(other) and world.entities.get_entity(other.entity_id)==other and other.location_id==source.location_id and not other.stowed and not other.ghost_phased and not other.vortex_captured and not other.is_queued_for_deletion() and absf(other.motion.elevation-source.motion.elevation)<=PRESSURE_HEIGHT and other.position.distance_to(source.position)<=PRESSURE_RADIUS

func _participants(source:Body,target:Body)->Array[String]:
	var ids:Array[String]=[source.entity_id,target.entity_id]
	if _luna_ally(source) and _close_to(source,world.actor) and world.actor.entity_id not in ids:ids.append(world.actor.entity_id)
	return ids

func _pressure(source:Body,target:Body,pursuing:Array[Body])->bool:
	var participants:=_participants(source,target)
	# Chase is the current resolved ordinary behavior, not a raw HOSTILE
	# field or a different fight elsewhere in the loaded world.
	for other:Body in pursuing:
		if not _close_to(source,other) or other==source or other==target or blocks_attack(other):continue
		var chased:=other.brain.last_target_id
		if chased in participants and other.is_pursuing(chased) and other.can_directly_harm(chased):return true
	# A real accepted directed action or an active damaging grip also
	# represents a clash, even if its owner is personally controlled.
	for action:Dictionary in runtime.directed.actions.values():
		var a:Body=action.source.get_ref()
		var b:Body=action.target.get_ref() if action.target!=null else null
		if _other_action(source,target,a,b,participants):return true
	for row:Dictionary in runtime.grip.states.values():
		if row.link.is_empty():continue
		if _other_action(source,target,row.body.get_ref(),row.target_ref.get_ref(),participants):return true
	return false

func _other_action(source:Body,target:Body,a:Body,b:Body,participants:Array[String])->bool:
	if not _close_to(source,a) or not _close_to(source,b) or a==source or a==target or blocks_attack(a):return false
	return (a.entity_id in participants or b.entity_id in participants) and (a.entity_id not in [source.entity_id,target.entity_id] or b.entity_id not in [source.entity_id,target.entity_id])

func observe_attack(attacker:Body,defender:Body)->void:
	# A new resolved danger ends a post-embrace rest without changing the
	# old relationship card. A third party's hit renews local pressure.
	if is_instance_valid(defender) and calm(defender):_clear_calm(defender.entity_id)
	for id:String in states:
		var row:Dictionary=states[id]
		if row.link.is_empty():continue
		var source:Body=row.body.get_ref()
		var target:Body=row.target_ref.get_ref()
		if not is_instance_valid(source) or not is_instance_valid(target):continue
		var parties:=_participants(source,target)
		if _other_action(source,target,attacker,defender,parties):row.link.pressure=PRESSURE_GRACE

func tick(dt:float,pursuing:Array[Body],ground_bodies:Array[Body])->void:
	if states.is_empty() and calms.is_empty() and pursuing.is_empty():return
	if not is_instance_valid(world) or not world.pause_world.mode.is_empty() or world.history_jump_pending:return
	if world.world_clock.superposition_active() or (is_instance_valid(world.white_void) and world.white_void.active) or (is_instance_valid(world.superposition) and world.superposition.escaping()):
		cancel_all("META_TRANSIT")
		return
	for id:String in calms.keys():
		var row:Dictionary=calms[id]
		var body:Body=row.body.get_ref()
		if not is_instance_valid(body) or world.entities.get_entity(id)!=body or not body.get_parameter("alive"):
			_clear_calm(id)
			continue
		if not body.stowed and body.magic_stasis_remaining<=0. and not body.has_meta(&"temporal_discrete"):
			row.remaining=maxf(0.,float(row.remaining)-dt*body.motion_time_scale())
		if row.remaining<=0.:_clear_calm(id)
	for id:String in states.keys():
		var row:Dictionary=states[id]
		var source:Body=row.body.get_ref()
		if not is_instance_valid(source) or world.entities.get_entity(id)!=source:
			if not row.link.is_empty():_release(id,"REMOVED")
			states.erase(id)
			continue
		var own_step:=dt*source.motion_time_scale()
		if row.link.is_empty():
			if not source.stowed and source.magic_stasis_remaining<=0. and not source.has_meta(&"temporal_discrete"):row.recovery=maxf(0.,float(row.recovery)-own_step)
			if row.recovery<=0.:states.erase(id)
			continue
		var target:Body=row.target_ref.get_ref()
		if not _link_ok(source,target,row):
			_release(id,"SEPARATED")
			continue
		var step:=minf(own_step,dt*target.motion_time_scale())
		if step<=0.:continue
		var link:Dictionary=row.link
		if not Contact.follow(world,source,target,Vector2(link.axis[0],link.axis[1]),step):
			_release(id,"OBSTRUCTED")
			continue
		target.set_meta(&"module_aim",target.position.direction_to(source.position))
		var touching:=source.position.distance_to(target.position)<=Contact.distance(source,target)+2.
		if link.struggle>0.:
			if touching:
				# A hostile physical contact can evoke the defender's real
				# passive reaction (e.g. paralysis of the attacker), but
				# the hug itself neither hurts nor paralyzes its target.
				if is_equal_approx(float(link.struggle),STRUGGLE):
					runtime.respond_to_attack(source,target)
					if row.link.is_empty() or not _link_ok(source,target,row):
						_release(id,"DEFENSE")
						continue
				link.struggle=maxf(0.,float(link.struggle)-step)
				link.shake_wait=maxf(0.,float(link.shake_wait)-step)
				if link.struggle>.000001 and link.shake_wait<=.000001 and target._can_act():
					# Visible movement is a small genuine lateral impulse.
					# No random escape roll, health loss or paralysis.
					var away:=source.position.direction_to(target.position)
					var sign_axis:float=1. if ceili(float(link.struggle)/STRUGGLE_INTERVAL)%2==0 else -1.
					target.apply_impulse(away.orthogonal()*sign_axis*(18.*target._total_mass()))
					link.shake_wait=STRUGGLE_INTERVAL
					struggled.emit(target.entity_id)
				if link.struggle<=.000001:
					link.struggle=0.
					link.shake_wait=0.
					surrendered.emit(target.entity_id)
		else:
			if touching:link.settle=maxf(0.,float(link.settle)-step)
		if _pressure(source,target,pursuing):link.pressure=PRESSURE_GRACE
		else:link.pressure=maxf(0.,float(link.pressure)-step)
		# No arbitrary combat-duration timeout: after the brief physical
		# surrender, only actual local pressure keeps the embrace going.
		if link.struggle<=0. and link.settle<=0. and link.pressure<=0.:_release(id,"FIGHT_ENDED")
	for body:Body in pursuing:
		if not is_instance_valid(body) or body.brain.last_resolved_mode not in ["CHASE","ATTACK"] or body.brain.last_target_id.is_empty() or blocks_attack(body) or not runtime.active(body,ABILITY):continue
		if not body.is_pursuing(body.brain.last_target_id):continue
		var prey:=world.entities.get_entity(body.brain.last_target_id) as Body
		if is_instance_valid(prey):request(body,prey)
	# A loyal companion can intercept the actual attacker's approach to
	# Luna instead of needing to rewrite its own FOLLOW as CHASE. The
	# ordinary threatened bearer can also defend itself. Reuse the
	# existing contact pass and only inspect bodies for real pursuit.
	var allies:Array[Body]=[]
	var allies_reviewed:=false
	for threat:Body in pursuing:
		if not is_instance_valid(threat) or blocks_attack(threat) or not threat.is_pursuing(threat.brain.last_target_id):continue
		var prey:=world.entities.get_entity(threat.brain.last_target_id) as Body
		if not is_instance_valid(prey) or not threat.can_directly_harm(prey.entity_id):continue
		if prey.get_parameter("ai_enabled") and prey.get_parameter("control_source")=="NONE" and runtime.active(prey,ABILITY) and request(prey,threat):continue
		if prey!=world.actor:continue
		if not allies_reviewed:
			allies_reviewed=true
			for candidate:Body in ground_bodies:
				if is_instance_valid(candidate) and candidate!=prey and candidate.location_id==prey.location_id and candidate.get_parameter("ai_enabled") and candidate.get_parameter("control_source")=="NONE" and runtime.active(candidate,ABILITY) and _luna_ally(candidate):allies.append(candidate)
		for ally:Body in allies:
			if ally==threat or ally.location_id!=threat.location_id or ally.position.distance_to(threat.position)>Contact.distance(ally,threat)+Contact.REACH:continue
			if request(ally,threat):break

func snapshot()->Dictionary:
	var saved:Dictionary={}
	var calm_rows:Dictionary={}
	for id:String in states:
		var row:Dictionary=states[id]
		var source:Body=row.body.get_ref()
		if not is_instance_valid(source) or world.entities.get_entity(id)!=source:continue
		var link:Dictionary=row.link.duplicate(true)
		var recovery:float=row.recovery
		if not link.is_empty() and not _link_ok(source,row.target_ref.get_ref(),row):
			link={}
			recovery=RECOVERY
		saved[id]={"recovery":recovery,"link":link}
	for id:String in calms:
		var body:Body=calms[id].body.get_ref()
		if is_instance_valid(body) and world.entities.get_entity(id)==body and body.get_parameter("alive"):calm_rows[id]=calms[id].remaining
	return {"states":saved,"calms":calm_rows}

static func valid_state(raw:Variant,ids:Dictionary,marks:Variant,grip:Variant)->bool:
	if not raw is Dictionary or not marks is Dictionary or not grip is Dictionary:return false
	if raw.is_empty():return true # older profile
	if raw.size()!=2 or not raw.get("states") is Dictionary or not raw.get("calms") is Dictionary or raw.states.size()>ids.size() or raw.calms.size()>ids.size():return false
	var paired:Dictionary={}
	# Grip already passed its own validator: no body can be in two pairs.
	for id in grip:
		var link:Dictionary=grip[id].link
		if not link.is_empty():
			paired[id]=true
			paired[link.target]=true
	for id in raw.states:
		if not id is String or not ids.has(id) or ids[id].get("category") in Contact.LIVING_EXCLUSIONS:return false
		var row:Variant=raw.states[id]
		if not row is Dictionary or row.size()!=2 or not Contact.number(row.get("recovery"),0.,RECOVERY) or not row.get("link") is Dictionary:return false
		var link:Dictionary=row.link
		if link.is_empty():continue
		if row.recovery!=0. or link.size()!=7 or not link.keys().all(func(k):return k in ["target","scope","axis","struggle","shake_wait","settle","pressure"]):return false
		if not link.get("target") is String or not ids.has(link.target) or link.target==id or paired.has(id) or paired.has(link.target) or raw.calms.has(id) or raw.calms.has(link.target):return false
		var source:Dictionary=ids[id]
		var target:Dictionary=ids[link.target]
		if not Contact.saved_body(source) or not Contact.saved_body(target) or not Contact.saved_module(source,marks,ABILITY) or not link.get("scope") is String or link.scope.is_empty() or link.scope!=source.get("location_id") or link.scope!=target.get("location_id"):return false
		for member:Dictionary in ids.values():
			var attachment:Variant=member.get("attachment",{})
			if not attachment is Dictionary or attachment.get("carrier_id","") in [id,link.target]:return false
		if not link.get("axis") is Array or link.axis.size()!=2 or not link.axis.all(func(n):return Contact.number(n,-1.,1.)) or absf(Vector2(link.axis[0],link.axis[1]).length()-1.)>.01:return false
		if not Contact.number(link.get("struggle"),0.,STRUGGLE) or not Contact.number(link.get("shake_wait"),0.,STRUGGLE_INTERVAL) or not Contact.number(link.get("settle"),0.,SETTLE) or not Contact.number(link.get("pressure"),0.,PRESSURE_GRACE):return false
		if link.struggle>0. and not is_equal_approx(float(link.settle),SETTLE) or link.struggle==0. and link.shake_wait!=0.:return false
		if not Contact.number(source.motion.get("elevation"),-1000.,1000.) or not Contact.number(target.motion.get("elevation"),-1000.,1000.) or absf(float(source.motion.elevation)-float(target.motion.elevation))>4.:return false
		var sr:=Contact.saved_radius(source)
		var tr:=Contact.saved_radius(target)
		var sp:=Contact.saved_position(source)
		var tp:=Contact.saved_position(target)
		if sr<=0. or tr<=0. or not sp.is_finite() or not tp.is_finite() or sp.distance_to(tp)>sr+tr+Contact.GAP+Contact.REACH+14.:return false
		if source.life.get("asleep",false) or not Contact.number(source.get("paralysis",0.),0.,0.):return false
		paired[id]=true
		paired[link.target]=true
	for id in raw.calms:
		if not id is String or not ids.has(id) or ids[id].get("category") in Contact.LIVING_EXCLUSIONS or not ids[id].get("life") is Dictionary or ids[id].life.get("alive")!=true or not Contact.number(raw.calms[id],.000001,AFTER_CALM):return false
	return true

func clear_runtime()->void:
	for row:Dictionary in states.values():
		if not row.link.is_empty():_unbind(row.body.get_ref(),row.target_ref.get_ref())
	states.clear()
	for id:String in calms.keys():_clear_calm(id)

func restore(raw:Dictionary)->void:
	clear_runtime()
	for id:String in raw.get("calms",{}):_set_calm(world.entities.get_entity(id),float(raw.calms[id]))
	for id:String in raw.get("states",{}):
		var source:Body=world.entities.get_entity(id)
		var row:Dictionary=raw.states[id].duplicate(true)
		row.body=weakref(source)
		states[id]=row
		if row.link.is_empty():continue
		var target:Body=world.entities.get_entity(row.link.target)
		_witness(source,target,row)
		if not _link_ok(source,target,row):
			_clear_link(row)
			continue
		_bind(source,target,row)
