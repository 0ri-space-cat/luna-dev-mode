extends RefCounted
## Ordinary fauna arrival on real contiguous dry support.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")

static func safe_spawn(world:Node,source:Body,point:Vector2,size:float)->bool:
	if not point.is_finite() or not world.spatial.contains(point) or world._entity_location(point)!=source.location_id:return false
	var height:=source.motion.elevation
	var radius:=Body.FOOT_RADIUS*size
	if not source.motion._has_support(point,height,world._decks,true) or not source._is_dry(point,height) or not world.native_perimeter_clear(point,height,radius,true) or not Body.clears_walls(point,height,radius,source.walls,Body.BODY_HEIGHT*size):return false
	# Real contiguous walking support and wall line, not merely a
	# playable endpoint across a water hole or remote level.
	var distance:=source.position.distance_to(point)
	var slices:=maxi(1,ceili(distance/16.))
	for i in range(1,slices+1):
		var p:=source.position.lerp(point,float(i)/float(slices))
		if world._entity_location(p)!=source.location_id or not source.motion._has_support(p,height,world._decks,true) or not source._is_dry(p,height) or not world.native_perimeter_clear(p,height,radius,true) or not Body.clears_walls(p,height,radius,source.walls,Body.BODY_HEIGHT*size):return false
	for candidate:Node in world.entities.live_entities_in_order():
		var other:=candidate as Body
		if other==null or other.stowed or other.location_id!=source.location_id or height>=other.motion.elevation+other.body_height() or other.motion.elevation>=height+Body.BODY_HEIGHT*size:continue
		if other.position.distance_to(point)<other.foot_radius()+radius+3.:return false
	return true
