extends RefCounted
## Episode bank plans ordinary physical actions. No spawned punchline,
## teleport, hidden access grant, permanent emotion or fabricated scene.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const KINDS:Array[String]=["FOX_NAP","GIANT_DONUT","LIGHT_SECRET","TREE_REFUGE","FAR_BANK","SOLO_NAP"]
const PACK_RADIUS:=125.0
const SEARCH_RADIUS:=320.0
const INVALID:=Vector2.INF
var world:Node
var recent:Array[String]=[]
var mode:=""
var outcome:=""
var target:=INVALID
var donut_id:=""
var gate:Dictionary={}
var refuge:Dictionary={}
var _refuge_air:=false
var route_points:=PackedVector2Array()
var route_height:=0.0
var route_location:=""
var _route_index:=0
var failed:Array[String]=[]
var _attempts:Dictionary={}
var prefer_authored:=false
var _next_scan:=0.0
var _refresh:=0.0
var _last:=INVALID
var _stuck:=0.0

func setup(owner:Node)->void:world=owner

func begin(rng:RandomNumberGenerator)->void:
	mode=""
	outcome=""
	target=INVALID
	donut_id=""
	gate={}
	refuge={}
	_refuge_air=false
	route_points.clear()
	_route_index=0
	route_location=""
	failed.clear()
	_attempts.clear()
	prefer_authored=rng.randf()<.5
	_next_scan=.15
	_refresh=0.0
	_last=INVALID
	_stuck=0.0

func snapshot()->Dictionary:return {"recent":recent.duplicate()}

static func valid_state(data:Variant)->bool:
	if not data is Dictionary or not data.keys().all(func(k):return k=="recent"):return false
	var list:Variant=data.get("recent",[])
	if not list is Array or list.size()>3:return false
	return list.all(func(id):return id is String and id in KINDS)

func restore(data:Variant)->bool:
	if not valid_state(data):return false
	recent.assign(data.get("recent",[]))
	mode=""
	outcome=""
	return true

func complete(controller)->void:
	# Report only something that is actually still true at the return.
	var actor:Body=controller.subject
	if outcome=="FOX_NAP":
		var sleeping:=_foxes(actor,actor.position,PACK_RADIUS).filter(func(body):return body.get_parameter("asleep"))
		if sleeping.size()<2 or not actor.get_parameter("asleep"):
			outcome="SOLO_NAP" if actor.get_parameter("asleep") else ""
	elif outcome=="GIANT_DONUT":
		var donut:Body=world.entities.get_entity(donut_id)
		if not is_instance_valid(donut) or donut.stowed or donut.location_id!=actor.location_id or float(donut.get_parameter("size"))<1.4 or donut.position.distance_to(actor.position)>240.0:outcome=""
	elif outcome=="FAR_BANK":
		if route_points.is_empty() or actor.location_id!=route_location or not actor.motion.grounded or not is_equal_approx(actor.motion.elevation,route_height) or actor.position.distance_to(route_points[-1])>32.0:outcome=""
	elif outcome=="TREE_REFUGE":
		if refuge.is_empty() or not actor.motion.grounded or not is_equal_approx(actor.motion.elevation,float(refuge.height)):outcome=""
	elif outcome=="SOLO_NAP" and not actor.get_parameter("asleep"):outcome=""
	if outcome.is_empty():_nap(controller,false)
	if outcome.is_empty():return
	recent.push_front(outcome)
	while recent.size()>3:recent.pop_back()

func _is_safe(actor:Body,point:Vector2,height:float,clearance:=5.0)->bool:
	if not world.utility_artifacts.portals._arrival_safe(actor,point,height,1.0,clearance,actor.location_id):return false
	if not world.utility_artifacts.antimemetic.safe_recovery_point(point,actor.location_id):return false
	for id:String in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if not is_instance_valid(body) or body==actor or body.stowed or not body.get_parameter("alive") or body.location_id!=actor.location_id:continue
		if body.position.distance_to(point)>180.0 or absf(body.motion.elevation-height)>50.0:continue
		if body.is_pursuing(actor.entity_id) or body.get_parameter("luna_relation")=="HOSTILE":return false
	return true

func _foxes(actor:Body,center:Vector2,radius:float)->Array[Body]:
	var list:Array[Body]=[]
	for id:String in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if not is_instance_valid(body) or body.record.category!="fox" or body.location_id!=actor.location_id:continue
		if body.stowed or body.is_attached() or body.has_passenger() or not body.get_parameter("alive") or not body.motion.grounded:continue
		if not body.get_parameter("ai_enabled") or body.get_parameter("control_source")!="NONE":continue
		if body.get_parameter("luna_relation") not in ["NEUTRAL","FRIEND","LOYAL"] or body.is_pursuing(actor.entity_id):continue
		if absf(body.motion.elevation-actor.motion.elevation)>.1 or body.position.distance_to(center)>radius:continue
		list.append(body)
	return list

func _fox_plan(controller)->Dictionary:
	var actor:Body=controller.subject
	var nearby:=_foxes(actor,actor.position,SEARCH_RADIUS)
	if nearby.size()<2:return {}
	if _foxes(actor,actor.position,100.0).size()>=2 and _is_safe(actor,actor.position,actor.motion.elevation,0.0):
		return {"kind":"FOX_NAP","point":actor.position}
	nearby.sort_custom(func(a:Body,b:Body):return a.position.distance_squared_to(actor.position)<b.position.distance_squared_to(actor.position))
	if nearby.size()>8:nearby.resize(8)
	var best:Dictionary={}
	var distance:=INF
	for i in nearby.size():
		for j in range(i+1,nearby.size()):
			var a:=nearby[i]
			var b:=nearby[j]
			if a.position.distance_to(b.position)>PACK_RADIUS*1.6:continue
			var center:=a.position.lerp(b.position,.5)
			for offset:Vector2 in [Vector2.ZERO,Vector2(45,0),Vector2(-45,0),Vector2(0,40),Vector2(0,-40),Vector2(55,40),Vector2(-55,40)]:
				var p:=center+offset
				var gap:=actor.position.distance_to(p)
				var spread:=maxf(p.distance_to(a.position),p.distance_to(b.position))
				var score:=gap+spread*2.0
				if score>=distance or gap>SEARCH_RADIUS or spread>PACK_RADIUS:continue
				if not _is_safe(actor,p,actor.motion.elevation) or not controller._dry_path(p):continue
				best={"kind":"FOX_NAP","point":p}
				distance=score
	return best

func _valid_donut(body:Body,actor:Body)->bool:
	return is_instance_valid(body) and body.record.category=="food" and world.hud.instance_item_art.get(body.entity_id,world.hud.ITEM_ART.get(body.entity_id,""))=="donut" \
		and not body.stowed and not body.is_attached() and body.motion.grounded and body.location_id==actor.location_id \
		and absf(body.motion.elevation-actor.motion.elevation)<.1 and float(body.get_parameter("size"))<1.4

func _donut_plan(controller)->Dictionary:
	var actor:Body=controller.subject
	if not world.projection.carried or world.access.wand_mode not in ["PLAYFUL","DEVELOPER"]:return {}
	var best:Dictionary={}
	var distance:=INF
	for id:String in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if not _valid_donut(body,actor) or body.position.distance_to(actor.position)>SEARCH_RADIUS:continue
		# Stand well clear of the actual enlarged geometry but inside wand reach.
		for i in 12:
			var p:=body.position+Vector2.from_angle(TAU*i/12.0)*132.0
			var gap:=actor.position.distance_to(p)
			if gap>=distance or gap>SEARCH_RADIUS or not _is_safe(actor,p,actor.motion.elevation) or not controller._dry_path(p):continue
			best={"kind":"GIANT_DONUT","point":p,"id":id}
			distance=gap
	return best

func _secret_plan(controller)->Dictionary:
	var actor:Body=controller.subject
	var best:Dictionary={}
	var distance:=220.0
	for candidate:Dictionary in world.spatial.gates_for(actor.location_id):
		if candidate.forward!="LIGHT_SECRET" or not is_equal_approx(float(candidate.height),actor.motion.elevation):continue
		var gap:=actor.position.distance_to(candidate.point)
		if gap>=distance or not controller._dry_path(candidate.point):continue
		if not world.route.resolve_door(candidate.door,world.access.avatar_access_level,candidate.entry).get("ok",false):continue
		best={"kind":"LIGHT_SECRET","point":candidate.point,"gate":candidate}
		distance=gap
	return best

# Walking a declared route is not permission to teleport to its endpoint.
# Every leg must have continuous, permanent, actual support at the actor's
# height, including the turns of a concave hidden bridge.
func _route_leg_safe(actor:Body,from:Vector2,to:Vector2,height:float)->bool:
	if actor.motion._support_exit(from,to,actor.surfaces)<1.0:return false
	var count:=maxi(1,ceili(from.distance_to(to)/7.0))
	for i in range(count+1):
		var p:=from.lerp(to,float(i)/count)
		if not actor.motion._has_support(p,height,actor.surfaces,true) or not actor._is_dry(p,height) or not actor.fits_walls_at(p,height,actor.foot_radius()):return false
	return true

func _far_bank_plan(controller)->Dictionary:
	var actor:Body=controller.subject
	var best:Dictionary={}
	var distance:=200.0
	for candidate:Dictionary in world.spatial.forward_paths_for(actor.location_id):
		var height:float=candidate.height
		var points:PackedVector2Array=candidate.points
		if not is_equal_approx(height,actor.motion.elevation) or points.size()<2:continue
		var gap:=actor.position.distance_to(points[0])
		if gap>=distance or not controller._dry_path(points[0]) or not _route_leg_safe(actor,actor.position,points[0],height):continue
		if not _is_safe(actor,points[-1],height):continue
		var valid:=true
		for i in range(1,points.size()):
			if not _route_leg_safe(actor,points[i-1],points[i],height):
				valid=false
				break
		if not valid:continue
		best={"kind":"FAR_BANK","point":points[0],"route":points,"height":height,"location":actor.location_id}
		distance=gap
	return best

func _far_bank_drive(controller,dt:float)->Dictionary:
	var actor:Body=controller.subject
	if route_points.is_empty() or actor.location_id!=route_location or not actor.motion.grounded or not is_equal_approx(actor.motion.elevation,route_height):
		_fail()
		return {}
	while _route_index<route_points.size() and actor.position.distance_to(route_points[_route_index])<=5.0:
		_route_index+=1
	if _route_index==route_points.size():
		if _is_safe(actor,actor.position,route_height,0.0):
			outcome="FAR_BANK"
			return {"drive":Vector2.ZERO}
		_fail()
		return {}
	var next:=route_points[_route_index]
	_stuck=_stuck+dt if actor.position.distance_to(_last)<.02 else 0.0
	_last=actor.position
	if controller.remaining<.7 or _stuck>1.0 or not _route_leg_safe(actor,actor.position,next,route_height):
		_fail()
		return {}
	if not controller._dry_path(next):return {"drive":Vector2.ZERO}
	# Correct the usual projected Y gait and approach the turning point
	# gently so we don't cut through the invisible inside corner.
	var offset:=next-actor.position
	return {"drive":Vector2(offset.x,offset.y/.72).normalized()*minf(1.0,offset.length()/18.0)}

func _threat_near(actor:Body)->bool:
	for id:String in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if not is_instance_valid(body) or body==actor or body.stowed or not body.get_parameter("alive") or body.location_id!=actor.location_id:continue
		if body.position.distance_to(actor.position)>180.0 or absf(body.motion.elevation-actor.motion.elevation)>24.0:continue
		if body.is_pursuing(actor.entity_id) or (body.get_parameter("luna_relation")=="HOSTILE" and body.get_parameter("ai_enabled")):return true
	return false

func _refuge_plan(controller)->Dictionary:
	var actor:Body=controller.subject
	if not actor.motion.grounded or not _threat_near(actor):return {}
	var best:Dictionary={}
	var distance:=200.0
	for candidate:Dictionary in world.spatial.forward_refuges_for(actor.location_id):
		if not is_equal_approx(float(candidate.approach_height),actor.motion.elevation):continue
		var gap:=actor.position.distance_to(candidate.approach)
		if gap>=distance or not controller._dry_path(candidate.approach):continue
		if not world.utility_artifacts.portals._arrival_safe(actor,candidate.perch,candidate.height,1.0,4.0,actor.location_id):continue
		best=candidate
		distance=gap
	return best

func _refuge_drive(controller,dt:float)->Dictionary:
	var actor:Body=controller.subject
	var top:float=refuge.height
	var point:Vector2=refuge.perch
	if _refuge_air:
		if actor.motion.grounded:
			if is_equal_approx(actor.motion.elevation,top) and actor.position.distance_to(point)<38.0:
				outcome="TREE_REFUGE"
				return {"drive":Vector2.ZERO}
			_fail()
			return {}
		# Wait until our actual feet clear the high support, then direct
		# ordinary airborne movement. No setting position or elevation.
		if actor.motion.elevation<top+.5:return {"drive":Vector2.ZERO}
		var delta:=point-actor.position
		if delta.length()<6.0:return {"drive":Vector2.ZERO}
		return {"drive":Vector2(delta.x,delta.y/.72).normalized()*minf(1.0,delta.length()/12.0)}
	if controller.remaining<2.0 or not actor.motion.grounded or not is_equal_approx(actor.motion.elevation,float(refuge.approach_height)):
		_fail()
		return {}
	var approach:Vector2=refuge.approach
	if actor.position.distance_to(approach)<=7.0:
		actor.jump()
		if actor.motion.grounded:
			_fail()
			return {}
		_refuge_air=true
		return {"drive":Vector2.ZERO}
	_stuck=_stuck+dt if actor.position.distance_to(_last)<.02 else 0.0
	_last=actor.position
	if _stuck>.85 or not controller._dry_path(approach):
		_fail()
		return {}
	return {"drive":actor._approach_on_support(approach,5.0,true)}

func _choose(controller)->void:
	# A real nearby threat takes precedence over comic editing.
	if "TREE_REFUGE" not in failed:
		var candidate:=_refuge_plan(controller)
		if not candidate.is_empty():
			mode="TREE_REFUGE"
			_attempts[mode]=int(_attempts.get(mode,0))+1
			refuge=candidate
			_refuge_air=false
			_last=controller.subject.position
			_stuck=0.0
			return
	var authored:Array[Dictionary]=[]
	var procedural:Array[Dictionary]=[]
	if "FOX_NAP" not in failed:authored.append(_fox_plan(controller))
	if "LIGHT_SECRET" not in failed:authored.append(_secret_plan(controller))
	if "FAR_BANK" not in failed:authored.append(_far_bank_plan(controller))
	if "GIANT_DONUT" not in failed:procedural.append(_donut_plan(controller))
	authored=authored.filter(func(row):return not row.is_empty())
	procedural=procedural.filter(func(row):return not row.is_empty())
	var candidates:=authored if prefer_authored else procedural
	if candidates.is_empty():candidates=procedural if prefer_authored else authored
	if candidates.is_empty():return
	var fresh:Array[Dictionary]=candidates.filter(func(row):return row.kind not in recent)
	if not fresh.is_empty():candidates=fresh
	else:
		var alternatives:Array[Dictionary]=authored+procedural
		alternatives=alternatives.filter(func(row):return row.kind not in recent)
		if not alternatives.is_empty():candidates=alternatives
	var plan:Dictionary=candidates[controller._rng.randi_range(0,candidates.size()-1)]
	mode=plan.kind
	_attempts[mode]=int(_attempts.get(mode,0))+1
	target=plan.point
	donut_id=plan.get("id","")
	gate=plan.get("gate",{})
	if mode=="FAR_BANK":
		route_points=plan.route.duplicate()
		route_location=plan.location
		route_height=plan.height
		_route_index=0
	_refresh=0.0
	_last=controller.subject.position
	_stuck=0.0
	if mode=="LIGHT_SECRET":
		controller._gate=gate.duplicate(true)
		controller.goal=gate.point
		controller._previous=controller.subject.position
		controller._stuck=0.0
		controller._rest=0.0
		controller._tried_gate=true

func _fail()->void:
	if not mode.is_empty() and int(_attempts.get(mode,0))>=3 and mode not in failed:failed.append(mode)
	_next_scan=world.utility_artifacts.time_forward.elapsed_world+1.25
	mode=""
	target=INVALID
	donut_id=""
	gate={}
	refuge={}
	_refuge_air=false
	route_points.clear()
	_route_index=0
	route_location=""

func gate_arrived(kind:String)->void:
	if kind=="LIGHT_SECRET" and mode=="LIGHT_SECRET":
		outcome="LIGHT_SECRET"
		mode=""
		gate={}

func gate_failed()->void:
	if mode=="LIGHT_SECRET":_fail()

func _nap(controller,with_foxes:bool)->bool:
	var actor:Body=controller.subject
	if not actor._can_act() or not actor.motion.grounded or not _is_safe(actor,actor.position,actor.motion.elevation,0.0):return false
	var friends:Array[Body]=[]
	if with_foxes:friends=_foxes(actor,actor.position,PACK_RADIUS)
	if with_foxes:
		friends=friends.filter(func(body):return body.can_fall_asleep())
		if friends.size()<2:return false
	# Timers retain their own ordinary world/body speed. Leave a short
	# wakeable rest after the player returns even at slow/fast Hourglass pace.
	var pace:float=world.world_clock.scale()
	var duration:float=controller.remaining*world.world_clock.luna_scale()/pace*actor.local_time_scale()+3.0
	if not actor.try_fall_asleep(duration,true):return false
	var sleeping:=0
	for friend:Body in friends:
		if friend.get_parameter("asleep") or friend.try_fall_asleep(controller.remaining*friend.local_time_scale()+6.0,true):sleeping+=1
	outcome="FOX_NAP" if with_foxes and sleeping>=2 else "SOLO_NAP"
	return true

func _enlarge(controller)->bool:
	var actor:Body=controller.subject
	var body:Body=world.entities.get_entity(donut_id)
	if not _valid_donut(body,actor) or not world.projection.carried:return false
	var before:float=body.get_parameter("size")
	for size:float in [2.0,1.8,1.6]:
		if size<before*1.5 or not body.can_set_size(size):continue
		# Luna uses her actual carried wand and ordinary authorized mutation,
		# not an episode-only bypass. Same target and physical scale as a player edit.
		var ok:bool=world.request_wand_parameter_edit(body.entity_id,"size",size)
		if ok:
			outcome="GIANT_DONUT"
			return true
	return false

## Empty dictionary delegates to the normal autonomous wander/gate controller.
## A drive-only result reserves the body for the selected real action.
func drive(controller,dt:float)->Dictionary:
	if not outcome.is_empty():
		return {} if outcome=="LIGHT_SECRET" else {"drive":Vector2.ZERO}
	var actor:Body=controller.subject
	var elapsed:float=controller.elapsed_world
	if mode=="LIGHT_SECRET":return {} # Ordinary gate controller owns the walk and crossing.
	if mode=="TREE_REFUGE":return _refuge_drive(controller,dt)
	if mode=="FAR_BANK":return _far_bank_drive(controller,dt)
	if not actor.motion.grounded:return {}
	if mode.is_empty() and elapsed>=_next_scan and controller.remaining>9.0:
		_next_scan=elapsed+1.5
		_choose(controller)
		if mode=="LIGHT_SECRET":return {}
		if mode=="TREE_REFUGE":return _refuge_drive(controller,dt)
		if mode=="FAR_BANK":return _far_bank_drive(controller,dt)
	if mode in ["FOX_NAP","GIANT_DONUT"]:
		_refresh-=dt
		if _refresh<=0.0:
			_refresh=.5
			if mode=="FOX_NAP":
				var next:=_fox_plan(controller)
				if next.is_empty():_fail()
				else:target=next.point
			else:
				if not _valid_donut(world.entities.get_entity(donut_id),actor):_fail()
				elif not controller._dry_path(target):
					var next:=_donut_plan(controller)
					if next.is_empty():_fail()
					else:
						target=next.point
						donut_id=next.id
		if not mode.is_empty() and target.is_finite():
			if controller.remaining<=5.0:
				if mode=="FOX_NAP" and _nap(controller,true):return {"drive":Vector2.ZERO}
				if mode=="GIANT_DONUT" and _enlarge(controller):return {"drive":Vector2.ZERO}
				if controller.remaining<=2.5:_fail()
			if not mode.is_empty():
				if actor.position.distance_to(target)<=5.0 and _is_safe(actor,actor.position,actor.motion.elevation,0.0):return {"drive":Vector2.ZERO}
				_stuck=_stuck+dt if actor.position.distance_to(_last)<.02 else 0.0
				_last=actor.position
				if _stuck>.8 or not controller._dry_path(target):_fail()
				else:return {"drive":actor._approach_on_support(target,1.5,true)}
	if mode.is_empty() and controller.remaining<=2.5 and _nap(controller,false):return {"drive":Vector2.ZERO}
	return {}
