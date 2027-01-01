extends Node2D
## Directed module actions. A body owns the action, not an inventory tool or
## a species-specific sprite. The same request API serves player and future AI.
signal landed(ability:String,source_id:String,target_id:String)
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Sockets=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd")
const Fall=preload("res://alpha2d/scripts/meadows/meadow_knockdown.gd")
const TONGUE:="STICKY_TONGUE"
const WIND:="GUST"
const TIME_JUMP:="TIME_JUMP"
const CLAW_GRIP:="CLAW_GRIP"
const STRONG_HUG:="STRONG_HUG"
const Gust=preload("res://alpha2d/scripts/skeleton/alchemy_gust_2d.gd")
const Effect=preload("res://alpha2d/scripts/meadows/element_vfx.gd")
const Elemental=preload("res://alpha2d/scripts/meadows/meadow_element_module.gd")
const Electric=preload("res://alpha2d/scripts/skeleton/electric_discharge_2d.gd")
const Thermal=preload("res://alpha2d/scripts/skeleton/thermal_reactions_2d.gd")
const WIND_DURATION:=.53
const WIND_POWER:=18
const WIND_REACH:=205.0
var gust:Gust
const EXTEND:=.13
const PULL:=.36
const RETRACT:=.17
const DURATION:=EXTEND+PULL+RETRACT
const REACH:=172.0
var world:Node
var runtime:Node
var actions:Dictionary={}

func setup(owner:Node,modules:Node)->void:
	world=owner
	runtime=modules
	z_index=3
	gust=Gust.new()
	gust.home=world
	add_child(gust)
	gust.hide() # Use the approved shared wind ribbon, not the debug streaks.

static func supports(id:String)->bool:return id in [TONGUE,WIND,TIME_JUMP,CLAW_GRIP,STRONG_HUG] or Elemental.supports(id)
func busy()->bool:return not actions.is_empty()
func active_id(body:Body)->String:
	if not is_instance_valid(body):return ""
	# Luna has one stamp; external callers choose the explicit property.
	if supports(body.temporary_ability) and runtime.active(body,body.temporary_ability):return body.temporary_ability
	for ability in [TONGUE,WIND,Elemental.FIRE,Elemental.BOLT,Elemental.FROST,Elemental.WATER,TIME_JUMP,CLAW_GRIP,STRONG_HUG]:
		if runtime.active(body,ability):return ability
	return ""
func progress(body:Body)->float:
	if not is_instance_valid(body) or not actions.has(body.entity_id):return 1.0
	var row:Dictionary=actions[body.entity_id]
	var duration:float=Elemental.duration(row.ability) if Elemental.supports(row.ability) else (WIND_DURATION if row.ability==WIND else DURATION)
	return clampf(float(row.age)/duration,0.0,1.0)

func _body_available(body:Body)->bool:
	return is_instance_valid(body) and not body.stowed and not body.is_attached() and not body.has_passenger() and not body.ghost_phased and not body.vortex_captured and body.sink_remaining<=0.0 and not body.has_meta(&"temporal_discrete") and not body.has_meta(&"antimemetic_fixed")

func _can_source(body:Body,ability:String)->bool:
	return _body_available(body) and world.entities.get_entity(body.entity_id)==body and runtime.active(body,ability) and body._can_act() and body.motion.grounded and not Fall.active(body)

func _target_ok(source:Body,target:Body,ability:=TONGUE)->bool:
	if ability==CLAW_GRIP:return runtime.grip.can_request(source,target)
	if ability==STRONG_HUG:return runtime.hug.can_request(source,target)
	if not _body_available(target) or world.entities.get_entity(target.entity_id)!=target or target==source or target.get_world_location_id()!=source.get_world_location_id() or not target.is_visible_in_tree():return false
	if Elemental.supports(ability):
		if not _effect_receiver(target,ability):return false
	elif not runtime.living(target) and not target.get_parameter("pickable"):return false
	if target.magic_stasis_remaining>0 or target.world_motion_scale<=0.0:return false
	var art:Sprite2D=world._visual_for_target(target.entity_id)
	if is_instance_valid(art) and not art.is_visible_in_tree():return false
	var offset:=target.position-source.position
	var h:=target.motion.elevation-source.motion.elevation
	if absf(h)>40.0 or Vector3(offset.x,offset.y,h).length()>clampf((WIND_REACH if ability==WIND else REACH)*sqrt(source.body_size),108.0,300.0):return false
	var start:=Vector3(source.position.x,source.position.y,source.motion.elevation+source.body_height()*.52)
	var end:=Vector3(target.position.x,target.position.y,target.motion.elevation+target.body_height()*.4)
	return Body.segment_clears_walls(start,end,source.walls)

# Exact physical body, real range, no free auto-aim or hidden target discovery.
func request(source:Body,ability:String,target:Body=null)->bool:
	if runtime.grip.active(source) or runtime.hug.blocks_attack(source):return false
	if ability==CLAW_GRIP:return runtime.grip.request(source,target)
	if ability==STRONG_HUG:return runtime.hug.request(source,target)
	if ability==TIME_JUMP:
		if is_instance_valid(target) and target!=source:return false
		if not _can_source(source,ability) or actions.has(source.entity_id):return false
		if not runtime.time_jump.request(source):return false
		landed.emit(ability,source.entity_id,source.entity_id)
		return true
	if not supports(ability) or not _can_source(source,ability) or actions.has(source.entity_id) or not _target_ok(source,target,ability):return false
	if source.world_motion_scale<=0.0 or not world.pause_world.mode.is_empty():return false
	if target.position.distance_to(source.position)<source.foot_radius()+target.foot_radius()+3.0:return false
	# The goal is to retrieve a real item or small creature, not teleport or
	# yoink gigantic fixed objects. Heavy mobile targets resist the pull.
	if ability==TONGUE and target._total_mass()>source._total_mass()*8.0:return false
	var delta:=source.position.direction_to(target.position)
	source.set_meta(&"module_aim",delta)
	actions[source.entity_id]={"source":weakref(source),"target":weakref(target),"ability":ability,"age":0.0,"retract_from":1.0,"hit":false,"last":_target_pin(target),"scope":source.get_world_location_id(),"heading":delta}
	if ability==WIND or Elemental.supports(ability):
		var fx:=Effect.new()
		fx.emitter_scale=clampf(sqrt(source.body_size),.65,1.65)
		add_child(fx)
		actions[source.entity_id].fx=fx
		if ability==Elemental.BOLT:
			var discharge:=Electric.new()
			discharge.home=world
			add_child(discharge)
			discharge.pulse_damage.connect(world._remember_creature_health)
			actions[source.entity_id].discharge=discharge
	queue_redraw()
	return true

func request_player(screen:Vector2)->bool:
	var source:Body=world.actor
	var ability:=active_id(source)
	if ability.is_empty() or not world._can_use_scene_controls() or not world._drag_id.is_empty() or world.hud.bag_open or not world.observer.luna_eyes_open or world.hud.catalog_open or world._underside_figure_active:return false
	if ability==TIME_JUMP:return request(source,ability)
	if not screen.is_finite() or not world.get_viewport_rect().has_point(screen) or not world.hud.hit(screen).is_empty():return false
	var best:Body=null
	var gap:=INF
	for id in world.entities.list_ids():
		var target:Body=world.entities.get_entity(id)
		if not world._hack_body_visible(target) or not _target_ok(source,target,ability):continue
		var rect:Rect2=world._hack_pick_rect(target)
		if rect.has_area() and rect.has_point(screen) and screen.distance_squared_to(rect.get_center())<gap:
			best=target
			gap=screen.distance_squared_to(rect.get_center())
	if is_instance_valid(best):return request(source,ability,best)
	if ability in [Elemental.FROST,Elemental.FIRE]:
		var water:Vector3=world.ice_support.pointer(screen,source.get_world_location_id())
		return request_water(source,ability,water)
	return false

# Explicit water target: no invisible target entity and no false inventory item.
func _water_ok(source:Body,ability:String,target:Vector3)->bool:
	if ability not in [Elemental.FROST,Elemental.FIRE] or not target.is_finite():return false
	var point:=Vector2(target.x,target.y)
	var real:Vector3=world.ice_support.water_at(point,source.get_world_location_id())
	if not real.is_finite() or absf(real.z-target.z)>.1:return false
	if ability==Elemental.FIRE and not world.ice_support.frozen_at(point):return false
	var start:=Elemental.point(source,.52)
	if Vector2(start.x,start.y).distance_to(point)<source.foot_radius()+4.0 or start.distance_to(target)>clampf(REACH*sqrt(source.body_size),108.0,300.0):return false
	return Body.segment_clears_walls(start,target,source.walls)

func request_water(source:Body,ability:String,target:Vector3)->bool:
	if not _can_source(source,ability) or actions.has(source.entity_id) or source.world_motion_scale<=0.0 or not world.pause_world.mode.is_empty() or not _water_ok(source,ability,target):return false
	var heading:=source.position.direction_to(Vector2(target.x,target.y))
	source.set_meta(&"module_aim",heading)
	var fx:=Effect.new()
	fx.emitter_scale=clampf(sqrt(source.body_size),.65,1.65)
	add_child(fx)
	actions[source.entity_id]={"source":weakref(source),"target":null,"water":target,"ability":ability,"age":0.0,"hit":false,"scope":source.get_world_location_id(),"heading":heading,"fx":fx}
	return true

func _end(id:String)->void:
	var body:Body=actions[id].source.get_ref()
	if is_instance_valid(body):body.remove_meta(&"module_aim")
	var fx:Node=actions[id].get("fx")
	if is_instance_valid(fx):
		fx.hide()
		fx.queue_free()
	var discharge:Node=actions[id].get("discharge")
	if is_instance_valid(discharge):
		discharge.hide()
		discharge.queue_free()
	actions.erase(id)
	queue_redraw()

func cancel_all()->void:
	for id:String in actions.keys():_end(id)

func tick(dt:float)->void:
	if actions.is_empty():return
	if not world.pause_world.mode.is_empty():return
	for id:String in actions.keys():
		var row:Dictionary=actions[id]
		var source:Body=row.source.get_ref()
		var target:Body=row.target.get_ref() if row.target!=null else null
		if not _can_source(source,row.ability) or source.get_world_location_id()!=row.scope:
			_end(id)
			continue
		# Clock/hack pause never advances the visual or grants delayed hits.
		var step:=dt*source.motion_time_scale()
		if step<=0.0:continue
		if row.ability==WIND:
			_tick_wind(id,row,source,target,step)
			continue
		if Elemental.supports(row.ability):
			_tick_element(id,row,source,target,step)
			continue
		var before:float=row.age
		row.age=minf(DURATION,before+step)
		var valid_target:=is_instance_valid(target) and _target_ok(source,target)
		if before<EXTEND+PULL and not valid_target:
			# Retract smoothly along the last physical target pin without contact.
			row.retract_from=smoothstep(0.0,EXTEND,before) if before<EXTEND else 1.0
			row.age=maxf(row.age,EXTEND+PULL)
		elif valid_target and before<EXTEND+PULL:
			row.last=_target_pin(target)
			source.set_meta(&"module_aim",source.position.direction_to(target.position))
			if row.age>=EXTEND and not row.hit:
				row.hit=true
				if runtime.living(target):
					target.take_nonlethal_damage(2)
					world._remember_creature_health(target)
					runtime.respond_to_attack(source,target)
				landed.emit(row.ability,source.entity_id,target.entity_id)
			if row.hit and row.age>EXTEND and _can_source(source,row.ability):
				# Only the overlapping pull interval imparts real impulse; no
				# dependence on render FPS and no teleporting through collision.
				var pull_dt:=maxf(0.0,minf(row.age,EXTEND+PULL)-maxf(before,EXTEND))
				_pull(source,target,pull_dt)
		if row.age>=DURATION:_end(id)
	queue_redraw()

# The same physical cone as wand wind, but with its own source, no wand
# cooldown/mana or sprite animation. One hit per release and no cross-room push.
func _wind_eligible(body:Body,source:Body)->bool:
	return _body_available(body) and body!=source and body.get_world_location_id()==source.get_world_location_id() and body.is_visible_in_tree() and body.world_motion_scale>0.0 and body.magic_stasis_remaining<=0.0 and (runtime.living(body) or body.get_parameter("pickable")) and body._total_mass()<=maxf(4.0,source._total_mass()*4.0)

func _tick_wind(id:String,row:Dictionary,source:Body,target:Body,step:float)->void:
	row.age=minf(WIND_DURATION,float(row.age)+step)
	var fx:Effect=row.fx
	if not row.hit:
		if not _target_ok(source,target,WIND) or source.position.distance_to(target.position)<source.foot_radius()+target.foot_radius()+3.0:
			_end(id)
			return
		row.heading=source.position.direction_to(target.position)
		source.set_meta(&"module_aim",row.heading)
		if row.age<EXTEND:
			var pin:=to_local(mouth_pin(source))
			fx.present(Effect.Element.WIND,pin,pin+Vector2(row.heading)*20.0,row.age/EXTEND,0.0,-1.0)
			return
		row.hit=true
		var origin:=Vector3(source.position.x,source.position.y,source.motion.elevation+10.0)
		var heading:Vector2=row.heading
		var reach:=clampf(WIND_REACH*sqrt(source.body_size),108.0,300.0)
		var ray:=Vector3(heading.x,heading.y,0.0)*reach
		var limit:=1.0
		if not Body.segment_clears_walls(origin,origin+ray,source.walls):
			var blocked:=1.0
			limit=0.0
			for i in 12:
				var probe:=(blocked+limit)*.5
				if Body.segment_clears_walls(origin,origin+ray*probe,source.walls):limit=probe
				else:blocked=probe
		var struck:=gust.release_at(origin,heading,source,WIND_POWER,reach,1.0,true,_wind_eligible.bind(source))
		row.origin=to_local(mouth_pin(source))
		row.end=to_local(world.layer.to_global(source.position+heading*reach*limit-Vector2(0,origin.z)))
		for body in struck:
			if runtime.living(body):
				if body.has_method("react_to_spell"):body.react_to_spell("WIND",heading)
				runtime.respond_to_attack(source,body)
			landed.emit(WIND,source.entity_id,body.entity_id)
	var age:=maxf(0.0,float(row.age)-EXTEND)
	fx.present(Effect.Element.WIND,row.origin,row.end,0.0,lerpf(.2,1.0,smoothstep(0.0,.136,age)),age)
	if row.age>=WIND_DURATION:_end(id)

func _effect_receiver(body:Body,ability:String)->bool:
	if not _body_available(body) or body.world_motion_scale<=0.0 or body.magic_stasis_remaining>0.0 or not body.is_visible_in_tree():return false
	if ability==Elemental.FIRE:return runtime.living(body) or Thermal.accepts_inactive(body,"PYRO")
	if ability==Elemental.FROST:return Thermal.can_chill(body)
	if ability==Elemental.WATER:return body.get_parameter("alive") or body.get_parameter("pickable") or Thermal.accepts_inactive(body,"HYDRO")
	return runtime.living(body) or Electric.is_conductor(body)

func _effect_blocker(body:Body)->bool:
	return _body_available(body) and body.is_visible_in_tree()

func _chain_receiver(body:Body,source:Body)->bool:
	return is_instance_valid(body) and body.get_world_location_id()==source.get_world_location_id() and _effect_receiver(body,Elemental.BOLT)

func _tick_element(id:String,row:Dictionary,source:Body,target:Body,step:float)->void:
	var ability:String=row.ability
	var fx:Effect=row.fx
	var end_time:=Elemental.duration(ability)
	var previous:float=row.age
	row.age=minf(end_time,previous+step)
	var kind:=Elemental.kind(ability)
	if not row.has("from"):
		if row.has("water"):
			if not _water_ok(source,ability,row.water):
				_end(id)
				return
			row.heading=source.position.direction_to(Vector2(row.water.x,row.water.y))
		else:
			if not _target_ok(source,target,ability) or source.position.distance_to(target.position)<source.foot_radius()+target.foot_radius()+3.0:
				_end(id)
				return
			row.heading=source.position.direction_to(target.position)
		source.set_meta(&"module_aim",row.heading)
		var muzzle:=to_local(mouth_pin(source))
		if row.age<Elemental.WINDUP:
			fx.present(kind,muzzle,muzzle+Vector2(row.heading)*16.0,float(row.age)/Elemental.WINDUP,0.0,-1.0)
			return
		row.from=Elemental.point(source,.52)
		row.to=row.water if row.has("water") else Elemental.point(target,.4)
		row.head=row.from
		row.origin=muzzle
		row.impact=-1.0
	var flight:float=Elemental.FLIGHT[ability]
	if not row.hit:
		var progress:=clampf(maxf(0.0,float(row.age)-Elemental.WINDUP)/flight,0.0,1.0)
		var goal:Vector3=Vector3(row.from).lerp(row.to,progress)
		var hit:=Elemental.sweep(world,source,row.scope,row.head,goal,_effect_blocker)
		row.head=hit.point
		var p:=to_local(world.layer.to_global(Elemental.project(row.head)))
		# Physics sweeps from the body centre. Ease the painted muzzle
		# offset out over the flight so the first cel never starts inside the face.
		if not hit.stopped:
			p+=(Vector2(row.origin)-to_local(world.layer.to_global(Elemental.project(row.from))))*(1.0-progress)
		var receiver:Body=hit.body
		if hit.stopped or progress>=1.0:
			row.hit=true
			row.impact=float(row.age)
			row.contact=p
			row.reacted=false
			if is_instance_valid(receiver) and _effect_receiver(receiver,ability):
				if ability in [Elemental.FIRE,Elemental.FROST] and runtime.crystal.intercept(receiver,source,"PYRO" if ability==Elemental.FIRE else "ICE"):
					row.reacted=true
					runtime.respond_to_attack(source,receiver)
				elif ability==Elemental.FIRE:
					var reaction:=Elemental.burn(receiver,int(Elemental.POWER[ability]))
					row.reacted=reaction.reacted
					if reaction.hurt:world._remember_creature_health(receiver)
					if reaction.hostile:runtime.respond_to_attack(source,receiver)
				elif ability==Elemental.FROST:
					var prior:Dictionary=receiver.thermal_state.duplicate()
					Thermal.apply(receiver,"ICE",int(Elemental.POWER[ability]))
					row.reacted=prior!=receiver.thermal_state
					if row.reacted:runtime.respond_to_attack(source,receiver)
				elif ability==Elemental.WATER:
					var reaction:=Elemental.splash(receiver,source,row.heading,int(Elemental.POWER[ability]))
					row.reacted=reaction.reacted
					if reaction.hostile:runtime.respond_to_attack(source,receiver)
				else:
					var discharge:Electric=row.discharge
					discharge.pulse(receiver,receiver.position,null,int(Elemental.POWER[ability]),source,_chain_receiver.bind(source),runtime.crystal.intercept.bind(source,"ELECTRO"))
					row.reacted=true
					runtime.respond_to_attack(source,receiver)
				if receiver.has_method("react_to_spell") and ability!=Elemental.WATER:receiver.react_to_spell("PYRO" if ability==Elemental.FIRE else ("ICE" if ability==Elemental.FROST else "ELECTRO"),row.heading)
				if row.reacted:landed.emit(ability,source.entity_id,receiver.entity_id)
			elif not hit.stopped and row.has("water") and progress>=1.0:
				row.reacted=world.ice_support.freeze(row.water,row.scope) if ability==Elemental.FROST else world.ice_support.melt(row.water,row.scope)
		else:
			if ability in [Elemental.FIRE,Elemental.FROST]:fx.present_projectile(kind,row.origin,p,Vector2(row.origin).direction_to(p),maxf(0.0,float(row.age)-Elemental.WINDUP))
			else:fx.present(kind,row.origin,p,0.0,1.0,-1.0)
			return
	if row.hit:
		var age:=maxf(0.0,float(row.age)-float(row.impact))
		if ability==Elemental.FIRE:
			fx.present_fire_contact(row.contact,age,row.reacted)
		else:
			fx.present(kind,row.origin,row.contact,0.0,1.0,age)
			if ability==Elemental.BOLT:
				var discharge:Electric=row.discharge
				discharge.tick(step if previous>=float(row.impact) else 0.0)
		if age>=Elemental.AFTER or row.age>=end_time:_end(id)

func _pull(source:Body,target:Body,dt:float)->void:
	var toward:=target.position.direction_to(source.position)
	var gap:=target.position.distance_to(source.position)-source.foot_radius()-target.foot_radius()-7.0
	if gap<=0.0 or dt<=0.0:return
	var ratio:=clampf(source._total_mass()/target._total_mass(),.1,2.0)
	var speed:=minf(240.0*sqrt(ratio),gap*10.0)
	var added:=clampf(speed-target._impulse_velocity.dot(toward),0.0,1200.0*dt*sqrt(ratio))
	if added>0.0:target.apply_impulse(toward*added*target._total_mass())

# Common actor/art socket resolver is independent of every active module.
func mouth_pin(body:Body)->Vector2:return Sockets.mouth(world,body)
func _target_pin(body:Body)->Vector2:return Sockets.center(world,body)

func _draw()->void:
	for row:Dictionary in actions.values():
		if row.ability!=TONGUE:continue
		var source:Body=row.source.get_ref()
		if not is_instance_valid(source) or not source.is_visible_in_tree():continue
		var start:=to_local(mouth_pin(source))
		var end:=to_local(row.last)
		var age:float=row.age
		var reach:=smoothstep(0.0,EXTEND,age) if age<EXTEND else float(row.retract_from)*(1.0-smoothstep(EXTEND+PULL,DURATION,age))
		if reach<=.01:continue
		end=start.lerp(end,reach)
		var length:=start.distance_to(end)
		if length<1.0:continue
		var width:=clampf(4.4*sqrt(source.body_size),2.4,11.0)*smoothstep(0.0,9.0,length)
		var line:=PackedVector2Array()
		var normal:=start.direction_to(end).orthogonal()
		var slack:=1.0-smoothstep(EXTEND,EXTEND+.09,age)+smoothstep(EXTEND+PULL,DURATION,age)
		for i in 21:
			var t:=float(i)/20.0
			var sag:=minf(length*.10,11.0)*(.24+.76*slack)
			line.append(start.lerp(end,t)+Vector2.DOWN*sin(t*PI)*sag)
		# Rounded root and soft tip. The highlight stops short of both ends.
		for edge in [true,false]:
			var color:=Color("#713051") if edge else Color("#f67f99")
			var rim:=1.2 if edge else 0.0
			draw_polyline(line,color,width+rim*2.0,true)
			draw_circle(start,width*.5+rim,color,true,-1.0,true)
			draw_circle(end,width*.79+rim,color,true,-1.0,true)
		if normal.y>0:normal=-normal
		var sheen:=PackedVector2Array()
		for i in range(2,18):sheen.append(line[i]+normal*width*.19)
		draw_polyline(sheen,Color("#ffb7bd"),width*.24,true)
		draw_circle(end+normal*width*.25,width*.23,Color("#ffe4dc"),true,-1.0,true)
