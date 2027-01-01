extends RefCounted
## Coupled horizontal inertia and existing DropMotion for real artifacts.
## Flight keeps a valid dry fallback directly under the moving anchor until
## cross-gap artifact recovery is implemented. No Entity or HUD duplicate.
const Body=preload("res://alpha2d/scripts/skeleton/elevation_body_2d.gd")
const Motion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const MAX_SPEED:=260.
const FOOT:=9.
const HEAD:=12.
const MASS:=1.0
const DRAG:=4.4
const MAX_HOP_HEIGHT:=90.
# Lowest ordinary compass magnitude (0.25 × 620).
const MIN_DOWNWARD:=155.
var velocities:Dictionary={}

# An artifact has its own fixed footprint, regardless of the current
# carrier's hacked size. Its safe landing and checkpoint use the same
# physical radius (not the default 14 px reserve of a living body).
static func new_motion()->Motion:
	var motion:=Motion.new()
	motion.safe_margin=FOOT
	motion.footprint_radius=FOOT
	return motion

func _real_walls(w:Node)->Array[Dictionary]:
	return w._walls.filter(func(wall):return not wall.get("native_boundary_band",false))

func _volume_clear(w:Node,point:Vector2,height:float,walls:Array[Dictionary])->bool:
	return w.native_perimeter_clear(point,height,FOOT,true) and Body.clears_walls(point,height,FOOT,walls,HEAD)

func anchor_valid(w:Node,point:Vector2,height:float)->bool:
	return point.is_finite() and is_finite(height) and w.spatial.contains(point) and _support(w,point,height) and _dry(w,point,height) and _volume_clear(w,point,height,_real_walls(w))

# Release animation is physical flight too. Start beneath a real ceiling,
# not inside it; this also applies to the otherwise unchanged wand art.
func release_lift(w:Node,point:Vector2,height:float,lift:float)->float:
	for slab:Dictionary in w._solid_slabs:
		var bounds:Rect2=slab.bounds
		if height+HEAD<=float(slab.bottom)+Motion.EPSILON and point.distance_to(point.clamp(bounds.position,bounds.end))<FOOT:
			lift=minf(lift,maxf(0.,float(slab.bottom)-HEAD-height))
	return lift

func _resting_clear(w:Node,point:Vector2,height:float,motion:Motion,walls:Array[Dictionary])->bool:
	return motion._has_support(point,height,w._surfaces,false) and _dry(w,point,height) and _volume_clear(w,point,height,walls)

# Temporary tops are real contacts, but never a permanent recovery pad.
# A deliberate placement still needs its whole footprint on the top and
# a dry, full-footprint fallback at the same XY. A real landing or nudge
# can use a marginal contact, like the existing one-way deck law.
func contact_anchor(w:Node,point:Vector2,height:float,full_contact:=true)->float:
	if anchor_valid(w,point,height):return height
	var walls:=_real_walls(w)
	if not point.is_finite() or not is_finite(height) or not w.spatial.contains(point) or not _resting_clear(w,point,height,new_motion(),walls):return INF
	if full_contact and not w._surfaces.any(func(surface):return is_equal_approx(Motion.surface_height(surface,point),height) and Motion.surface_contains(surface,point,FOOT)):return INF
	var lower:float=-INF
	for surface:Dictionary in w._surfaces:
		var h:=Motion.surface_height(surface,point)
		if h<height-.01 and h>lower and anchor_valid(w,point,h):lower=h
	return lower if is_finite(lower) else INF

func reset_contact(w:Node,motion:Motion,point:Vector2,height:float)->bool:
	var anchor:=contact_anchor(w,point,height,false)
	if not is_finite(anchor):return false
	motion.reset_on_surface(point,height)
	motion._safe_elevation=anchor
	return true

func begin_release(w:Node,motion:Motion,point:Vector2,height:float,lift:float)->bool:
	if not reset_contact(w,motion,point,height):return false
	motion.elevation+=release_lift(w,point,height,lift)
	motion.vertical_speed=-8.
	motion.grounded=false
	motion.landing_contact=Vector3.INF
	return true

# Older compact rows recorded only the actual resting height. Recover
# the nearest full-footprint support below without relocating it.
func migrate_grounded(w:Node,point:Vector2,height:float)->Dictionary:
	var lower:=contact_anchor(w,point,height,false)
	if not is_finite(lower) or lower>=height-.01:return {}
	return {"height":lower,"motion":{"elevation":height,"vertical_speed":0.,"grounded":true,"anchor":[point.x,point.y,lower]}}

# A disappearing observation, timed or elemental top releases every
# actual artifact without replacing its physical pose or fallback.
func release_unsupported(w:Node,removed:Array[Dictionary])->void:
	for row:Dictionary in physical(w).values():
		var motion:Motion=row.motion
		if not motion.grounded or not removed.any(func(surface):return is_equal_approx(Motion.surface_height(surface,row.point),motion.elevation) and surface.bounds.has_point(row.point)):continue
		if not motion._has_support(row.point,motion.elevation,w._surfaces,false):
			motion.grounded=false
			motion.landing_contact=Vector3.INF

# Carriers use the exact same fixed physical footprint as a real shove.
func carrier_sweep_clear(w:Node,row:Dictionary,next:float,walls:Array[Dictionary])->bool:
	var bottom:=minf(row.height,next)
	return w.native_perimeter_clear(row.point,bottom,FOOT,true) and Body.clears_walls(row.point,bottom,FOOT,walls,absf(next-float(row.height))+HEAD)

func carry_on_surface(row:Dictionary,height:float)->void:
	var motion:Motion=row.motion
	motion.elevation=height
	if row.has("row"):
		row.row.height=height
		row.row.node.position=row.point-Vector2(0,height)

# Both current volume and the valid dry recovery anchor must exist.
# Do this after both physical wand identities and every floor tool are
# restored, so JSON ordering cannot hide overlaps with the second wand.
func validate_placed(w:Node)->bool:
	var items:=physical(w)
	var walls:=_real_walls(w)
	for id:String in items:
		var row:Dictionary=items[id]
		var point:Vector2=row.point
		var motion:Motion=row.motion
		if motion._safe_position.distance_to(point)>.1 or not anchor_valid(w,motion._safe_position,motion._safe_elevation) or not _volume_clear(w,point,row.height,walls):return false
		if motion.grounded and not _resting_clear(w,point,row.height,motion,walls):return false
		var placement_id:=id
		if row.has("field"):placement_id="wand" if row.field==w.projection else "wand-other"
		if not w._clear_of_ground_tools(placement_id,point):return false
	return true

static func wand_identity(w:Node)->String:
	return "wand-copy" if is_instance_valid(w.wand_pair) and w.wand_pair.retained==w.WandPair.DUPLICATE else "wand"

func physical(w:Node)->Dictionary:
	var items:Dictionary={}
	for id:String in w._showcase_ground:
		var row:Dictionary=w._showcase_ground[id]
		if row.has("appearance"):continue # A placed, spatially anchored Luna Door.
		items[id]={"point":row.point,"height":row.drop.elevation,"base_height":row.drop.elevation if row.drop.grounded else row.drop._safe_elevation,"art":row.icon,"row":row,"motion":row.drop}
	if not is_instance_valid(w.wand_pair):return items
	var retained:String=wand_identity(w)
	if not w.projection.carried and not w.wand_custody.active():
		items[retained]={"point":w.projection.ground_position,"height":w._wand_drop_motion.elevation,"base_height":w._wand_drop_motion.elevation if w._wand_drop_motion.grounded else w._wand_drop_motion._safe_elevation,"art":w._ground_wand,"field":w.projection,"motion":w._wand_drop_motion}
	var other=w.wand_pair.other()
	if other!=null and not other.carried:
		var id:="wand-copy" if retained=="wand" else "wand"
		items[id]={"point":other.ground_position,"height":w.duplication_lake.other_motion.elevation,"base_height":w.duplication_lake.other_motion.elevation if w.duplication_lake.other_motion.grounded else w.duplication_lake.other_motion._safe_elevation,"art":w.duplication_lake.other_art,"field":other,"motion":w.duplication_lake.other_motion}
	return items

func push(w:Node,id:String,impulse:Vector2,lift:=0.)->bool:
	if not impulse.is_finite() or not is_finite(lift) or lift<0. or (impulse.length_squared()<.01 and lift<.01):return false
	var items:=physical(w)
	if not items.has(id):return false
	var row:Dictionary=items[id]
	# The safety guarantee is the same for hand-placed and physical tools.
	var motion:Motion=row.motion
	if not anchor_valid(w,motion._safe_position,motion._safe_elevation) or motion._safe_position.distance_to(row.point)>.1:return false
	if motion.grounded and not _resting_clear(w,row.point,motion.elevation,motion,_real_walls(w)):return false
	var prior:Vector2=velocities.get(id,Vector2.ZERO)
	if impulse.length_squared()>=.01:velocities[id]=(prior+impulse/MASS).limit_length(MAX_SPEED)
	if lift>0.:
		var clearance:=maxf(0.,motion.elevation-float(row.base_height))
		var ceiling_speed:=sqrt(2.*MIN_DOWNWARD*maxf(0.,MAX_HOP_HEIGHT-clearance))
		var added:=minf(lift/MASS,maxf(0.,ceiling_speed-motion.vertical_speed))
		if added>0.:
			if motion.grounded:
				# Launch from the true current support, not a lower
				# recovery anchor on a partial one-way landing.
				motion.landing_contact=Vector3.INF
			motion.add_impulse(added)
	return true

func _dry(w:Node,point:Vector2,height:float)->bool:
	for volume in w._water_volumes:
		if volume.submerged_fraction(point,height,HEAD)>0.:return false
	return true

func _support(w:Node,point:Vector2,height:float)->bool:
	for surface:Dictionary in w._surfaces:
		if surface.get("safe",true) and is_equal_approx(Motion.surface_height(surface,point),height) and Motion.surface_contains(surface,point,FOOT):return true
	return Motion.ramp_safe_anchor(point,height,w._surfaces,FOOT)

func _target_base_height(w:Node,id:String,from:Vector2,target:Vector2,height:float,scope:String,items:Dictionary,real_walls:Variant=null)->float:
	var base_height:float=items[id].get("base_height",height)
	var motion:Motion=items[id].motion
	if not w.spatial.regions.get(scope,{}).get("ramps",[]).is_empty():
		var probe:=Motion.new()
		probe.elevation=base_height
		var trace:=probe._ramp_trace(from,target,w._surfaces)
		if not trace.is_empty():
			if float(trace.fraction)<1.-Motion.EPSILON:return INF
			base_height=float(trace.height)
	# A hopping tool can approach a slope but may not cross above its
	# current ballistic height; the next real vertical step lands there.
	if not motion.grounded and base_height>height+.002:return INF
	var target_height:=base_height if motion.grounded else height
	if w._entity_location(target)!=scope or not w.spatial.contains(target):return INF
	# Never leave a landing position in a wall or enter an overhead slab.
	var walls:Array[Dictionary]=_real_walls(w) if real_walls==null else real_walls
	if not _dry(w,target,base_height) or not _volume_clear(w,target,base_height,walls) or (not is_equal_approx(base_height,target_height) and not _volume_clear(w,target,target_height,walls)):return INF
	# A partial but real top contact may keep a lower safe anchor. Permit
	# creeping inward instead of trapping an artifact at that edge. The
	# actual top and lower fallback must both remain present at the next XY.
	if not _support(w,target,base_height):
		if not motion.grounded or not _resting_clear(w,target,base_height,motion,walls) or not _support(w,target,motion._safe_elevation) or not _dry(w,target,motion._safe_elevation) or not _volume_clear(w,target,motion._safe_elevation,walls):return INF
	# Keep this supported-hop contract on its actual base surface. Entering
	# above a slab from below would create a different landing surface and
	# might lose the only safe fallback at the edge of its roof.
	for slab:Dictionary in w._solid_slabs:
		if base_height>=float(slab.height) or target_height<float(slab.height):continue
		var footprint:Rect2=slab.bounds
		if target.distance_to(target.clamp(footprint.position,footprint.end))<FOOT:return INF
	if not Body.segment_clears_walls(Vector3(from.x,from.y,height+HEAD*.5),Vector3(target.x,target.y,target_height+HEAD*.5),walls):return INF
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
	var safe_height:=motion._safe_elevation
	var base:float=row.base_height
	motion.reset_on_surface(point,base if _support(w,point,base) else safe_height)
	motion.elevation=base if grounded else height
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
	var walls:=_real_walls(w)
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
			var base:=_target_base_height(w,id,point,next,height,scope,items,walls)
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
		var motion:Motion=row.motion
		if not anchor_valid(w,motion._safe_position,motion._safe_elevation):return false
		if not raw.all(func(n):return (n is float or n is int) and is_finite(float(n)) and absf(float(n))<=MAX_SPEED+.01):return false
		var v:=Vector2(raw[0],raw[1])
		if v.length()>MAX_SPEED+.01:return false
		restored[id]=v
	velocities=restored
	return true
