extends RefCounted
## Mutual clone encounter reservation. This is the physical staging contract
## for the six author-approved performances, not a substitute for their art.
## The two existing bodies walk to each other on actual supports; no teleport,
## changed AI parameters, collision exceptions, or temporary duplicate actors.
const Hero=preload("res://scripts/meadows/meadow_named_hero_body.gd")
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
const REACTIONS:={"leya":"POINT_AND_JUMP","toffi":"HUG","ori":"CATALOG","yuki":"WHISPER_AND_RUN","miya":"NOD_AND_WHISPER","oni":"DATA_EXCHANGE"}
# Revision zero is staging only. Installing a future illustrated performance
# increments that identity, so a rehearsal never consumes its real easter egg.
const REACTION_REVISION:={"leya":1,"toffi":1,"ori":1,"yuki":0,"miya":1,"oni":1}
const SEARCH_RADIUS:=280.
const APPROACH_SECONDS:=8.
const MEET_SECONDS:=1.25
const TOFFI_MEET_SECONDS:=2.15
const MIYA_MEET_SECONDS:=4.35
const ONI_MEET_SECONDS:=4.05
const ORI_MEET_SECONDS:=2.05
const ORI_AFTER_SECONDS:=1.3
# Derived from the registered physical palm at (344,229), foot (200,703)
# in the authored 440×735 cel, in the exact original east world units.
const ONI_PALM_REACH:=144.*.2938659
const ONI_PALM_RISE:=474.*.2938659
const ONI_PALM_HALF_HEIGHT:=24.*.2938659
const TOFFI_RELEASE_SECONDS:=1.2
const TOFFI_SIZE_RATIO:=1.45
const HOP_SECONDS:=2.8
const LAND_SECONDS:=1.8
const RETRY_SECONDS:=2.
const ARRIVAL_TOLERANCE:=4.
var active:Array[Dictionary]=[]
var completed:Dictionary={}
var retry:Dictionary={}
var _tracked:Dictionary={}

static func _kind(b:Hero)->String:
	return Registry.key_for(b.record.category)

static func _eligible(b:Hero,ground_required:=true)->bool:
	return is_instance_valid(b) and REACTIONS.has(_kind(b)) and b.meeting_available(ground_required)

static func _gap(a:Hero,b:Hero)->float:
	# Leave room for the authored full silhouettes, not just feet. Specific
	# future pose banks can register their own physical/visual contact spacing.
	var kind:=_kind(a)
	var total:=a.body_size+b.body_size
	if kind=="toffi":
		# Two profile torsos meet while the complementary near arms reach
		# around each other. Registration scales with their real body sizes.
		return maxf(a.foot_radius()+b.foot_radius()+2.*total,27.*total)
	if kind=="oni":return ONI_PALM_REACH*total
	if kind=="ori":return maxf(a.foot_radius()+b.foot_radius()+12.,58.*total)
	return maxf(a.foot_radius()+b.foot_radius()+12.,(77. if kind=="leya" else (40. if kind=="miya" else 42.))*total)

static func _compatible(a:Hero,b:Hero,ground_phase:=true)->bool:
	if not is_instance_valid(a) or not is_instance_valid(b) or a==b or a.record.category!=b.record.category or a.location_id!=b.location_id:return false
	# A wildly different size needs a distinct kneeling/leg-hug drawing.
	# Until one exists, keep incompatible actors free instead of hugging air.
	if _kind(a)=="toffi" and maxf(a.body_size,b.body_size)>TOFFI_SIZE_RATIO*minf(a.body_size,b.body_size):return false
	if _kind(a)=="oni" and not _oni_palms_level(a,b):return false
	return not ground_phase or (absf(a.motion.elevation-b.motion.elevation)<=2. and a.position.distance_to(b.position)<=maxf(SEARCH_RADIUS,_gap(a,b)+28.))

static func _oni_palms_level(a:Hero,b:Hero)->bool:
	var ay:=ONI_PALM_RISE*a.body_size+a.motion.elevation
	var by:=ONI_PALM_RISE*b.body_size+b.motion.elevation
	return absf(ay-by)<=maxf(.5,ONI_PALM_HALF_HEIGHT*(a.body_size+b.body_size)-2.)

static func _horizontal(kind:String)->bool:
	return kind in ["leya","toffi","miya","oni","ori"]

static func _tolerance(a:Hero,b:Hero)->float:
	if _kind(a)=="oni":return clampf(1.2*minf(a.body_size,b.body_size),.6,1.2)
	return minf(2.,2.*minf(a.body_size,b.body_size)) if _kind(a)=="toffi" else ARRIVAL_TOLERANCE

static func _meet_limit(kind:String,revision:int)->float:
	if revision<1:return MEET_SECONDS
	if kind=="toffi":return TOFFI_MEET_SECONDS
	if kind=="miya":return MIYA_MEET_SECONDS
	if kind=="oni":return ONI_MEET_SECONDS
	if kind=="ori":return ORI_MEET_SECONDS
	return MEET_SECONDS

static func _toffi_high(a:Hero,b:Hero)->String:
	return a.entity_id if a.body_size<=b.body_size else b.entity_id

static func _side(a:Hero,b:Hero)->int:
	return -1 if b.position.x<a.position.x else 1

static func _goals(a:Hero,b:Hero,side:int,release:=false)->Array[Vector2]:
	var offset:=b.position-a.position
	var direction:=Vector2(side,0.) if _horizontal(_kind(a)) else offset.normalized()
	if direction.is_zero_approx():direction=Vector2.RIGHT
	var center:=(a.position+b.position)*.5
	var gap:=_gap(a,b)
	if release:gap+=16.*(a.body_size+b.body_size)
	if not _horizontal(_kind(a)) and offset.length()<=gap:return [a.position,b.position]
	return [center-direction*gap*.5,center+direction*gap*.5]

static func _arrived(a:Hero,b:Hero,side:int)->bool:
	var goals:=_goals(a,b,side)
	return a.position.distance_to(goals[0])<=_tolerance(a,b) and b.position.distance_to(goals[1])<=_tolerance(a,b) and _clear_contact(a,b)

static func _clear_approach(a:Hero,b:Hero,side:int)->bool:
	if _arrived(a,b,side):return true
	var goals:=_goals(a,b,side)
	if a.position.distance_to(goals[0])<=_tolerance(a,b) and b.position.distance_to(goals[1])<=_tolerance(a,b):return false
	return (a.position.distance_to(goals[0])<=.5 or a.can_walk_probe(goals[0])) and (b.position.distance_to(goals[1])<=.5 or b.can_walk_probe(goals[1]))

static func _clear_contact(a:Hero,b:Hero)->bool:
	return a._clear_step(b.position,a.motion.elevation,b) and b._clear_step(a.position,b.motion.elevation,a)

func register(b:Hero)->void:
	if not is_instance_valid(b) or not REACTIONS.has(_kind(b)):return
	var id:=b.entity_id
	if _tracked.has(id) and _tracked[id].get_ref()!=b:
		# A reused physical ID is a new body, not the removed body's scene.
		completed.erase(id)
		retry.erase(id)
		for i in range(active.size()-1,-1,-1):
			if id not in [active[i].a,active[i].b]:continue
			var other:String=active[i].b if active[i].a==id else active[i].a
			if _tracked.has(other):
				if active[i].phase=="ORI_AFTER":completed[other]=1
				else:retry[other]=RETRY_SECONDS
				var partner:=_tracked[other].get_ref() as Hero
				if is_instance_valid(partner):partner.clear_meeting_drive()
			active.remove_at(i)
	_tracked[id]=weakref(b)

func _participants(w:Node)->Dictionary:
	# The real map can contain many ordinary animals; no global population
	# scan in the per-tick path when there are zero named actors.
	var found:Dictionary={}
	for id:String in _tracked:
		var b:=w.entities.get_entity(id) as Hero
		if is_instance_valid(b) and REACTIONS.has(_kind(b)):
			found[id]=b
	return found

func _release(row:Dictionary,actors:Dictionary,done:bool)->void:
	for id:String in [row.a,row.b]:
		if not actors.has(id):continue
		if done:
			completed[id]=int(REACTION_REVISION[_kind(actors[id])])
			retry.erase(id)
		else:
			retry[id]=RETRY_SECONDS

# Fixed illustrated conversational beats; no generated dialogue or extra
# speaker UI. Their gestures are a shared world-time sequence that restores
# from the very same remaining-time field as any pair.
static func _miya_talk(elapsed:float)->String:
	return "talk_a" if posmod(floori(elapsed/.18),2)==0 else "talk_b"

static func _miya_poses(remaining:float)->Array[String]:
	var elapsed:=clampf(MIYA_MEET_SECONDS-remaining,0.,MIYA_MEET_SECONDS)
	if elapsed<.12:return ["",""]
	if elapsed<.34:return ["nod","nod"]
	if elapsed<.50:return ["",""]
	if elapsed<1.62:return [_miya_talk(elapsed-.50),"nod" if elapsed>=1.13 and elapsed<1.33 else ""]
	if elapsed<2.74:return ["nod" if elapsed>=2.23 and elapsed<2.43 else "",_miya_talk(elapsed-1.62)]
	if elapsed<2.89:return ["",""]
	if elapsed<3.42:return ["whisper",""]
	if elapsed<3.55:return ["",""]
	if elapsed<4.08:return ["","whisper"]
	if elapsed<4.27:return ["nod","nod"]
	return ["",""]

func _drive(row:Dictionary,actors:Dictionary,launch:=false)->void:
	var a:Hero=actors[row.a]
	var b:Hero=actors[row.b]
	var offset:=b.position-a.position
	var direction:=Vector2(row.side,0.) if _horizontal(_kind(a)) else offset.normalized()
	if direction.is_zero_approx():direction=Vector2.RIGHT
	if row.phase in ["MEET","ORI_AFTER"]:
		a.meeting_face=direction
		b.meeting_face=-direction
		a.meeting_reaction=REACTIONS[_kind(a)]
		b.meeting_reaction=REACTIONS[_kind(b)]
		a.meeting_hold=true
		b.meeting_hold=true
		if _kind(a)=="leya":
			var pose:="recognize" if float(row.remaining)>MEET_SECONDS-.24 else "point"
			a.meeting_pose=pose
			b.meeting_pose=pose
		elif _kind(a)=="toffi":
			var opening:bool=float(row.remaining)>TOFFI_MEET_SECONDS-.30 or float(row.remaining)<.24
			a.meeting_pose="open" if opening else ("hug_high" if row.high==row.a else "hug_low")
			b.meeting_pose="open" if opening else ("hug_high" if row.high==row.b else "hug_low")
		elif _kind(a)=="miya":
			var poses:=_miya_poses(float(row.remaining))
			a.meeting_pose=poses[0]
			b.meeting_pose=poses[1]
		elif _kind(a)=="ori":
			if row.phase=="ORI_AFTER":
				var elapsed:=ORI_AFTER_SECONDS-float(row.remaining)
				for hero:Hero in [a,b]:
					hero.meeting_pose="giggle" if posmod(floori((elapsed+(.08 if hero==b else 0.))/.19),2)==0 else ""
			else:
				var elapsed:=ORI_MEET_SECONDS-float(row.remaining)
				if elapsed>=.18:a.meeting_pose="show" if elapsed<.83 or posmod(floori((elapsed-.83)/.26),2)==0 else "point"
		elif _kind(a)=="oni":
			var elapsed:=ONI_MEET_SECONDS-float(row.remaining)
			if elapsed<1.86:
				var mode:=0 if elapsed<.24 else (1 if elapsed<1.4 else 2)
				for hero:Hero in [a,b]:
					hero.meeting_pose="palm"
					hero.meeting_eye_mode=mode
					hero.meeting_eye_clock=elapsed
			elif elapsed<2.0:
				pass # The palms lower to their original resting cels.
			elif elapsed<2.95:
				a.meeting_pose="talk_a" if posmod(floori((elapsed-2.0)/.24),2)==0 else "talk_b"
			elif elapsed<3.90:
				b.meeting_pose="talk_a" if posmod(floori((elapsed-2.95)/.24),2)==0 else "talk_b"
	elif row.phase in ["HOP","LAND"]:
		var elapsed:=HOP_SECONDS-float(row.remaining) if row.phase=="HOP" else HOP_SECONDS
		var gait:=1. if elapsed<.9 or elapsed>=1.8 else -1.
		for hero:Hero in [a,b]:
			var away:=Vector2(-row.side if hero==a else row.side,0.)*gait
			hero.meeting_reaction="POINT_AND_JUMP"
			hero.meeting_pose="hop"
			hero.meeting_face=away
			if row.phase=="LAND":continue
			if not hero.motion.grounded:
				hero.meeting_hop_direction=away
			elif launch and row.remaining>.75 and (hero==a or elapsed>=.15) and hero.can_walk_probe(hero.position+away*55.):
				hero.meeting_hop_direction=away
				hero.jump()
	else:
		var goals:=_goals(a,b,int(row.side),row.phase=="UNHUG")
		a.meeting_goal=goals[0]
		b.meeting_goal=goals[1]

func _reserved()->Dictionary:
	var reserved:Dictionary={}
	for row:Dictionary in active:
		reserved[row.a]=true
		reserved[row.b]=true
	return reserved

# Each named identity has at most one original + 12 copies. A small exact
# matching prevents a very close middle pair from stranding two other
# reachable bodies. Distance is a tie-break after number of real pairs.
static func _matching(ids:Array[String],edges:Dictionary,mask:int,memo:Dictionary)->Dictionary:
	if mask==0:return {"count":0,"cost":0.,"signature":"","edges":[]}
	if memo.has(mask):return memo[mask]
	var first:=0
	while (mask & (1<<first))==0:first+=1
	var rest:=mask & ~(1<<first)
	var best:=_matching(ids,edges,rest,memo)
	for j in range(first+1,ids.size()):
		if (rest & (1<<j))==0:continue
		var key:=ids[first]+":"+ids[j]
		if not edges.has(key):continue
		var edge:Dictionary=edges[key]
		var tail:=_matching(ids,edges,rest & ~(1<<j),memo)
		var count:int=tail.count+1
		var cost:float=tail.cost+edge.distance
		var signature:String=key+"|"+tail.signature
		if count>best.count or (count==best.count and (cost<best.cost or (cost==best.cost and signature<best.signature))):
			best={"count":count,"cost":cost,"signature":signature,"edges":[edge]+tail.edges}
	memo[mask]=best
	return best

func _scan(actors:Dictionary,eligible:Dictionary)->void:
	var reserved:=_reserved()
	var groups:Dictionary={}
	for id:String in actors:
		if reserved.has(id) or completed.has(id) or retry.has(id) or not eligible.has(id):continue
		var key:=_kind(actors[id])
		if not groups.has(key):groups[key]=[]
		groups[key].append(id)
	var blocked:Dictionary={}
	for key:String in groups:
		var ids:Array[String]=[]
		ids.assign(groups[key])
		ids.sort()
		if ids.size()<2:continue
		var edges:Dictionary={}
		for i in ids.size():
			var first:String=ids[i]
			var a:Hero=actors[first]
			for j in range(i+1,ids.size()):
				var second:String=ids[j]
				var b:Hero=actors[second]
				if not _compatible(a,b):continue
				var side:=_side(a,b)
				if not _clear_approach(a,b,side):
					blocked[first]=true
					blocked[second]=true
					continue
				var goals:=_goals(a,b,side)
				edges[first+":"+second]={"a":first,"b":second,"side":side,"distance":a.position.distance_to(goals[0])+b.position.distance_to(goals[1])}
		if edges.is_empty():continue
		var plan:=_matching(ids,edges,(1<<ids.size())-1,{})
		for candidate:Dictionary in plan.edges:
			var row:Dictionary={"a":candidate.a,"b":candidate.b,"phase":"APPROACH","remaining":APPROACH_SECONDS,"side":candidate.side,"revision":int(REACTION_REVISION[key])}
			if key=="toffi":row.high=_toffi_high(actors[row.a],actors[row.b])
			active.append(row)
			reserved[row.a]=true
			reserved[row.b]=true
			_drive(row,actors)
	for id:String in blocked:
		if not reserved.has(id):retry[id]=RETRY_SECONDS

func tick(w:Node,world_dt:float)->void:
	if world_dt<=0. or _tracked.is_empty():return
	var actors:=_participants(w)
	for id:String in _tracked.keys():
		if not actors.has(id):_tracked.erase(id)
	# Reset only our voluntary overlay. All ordinary forces and author-owned
	# routes are untouched. A frozen world doesn't advance this clock.
	var eligible:Dictionary={}
	for b:Hero in actors.values():
		b.clear_meeting_drive()
		if _eligible(b):eligible[b.entity_id]=true
	for id:String in completed.keys():
		if not actors.has(id):completed.erase(id)
	for id:String in retry.keys():
		if not actors.has(id):
			retry.erase(id)
			continue
		var b:Hero=actors[id]
		retry[id]=maxf(0.,float(retry[id])-world_dt*b.local_time_scale())
		if retry[id]<=0.:retry.erase(id)
	for i in range(active.size()-1,-1,-1):
		var row:Dictionary=active[i]
		var a:Hero=actors.get(row.a)
		var b:Hero=actors.get(row.b)
		var airborne_phase:bool=row.phase in ["HOP","LAND"]
		var ready:bool=(_eligible(a,false) and _eligible(b,false)) if airborne_phase else eligible.has(row.a) and eligible.has(row.b)
		if not ready or not _compatible(a,b,not airborne_phase):
			_release(row,actors,row.phase in ["UNHUG","ORI_AFTER"])
			active.remove_at(i)
			continue
		var d:=a.position.distance_to(b.position)
		var delta:=world_dt*minf(a.local_time_scale(),b.local_time_scale())
		if row.phase=="APPROACH" and _arrived(a,b,int(row.side)):
			row.phase="MEET"
			row.remaining=_meet_limit(_kind(a),int(row.revision))
			if _kind(a)=="toffi":row.high=_toffi_high(a,b)
		elif row.phase in ["MEET","ORI_AFTER"] and (d>_gap(a,b)+22. or d<a.foot_radius()+b.foot_radius()-1. or (_kind(a)=="leya" and absf(a.position.y-b.position.y)>15.) or (_kind(a)=="miya" and (absf(d-_gap(a,b))>16.*maxf(.5,minf(a.body_size,b.body_size)) or absf(a.position.y-b.position.y)>12.*maxf(.5,minf(a.body_size,b.body_size)))) or (_kind(a)=="ori" and (absf(d-_gap(a,b))>13.*maxf(.5,minf(a.body_size,b.body_size)) or absf(a.position.y-b.position.y)>12.*maxf(.5,minf(a.body_size,b.body_size)))) or (_kind(a)=="oni" and (absf(d-_gap(a,b))>3.*maxf(.6,minf(a.body_size,b.body_size)) or absf(a.position.y-b.position.y)>3.*maxf(.6,minf(a.body_size,b.body_size)))) or (_kind(a)=="toffi" and (absf(d-_gap(a,b))>10.*maxf(.5,minf(a.body_size,b.body_size)) or absf(a.position.y-b.position.y)>8.*maxf(.5,minf(a.body_size,b.body_size)))) or not _clear_contact(a,b)):
			_release(row,actors,row.phase=="ORI_AFTER")
			active.remove_at(i)
			continue
		else:
			row.remaining=maxf(0.,float(row.remaining)-delta)
		if row.remaining<=0.:
			if row.phase=="MEET" and _kind(a)=="leya":
				row.phase="HOP"
				row.remaining=HOP_SECONDS
			elif row.phase=="MEET" and _kind(a)=="ori":
				var identity:String=w.utility_artifacts.summons.print_for_named_pair(a,b)
				if identity.is_empty():
					_release(row,actors,false)
					active.remove_at(i)
					continue
				# The new body is already in the authoritative world snapshot.
				# This phase is the commit boundary; no replay after interruption.
				row.phase="ORI_AFTER"
				row.remaining=ORI_AFTER_SECONDS
			elif row.phase=="MEET" and _kind(a)=="toffi":
				row.phase="UNHUG"
				row.remaining=TOFFI_RELEASE_SECONDS
			elif row.phase=="HOP" and (not a.motion.grounded or not b.motion.grounded):
				row.phase="LAND"
				row.remaining=LAND_SECONDS
			else:
				_release(row,actors,row.phase!="APPROACH")
				active.remove_at(i)
				continue
		elif row.phase=="UNHUG" and d>=_gap(a,b)+16.*(a.body_size+b.body_size)-6.:
			_release(row,actors,true)
			active.remove_at(i)
			continue
		elif row.phase=="LAND" and a.motion.grounded and b.motion.grounded:
			_release(row,actors,true)
			active.remove_at(i)
			continue
		_drive(row,actors,true)
	_scan(actors,eligible)

func snapshot(w:Node)->Dictionary:
	# A body can be removed between ticks. Serialize only actual identities;
	# a historical snapshot may legitimately contain an interrupted pair.
	var actors:=_participants(w)
	var done:Dictionary={}
	var ids:Array=completed.keys()
	ids.sort()
	for id:String in ids:
		if actors.has(id):done[id]=completed[id]
	var cooldowns:Dictionary={}
	for id:String in retry:
		if actors.has(id):cooldowns[id]=retry[id]
	var pairs:Array[Dictionary]=[]
	for row:Dictionary in active:
		if actors.has(row.a) and actors.has(row.b):pairs.append(row.duplicate(true))
		else:
			for id:String in [row.a,row.b]:
				if actors.has(id):
					if row.phase=="ORI_AFTER":done[id]=1
					else:cooldowns[id]=RETRY_SECONDS
	return {"completed":done,"retry":cooldowns,"active":pairs}

static func _valid_number(v:Variant,maximum:float)->bool:
	return (v is float or v is int) and is_finite(float(v)) and float(v)>0. and float(v)<=maximum

static func _valid_revision(value:Variant,key:String)->bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floor(float(value)) and value>=0 and value<=REACTION_REVISION[key]

static func valid_state(data:Variant,states:Variant)->bool:
	# Missing field is the pre-encounter profile. Never synthesize completed
	# participants or pretend an encounter was already played in old saves.
	if not data is Dictionary or not states is Array:return false
	if data.is_empty():return true
	if data.size()!=3 or not data.get("completed") is Dictionary or not data.get("retry") is Dictionary or not data.get("active") is Array:return false
	var actors:Dictionary={}
	for row:Variant in states:
		if not row is Dictionary or not row.get("id") is String:continue
		var key:=Registry.key_for(str(row.get("category","")))
		if REACTIONS.has(key) and Registry.valid_identity(row):actors[row.id]=key
	var used:Dictionary={}
	for id:Variant in data.completed:
		if not id is String or not actors.has(id) or used.has(id) or not _valid_revision(data.completed[id],actors[id]):return false
		used[id]=true
	for id:Variant in data.retry:
		if not id is String or not actors.has(id) or used.has(id) or not _valid_number(data.retry[id],RETRY_SECONDS):return false
		used[id]=true
	for row:Variant in data.active:
		if not row is Dictionary or row.size() not in [6,7] or not row.get("a") is String or not row.get("b") is String or row.a>=row.b:return false
		if not actors.has(row.a) or not actors.has(row.b) or actors[row.a]!=actors[row.b] or used.has(row.a) or used.has(row.b):return false
		var side:Variant=row.get("side")
		if not (side is int or side is float) or float(side) not in [-1.,1.] or row.get("phase") not in ["APPROACH","MEET","HOP","LAND","UNHUG","ORI_AFTER"]:return false
		if not _valid_revision(row.get("revision"),actors[row.a]):return false
		var toffi:bool=actors[row.a]=="toffi" and int(row.revision)>=1
		if toffi:
			if row.size()!=7 or row.get("high") not in [row.a,row.b]:return false
		elif row.size()!=6:return false
		if row.phase=="UNHUG" and not toffi:return false
		if row.phase=="ORI_AFTER" and (actors[row.a]!="ori" or int(row.revision)<1):return false
		if row.phase in ["HOP","LAND"] and (actors[row.a]!="leya" or int(row.revision)<1):return false
		var maximum:float={"APPROACH":APPROACH_SECONDS,"MEET":_meet_limit(actors[row.a],int(row.revision)),"HOP":HOP_SECONDS,"LAND":LAND_SECONDS,"UNHUG":TOFFI_RELEASE_SECONDS,"ORI_AFTER":ORI_AFTER_SECONDS}[row.phase]
		if not _valid_number(row.get("remaining"),maximum):return false
		used[row.a]=true
		used[row.b]=true
	return true

func restore(data:Dictionary,w:Node)->void:
	active.clear()
	_tracked.clear()
	for id:String in w.entities.list_ids():register(w.entities.get_entity(id) as Hero)
	completed.clear()
	retry.clear()
	var actors:=_participants(w)
	var done:Dictionary=data.get("completed",{})
	for id:String in done:
		if actors.has(id) and int(done[id])==REACTION_REVISION[_kind(actors[id])]:completed[id]=int(done[id])
	retry=data.get("retry",{}).duplicate(true)
	for row:Dictionary in data.get("active",[]):
		if not actors.has(row.a) or not actors.has(row.b) or int(row.revision)!=REACTION_REVISION[_kind(actors[row.a])]:continue
		var restored:=row.duplicate(true)
		restored.side=int(row.side)
		restored.revision=int(row.revision)
		restored.remaining=float(row.remaining)
		active.append(restored)
	# The freshly restored state can expose its stage immediately, but never
	# move a body during load. The first physics tick handles interruptions.
	for row:Dictionary in active:
		var grounded:bool=row.phase not in ["HOP","LAND"]
		if _eligible(actors.get(row.a),grounded) and _eligible(actors.get(row.b),grounded) and _compatible(actors.get(row.a),actors.get(row.b),grounded):_drive(row,actors)
