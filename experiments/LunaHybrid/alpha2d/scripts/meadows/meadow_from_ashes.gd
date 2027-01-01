extends Node2D
## One lethal-hit recovery between actual rests, attached to the existing
## body rather than to a token, species or cosmetic effect.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Fauna=preload("res://alpha2d/scripts/skeleton/fauna_body_2d.gd")
const Sockets=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd")
const ABILITY:="FROM_ASHES"
const REST:=3.0
const HEALTH_RATIO:=.15
const CUE:=.65
const SPENT:=&"ashes_rest_progress"
const VISUAL:=&"ashes_cue_remaining"
var world:Node
var modules:Node
var _has_drawn_cues:=false
signal reborn(identity:String)
signal recharged(identity:String)

func setup(owner:Node,runtime:Node)->void:
	world=owner
	modules=runtime
	z_index=5

static func has_lifecycle(body:Body)->bool:
	return is_instance_valid(body) and body.record!=null and (body is Fauna or body.record.category=="player") and float(body.record.registry.get_spec(body.record.category,"health").get("min",1.0))<=0.0

func spent(body:Body)->bool:
	return is_instance_valid(body) and body.has_meta(SPENT)

# Caller has already resolved a genuinely lethal hit. Do not intercept a
# manual IS_ALIVE change, nonlethal damage, or delayed hypothetical hit.
func try_rebirth(body:Body)->bool:
	if not has_lifecycle(body) or not modules.active(body,ABILITY) or spent(body) or body.stowed:return false
	if world.entities.get_entity(body.entity_id)!=body or body.magic_stasis_remaining>0.0 or body.vortex_captured or body.has_meta(&"temporal_discrete"):return false
	var hp:=maxi(1,ceili(float(body.get_parameter("max_health"))*HEALTH_RATIO))
	if not body.record.set_parameter("health",hp):return false
	body.set_meta(SPENT,0.0)
	body.set_meta(VISUAL,CUE)
	body.thermal_state={}
	# A lethal strike has been consumed, rather than starting natural death
	# and then reviving/replacing the recipient. No extra invulnerability.
	reborn.emit(body.entity_id)
	queue_redraw()
	return true

func tick_body(body:Body,dt:float)->void:
	if dt<=0.0:return
	if body.has_meta(VISUAL):
		var left:=maxf(0.0,float(body.get_meta(VISUAL))-dt)
		if left<=0.0:body.remove_meta(VISUAL)
		else:body.set_meta(VISUAL,left)
		queue_redraw()
	if not spent(body):return
	# Actual consecutive grounded sleep. Re-equipping the token, a single
	# asleep toggle or merely waiting while awake does not recharge it.
	var resting:bool=body.get_parameter("alive") and body.get_parameter("asleep") and body.motion.grounded and not body.is_attached() and not body.has_passenger() and not body.thermal_state.get("mode","") in ["burn","heat"] and body.motion.vertical_speed==0.0 and body.velocity.length()<2.0
	var progress:=float(body.get_meta(SPENT)) + dt if resting else 0.0
	if progress>=REST-.00001:
		body.remove_meta(SPENT)
		recharged.emit(body.entity_id)
	else:body.set_meta(SPENT,progress)

func snapshot()->Dictionary:
	var result:Dictionary={}
	for id in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if spent(body):result[id]=float(body.get_meta(SPENT))
	return result

func restore(raw:Variant)->bool:
	if not raw is Dictionary or raw.size()>world._entity_limit():return false
	for id in raw:
		var progress:Variant=raw[id]
		if not id is String or not (progress is int or progress is float) or not is_finite(float(progress)) or float(progress)<0.0 or float(progress)>=REST:return false
		var body:Body=world.entities.get_entity(id)
		if not has_lifecycle(body):return false
	for id in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if not is_instance_valid(body):continue
		if body.has_meta(SPENT):body.remove_meta(SPENT)
		if body.has_meta(VISUAL):body.remove_meta(VISUAL)
	for id in raw:
		var body:Body=world.entities.get_entity(id)
		body.set_meta(SPENT,float(raw[id]))
	queue_redraw()
	return true

func _process(_dt:float)->void:
	# Clear the last cached draw if the source left the visible scene,
	# was picked up or disappeared before its next active-time tick.
	if _has_drawn_cues:queue_redraw()

func _draw()->void:
	_has_drawn_cues=false
	if not is_instance_valid(world) or not is_instance_valid(world.actor) or not world.observer.luna_eyes_open or world._underside_figure_active:return
	for id in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if not is_instance_valid(body) or not body.has_meta(VISUAL) or not body.get_parameter("alive") or body.stowed or body.get_world_location_id()!=world.actor.get_world_location_id():continue
		var art:Sprite2D=world._visual_for_target(id)
		if not is_instance_valid(art) or art.texture==null or not art.is_visible_in_tree():continue
		_has_drawn_cues=true
		var bounds:=Sockets.visible_bounds(art)
		var center:=to_local(art.to_global(bounds.get_center()))
		var extent:=to_local(art.to_global(bounds.end))-to_local(art.to_global(bounds.position))
		var radius:=clampf(absf(extent.x)*.48,8.0,240.0)
		var height:=clampf(absf(extent.y)*.45,8.0,260.0)
		var t:=clampf(1.0-float(body.get_meta(VISUAL))/CUE,0.,1.)
		# Small generic ash and warm sparks, not a replacement creature cel.
		for i in 14:
			var angle:=float(i)*2.399963
			var k:=float(i%4)/4.
			var p:=center+Vector2(cos(angle)*radius*(.25+.9*t),sin(angle)*height*(.24+.52*t)-height*t)
			var fade:=sin(t*PI)*(.64+.28*k)
			var tint:=Color("#e8ad91").lerp(Color("#fff1ae"),k)
			tint.a=fade
			var r:=clampf(radius*.035,1.,4.)*(.6+.6*k)
			draw_circle(p,r*2.1,Color(tint.r,tint.g,tint.b,fade*.15),true,-1,true)
			draw_circle(p,r,tint,true,-1,true)
