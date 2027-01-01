extends RefCounted
## Shared physical contact geometry, not an attachment or a gameplay state.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const LIVING_EXCLUSIONS:=["item","food","drink","potion","tool","prop","fridge","monolith","tree"]
const REACH:=15.
const GAP:=1.
const FOLLOW_SPEED:=260.

static func eligible(world:Node,runtime:Node,body:Body)->bool:
	return runtime.living(body) and world.entities.get_entity(body.entity_id)==body and not body.is_queued_for_deletion() and body.visible and body.motion.grounded and not body.stowed and not body.is_attached() and not body.has_passenger() and not body.is_squeezed() and not body.ghost_phased and not body.vortex_captured and body.sink_remaining<=0. and body.magic_stasis_remaining<=0. and not body.has_meta(&"temporal_discrete") and not body.has_meta(&"antimemetic_fixed") and body.location_id==world._entity_location(body.position) and world.spatial.contains(body.position) and body._is_dry(body.position,body.motion.elevation)

static func clear_pair(source:Body,target:Body)->bool:
	if source.location_id!=target.location_id or absf(source.motion.elevation-target.motion.elevation)>4.:return false
	var a:=Vector3(source.position.x,source.position.y,source.motion.elevation+source.body_height()*.52)
	var b:=Vector3(target.position.x,target.position.y,target.motion.elevation+target.body_height()*.44)
	return Body.segment_clears_walls(a,b,source.walls)

static func distance(source:Body,target:Body)->float:
	return source.foot_radius()+target.foot_radius()+GAP

static func follow(world:Node,source:Body,target:Body,axis:Vector2,step:float)->bool:
	var goal:=target.position+axis*distance(source,target)
	var displacement:=goal-source.position
	# A fast external impulse or a discontinuous movement can detach the
	# attacker; this is not a second portal or a passenger transaction.
	if displacement.length()>FOLLOW_SPEED*step+REACH+5.:return false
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

static func number(value:Variant,lo:float,hi:float)->bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=lo and float(value)<=hi

static func saved_body(row:Dictionary)->bool:
	return row.get("category") not in LIVING_EXCLUSIONS and not row.get("stowed",true) and row.get("life") is Dictionary and row.life.get("alive")==true and row.get("motion") is Dictionary and row.motion.get("grounded")==true and row.get("attachment") is Dictionary and row.attachment.get("carrier_id","") == "" and row.get("magic_stasis",0.)==0.

static func saved_module(row:Dictionary,marks:Dictionary,ability:String)->bool:
	var installed:Variant=row.get("components",{}).get("ABILITY_SET",{})
	if not installed is Dictionary:return false
	if installed.get("ids",[]) is Array and ability in installed.get("ids",[]):return true
	var instances:Variant=installed.get("instances",{})
	if not instances is Dictionary:return false
	for module:Variant in instances.values():
		if module is Dictionary and module.get("enabled")==true and module.get("ability_id")==ability:return true
	var mark:Variant=marks.get(row.id,{})
	return mark is Dictionary and mark.get("ability")==ability and number(mark.get("remaining"),.000001,3600.)


static func saved_radius(row:Dictionary)->float:
	var movement:Variant=row.get("movement")
	if not movement is Dictionary or not number(movement.get("size"),.001,1000.):return -1.
	var base:=float(movement.size)
	var size_state:Variant=row.get("alchemy_size",{})
	var reaction:Variant=row.get("turning_red",{})
	if not size_state is Dictionary or not reaction is Dictionary:return -1.
	var mode:Variant=size_state.get("mode","")
	if not mode is String:return -1.
	var titan:Variant=row.get("alchemy_titan",0.)
	var factor:Variant=reaction.get("factor",1.)
	if not number(titan,0.,3600.) or not number(factor,1.,Body.REACTION_MAX_FACTOR):return -1.
	var actual:=Body._potion_body_size("TITAN" if float(titan)>0. else mode,base)
	if float(factor)>1.:actual=maxf(actual,maxf(base,minf(base*float(factor),Body.REACTION_MAX_SIZE)))
	return Body.FOOT_RADIUS*actual

static func saved_position(row:Dictionary)->Vector2:
	var raw:Variant=row.get("position")
	if not raw is Array or raw.size()!=2 or not raw.all(func(n):return number(n,-10000.,10000.)):return Vector2.INF
	return Vector2(raw[0],raw[1])
