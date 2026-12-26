extends RefCounted
## Directed elemental emission uses a finite swept ray in world coordinates,
## independent of the wand, the species art and the current observer.
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Fauna=preload("res://scripts/skeleton/fauna_body_2d.gd")
const Thermal=preload("res://scripts/skeleton/thermal_reactions_2d.gd")
const Electric=preload("res://scripts/skeleton/electric_discharge_2d.gd")
const Portion=preload("res://scripts/skeleton/flask_portion_2d.gd")
const Effect=preload("res://scripts/meadows/element_vfx.gd")
const FIRE:="FIRE_BREATH"
const BOLT:="ELECTRICITY"
const FROST:="FROST"
const POWER:={FIRE:6,BOLT:6,FROST:5}
const FLIGHT:={FIRE:.19,BOLT:.065,FROST:.21}
const WINDUP:=.13
const AFTER:=.38

static func supports(id:String)->bool:return POWER.has(id)
static func kind(id:String)->int:return Effect.Element.FIRE if id==FIRE else (Effect.Element.ICE if id==FROST else Effect.Element.BOLT)
static func duration(id:String)->float:return WINDUP+float(FLIGHT[id])+AFTER
static func point(body:Body,ratio:float)->Vector3:return Vector3(body.position.x,body.position.y,body.motion.elevation+body.body_height()*ratio)
static func project(p:Vector3)->Vector2:return Vector2(p.x,p.y-p.z)

# First physical body on this portion of the trajectory. A wall always
# truncates the reachable ray before any body beyond it can react.
static func sweep(world:Node,source:Body,scope:String,a:Vector3,b:Vector3,eligible:Callable)->Dictionary:
	var blocked:=not Body.segment_clears_walls(a,b,source.walls)
	var end:=b
	if blocked:
		var clear:=0.0
		var stop:=1.0
		for i in 12:
			var mid:=(clear+stop)*.5
			if Body.segment_clears_walls(a,a.lerp(b,mid),source.walls):clear=mid
			else:stop=mid
		end=a.lerp(b,clear)
	var best:Body=null
	var distance:=INF
	for id in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if body==source or not eligible.call(body) or body.get_world_location_id()!=scope:continue
		var along:=Portion.body_contact_distance(body,a,end)
		if along<distance:
			best=body
			distance=along
	if is_instance_valid(best):
		var length:=Vector2(a.x,a.y).distance_to(Vector2(end.x,end.y))
		return {"body":best,"point":a.lerp(end,clampf(distance/maxf(length,.001),0.0,1.0)),"stopped":true}
	return {"body":null,"point":end,"stopped":blocked}

# Same existing thermal law (including fire vs wet, thaw and lethal fauna).
# The caller attributes confirmed hostile contact to the real emitter.
static func burn(body:Body,power:int)->Dictionary:
	if not body.get_parameter("alive") and not Thermal.accepts_inactive(body,"PYRO"):return {"reacted":false,"hurt":false,"hostile":false}
	var previous:=body.thermal_state.duplicate()
	Thermal.apply(body,"PYRO",power)
	var hurt:=false
	if body is Fauna and body.thermal_state.get("mode")=="burn":
		var health:int=body.get_parameter("health")
		(body as Fauna).take_fire_damage(2)
		hurt=body.get_parameter("health")<health
	return {"reacted":hurt or previous!=body.thermal_state,"hurt":hurt,"hostile":hurt or (body.get_parameter("alive") and body.thermal_state.get("mode")=="burn" and previous!=body.thermal_state)}
