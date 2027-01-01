extends Node2D
## Single Meadows compatibility registry and real contact-driven effects.
## A card becomes transferable only when its effect is implemented here or
## in the shared body runtime. Module instances remain in the ability bank.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const IMPLEMENTED := {
	"FLY":"flight","GLOW":"light","SLOW_FALL":"descent","SWIM":"swimming",
	"STOMP":"landing","BOUNCY_BACK":"contact","PARALYSIS":"hostile_hit","STICKY_TONGUE":"directed","GUST":"directed","FIRE_BREATH":"directed","ELECTRICITY":"directed","FROST":"directed","CRYSTAL_ARMOR":"magic_guard","TURNING_RED":"danger_form","WATER_STREAM":"directed","FROM_ASHES":"lethal_recovery","TIME_JUMP":"historical_self_return","BURROW":"autonomous_burrow","CLAW_GRIP":"physical_contact_grip","STRONG_HUG":"physical_surrender_hold","CALL_FOR_HELP":"local_kin_guard","REGENERATION":"self_heal","DUPLICATE":"defensive_self_copy",
}
const LIVING_EXCLUSIONS := ["item","food","drink","potion","tool","prop","fridge","monolith","tree"]
const STOMP_MIN_SPEED := 92.0
const STOMP_RADIUS := 118.0
const BOUNCE_MIN_SPEED := 36.0
const Sockets=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd")
const Active=preload("res://alpha2d/scripts/meadows/meadow_active_abilities.gd")
var directed:Active
const Crystal=preload("res://alpha2d/scripts/meadows/meadow_crystal_defense.gd")
var crystal:Crystal
const TurningRed=preload("res://alpha2d/scripts/meadows/meadow_turning_red.gd")
var anger:=TurningRed.new()
const Ashes=preload("res://alpha2d/scripts/meadows/meadow_from_ashes.gd")
var ashes:Ashes
const TimeJump=preload("res://alpha2d/scripts/meadows/meadow_time_jump.gd")
var time_jump:=TimeJump.new()
const Burrow=preload("res://alpha2d/scripts/meadows/meadow_burrow.gd")
var burrow:=Burrow.new()
const Grip=preload("res://alpha2d/scripts/meadows/meadow_claw_grip.gd")
var grip:=Grip.new()
const Hug=preload("res://alpha2d/scripts/meadows/meadow_strong_hug.gd")
var hug:=Hug.new()
const CallHelp=preload("res://alpha2d/scripts/meadows/meadow_call_help.gd")
var call_help:=CallHelp.new()
const Regeneration=preload("res://alpha2d/scripts/meadows/meadow_regeneration.gd")
var regeneration:=Regeneration.new()
const SelfDuplicate=preload("res://alpha2d/scripts/meadows/meadow_self_duplicate.gd")
var self_duplicate:=SelfDuplicate.new()
var view:Node
var _before:Dictionary={}
var _rings:Array[Dictionary]=[]
var _cooldown:Dictionary={}

static func supports(id:String) -> bool:return IMPLEMENTED.has(id)

static func living(body:Node) -> bool:
	return is_instance_valid(body) and body.get("record")!=null and body.get_parameter("alive") and body.record.category not in LIVING_EXCLUSIONS

static func compatible(body:Node,id:String,temporary:=false,restoring_mark:=false) -> bool:
	# A body already stamped before entering its capsule retains that same
	# saved lease. Stowed bodies are still never new targets or active emitters.
	if not supports(id) or not is_instance_valid(body) or body.get("record")==null or (body.stowed and not restoring_mark):return false
	if id=="FROM_ASHES" and not Ashes.has_lifecycle(body):return false
	if id=="CALL_FOR_HELP" and not CallHelp.supports_species(body.record.category):return false
	if id=="DUPLICATE" and (not SelfDuplicate.supports_species(body.record.category) or SelfDuplicate.is_copy(body.entity_id)):return false
	if body.record.category in ["player","luna"]:return temporary and living(body)
	if body.record.category in ["prop","fridge"]:
		# Ordinary inert emitters can only carry their own light. An awakened
		# object uses compatible physical landing and water emission behaviors.
		return id=="GLOW" or (body.get_parameter("alive") and id in ["STOMP","WATER_STREAM"])
	return living(body)

static func active(body:Body,id:String) -> bool:
	return is_instance_valid(body) and compatible(body,id,true) and body.uses_module(id)

func setup(world:Node) -> void:
	view=world
	z_index=2
	directed=Active.new()
	world.layer.add_child(directed)
	directed.setup(world,self)
	crystal=Crystal.new()
	world.layer.add_child(crystal)
	crystal.setup(world,self)
	anger.setup(world,self)
	ashes=Ashes.new()
	world.layer.add_child(ashes)
	ashes.setup(world,self)
	time_jump.setup(world,self)
	burrow.setup(world,self)
	grip.setup(world,self)
	hug.setup(world,self)
	call_help.setup(world,self)
	regeneration.setup(world,self)
	self_duplicate.setup(world,self)

func release_contacts(body:Body,reason:String)->void:
	grip.release_body(body,reason)
	hug.release_body(body,reason)

func _eligible(body:Body) -> bool:
	return is_instance_valid(body) and body.get_parameter("alive") and not body.stowed and not body.is_attached() and not body.has_passenger() and not body.ghost_phased and not body.vortex_captured and body.sink_remaining<=0.0

func begin_step() -> void:
	_before.clear()
	for candidate:Node in view.entities.live_entities_in_order():
		var body:=candidate as Body
		# after_motion can only resolve a body already airborne and
		# descending fast enough BEFORE the native physics step. Other
		# bodies never use this sample, not even if they land next tick.
		if not is_instance_valid(body) or body.motion.grounded or body.motion.vertical_speed>=-BOUNCE_MIN_SPEED:continue
		if _eligible(body):_before[body.entity_id]={"position":body.position,"height":body.motion.elevation,"speed":body.motion.vertical_speed,"grounded":body.motion.grounded}

func after_motion(dt:float) -> void:
	if not is_instance_valid(view):return
	for key in _cooldown.keys():
		var elapsed:float=view.world_clock.luna_delta(dt) if key==view.actor.entity_id else view.world_clock.sim_delta(dt)
		_cooldown[key]=maxf(0.0,float(_cooldown[key])-elapsed)
		if _cooldown[key]<=0.0:_cooldown.erase(key)
	if not view.pause_world.mode.is_empty():
		_before.clear()
		return
	if (is_instance_valid(view.white_void) and view.white_void.active) or (is_instance_valid(view.superposition) and view.superposition.escaping()):
		directed.cancel_all()
		grip.cancel_all("META_TRANSIT")
		hug.cancel_all("META_TRANSIT")
		_before.clear()
		return
	crystal.tick(dt)
	time_jump.tick(dt)
	burrow.tick(dt)
	anger.tick(dt)
	directed.tick(dt)
	for id in _before:
		var subject:Body=view.entities.get_entity(id)
		if not _eligible(subject) or subject.world_motion_scale<=0.0 or subject.has_meta(&"temporal_discrete"):continue
		var previous:Dictionary=_before[id]
		if previous.grounded or float(previous.speed)>=-BOUNCE_MIN_SPEED:continue
		# Bouncy back is a one-way physical top contact, before an ordinary
		# landing can trigger another effect. Ascending from below never bounces.
		if _bounce(subject,previous):continue
		if active(subject,"STOMP") and not _cooldown.has(id) and float(previous.speed)<-STOMP_MIN_SPEED and subject.motion.landing_contact.is_finite():
			_stomp(subject,subject.motion.landing_contact,-float(previous.speed))
			_cooldown[id]=.65
	_before.clear()

# Respond to a confirmed directed attack, not proximity, incidental collisions,
# burn ticks, wet ground or another defensive shock. The actual attacker is
# captured when a projectile is released, not inferred from the current hero.
func respond_to_attack(attacker:Body,defender:Body) -> bool:
	if not is_instance_valid(attacker) or not is_instance_valid(defender) or attacker==defender:
		return false
	hug.observe_attack(attacker,defender)
	call_help.observe_attack(attacker,defender)
	self_duplicate.observe_attack(attacker,defender)
	var grew:=anger.on_threat(attacker,defender)
	if not living(attacker) or not active(defender,"PARALYSIS") or attacker.stowed:
		return grew
	if attacker.get_world_location_id()!=defender.get_world_location_id():
		return grew
	if attacker.world_motion_scale<=0.0 or defender.world_motion_scale<=0.0 or not view.pause_world.mode.is_empty():
		return grew
	var start:=Vector3(defender.position.x,defender.position.y,defender.motion.elevation+defender.body_height()*.44)
	var finish:=Vector3(attacker.position.x,attacker.position.y,attacker.motion.elevation+attacker.body_height()*.44)
	if not Body.segment_clears_walls(start,finish,defender.walls) or not attacker.apply_paralysis():
		return grew
	view.fire.electric.present_defensive_arc(defender,attacker)
	return true


func bounce_top(bearer:Body) -> float:
	var top:=bearer.motion.elevation+bearer.body_height()*.72
	# The visual back occupies more than the abstract collision capsule;
	# derive its support height from the actual live sprite alpha bounds.
	var art:Sprite2D=view._visual_for_target(bearer.entity_id)
	if is_instance_valid(art) and art.texture!=null:
		var pin:Vector2=bearer.to_local(Sockets.art_pin(art,"back",Vector2(.5,.46)))
		top=maxf(top,-pin.y)
	return top

func _bounce(subject:Body,previous:Dictionary) -> bool:
	if subject._current_water()!=null:return false
	var best:Body=null
	var best_top:float=-INF
	for id in view.entities.list_ids():
		var bearer:Body=view.entities.get_entity(id)
		if bearer==subject or not _eligible(bearer) or not active(bearer,"BOUNCY_BACK") or not bearer.motion.grounded or bearer.get_world_location_id()!=subject.get_world_location_id():continue
		var top:float=bounce_top(bearer)
		if float(previous.height)<top or subject.motion.elevation>top or top<=best_top:continue
		if subject.position.distance_to(bearer.position)>bearer.foot_radius()+subject.foot_radius()*.65:continue
		if not subject.fits_walls_at(subject.position,top,subject.foot_radius()):continue
		best=bearer
		best_top=top
	if not is_instance_valid(best):return false
	subject.motion.elevation=best_top
	subject.motion.grounded=false
	subject.motion.vertical_speed=clampf(-float(previous.speed)*1.12,175.0,360.0)
	subject.motion.landing_contact=Vector3.INF
	subject._sync_projection()
	_ring(best.position,best.motion.elevation,38.0*sqrt(best.body_size),Color("#91e6f4"))
	return true

func _stomp(source:Body,contact:Vector3,impact_speed:float) -> void:
	var center:=Vector2(contact.x,contact.y)
	var radius:=clampf(STOMP_RADIUS*sqrt(source.body_size),72.0,340.0)
	for id in view.entities.list_ids():
		var target:Body=view.entities.get_entity(id)
		if target==source or not _eligible(target) or not living(target) or not target.motion.grounded or target.world_motion_scale<=0.0 or target.get_world_location_id()!=source.get_world_location_id():continue
		if absf(target.motion.elevation-contact.z)>9.0:continue
		var gap:=center.distance_to(target.position)
		if gap>radius+target.foot_radius():continue
		if not Body.segment_clears_walls(Vector3(center.x,center.y,contact.z+12.0),Vector3(target.position.x,target.position.y,target.motion.elevation+12.0),source.walls):continue
		var away:=center.direction_to(target.position)
		if away.is_zero_approx():away=Vector2.RIGHT
		target.apply_impulse(away*(90.0*sqrt(target._total_mass())))
		view.knock_body_down(target,away.x if absf(away.x)>.05 else away.y)
		anger.on_threat(source,target)
	view.breakable_terrain.impact(source,contact,radius)
	_ring(center,contact.z,radius,Color("#ffe3a2"))
	view.request_stomp_tremor(center,source.body_size,source._total_mass(),impact_speed)

func _ring(point:Vector2,height:float,radius:float,tint:Color) -> void:
	_rings.append({"point":point-Vector2(0,height),"radius":radius,"tint":tint,"age":0.0})
	if _rings.size()>12:_rings.pop_front()
	queue_redraw()

func _process(dt:float) -> void:
	if not is_instance_valid(view) or not view.pause_world.mode.is_empty():return
	view.breakable_terrain.tick(view.world_clock.sim_delta(dt))
	if _rings.is_empty():return
	for ring in _rings:ring.age=float(ring.age)+view.world_clock.sim_delta(dt)
	for i in range(_rings.size()-1,-1,-1):
		if float(_rings[i].age)>.38:_rings.remove_at(i)
	queue_redraw()

func _draw() -> void:
	for ring in _rings:
		var t:=clampf(float(ring.age)/.38,0.0,1.0)
		var radius:=float(ring.radius)*lerpf(.18,1.0,smoothstep(0.0,1.0,t))
		var tint:Color=ring.tint
		tint.a=.82*(1.0-t)
		draw_set_transform(ring.point,0.0,Vector2(1.0,.48))
		# Broken expanding arcs leave ground detail visible between impacts.
		for i in 7:
			var angle:=i*TAU/7.0+.11
			var span:=(.76-.08*(i%3))*(1.0-.4*t)
			var width:=lerpf(3.4,.65,t)
			draw_arc(Vector2.ZERO,radius,angle,angle+span,16,Color("#935e78",tint.a*.36),width+1.6,true)
			draw_arc(Vector2.ZERO,radius,angle,angle+span,16,tint,width,true)
	draw_set_transform(Vector2.ZERO)
