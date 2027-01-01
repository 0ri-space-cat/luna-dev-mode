extends RefCounted
## An optional shallow water volume is supplied by one actual resident.
## It is registered once; presence in the ordinary shared water array is
## derived from the same resident, with no second water simulation or save.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Water=preload("res://alpha2d/scripts/skeleton/water_volume_2d.gd")
const Schedule=preload("res://alpha2d/scripts/meadows/meadow_daily_schedule.gd")
const REACH:=48.
const WORK_RADIUS:=20.
const LIMIT:=16
var rows:Array[Dictionary]=[]

static func prepare(raw:Variant)->Dictionary:
	if not raw is Dictionary or raw.size()!=1:return {}
	var identity:Variant=raw.get("entity")
	if not identity is String or not identity.begins_with("LEVEL_") or not identity.is_valid_identifier() or identity.length()>96:return {}
	return {"entity":identity}

static func validate_catalog(regions:Dictionary,residents:Dictionary)->bool:
	var used:Dictionary={}
	for address:String in regions:
		var region:Dictionary=regions[address]
		for wet:Dictionary in region.water:
			if not wet.has("supply"):continue
			var source:Dictionary=wet.supply
			var resident:Dictionary=residents.get(source.entity,{})
			if used.size()>=LIMIT or used.has(source.entity) or resident.get("form")!="emot" or resident.get("location")!=address or not is_zero_approx(float(resident.get("height",INF))):return false
			var work:Vector2=resident.point
			if wet.bounds.has_point(work) or work.distance_to(work.clamp(wet.bounds.position,wet.bounds.end))>REACH-4.:return false
			source.anchor=work
			resident.fountain_source=true
			used[source.entity]=true
	return true

func register(volume:Water,spec:Dictionary,address:String)->void:
	rows.append({"volume":volume,"supply":spec,"location":address})

func _working(w:Node,row:Dictionary,body:Body,minute:float,staging:=false)->bool:
	if not is_instance_valid(body) or body.is_queued_for_deletion() or body.record.category!="emot" or (not staging and not body.has_meta(&"antimemetic_physical")):return false
	if not body._can_act() or not body.get_parameter("ai_enabled") or body.get_parameter("control_source")!="NONE":return false
	var mode:Variant=body.get_parameter("behavior_mode")
	if mode!="IDLE":
		# A regular WAIT at the physical workplace is the same working
		# state for a scheduled hidden resident; REST explicitly stops it.
		var spec:Dictionary=w.spatial.population.get(row.supply.entity,{})
		var plan:Array=spec.get("daily_schedule",[])
		if mode!="WANDER" or plan.is_empty() or plan[Schedule.phase_for(plan,minute)].action!="WAIT" or not Schedule._can_schedule(body,spec):return false
	if not body.motion.grounded or body.location_id!=row.location or body.is_attached() or body.has_passenger() or body.ghost_phased or body.sink_remaining>0. or absf(body.motion.elevation)>.1:return false
	if body.position.distance_to(row.supply.anchor)>WORK_RADIUS:return false
	var volume:Water=row.volume
	var inlet:=body.position.clamp(volume.bounds.position,volume.bounds.end)
	if body.position.distance_to(inlet)>REACH:return false
	var mouth:=Vector3(body.position.x,body.position.y,body.motion.elevation+minf(body.body_height()*.45,12.))
	return Body.segment_clears_walls(mouth,Vector3(inlet.x,inlet.y,volume.surface),w._walls)

func _set_supply(w:Node,row:Dictionary,wanted:bool)->bool:
	var volume:Water=row.volume
	var mounted:bool=w._water_volumes.has(volume)
	if mounted==wanted:return false
	if wanted:w._water_volumes.append(volume)
	else:w._water_volumes.erase(volume)
	return true

func sync(w:Node,reconcile_ice:=true)->void:
	if rows.is_empty():return
	var changed:=false
	for row:Dictionary in rows:
		var source:=w.entities.get_entity(row.supply.entity) as Body
		changed=_set_supply(w,row,_working(w,row,source,w.world_clock.precise_minute_of_day())) or changed
	if changed and reconcile_ice and is_instance_valid(w.ice_support):
		w.ice_support.reconcile_water_geometry()

# The existing body restore is the authority on working state. Stage this
# derived shallow geometry before ice or supported-body restoration; a
# malformed candidate is still rejected by the ordinary entity validator.
func membership(w:Node)->Array[bool]:
	var result:Array[bool]=[]
	for row:Dictionary in rows:result.append(w._water_volumes.has(row.volume))
	return result

func restore_membership(w:Node,previous:Array[bool])->void:
	for i in rows.size():_set_supply(w,rows[i],previous[i])

func stage(w:Node,states:Array,version:int,minute:float)->void:
	if rows.is_empty():return
	var saved:Dictionary={}
	var occupied:Dictionary={}
	for state:Dictionary in states:
		saved[state.id]=state
		var rider:Dictionary=state.get("attachment",{})
		if rider.get("carrier_id","")!="":occupied[rider.carrier_id]=true
	for row:Dictionary in rows:
		var data:Dictionary=saved.get(row.supply.entity,{})
		var wanted:=false
		if not data.is_empty() and not data.get("stowed",false) and not occupied.has(data.id) and data.get("attachment",{}).get("carrier_id","")=="":
			var candidate:Body=w._build_saved_entity(data,version)
			if candidate!=null:
				wanted=_working(w,row,candidate,minute,true)
				candidate.free()
		_set_supply(w,row,wanted)
