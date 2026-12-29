extends RefCounted
## Physical contact leash. The victim keeps its normal movement and attacks;
## the attacker follows at its edge using a bounded, swept ground correction.
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Fauna=preload("res://scripts/skeleton/fauna_body_2d.gd")
const Fall=preload("res://scripts/meadows/meadow_knockdown.gd")
const ABILITY:="CLAW_GRIP"
const LIVING_EXCLUSIONS:=["item","food","drink","potion","tool","prop","fridge","monolith","tree"]
const CONTACT_REACH:=15.
const CONTACT_GAP:=1.
const FOLLOW_SPEED:=260.
const MAX_DURATION:=6.
const RECOVERY:=1.5
const HIT_INTERVAL:=.5
const DAMAGE:=2
const SHAKE_INTERVAL:=.8
const ESCAPE_CHANCE:=.20
const MAX_RNG:=2147483647
var world:Node
var runtime:Node
var states:Dictionary={}
signal caught(source_id:String,target_id:String)
signal struck(source_id:String,target_id:String,health:int)
signal shaken(target_id:String,source_id:String,escaped:bool)
signal released(source_id:String,target_id:String,reason:String)

func setup(owner:Node,modules:Node)->void:
	world=owner
	runtime=modules

func _new_state(source:Body)->Dictionary:
	return {"body":weakref(source),"rng":1+posmod(randi(),MAX_RNG-1),"cooldown":0.,"link":{}}

func _row(source:Body)->Dictionary:
	if not is_instance_valid(source):return {}
	var row:Dictionary=states.get(source.entity_id,{})
	return row if not row.is_empty() and row.body.get_ref()==source else {}

func active(source:Body)->bool:
	return not _row(source).get("link",{}).is_empty()

func incoming(target:Body)->Body:
	if not is_instance_valid(target):return null
	for id:String in states:
		var row:Dictionary=states[id]
		if not row.link.is_empty() and row.get("target_ref")!=null and row.target_ref.get_ref()==target:
			var source:Body=row.body.get_ref()
			if is_instance_valid(source) and world.entities.get_entity(id)==source:return source
	return null

func _eligible(body:Body)->bool:
	return runtime.living(body) and world.entities.get_entity(body.entity_id)==body and not body.is_queued_for_deletion() and body.visible and body.motion.grounded and not body.stowed and not body.is_attached() and not body.has_passenger() and not body.is_squeezed() and not body.ghost_phased and not body.vortex_captured and body.sink_remaining<=0. and body.magic_stasis_remaining<=0. and not body.has_meta(&"temporal_discrete") and not body.has_meta(&"antimemetic_fixed") and body.location_id==world._entity_location(body.position) and world.spatial.contains(body.position) and body._is_dry(body.position,body.motion.elevation)

func _pair_ok(source:Body,target:Body)->bool:
	if not _eligible(source) or not _eligible(target) or source==target or not runtime.active(source,ABILITY) or not source._can_act() or source.root_remaining>0. or Fall.active(source) or not source.can_directly_harm(target.entity_id):return false
	if source.location_id!=target.location_id or absf(source.motion.elevation-target.motion.elevation)>4.:return false
	var a:=Vector3(source.position.x,source.position.y,source.motion.elevation+source.body_height()*.52)
	var b:=Vector3(target.position.x,target.position.y,target.motion.elevation+target.body_height()*.44)
	return Body.segment_clears_walls(a,b,source.walls)

func _contact_distance(source:Body,target:Body)->float:
	return source.foot_radius()+target.foot_radius()+CONTACT_GAP

func can_request(source:Body,target:Body)->bool:
	if not _pair_ok(source,target) or source.world_motion_scale<=0. or target.world_motion_scale<=0. or not world.pause_world.mode.is_empty() or world.history_jump_pending or world.world_clock.superposition_active():return false
	if active(source) or active(target) or is_instance_valid(incoming(source)) or is_instance_valid(incoming(target)) or runtime.directed.actions.has(source.entity_id) or float(_row(source).get("cooldown",0.))>0.:return false
	if source.position.distance_to(target.position)>_contact_distance(source,target)+CONTACT_REACH:return false
	return source.position.distance_squared_to(target.position)>.0001

func request(source:Body,target:Body)->bool:
	if not can_request(source,target):return false
	var row:=_row(source)
	if row.is_empty():
		row=_new_state(source)
		states[source.entity_id]=row
	var axis:=target.position.direction_to(source.position)
	row.link={"target":target.entity_id,"scope":source.location_id,"axis":[axis.x,axis.y],"age":0.,"hit_wait":HIT_INTERVAL,"shake_wait":SHAKE_INTERVAL,"struck":false}
	_bind(source,target,row)
	caught.emit(source.entity_id,target.entity_id)
	return true

func _witness(source:Body,target:Body,row:Dictionary)->void:
	row.target_ref=weakref(target)
	row.source_epoch=source.local_history_epoch
	row.target_epoch=target.local_history_epoch

func _bind(source:Body,target:Body,row:Dictionary)->void:
	_witness(source,target,row)
	source.voluntary_motion_block_provider=world._module_holds_motion
	source.set_meta(&"claw_grip_attacker",true)
	source.set_meta(&"module_aim",source.position.direction_to(target.position))
	source._stop_active_motion()

func _unbind(source:Body)->void:
	if not is_instance_valid(source):return
	source.remove_meta(&"claw_grip_attacker")
	source.remove_meta(&"module_aim")
	source.voluntary_motion_block_provider=world._module_holds_motion if not world.spatial.burrow_routes.is_empty() else Callable()

func _clear_link(row:Dictionary)->void:
	row.link={}
	row.erase("target_ref")
	row.erase("source_epoch")
	row.erase("target_epoch")
	row.cooldown=RECOVERY

func _release(id:String,reason:String)->void:
	if not states.has(id):return
	var row:Dictionary=states[id]
	if row.link.is_empty():return
	var target_id:String=row.link.target
	_unbind(row.body.get_ref())
	_clear_link(row)
	released.emit(id,target_id,reason)

func release_body(body:Body,reason:String)->void:
	if not is_instance_valid(body):return
	if active(body):_release(body.entity_id,reason)
	var attacker:=incoming(body)
	if is_instance_valid(attacker):_release(attacker.entity_id,reason)

func cancel_all(reason:String)->void:
	for id:String in states.keys():_release(id,reason)

func _link_ok(source:Body,target:Body,row:Dictionary)->bool:
	return _pair_ok(source,target) and source.location_id==row.link.scope and source.local_history_epoch==row.source_epoch and target.local_history_epoch==row.target_epoch and source.position.distance_to(target.position)<=_contact_distance(source,target)+CONTACT_REACH+14.

func _correction(source:Body,target:Body,row:Dictionary,step:float)->bool:
	var axis:=Vector2(float(row.link.axis[0]),float(row.link.axis[1]))
	var goal:=target.position+axis*_contact_distance(source,target)
	var displacement:=goal-source.position
	# A fast external impulse or a discontinuous movement can detach the
	# attacker; this is not a second portal or a passenger transaction.
	if displacement.length()>FOLLOW_SPEED*step+CONTACT_REACH+5.:return false
	var point:=source.position+displacement.limit_length(FOLLOW_SPEED*step)
	if not world.spatial.contains(point) or world._entity_location(point)!=source.location_id:return false
	var height:=source.walk_probe_height(point)
	if not is_finite(height) or absf(height-target.motion.elevation)>4. or not world.native_perimeter_clear(point,height,source.foot_radius(),true) or not source.fits_motion_walls_at(point,height) or not source._clear_step(point,source.motion.elevation,target):return false
	# The contact solver includes the native body footprint; the joint must
	# not step through a third body even when that body has no native layer.
	for other:Node in world.entities.live_entities_in_order():
		if not other is Body or other==source or other==target or other.stowed or other.ghost_phased or not other.visible or other.location_id!=source.location_id:continue
		if height>=other.motion.elevation+other.body_height() or other.motion.elevation>=height+source.body_height():continue
		var required:float=source.foot_radius()+other.foot_radius()
		var nearest:=Geometry2D.get_closest_point_to_segment(other.position,source.position,point)
		if nearest.distance_to(other.position)<required-.65 and point.distance_to(other.position)<source.position.distance_to(other.position)+.001:return false
	# Same bounded correction contract as ordinary contact resolution.
	source.position=point
	source.motion.elevation=height
	source.motion._update_anchor(point,source.surfaces)
	source._sync_projection()
	source.set_meta(&"module_aim",source.position.direction_to(target.position))
	return true

func _draw(row:Dictionary)->float:
	row.rng=(int(row.rng)*48271)%MAX_RNG
	return float(row.rng)/float(MAX_RNG)

func _shake(source:Body,target:Body,row:Dictionary)->bool:
	if not _link_ok(source,target,row) or not target._can_act() or source.world_motion_scale<=0. or target.world_motion_scale<=0. or float(row.link.shake_wait)>0.:return false
	row.link.shake_wait=SHAKE_INTERVAL
	var escaped:=_draw(row)<ESCAPE_CHANCE
	# Every attempt is a real small body motion, not a cosmetic roll.
	var away:=source.position.direction_to(target.position)
	target.apply_impulse(away*(25.*target._total_mass()))
	if escaped:
		source.apply_impulse(-away*(55.*source._total_mass()))
		_release(source.entity_id,"SHAKEN")
	shaken.emit(target.entity_id,source.entity_id,escaped)
	return true

func shake_target(target:Body)->bool:
	var source:=incoming(target)
	return is_instance_valid(source) and target.accepts_player_input() and _shake(source,target,_row(source))

func shake_candidate(target:Body,screen:Vector2)->bool:
	var source:=incoming(target)
	return is_instance_valid(source) and screen.is_finite() and world.hud.hit(screen).is_empty() and world._hack_body_visible(source) and world._hack_pick_rect(source).has_point(screen)

func _damage(source:Body,target:Body,row:Dictionary)->void:
	if target==world.actor and target.record.category=="player":
		world.player_life.damage(target,DAMAGE)
	elif target is Fauna:
		target.take_resolved_damage(DAMAGE)
	else:
		target.take_nonlethal_damage(DAMAGE)
	world._remember_creature_health(target)
	if not row.link.is_empty() and not row.link.struck:
		row.link.struck=true
		runtime.respond_to_attack(source,target)
	if is_instance_valid(target):struck.emit(source.entity_id,target.entity_id,int(target.get_parameter("health")))

func tick(dt:float,pursuing:Array[Body])->void:
	if states.is_empty() and pursuing.is_empty():return
	if not is_instance_valid(world) or not world.pause_world.mode.is_empty():return
	if world.history_jump_pending:return
	if world.world_clock.superposition_active() or (is_instance_valid(world.white_void) and world.white_void.active) or (is_instance_valid(world.superposition) and world.superposition.escaping()):
		cancel_all("SUPERPOSITION")
		return
	for id:String in states.keys():
		var row:Dictionary=states[id]
		var source:Body=row.body.get_ref()
		if not is_instance_valid(source) or world.entities.get_entity(id)!=source:
			if not row.link.is_empty():_release(id,"REMOVED")
			states.erase(id)
			continue
		var source_step:=dt*source.motion_time_scale()
		if row.link.is_empty():
			if not source.stowed and source.magic_stasis_remaining<=0. and not source.has_meta(&"temporal_discrete"):row.cooldown=maxf(0.,float(row.cooldown)-source_step)
			continue
		var target:Body=row.target_ref.get_ref()
		if not _link_ok(source,target,row):
			_release(id,"SEPARATED")
			continue
		var step:=minf(source_step,dt*target.motion_time_scale())
		if step<=0.:continue
		if not _correction(source,target,row,step):
			_release(id,"OBSTRUCTED")
			continue
		var link:Dictionary=row.link
		link.age=minf(MAX_DURATION,float(link.age)+step)
		link.shake_wait=maxf(0.,float(link.shake_wait)-step)
		# A chasing or otherwise autonomous victim struggles on its own;
		# an explicitly controlled victim uses pointed E, without a new key.
		if target.get_parameter("ai_enabled") and target.get_parameter("control_source")=="NONE" and _shake(source,target,row) and row.link.is_empty():continue
		link.hit_wait=maxf(0.,float(link.hit_wait)-step)
		if link.hit_wait<=.000001 and source.position.distance_to(target.position)<=_contact_distance(source,target)+2.:
			link.hit_wait=HIT_INTERVAL
			_damage(source,target,row)
			if row.link.is_empty() or not _link_ok(source,target,row):
				_release(id,"CONTACT_ENDED")
				continue
		if link.age>=MAX_DURATION:_release(id,"EXPIRED")
	# Autonomous aggression is established by the ordinary behavior brain.
	# Proximity, FRIEND, neutral wandering and a visible click alone are not
	# a new hostile AI rule.
	for body:Body in pursuing:
		if not is_instance_valid(body) or body.brain.last_resolved_mode!="CHASE" or body.brain.last_target_id.is_empty():continue
		if not runtime.active(body,ABILITY) or active(body) or float(_row(body).get("cooldown",0.))>0.:continue
		if not body.is_pursuing(body.brain.last_target_id):continue
		var prey:=world.entities.get_entity(body.brain.last_target_id) as Body
		if is_instance_valid(prey):request(body,prey)

func snapshot()->Dictionary:
	var result:Dictionary={}
	for id:String in states:
		var row:Dictionary=states[id]
		var source:Body=row.body.get_ref()
		if not is_instance_valid(source) or world.entities.get_entity(id)!=source:continue
		var link:Dictionary=row.link.duplicate(true)
		var remaining:float=row.cooldown
		if not link.is_empty() and not _link_ok(source,row.target_ref.get_ref(),row):
			link={}
			remaining=RECOVERY
		result[id]={"rng":row.rng,"cooldown":remaining,"link":link}
	return result

static func _number(value:Variant,lo:float,hi:float)->bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=lo and float(value)<=hi

static func _saved_body(row:Dictionary)->bool:
	return row.get("category") not in LIVING_EXCLUSIONS and not row.get("stowed",true) and row.get("life") is Dictionary and row.life.get("alive")==true and row.get("motion") is Dictionary and row.motion.get("grounded")==true and row.get("attachment") is Dictionary and row.attachment.get("carrier_id","") == "" and row.get("magic_stasis",0.)==0.

static func _saved_module(row:Dictionary,marks:Dictionary)->bool:
	var installed:Variant=row.get("components",{}).get("ABILITY_SET",{})
	if not installed is Dictionary:return false
	if installed.get("ids",[]) is Array and ABILITY in installed.get("ids",[]):return true
	var instances:Variant=installed.get("instances",{})
	if not instances is Dictionary:return false
	for module:Variant in instances.values():
		if module is Dictionary and module.get("enabled")==true and module.get("ability_id")==ABILITY:return true
	var mark:Variant=marks.get(row.id,{})
	return mark is Dictionary and mark.get("ability")==ABILITY and _number(mark.get("remaining"),.000001,3600.)


static func _saved_radius(row:Dictionary)->float:
	var movement:Variant=row.get("movement")
	if not movement is Dictionary or not _number(movement.get("size"),.001,1000.):return -1.
	var base:=float(movement.size)
	var size_state:Variant=row.get("alchemy_size",{})
	var reaction:Variant=row.get("turning_red",{})
	if not size_state is Dictionary or not reaction is Dictionary:return -1.
	var mode:Variant=size_state.get("mode","")
	if not mode is String:return -1.
	var titan:Variant=row.get("alchemy_titan",0.)
	var factor:Variant=reaction.get("factor",1.)
	if not _number(titan,0.,3600.) or not _number(factor,1.,Body.REACTION_MAX_FACTOR):return -1.
	var actual:=Body._potion_body_size("TITAN" if float(titan)>0. else mode,base)
	if float(factor)>1.:actual=maxf(actual,maxf(base,minf(base*float(factor),Body.REACTION_MAX_SIZE)))
	return Body.FOOT_RADIUS*actual

static func _saved_position(row:Dictionary)->Vector2:
	var raw:Variant=row.get("position")
	if not raw is Array or raw.size()!=2 or not raw.all(func(n):return _number(n,-10000.,10000.)):return Vector2.INF
	return Vector2(raw[0],raw[1])

static func valid_state(raw:Variant,ids:Dictionary,marks:Variant)->bool:
	if not raw is Dictionary or raw.size()>ids.size() or not marks is Dictionary:return false
	var paired:Dictionary={}
	for id in raw:
		if not id is String or not ids.has(id) or ids[id].get("category") in LIVING_EXCLUSIONS:return false
		var row:Variant=raw[id]
		if not row is Dictionary or row.size()!=3 or not row.keys().all(func(k):return k in ["rng","cooldown","link"]):return false
		if not _number(row.get("rng"),1,MAX_RNG-1) or float(row.rng)!=floorf(float(row.rng)) or not _number(row.get("cooldown"),0.,RECOVERY) or not row.get("link") is Dictionary:return false
		var link:Dictionary=row.link
		if link.is_empty():continue
		if row.cooldown!=0. or link.size()!=7 or not link.keys().all(func(k):return k in ["target","scope","axis","age","hit_wait","shake_wait","struck"]):return false
		if not link.get("target") is String or not ids.has(link.target) or link.target==id or paired.has(id) or paired.has(link.target):return false
		var source:Dictionary=ids[id]
		var target:Dictionary=ids[link.target]
		if not _saved_body(source) or not _saved_body(target) or not _saved_module(source,marks) or not link.get("scope") is String or link.scope.is_empty() or link.scope!=source.get("location_id") or link.scope!=target.get("location_id"):return false
		for member:Dictionary in ids.values():
			var attachment:Variant=member.get("attachment",{})
			if not attachment is Dictionary or attachment.get("carrier_id","") in [id,link.target]:return false
		if not link.get("axis") is Array or link.axis.size()!=2 or not link.axis.all(func(n):return _number(n,-1.,1.)) or absf(Vector2(link.axis[0],link.axis[1]).length()-1.)>.01:return false
		if not _number(link.get("age"),0.,MAX_DURATION) or not _number(link.get("hit_wait"),0.,HIT_INTERVAL) or not _number(link.get("shake_wait"),0.,SHAKE_INTERVAL) or not link.get("struck") is bool:return false
		if not _number(source.motion.get("elevation"),-1000.,1000.) or not _number(target.motion.get("elevation"),-1000.,1000.) or absf(float(source.motion.elevation)-float(target.motion.elevation))>4.:return false
		var sr:=_saved_radius(source)
		var tr:=_saved_radius(target)
		var sp:=_saved_position(source)
		var tp:=_saved_position(target)
		if sr<=0. or tr<=0. or not sp.is_finite() or not tp.is_finite() or sp.distance_to(tp)>sr+tr+CONTACT_GAP+CONTACT_REACH+14.:return false
		if source.life.get("asleep",false) or not _number(source.get("paralysis",0.),0.,0.):return false
		paired[id]=true
		paired[link.target]=true
	return true

func restore(raw:Dictionary)->void:
	for row:Dictionary in states.values():
		if not row.link.is_empty():_unbind(row.body.get_ref())
	states.clear()
	for id:String in raw:
		var source:Body=world.entities.get_entity(id)
		var row:Dictionary=raw[id].duplicate(true)
		row.body=weakref(source)
		states[id]=row
		if row.link.is_empty():continue
		var target:Body=world.entities.get_entity(row.link.target)
		_witness(source,target,row)
		if not _link_ok(source,target,row):
			# A changed authored wall can invalidate a historically legal
			# joint. Preserve the bodies' restored motion, never bind then
			# cancel a movement belonging to an already detached body.
			_clear_link(row)
			continue
		_bind(source,target,row)
