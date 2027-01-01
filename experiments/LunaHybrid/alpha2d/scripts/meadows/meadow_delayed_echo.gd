extends RefCounted
## Physical "echo" drives for authored situations. A source emits intentions,
## not world coordinates; each follower has its own persistent time offset,
## body, collision, and movement limits. Birth is an explicit transaction,
## never a side effect of a replayed command.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Named=preload("res://alpha2d/scripts/meadows/meadow_named_hero_body.gd")
const Registry=preload("res://alpha2d/scripts/meadows/meadow_named_heroes.gd")
const MIN_DELAY:=.5
const MAX_DELAY:=1.5
const MAX_GROUPS:=4
const MAX_FOLLOWERS:=12
const MAX_EVENTS:=512
var groups:Dictionary={}

func _body(w:Node,id:String)->Body:
	return w.entities.get_entity(id) as Body

func _owner(id:String)->String:
	for source:String in groups:
		if source==id or groups[source].followers.has(id):return source
	return ""

func _eligible(body:Body)->bool:
	return is_instance_valid(body) and body.get_parameter("alive") and not body.stowed

func _follower_available(body:Body,source:Body)->bool:
	return body is Named and _eligible(body) and body!=source and body.location_id==source.location_id and body.get_parameter("ai_enabled") and body.get_parameter("control_source")=="NONE" and body.mirror_source_id.is_empty() and body.companion_owner.is_empty() and body._ordinary_wander_available()

func start(w:Node,source_id:String,followers:Dictionary)->bool:
	if groups.size()>=MAX_GROUPS or followers.is_empty() or followers.size()>MAX_FOLLOWERS or not _owner(source_id).is_empty():return false
	var source:=_body(w,source_id)
	if not _eligible(source):return false
	for id:Variant in followers:
		if not id is String or not _owner(id).is_empty() or not _follower_available(_body(w,id),source):return false
		if not _number(followers[id],MIN_DELAY,MAX_DELAY):return false
	var heading:=source.direction.limit_length() if source._can_act() else Vector2.ZERO
	var run:=_running(source)
	var group:Dictionary={"clock":0.,"last":[heading.x,heading.y,run],"pending_jump":false,"events":[[0.,heading.x,heading.y,run,false]],"followers":{}}
	for id:String in followers:
		group.followers[id]={"delay":float(followers[id]),"until":-MAX_DELAY}
		(_body(w,id) as Named).set_echo_drive(Vector2.ZERO,false)
	groups[source_id]=group
	_bind(source,source_id)
	return true

func attach(w:Node,source_id:String,follower_id:String,delay:=-1.)->bool:
	if not groups.has(source_id) or not _owner(follower_id).is_empty():return false
	var source:=_body(w,source_id)
	var f:=_body(w,follower_id)
	var group:Dictionary=groups[source_id]
	if not _eligible(source) or not _follower_available(f,source) or group.followers.size()>=MAX_FOLLOWERS:return false
	if delay<0.:delay=MIN_DELAY+float(posmod(follower_id.hash(),1001))/1000.
	if not _number(delay,MIN_DELAY,MAX_DELAY):return false
	# A newborn follower starts listening now. Archived jump events are
	# not executed at birth; it waits for the full selected time offset.
	group.followers[follower_id]={"delay":delay,"until":float(group.clock)}
	(f as Named).set_echo_drive(Vector2.ZERO,false)
	return true

# Scripted copy birth. Search nearby on real dry support, then instantiate
# one separate named body, copy its safe physical values and bind its
# individual delay. Failure rolls back just the newly created identity.
func spawn_copy(w:Node,source_id:String,delay:=-1.)->String:
	var source:=_body(w,source_id) as Named
	if not _eligible(source) or not source.motion.grounded or source.is_attached() or source.has_passenger() or not source._can_act() or not source._ordinary_wander_available():return ""
	if delay!=-1. and not _number(delay,MIN_DELAY,MAX_DELAY):return ""
	var owner:=_owner(source_id)
	if not owner.is_empty() and owner!=source_id:return ""
	if groups.has(source_id):
		if groups[source_id].followers.size()>=MAX_FOLLOWERS:return ""
	elif groups.size()>=MAX_GROUPS:return ""
	if w.entities.count_live()>=w._entity_limit():return ""
	var key:=Registry.key_for(source.record.category)
	var id:String=w._next_named_copy_id(source)
	if key.is_empty() or id.is_empty():return ""
	if delay<0.:delay=MIN_DELAY+float(posmod(id.hash(),1001))/1000.
	var start:=posmod(id.hash(),8)
	var spacing:=maxf(42.,source.foot_radius()*2.+10.)
	for ring:float in [1.,1.5,2.]:
		for i in 8:
			var radius:=spacing*ring
			var point:=source.position+Vector2.from_angle(float(posmod(start+i,8))*PI/4.)*radius
			# The preflight tests the full, actual source-size footprint and
			# straight approach, including every other body, not the default
			# spawn radius of a miniature.
			var height:float=source.motion.elevation
			if w._entity_location(point)!=source.location_id or not w._can_drop_at(source,point,height,radius+.1,source):continue
			var copy:=w.spawn_named_hero(key,point,height,id) as Named
			if not is_instance_valid(copy):continue
			var accepted:=true
			for field:String in Registry.FIELDS+["color"]:
				if not copy.set_parameter(field,source.get_parameter(field)):
					accepted=false
					break
			if accepted:
				accepted=attach(w,source_id,id,delay) if groups.has(source_id) else start(w,source_id,{id:delay})
			if accepted:return id
			w.fire.untrack_body(copy)
			w.entities.unregister_entity(id)
			copy.free()
	return ""

func _running(body:Body)->bool:
	return body.sprinting or (body is Named and body.meeting_run)

func _bind(body:Body,id:String)->void:
	var cb:=_source_jumped.bind(id)
	if not body.jumped.is_connected(cb):body.jumped.connect(cb)

func _source_jumped(id:String)->void:
	if groups.has(id):groups[id].pending_jump=true

func _clear_follower(w:Node,id:String)->void:
	var f:=_body(w,id)
	if f is Named:f.clear_echo_drive()

func stop(w:Node,source_id:String)->void:
	if not groups.has(source_id):return
	var group:Dictionary=groups[source_id]
	for id:String in group.followers:_clear_follower(w,id)
	var source:=_body(w,source_id)
	var cb:=_source_jumped.bind(source_id)
	if is_instance_valid(source) and source.jumped.is_connected(cb):source.jumped.disconnect(cb)
	groups.erase(source_id)

func tick(w:Node,dt:float)->void:
	if not is_finite(dt) or dt<=0.:return
	for id:String in groups.keys():
		var g:Dictionary=groups[id]
		var source:=_body(w,id)
		if not _eligible(source):
			stop(w,id)
			continue
		g.clock=float(g.clock)+dt
		var heading:=source.direction.limit_length() if source._can_act() and not source.is_attached() else Vector2.ZERO
		var run:=_running(source) and not heading.is_zero_approx()
		var old:=Vector2(g.last[0],g.last[1])
		if not old.is_equal_approx(heading) or run!=g.last[2] or g.pending_jump:
			g.events.append([g.clock,heading.x,heading.y,run,bool(g.pending_jump)])
			g.last=[heading.x,heading.y,run]
		g.pending_jump=false
		# Retain a baseline event plus bounded recent events. Already matured
		# events never replay twice even after save, restore or tempo changes.
		var lower:float=float(g.clock)-MAX_DELAY-.12
		while g.events.size()>1 and float(g.events[1][0])<lower:g.events.pop_front()
		if g.events.size()>MAX_EVENTS:
			stop(w,id)
			continue
		for follower_id:String in g.followers.keys():
			var f:=_body(w,follower_id) as Named
			if not _follower_available(f,source):
				_clear_follower(w,follower_id)
				g.followers.erase(follower_id)
				continue
			_drive(f,g,g.followers[follower_id],true)
		if g.followers.is_empty():stop(w,id)

func _drive(body:Named,group:Dictionary,follower:Dictionary,execute_jump:bool)->void:
	var due:float=float(group.clock)-float(follower.delay)
	var until:float=float(follower.until)
	# If born at time T, the previous cursor T is greater than due until
	# the full delay has elapsed.
	if due<until:
		body.set_echo_drive(Vector2.ZERO,false)
		return
	var move:=Vector2.ZERO
	var run:=false
	var jump:=false
	for event:Array in group.events:
		if float(event[0])>due+0.000001:break
		move=Vector2(event[1],event[2])
		run=bool(event[3])
		if float(event[0])>until+0.000001 and event[4]:jump=true
	body.set_echo_drive(move,run)
	if execute_jump:
		if jump and body.motion.grounded and body._can_act() and not body.is_attached():body.jump()
		follower.until=maxf(until,due)

func snapshot()->Dictionary:
	return groups.duplicate(true)

static func _number(x:Variant,lo:float,hi:float)->bool:
	return (x is int or x is float) and is_finite(float(x)) and float(x)>=lo and float(x)<=hi

static func valid_state(raw:Variant,rows:Variant)->bool:
	if not raw is Dictionary or raw.size()>MAX_GROUPS or not rows is Array:return false
	var ids:Dictionary={}
	for row:Variant in rows:
		if row is Dictionary and row.get("id") is String:ids[row.id]=str(row.get("category",""))
	var used:Dictionary={}
	for id:Variant in raw:
		if not id is String or not ids.has(id) or used.has(id):return false
		used[id]=true
		var g:Variant=raw[id]
		if not g is Dictionary or g.size()!=5 or not _number(g.get("clock"),0.,1.0e9) or not g.get("pending_jump") is bool or not g.get("followers") is Dictionary:return false
		if g.followers.is_empty() or g.followers.size()>MAX_FOLLOWERS:return false
		var last:Variant=g.get("last")
		if not last is Array or last.size()!=3 or not _number(last[0],-1.,1.) or not _number(last[1],-1.,1.) or Vector2(last[0],last[1]).length()>1.001 or not last[2] is bool:return false
		if not g.get("events") is Array or g.events.is_empty() or g.events.size()>MAX_EVENTS:return false
		var previous:=-1.
		for e:Variant in g.events:
			if not e is Array or e.size()!=5 or not _number(e[0],0.,float(g.clock)) or float(e[0])<=previous:return false
			previous=float(e[0])
			if not _number(e[1],-1.,1.) or not _number(e[2],-1.,1.) or Vector2(e[1],e[2]).length()>1.001 or not e[3] is bool or not e[4] is bool:return false
		var tail:Array=g.events.back()
		if tail[1]!=last[0] or tail[2]!=last[1] or tail[3]!=last[2]:return false
		for follower_id:Variant in g.followers:
			if not follower_id is String or not ids.has(follower_id) or not ids[follower_id].begins_with("hero_") or used.has(follower_id):return false
			used[follower_id]=true
			var f:Variant=g.followers[follower_id]
			if not f is Dictionary or f.size()!=2 or not _number(f.get("delay"),MIN_DELAY,MAX_DELAY) or not _number(f.get("until"),-MAX_DELAY,float(g.clock)):return false
	return true

func restore(w:Node,raw:Dictionary)->void:
	for id:String in groups.keys():stop(w,id)
	groups=raw.duplicate(true)
	for id:String in groups:
		var source:=_body(w,id)
		if is_instance_valid(source):_bind(source,id)
		var g:Dictionary=groups[id]
		for follower:String in g.followers:
			var body:=_body(w,follower) as Named
			if is_instance_valid(body):_drive(body,g,g.followers[follower],false)
