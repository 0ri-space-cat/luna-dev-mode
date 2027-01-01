extends RefCounted
## A carrier chooses its own underground route; riding is not a request.
## The saved random cursor and readiness belong to the carrier, not its token.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://alpha2d/scripts/meadows/meadow_travel.gd")
const Fall=preload("res://alpha2d/scripts/meadows/meadow_knockdown.gd")
const ABILITY:="BURROW"
const WINDUP:=.35
const RETRY:=.25
const MAX_DELAY:=120.
const MAX_RNG:=2147483647
var world:Node
var modules:Node
var states:Dictionary={}
signal ready_to_burrow(identity:String)
signal burrow_started(identity:String)
signal burrow_arrived(identity:String,from:String,to:String)
signal burrow_interrupted(identity:String)

func setup(owner:Node,runtime:Node)->void:
	world=owner
	modules=runtime

func _new_state(body:Body)->Dictionary:
	# A private saved sequence avoids a new roll on boarding, save/reload
	# or unrelated effects consuming the global random stream.
	var seed_value:=1+posmod(randi(),MAX_RNG-1)
	return {"body":weakref(body),"remaining":0.,"rng":seed_value,"signaled":false,"source":"","choice":-1,"windup":0.,"retry":0.}

func _draw(row:Dictionary)->int:
	row.rng=(int(row.rng)*48271)%MAX_RNG
	return row.rng

func remaining(body:Body)->float:
	var row:Dictionary=states.get(body.entity_id,{})
	return float(row.remaining) if not row.is_empty() and row.body.get_ref()==body else 0.

func winding(body:Body)->bool:
	var row:Dictionary=states.get(body.entity_id,{})
	return not row.is_empty() and row.body.get_ref()==body and row.windup>0. and row.source==body.location_id and _eligible(body) and (not _companion(body) or body.has_rider())

# A ready companion already near Luna waits there instead of wandering
# off. Normal loyalty/companion following still brings it from farther away;
# hostile/afraid relations and direct control retain their own ordinary drive.
func holds_voluntary_motion(body:Body)->bool:
	if winding(body):return true
	var row:Dictionary=states.get(body.entity_id,{})
	return not row.is_empty() and row.body.get_ref()==body and row.remaining<=0. and world.spatial.burrow_routes.has(body.location_id) and _eligible(body) and _companion(body) and not body.has_rider() and not body.accepts_player_input() and body.relation_to(world.actor) in ["NEUTRAL","FRIEND","LOYAL"] and body.location_id==world.actor.location_id and body.position.distance_to(world.actor.position)<110.

func _companion(body:Body)->bool:
	return body.companion_owner==world.actor.entity_id or body.relation_to(world.actor)=="LOYAL" or body.get_meta(world.utility_artifacts.TAMA_CARED,false)

func _eligible(body:Body)->bool:
	if body.has_meta(&"strong_hug_held") or not modules.active(body,ABILITY) or not body._can_act() or not body.motion.grounded or body.is_attached() or body.is_squeezed() or body.root_remaining>0. or Fall.active(body):return false
	if body.world_motion_scale<=0. or body.location_id!=world._entity_location(body.position) or not body._is_dry(body.position,body.motion.elevation) or not body.motion._has_support(body.position,body.motion.elevation,world._decks,true):return false
	if body.has_passenger() and (not body.has_rider() or body._rider!=world.actor):return false
	for member:Body in body.map_travelers():
		if world.entities.get_entity(member.entity_id)!=member or member.location_id!=body.location_id or member.is_queued_for_deletion() or member.stowed or member.ghost_phased or member.vortex_captured or member.sink_remaining>0. or member.magic_stasis_remaining>0. or member.is_squeezed() or member.has_meta(&"temporal_discrete") or member.has_meta(&"antimemetic_fixed") or not member.get_parameter("alive"):return false
	return true

func _interrupt(body:Body,row:Dictionary)->void:
	if row.windup>0.:
		row.windup=0.
		burrow_interrupted.emit(body.entity_id)

func _clear_choice(body:Body,row:Dictionary)->void:
	_interrupt(body,row)
	row.source=""
	row.choice=-1
	row.retry=0.

func tick(dt:float)->void:
	if not is_instance_valid(world) or world.spatial.burrow_routes.is_empty() or not world.pause_world.mode.is_empty():return
	# Iterate over a stable live snapshot: a successful route may cause
	# region activation and registry notifications.
	for id:String in states.keys():
		var old:Dictionary=states[id]
		var live:Body=old.body.get_ref()
		if not is_instance_valid(live) or world.entities.get_entity(id)!=live:states.erase(id)
	for candidate:Node in world.entities.live_entities_in_order():
		var body:=candidate as Body
		if not is_instance_valid(body):continue
		var route:Dictionary=world.spatial.burrow_routes.get(body.location_id,{})
		var row:Dictionary=states.get(body.entity_id,{})
		if row.is_empty():
			if route.is_empty() or not modules.active(body,ABILITY):continue
			row=_new_state(body)
			states[body.entity_id]=row
		if body.stowed or body.magic_stasis_remaining>0. or body.has_meta(&"temporal_discrete"):
			_interrupt(body,row)
			continue
		var elapsed:float=(world.world_clock.luna_delta(dt) if body==world.actor else world.world_clock.sim_delta(dt))*body.local_time_scale()
		if elapsed<=0.:continue
		if row.remaining>0.:
			row.remaining=maxf(0.,float(row.remaining)-elapsed)
			if row.remaining>0.:continue
		if row.source!="" and row.source!=body.location_id:_clear_choice(body,row)
		if route.is_empty() or not _eligible(body):
			_interrupt(body,row)
			continue
		if world.history_jump_pending or world.world_clock.superposition_active() or not world._profile_quiet(false,false,false,true) or world.luna_door.in_room or world.utility_artifacts.portals.takes_input():
			_interrupt(body,row)
			continue
		if _companion(body) and not body.has_rider():
			_interrupt(body,row)
			if not row.signaled and body.location_id==world.actor.location_id and body.position.distance_to(world.actor.position)<110.:
				row.signaled=true
				ready_to_burrow.emit(body.entity_id)
			continue
		# Do not choose a different exit because the rider dismounts,
		# the chosen landing is occupied, or a pause interrupts windup.
		if row.choice<0:
			var ticket:=_draw(row)%int(route.total)
			for i in route.exits.size():
				ticket-=int(route.exits[i].weight)
				if ticket<0:
					row.choice=i
					break
			row.source=body.location_id
		# Occupied landing retries are bounded, without drawing a new
		# route or starting another full recovery. Windup only validates
		# the destination at its start and its actual commit.
		if row.retry>0.:
			row.retry=maxf(0.,float(row.retry)-elapsed)
			if row.retry>0.:continue
		var committing:bool=row.windup>0.
		if committing:
			row.windup=maxf(0.,float(row.windup)-elapsed)
			if row.windup>0.:continue
		var exit:Dictionary=route.exits[int(row.choice)]
		var entry:Dictionary=world.spatial.resolve_entry(world.route,exit.address,world.access.avatar_access_level,exit.entry)
		if not entry.get("ok",false) or world.spatial.is_abyss_at(exit.address,entry.position):
			row.retry=RETRY
			if committing:burrow_interrupted.emit(body.entity_id)
			continue
		if not committing:
			if Travel.group_arrival(world,body,entry.position,entry.height,exit.address).is_empty():
				row.retry=RETRY
				continue
			row.windup=WINDUP
			burrow_started.emit(body.entity_id)
			continue
		var origin:=body.location_id
		if not Travel.place_group(world,body,entry.position,entry.height,exit.address):
			row.retry=RETRY
			burrow_interrupted.emit(body.entity_id)
			continue
		var delay:Vector2=route.delay
		row.remaining=lerpf(delay.x,delay.y,float(_draw(row))/float(MAX_RNG))
		row.signaled=false
		row.choice=-1
		row.source=""
		row.retry=0.
		burrow_arrived.emit(body.entity_id,origin,exit.address)

func snapshot()->Dictionary:
	var result:Dictionary={}
	for id:String in states:
		var row:Dictionary=states[id]
		var body:Body=row.body.get_ref()
		if not is_instance_valid(body) or world.entities.get_entity(id)!=body:continue
		var saved:=row.duplicate()
		saved.erase("body")
		result[id]=saved
	return result

static func valid_state(raw:Variant,ids:Dictionary,routes:Dictionary)->bool:
	if not raw is Dictionary or raw.size()>ids.size():return false
	for id in raw:
		if not id is String or not ids.has(id):return false
		if ids[id].get("category") in ["item","food","drink","potion","tool","prop","fridge","monolith","tree"]:return false
		var row:Variant=raw[id]
		if not row is Dictionary or row.size()!=7 or not row.keys().all(func(k):return k in ["remaining","rng","signaled","source","choice","windup","retry"]):return false
		for field:String in ["remaining","rng","choice","windup","retry"]:
			if not (row.get(field) is int or row.get(field) is float) or not is_finite(float(row[field])):return false
		if row.remaining<0. or row.remaining>MAX_DELAY or row.windup<0. or row.windup>WINDUP or row.retry<0. or row.retry>RETRY or row.windup>0. and row.retry>0. or row.rng<1 or row.rng>=MAX_RNG or row.rng!=floorf(row.rng) or row.choice!=floorf(row.choice):return false
		if not row.signaled is bool or not row.source is String:return false
		if row.source.is_empty():
			if row.choice!=-1 or row.windup!=0. or row.retry!=0.:return false
		elif not routes.has(row.source) or row.choice<0 or row.choice>=routes[row.source].exits.size() or row.remaining>0.:return false
	return true

func restore(raw:Dictionary)->void:
	states.clear()
	for id:String in raw:
		var row:Dictionary=raw[id].duplicate()
		row.body=weakref(world.entities.get_entity(id))
		states[id]=row
