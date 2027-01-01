extends RefCounted
## Physical calendar arrival actions for the approved hidden lantern keeper.
## A visit toggles the EXISTING lamp module; no copies, artificial daylight,
## second clock, visual-only lamp state, or automatic regrant on extraction.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Forms=preload("res://alpha2d/scripts/meadows/meadow_prop_forms.gd")
const REACH:=48.
const PAUSE:=.6

static func prepare_stops(raw:Variant,legs:int)->Dictionary:
	if not raw is Array or raw.is_empty() or raw.size()>legs:return {}
	var result:Dictionary={}
	var targets:Dictionary={}
	for visit in raw:
		if not visit is Dictionary or visit.size()!=3:return {}
		var leg:Variant=visit.get("leg")
		var id:Variant=visit.get("lamp")
		var enabled:Variant=visit.get("enabled")
		if not (leg is float or leg is int) or not is_finite(float(leg)) or int(leg)!=float(leg) or int(leg)<0 or int(leg)>=legs or result.has(int(leg)):return {}
		if not id is String or not id.begins_with("LEVEL_") or not id.is_valid_identifier() or id.length()>96 or targets.has(id) or not enabled is bool:return {}
		targets[id]=true
		result[int(leg)]={"lamp":id,"enabled":enabled}
	return result

# Resolve stable IDs only after the full catalogue has been parsed.
# Each lamp may belong to one walking keeper; different phases may revisit it.
static func validate_catalog(residents:Dictionary)->bool:
	var owners:Dictionary={}
	for spec:Dictionary in residents.values():
		var lamp_ids:Array[String]=[]
		for phase:Dictionary in spec.daily_schedule:
			var stops:Dictionary=phase.get("lamp_stops",{})
			for leg:int in stops:
				var stop:Dictionary=stops[leg]
				var lamp:Dictionary=residents.get(stop.lamp,{})
				if lamp.get("form")!="lamp" or lamp.get("location")!=spec.location:return false
				if owners.has(stop.lamp) and owners[stop.lamp]!=spec.id:return false
				var goal:Vector3=phase.path3d[leg]
				var distance:=Vector2(goal.x,goal.y).distance_to(lamp.point)
				if absf(goal.z-float(lamp.height))>.01 or distance<Body.FOOT_RADIUS*2.3+6. or distance>REACH-6.:return false
				owners[stop.lamp]=spec.id
				if stop.lamp not in lamp_ids:lamp_ids.append(stop.lamp)
		if not lamp_ids.is_empty():spec.lamp_ids=lamp_ids
	return true

static func apply_visit(world:Node,keeper:Body,visit:Dictionary)->bool:
	if not is_instance_valid(keeper) or not keeper._can_act() or not keeper.motion.grounded or keeper.ghost_phased or keeper.sink_remaining>0.:return false
	var lamp:=world.entities.get_entity(visit.lamp) as Body
	if not Forms.is_lamp(lamp) or lamp.stowed or not lamp.motion.grounded or lamp.is_attached() or lamp.location_id!=keeper.location_id:return false
	if absf(lamp.motion.elevation-keeper.motion.elevation)>.1 or keeper.position.distance_to(lamp.position)>REACH:return false
	var a:=Vector3(keeper.position.x,keeper.position.y,keeper.motion.elevation+18.)
	var b:=Vector3(lamp.position.x,lamp.position.y,lamp.motion.elevation+18.)
	if not Body.segment_clears_walls(a,b,world._walls):return false
	var set_data:Dictionary=lamp.record.get_component("ABILITY_SET")
	var instances:Dictionary=set_data.get("instances",{})
	for token:String in instances:
		var module:Dictionary=instances[token]
		if module.ability_id!="GLOW":continue
		if module.enabled==visit.enabled:return true
		module.enabled=visit.enabled
		return lamp.record.set_component("ABILITY_SET",set_data)
	# If the player extracted the lamp's only GLOW, nothing to light.
	return false

# The same actual lights determine the keeper's visible brilliance. Not a
# second light source, and never an input to perception, navigation or schedule.
static func brightness(world:Node,spec:Dictionary)->float:
	var linked:Array=spec.get("lamp_ids",[])
	if linked.is_empty():return 1.
	var lit:=0
	for id:String in linked:
		var lamp:=world.entities.get_entity(id) as Body
		if Forms.is_lamp(lamp) and not lamp.stowed and lamp.location_id==spec.location and lamp.has_active_ability("GLOW"):lit+=1
	return lerpf(1.0,.6,float(lit)/linked.size())
