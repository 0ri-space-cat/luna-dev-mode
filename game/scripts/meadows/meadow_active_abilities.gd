extends Node2D
## Directed module actions. A body owns the action, not an inventory tool or
## a species-specific sprite. The same request API serves player and future AI.
signal landed(ability:String,source_id:String,target_id:String)
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
const Fall=preload("res://scripts/meadows/meadow_knockdown.gd")
const TONGUE:="STICKY_TONGUE"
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

static func supports(id:String)->bool:return id==TONGUE
func busy()->bool:return not actions.is_empty()
func active_id(body:Body)->String:
	return TONGUE if is_instance_valid(body) and runtime.active(body,TONGUE) else ""
func progress(body:Body)->float:
	return clampf(float(actions.get(body.entity_id,{}).get("age",DURATION))/DURATION,0.0,1.0) if is_instance_valid(body) else 1.0

func _body_available(body:Body)->bool:
	return is_instance_valid(body) and not body.stowed and not body.is_attached() and not body.has_passenger() and not body.ghost_phased and not body.vortex_captured and body.sink_remaining<=0.0 and not body.has_meta(&"temporal_discrete") and not body.has_meta(&"antimemetic_fixed")

func _can_source(body:Body,ability:String)->bool:
	return _body_available(body) and world.entities.get_entity(body.entity_id)==body and runtime.active(body,ability) and body._can_act() and body.motion.grounded and not Fall.active(body)

func _target_ok(source:Body,target:Body)->bool:
	if not _body_available(target) or world.entities.get_entity(target.entity_id)!=target or target==source or target.get_world_location_id()!=source.get_world_location_id() or not target.is_visible_in_tree():return false
	if not runtime.living(target) and not target.get_parameter("pickable"):return false
	if target.magic_stasis_remaining>0 or target.world_motion_scale<=0.0:return false
	var art:Sprite2D=world._visual_for_target(target.entity_id)
	if is_instance_valid(art) and not art.is_visible_in_tree():return false
	var offset:=target.position-source.position
	var h:=target.motion.elevation-source.motion.elevation
	if absf(h)>40.0 or Vector3(offset.x,offset.y,h).length()>clampf(REACH*sqrt(source.body_size),108.0,300.0):return false
	var start:=Vector3(source.position.x,source.position.y,source.motion.elevation+source.body_height()*.52)
	var end:=Vector3(target.position.x,target.position.y,target.motion.elevation+target.body_height()*.4)
	return Body.segment_clears_walls(start,end,source.walls)

# Exact physical body, real range, no free auto-aim or hidden target discovery.
func request(source:Body,ability:String,target:Body)->bool:
	if not supports(ability) or not _can_source(source,ability) or actions.has(source.entity_id) or not _target_ok(source,target):return false
	if source.world_motion_scale<=0.0 or not world.pause_world.mode.is_empty():return false
	if target.position.distance_to(source.position)<source.foot_radius()+target.foot_radius()+3.0:return false
	# The goal is to retrieve a real item or small creature, not teleport or
	# yoink gigantic fixed objects. Heavy mobile targets resist the pull.
	if target._total_mass()>source._total_mass()*8.0:return false
	var delta:=source.position.direction_to(target.position)
	source.set_meta(&"module_aim",delta)
	actions[source.entity_id]={"source":weakref(source),"target":weakref(target),"ability":ability,"age":0.0,"retract_from":1.0,"hit":false,"last":_target_pin(target),"scope":source.get_world_location_id()}
	queue_redraw()
	return true

func request_player(screen:Vector2)->bool:
	var source:Body=world.actor
	var ability:=active_id(source)
	if ability.is_empty() or not world._can_use_scene_controls() or not world._drag_id.is_empty() or world.hud.bag_open or not world.observer.luna_eyes_open or world.hud.catalog_open or world._underside_figure_active or not screen.is_finite() or not world.get_viewport_rect().has_point(screen) or not world.hud.hit(screen).is_empty():return false
	var best:Body=null
	var gap:=INF
	for id in world.entities.list_ids():
		var target:Body=world.entities.get_entity(id)
		if not world._hack_body_visible(target) or not _target_ok(source,target):continue
		var rect:Rect2=world._hack_pick_rect(target)
		if rect.has_area() and rect.has_point(screen) and screen.distance_squared_to(rect.get_center())<gap:
			best=target
			gap=screen.distance_squared_to(rect.get_center())
	return is_instance_valid(best) and request(source,ability,best)

func _end(id:String)->void:
	var body:Body=actions[id].source.get_ref()
	if is_instance_valid(body):body.remove_meta(&"module_aim")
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
		var target:Body=row.target.get_ref()
		if not _can_source(source,row.ability) or source.get_world_location_id()!=row.scope:
			_end(id)
			continue
		# Clock/hack pause never advances the visual or grants delayed hits.
		var step:=dt*source.motion_time_scale()
		if step<=0.0:continue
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
		var source:Body=row.source.get_ref()
		if not is_instance_valid(source) or not source.is_visible_in_tree():continue
		var start:=to_local(mouth_pin(source))
		var end:=to_local(row.last)
		var age:float=row.age
		var reach:=smoothstep(0.0,EXTEND,age) if age<EXTEND else float(row.retract_from)*(1.0-smoothstep(EXTEND+PULL,DURATION,age))
		if reach<=.01:continue
		end=start.lerp(end,reach)
		var width:=clampf(6.2*sqrt(source.body_size),3.0,16.0)
		var line:=PackedVector2Array()
		for i in 13:
			var t:=float(i)/12.0
			line.append(start.lerp(end,t)+Vector2(0,sin(t*PI)*minf(start.distance_to(end)*.047,7.0)))
		draw_polyline(line,Color("#793c65"),width+2.2,true)
		draw_polyline(line,Color("#ec83ad"),width,true)
		var sheen:=PackedVector2Array()
		for p in line:sheen.append(p-Vector2(0,width*.19))
		draw_polyline(sheen,Color("#ffb8ce"),maxf(1.0,width*.23),true)
		draw_circle(end,width*.68,Color("#793c65"),true,-1.0,true)
		draw_circle(end,width*.54,Color("#ec83ad"),true,-1.0,true)
		draw_circle(end-Vector2(0,width*.17),width*.19,Color("#ffd5e4"),true,-1.0,true)
