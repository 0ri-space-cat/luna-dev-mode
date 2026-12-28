extends RefCounted
## Coupled horizontal inertia and existing DropMotion for real artifacts.
## Flight keeps a valid dry fallback directly under the moving anchor until
## cross-gap artifact recovery is implemented. No Entity or HUD duplicate.
const Body=preload("res://scripts/skeleton/elevation_body_2d.gd")
const Motion=preload("res://scripts/skeleton/elevation_motion_2d.gd")
const MAX_SPEED:=260.
const FOOT:=9.
const HEAD:=12.
const MASS:=1.0
const DRAG:=4.4
const MAX_HOP_HEIGHT:=90.
# Lowest ordinary compass magnitude (0.25 × 620).
const MIN_DOWNWARD:=155.
var velocities:Dictionary={}

static func wand_identity(w:Node)->String:
	return "wand-copy" if is_instance_valid(w.wand_pair) and w.wand_pair.retained==w.WandPair.DUPLICATE else "wand"

func physical(w:Node)->Dictionary:
	var items:Dictionary={}
	for id:String in w._showcase_ground:
		var row:Dictionary=w._showcase_ground[id]
		if row.has("appearance"):continue # A placed, spatially anchored Luna Door.
		items[id]={"point":row.point,"height":row.drop.elevation,"base_height":row.height,"art":row.icon,"row":row,"motion":row.drop}
	if not is_instance_valid(w.wand_pair):return items
	var retained:String=wand_identity(w)
	if not w.projection.carried:
		items[retained]={"point":w.projection.ground_position,"height":w._wand_drop_motion.elevation,"base_height":w._wand_drop_motion.snapshot().anchor[2],"art":w._ground_wand,"field":w.projection,"motion":w._wand_drop_motion}
	var other=w.wand_pair.other()
	if other!=null and not other.carried:
		var id:="wand-copy" if retained=="wand" else "wand"
		items[id]={"point":other.ground_position,"height":w.duplication_lake.other_motion.elevation,"base_height":w.duplication_lake.other_motion.snapshot().anchor[2],"art":w.duplication_lake.other_art,"field":other,"motion":w.duplication_lake.other_motion}
	return items

func push(w:Node,id:String,impulse:Vector2,lift:=0.)->bool:
	if not impulse.is_finite() or not is_finite(lift) or lift<0. or (impulse.length_squared()<.01 and lift<.01):return false
	var items:=physical(w)
	if not items.has(id):return false
	var row:Dictionary=items[id]
	# The safety guarantee is the same for hand-placed and physical tools.
	if not _support(w,row.point,row.base_height) or not _dry(w,row.point,row.base_height):return false
	var prior:Vector2=velocities.get(id,Vector2.ZERO)
	if impulse.length_squared()>=.01:velocities[id]=(prior+impulse/MASS).limit_length(MAX_SPEED)
	if lift>0.:
		var motion:Motion=row.motion
		var clearance:=maxf(0.,motion.elevation-float(row.base_height))
		var ceiling_speed:=sqrt(2.*MIN_DOWNWARD*maxf(0.,MAX_HOP_HEIGHT-clearance))
		var added:=minf(lift/MASS,maxf(0.,ceiling_speed-motion.vertical_speed))
		if added>0.:
			if motion.grounded:
				motion.reset_on_surface(row.point,float(row.base_height))
				motion.landing_contact=Vector3.INF
			motion.add_impulse(added)
	return true

func _dry(w:Node,point:Vector2,height:float)->bool:
	for volume in w._water_volumes:
		if volume.submerged_fraction(point,height,HEAD)>0.:return false
	return true

func _support(w:Node,point:Vector2,height:float)->bool:
	for surface:Dictionary in w._decks:
		if surface.get("safe",true) and is_equal_approx(Motion.surface_height(surface,point),height) and Motion.surface_contains(surface,point,14.):return true
	return Motion.ramp_safe_anchor(point,height,w._decks,14.)

func _target_base_height(w:Node,id:String,from:Vector2,target:Vector2,height:float,scope:String,items:Dictionary)->float:
	var base_height:float=items[id].get("base_height",height)
	var motion:Motion=items[id].motion
	if not w.spatial.regions.get(scope,{}).get("ramps",[]).is_empty():
		var probe:=Motion.new()
		probe.elevation=base_height
		var trace:=probe._ramp_trace(from,target,w._decks)
		if not trace.is_empty():
			if float(trace.fraction)<1.-Motion.EPSILON:return INF
			base_height=float(trace.height)
	# A hopping tool can approach a slope but may not cross above its
	# current ballistic height; the next real vertical step lands there.
	if not motion.grounded and base_height>height+.002:return INF
	var target_height:=base_height if motion.grounded else height
	if w._entity_location(target)!=scope or not w.spatial.contains(target) or not _support(w,target,base_height) or not _dry(w,target,base_height):return INF
	# Never leave a landing position in a wall or enter an overhead slab.
	if not Body.clears_walls(target,base_height,FOOT,w._walls,HEAD) or not Body.clears_walls(target,target_height,FOOT,w._solid_slabs,HEAD):return INF
	# Keep this supported-hop contract on its actual base surface. Entering
	# above a slab from below would create a different landing surface and
	# might lose the only safe fallback at the edge of its roof.
	for slab:Dictionary in w._solid_slabs:
		if base_height>=float(slab.height) or target_height<float(slab.height):continue
		var footprint:Rect2=slab.bounds
		if target.distance_to(target.clamp(footprint.position,footprint.end))<FOOT:return INF
	if not Body.clears_walls(target,target_height,FOOT,w._walls,HEAD) or not Body.segment_clears_walls(Vector3(from.x,from.y,height+HEAD*.5),Vector3(target.x,target.y,target_height+HEAD*.5),w._walls):return INF
	for other:String in items:
		if other==id:continue
		var row:Dictionary=items[other]
		if target.distance_to(row.point)<2.*FOOT:return INF
	# The existing placement/profile contract also reserves every tool
	# anchor (including airborne drops and the installed Luna Door).
	# Never produce an anchor that the ordinary save restore would reject.
	var placement_id:=id
	if items[id].has("field"):placement_id="wand" if items[id].field==w.projection else "wand-other"
	if not w._clear_of_ground_tools(placement_id,target):return INF
	for identity:String in w.entities.list_ids():
		var body=w.entities.get_entity(identity)
		if not is_instance_valid(body) or body.stowed or body.ghost_phased or body.vortex_captured or body.sink_remaining>0. or (not body.is_visible_in_tree() and not body.has_meta(&"antimemetic_physical")) or body.location_id!=scope:continue
		if (target_height<body.motion.elevation+body.body_height() and body.motion.elevation<target_height+HEAD) or (base_height<body.motion.elevation+body.body_height() and body.motion.elevation<base_height+HEAD):
			if target.distance_to(body.position)<FOOT+body.foot_radius() and target.distance_to(body.position)<=from.distance_to(body.position):return INF
	return base_height


func _clear(w:Node,id:String,from:Vector2,target:Vector2,height:float,scope:String,items:Dictionary)->bool:
	return is_finite(_target_base_height(w,id,from,target,height,scope,items))

func _move(w:Node,row:Dictionary,point:Vector2)->void:
	row.point=point
	# Change only the XY safe anchor. Preserve the same ballistic state
	# and landing event; resetting elevation every horizontal step would
	# turn an actual leap into a decorative planar slide.
	var motion:Motion=row.motion
	var height:=motion.elevation
	var speed:=motion.vertical_speed
	var grounded:=motion.grounded
	motion.reset_on_surface(point,float(row.base_height))
	motion.elevation=float(row.base_height) if grounded else height
	motion.vertical_speed=speed
	motion.grounded=grounded
	if row.has("field"):
		row.field.ground_position=point
		row.field.ground_location_id=w._entity_location(point)
	else:
		row.row.point=point
		row.row.height=float(row.base_height)
		row.row.node.position=point-Vector2(0,float(row.base_height))

func step(w:Node,dt:float)->void:
	if dt<=0.:return
	if velocities.is_empty() and w.airflow.by_location.is_empty():return
	var items:=physical(w)
	for id:String in velocities.keys():
		if not items.has(id):velocities.erase(id)
	# Stable physical identity order also survives JSON key sorting.
	var ids:Array=items.keys()
	ids.sort()
	# Pointer interaction owns only its own anchor, not every other tool.
	for id:String in ids:
		var row:Dictionary=items[id]
		if id=="tamagotchi" and w.utility_artifacts.capsule.busy():
			velocities.erase(id)
			continue
		var retained:bool=id==wand_identity(w)
		if (retained and w._drag_id==w.DRAG_WAND) or w._drag_id==w.DRAG_PREVIEW_PREFIX+id or (row.has("field") and not retained and w.duplication_lake.other_hold>=0.):
			velocities.erase(id)
			continue
		var point:Vector2=row.point
		var height:float=row.height
		var scope:String=w._entity_location(point)
		var velocity:Vector2=velocities.get(id,Vector2.ZERO)
		var flow:=Vector2.ZERO
		if not w.airflow.by_location.is_empty():
			var wind:Vector3=w.airflow.sample_at(Vector3(point.x,point.y,height+HEAD*.5),scope)
			flow=(Vector2(wind.x,wind.y)/(MASS*DRAG)).limit_length(MAX_SPEED)
		var drag:=1.6 if id=="tamagotchi" and w.rift.capsule_scene_active() else DRAG
		var decay:=exp(-drag*dt)
		var next_velocity:=flow+(velocity-flow)*decay
		if velocity.length()<.8 and next_velocity.length()<.8:
			velocities.erase(id)
			continue
		# Substep distance at most 2 px, same law at 30, 60 and high time pace.
		var delta:=flow*dt+(velocity-flow)*(1.-decay)/drag
		var count:=maxi(1,ceili(delta.length()/2.))
		var stopped:=false
		for i in count:
			var next:=point+delta/float(count)
			var base:=_target_base_height(w,id,point,next,height,scope,items)
			if not is_finite(base):
				stopped=true
				break
			row.base_height=base
			if row.motion.grounded:height=base
			point=next
		if point!=row.point:_move(w,row,point)
		if stopped:velocities.erase(id)
		else:velocities[id]=next_velocity

func snapshot(w:Node)->Dictionary:
	var result:Dictionary={}
	if velocities.is_empty():return result
	var items:=physical(w)
	for id:String in velocities:
		var v:Vector2=velocities[id]
		if items.has(id) and v.is_finite() and v.length()>=.8:result[id]=[v.x,v.y]
	return result

func restore(w:Node,data:Variant)->bool:
	if not data is Dictionary or data.size()>24:return false
	var restored:Dictionary={}
	var items:=physical(w)
	for id in data:
		var raw:Variant=data[id]
		if not id is String or not items.has(id) or not raw is Array or raw.size()!=2:return false
		var row:Dictionary=items[id]
		if not _support(w,row.point,row.base_height) or not _dry(w,row.point,row.base_height):return false
		if not raw.all(func(n):return (n is float or n is int) and is_finite(float(n)) and absf(float(n))<=MAX_SPEED+.01):return false
		var v:=Vector2(raw[0],raw[1])
		if v.length()>MAX_SPEED+.01:return false
		restored[id]=v
	velocities=restored
	return true
