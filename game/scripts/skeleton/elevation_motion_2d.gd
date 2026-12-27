extends RefCounted
## Vertical motion for a body whose horizontal position belongs to physics.
## Supports are one-way top surfaces described in world coordinates.

const EPSILON := 0.00001
const REST_SPEED := 22.0
const MAX_STEP_RISE := 6.0

var elevation := 0.0
var vertical_speed := 0.0
var grounded := false
var landing_contact := Vector3.INF
var safe_margin := 14.0
var anchor_clearance: Callable
# F6 opts into an exact stationary-support fast path. The cached index
# is only a hint into the CURRENT support array, never retained geometry.
var fast_stationary:=false
var _stationary_support_index:=-1
var _safe_position := Vector2.ZERO
var _safe_elevation := 0.0


func reset_on_surface(point: Vector2, height: float) -> void:
	elevation = height
	vertical_speed = 0.0
	grounded = true
	_safe_position = point
	_safe_elevation = height


func start_on_safe_support(point: Vector2, height: float, surfaces: Array[Dictionary]) -> bool:
	if not _has_support(point, height, surfaces, true):
		return false
	reset_on_surface(point, height)
	return true


func add_impulse(speed_delta: float) -> void:
	if grounded and speed_delta <= 0.0:
		return
	vertical_speed += speed_delta
	if vertical_speed > 0.0:
		grounded = false


func step(from: Vector2, to: Vector2, delta: float, acceleration: float,
		surfaces: Array[Dictionary], bounciness: float = 0.0,
		slabs:Array[Dictionary]=[],radius:=0.0,height_of_body:=0.0) -> void:
	if delta <= EPSILON:
		return
	if acceleration > 0.0 and grounded:
		grounded = false
	# With no XY motion, entering a higher tread is impossible. A live
	# same-height support supplies the full interval as before. Recheck
	# the actual surface each tick (melt, calendar, carrier, breakage).
	if fast_stationary and grounded and from==to and _stationary_supported(to,surfaces):
		if _safe_position!=to or _safe_elevation!=elevation:_update_anchor(to,surfaces)
		return
	var start := from
	var remaining := delta
	while remaining > EPSILON:
		if grounded:
			var next_tread := _entered_tread_height(start,to,surfaces,slabs,radius,height_of_body)
			if next_tread > elevation:
				elevation = next_tread
				_update_anchor(to, surfaces)
				return
			var end_on_support := _support_exit(start, to, surfaces)
			if end_on_support >= 1.0:
				_update_anchor(to, surfaces)
				return
			var lower_tread:=_entered_lower_tread_height(start,to,surfaces,end_on_support)
			if lower_tread<elevation:
				elevation=lower_tread
				vertical_speed=0.
				_update_anchor(to,surfaces)
				return
			start = start.lerp(to, end_on_support)
			remaining *= 1.0 - end_on_support
			grounded = false
		var landing_time := remaining + EPSILON
		var landing_height := elevation
		for surface in surfaces:
			var height: float = surface["height"]
			var impact := _descending_impact(height, acceleration)
			if impact < 0.0 or impact >= landing_time:
				continue
			var position_at_impact := start.lerp(to, clampf(impact / remaining, 0.0, 1.0))
			if not surface_contains(surface, position_at_impact):
				continue
			# Leaving a platform at time zero must not land on its departing edge.
			if impact <= EPSILON and (not surface_contains(surface, to) or (fast_stationary and not _continues_ahead(surface,position_at_impact,to))):
				continue
			landing_time = impact
			landing_height = height
		# Upward contact competes with downward landing within the same
		# physical interval. A slab cannot be crossed by a fast jump.
		var ceiling_time:=remaining+EPSILON
		var ceiling_height:=INF
		for slab:Dictionary in slabs:
			var limit:=float(slab.bottom)-height_of_body
			if elevation>limit+EPSILON:continue
			var impact:=_ascending_impact(limit,acceleration)
			if impact<0.0 or impact>=ceiling_time:continue
			var at:=start.lerp(to,clampf(impact/remaining,0.,1.))
			var rect:Rect2=slab.bounds
			if at.distance_to(at.clamp(rect.position,rect.end))>=radius-EPSILON:
				# The head may pass the underside height just outside the
				# footprint, then enter it during the same XY sweep. Keep
				# the body below the solid if that would end inside it.
				var end_height:=elevation+vertical_speed*remaining+.5*acceleration*remaining*remaining
				if to.distance_to(to.clamp(rect.position,rect.end))>=radius-EPSILON or end_height<=limit or end_height>=float(slab.height):continue
				impact=remaining
			if impact>=ceiling_time:continue
			ceiling_time=impact
			ceiling_height=limit
		if ceiling_time<=remaining and ceiling_time<landing_time:
			start=start.lerp(to,clampf(ceiling_time/remaining,0.,1.))
			remaining-=ceiling_time
			elevation=ceiling_height
			vertical_speed=0.0
			grounded=false
			if acceleration>=0.0:return
			continue
		if landing_time > remaining:
			elevation += vertical_speed * remaining + 0.5 * acceleration * remaining * remaining
			vertical_speed += acceleration * remaining
			return
		var impact_speed := -(vertical_speed + acceleration * landing_time)
		start = start.lerp(to, landing_time / remaining)
		remaining -= landing_time
		elevation = landing_height
		if not landing_contact.is_finite():
			landing_contact = Vector3(start.x, start.y, landing_height)
		var rebound := impact_speed * bounciness
		if rebound >= REST_SPEED:
			vertical_speed = rebound
		else:
			vertical_speed = 0.0
			grounded = true
			_update_anchor(start, surfaces)


func recover() -> Vector2:
	reset_on_surface(_safe_position, _safe_elevation)
	return _safe_position


func snapshot(point: Vector2 = Vector2.INF, supports: Array[Dictionary] = []) -> Dictionary:
	# A support can melt after this body moved but before the profile is written.
	var on_support := grounded and (not point.is_finite() or _has_support(point, elevation, supports, false))
	return {
		"elevation": elevation, "vertical_speed": vertical_speed, "grounded": on_support,
		"anchor": [_safe_position.x, _safe_position.y, _safe_elevation],
	}


func load_snapshot(data: Dictionary, position: Vector2, surfaces: Array[Dictionary],
		minimum_height: float) -> bool:
	var height: Variant = data.get("elevation")
	var speed: Variant = data.get("vertical_speed")
	var on_support: Variant = data.get("grounded")
	var anchor: Variant = data.get("anchor")
	if not _is_finite_number(height) or not _is_finite_number(speed) or not on_support is bool:
		return false
	if float(height) < minimum_height or absf(float(height)) > 100000.0 \
			or absf(float(speed)) > 100000.0 or not anchor is Array or anchor.size() != 3:
		return false
	for coordinate in anchor:
		if not _is_finite_number(coordinate):
			return false
	var safe_position := Vector2(float(anchor[0]), float(anchor[1]))
	var safe_elevation := float(anchor[2])
	if not _has_support(safe_position, safe_elevation, surfaces, true):
		return false
	if on_support and (not is_zero_approx(float(speed))
			or not _has_support(position, float(height), surfaces, false)):
		return false
	_safe_position = safe_position
	_safe_elevation = safe_elevation
	elevation = float(height)
	vertical_speed = float(speed)
	grounded = on_support
	return true


func _ascending_impact(height:float,acceleration:float)->float:
	if absf(acceleration)<EPSILON:
		return maxf(0.,(height-elevation)/vertical_speed) if vertical_speed>EPSILON else -1.
	var discriminant:=vertical_speed*vertical_speed+2.*acceleration*(height-elevation)
	if discriminant<0.:return -1.
	var up_speed:=sqrt(discriminant)
	if up_speed<=EPSILON and not (acceleration>0. and absf(height-elevation)<=EPSILON):return -1.
	var t:=(-vertical_speed+up_speed)/acceleration
	return maxf(0.,t) if t>=-EPSILON else -1.


func _descending_impact(height: float, acceleration: float) -> float:
	if absf(acceleration) < EPSILON:
		return (height - elevation) / vertical_speed if vertical_speed < 0.0 else -1.0
	var discriminant := vertical_speed * vertical_speed + 2.0 * acceleration * (height - elevation)
	if discriminant < 0.0:
		return -1.0
	var descending_speed := sqrt(discriminant)
	if acceleration > 0.0 and descending_speed <= EPSILON:
		return -1.0
	return (-vertical_speed - descending_speed) / acceleration


func _entered_tread_height(from:Vector2,to:Vector2,surfaces:Array[Dictionary],slabs:Array[Dictionary]=[],radius:=0.,head:=0.) -> float:
	var result := elevation
	for surface in surfaces:
		if not surface.get("walk_up", false):
			continue
		var height: float = surface["height"]
		if height > result and height <= elevation + MAX_STEP_RISE and surface_contains(surface,to) \
				and not surface_contains(surface,from):
			# A low ceiling also blocks walking up a tread; never raise a
			# body's head into a solid overhead volume.
			var blocked:=false
			for slab:Dictionary in slabs:
				var rect:Rect2=slab.bounds
				if height<float(slab.height) and height+head>float(slab.bottom)+EPSILON and to.distance_to(to.clamp(rect.position,rect.end))<radius-EPSILON:
					blocked=true
					break
			if not blocked:result = height
	return result


func _entered_lower_tread_height(from:Vector2,to:Vector2,surfaces:Array[Dictionary],exit_fraction:float)->float:
	var from_stair:=surfaces.any(func(s):return s.get("stair_step",false) and is_equal_approx(float(s.height),elevation) and surface_contains(s,from))
	var edge:=from.lerp(to,minf(1.,exit_fraction+maxf(.001,.02/maxf(.001,from.distance_to(to)))))
	var lower:=-INF
	for surface:Dictionary in surfaces:
		var h:=float(surface.height)
		if h>=elevation-EPSILON or elevation-h>MAX_STEP_RISE+EPSILON:continue
		if not (from_stair or surface.get("stair_step",false)):continue
		if not surface_contains(surface,to) or not surface_contains(surface,edge):continue
		lower=maxf(lower,h)
	return lower if is_finite(lower) else elevation


# Only validated static F6 outlines may opt in. A convex hull must contain
# exactly the authored vertices in cyclic order; a star or concave shape
# never receives the shortcut, even if its local edge signs look regular.
static func verified_convex_outline(points:PackedVector2Array)->bool:
	if points.size()<3:return false
	var hull:=Geometry2D.convex_hull(points)
	var n:=points.size()
	if hull.size()==n+1 and hull[0]==hull[n]:hull.resize(n)
	if hull.size()!=n:return false
	for i in n:
		var a:=hull.find(points[i])
		var b:=hull.find(points[(i+1)%n])
		if a<0 or b<0 or posmod(b-a,n) not in [1,n-1]:return false
	return true

# A departing edge of a concave floor may share its final destination
# with the opposite bank. It cannot catch the body at t=0 across the gap.
# Test the real first support interval, rather than only the endpoint;
# otherwise the zero-duration land/depart loop can never consume time.
func _continues_ahead(surface:Dictionary,from:Vector2,to:Vector2)->bool:
	if from.is_equal_approx(to):return true
	var bounds_interval:=_support_interval(from,to-from,surface.bounds)
	if bounds_interval.x>EPSILON or bounds_interval.y<=EPSILON:return false
	if not surface.has("outline"):return true
	var intervals:Array[Vector2]=[]
	_append_outline_intervals(intervals,from,to,surface.outline)
	for span in intervals:
		if span.x<=EPSILON and span.y>EPSILON:return true
	return false

func _continuous_convex_surface(surface:Dictionary,to:Vector2)->bool:
	return (not surface.has("outline") or surface.get("convex_outline",false)) and surface_contains(surface,to)

func _same_convex_support(from:Vector2,to:Vector2,surfaces:Array[Dictionary])->bool:
	if _stationary_support_index>=0 and _stationary_support_index<surfaces.size():
		var hint:=surfaces[_stationary_support_index]
		if is_equal_approx(float(hint.height),elevation) and surface_contains(hint,from):return _continuous_convex_surface(hint,to)
	for i in surfaces.size():
		var floor:=surfaces[i]
		if is_equal_approx(float(floor.height),elevation) and surface_contains(floor,from):
			_stationary_support_index=i
			return _continuous_convex_surface(floor,to)
	return false

func _support_exit(from: Vector2, to: Vector2, surfaces: Array[Dictionary]) -> float:
	# Two points of the same proven convex support imply the entire segment
	# is supported. Curves, holes and chained floors still use exact union.
	if fast_stationary and _same_convex_support(from,to,surfaces):return 1.0
	# Walk across a continuous union of same-height floors in either direction.
	if not _has_support(from, elevation, surfaces, false):
		return 0.0
	var delta := to - from
	var intervals: Array[Vector2] = []
	for surface in surfaces:
		if not is_equal_approx(float(surface["height"]), elevation):
			continue
		var bounds: Rect2 = surface["bounds"]
		var interval := _support_interval(from, delta, bounds)
		if interval.x <= interval.y:
			if surface.has("outline"):
				_append_outline_intervals(intervals,from,to,surface["outline"])
			else:
				intervals.append(interval)
	intervals.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var covered := 0.0
	for interval in intervals:
		if interval.x > covered + EPSILON:
			break
		covered = maxf(covered, interval.y)
		if covered >= 1.0:
			return 1.0
	return covered


func _append_outline_intervals(result: Array[Vector2], from: Vector2, to: Vector2, outline: PackedVector2Array) -> void:
	var delta := to - from
	if delta.length_squared() <= EPSILON * EPSILON:
		if Geometry2D.is_point_in_polygon(from, outline):
			result.append(Vector2(0,1))
		return
	var cuts: Array[float] = [0.0,1.0]
	for i in outline.size():
		var hit: Variant = Geometry2D.segment_intersects_segment(from,to,outline[i],outline[(i+1) % outline.size()])
		if hit != null:
			cuts.append(clampf((hit as Vector2 - from).dot(delta) / delta.length_squared(),0.0,1.0))
	cuts.sort()
	for i in cuts.size()-1:
		if cuts[i+1] - cuts[i] <= EPSILON:
			continue
		if Geometry2D.is_point_in_polygon(from.lerp(to,(cuts[i]+cuts[i+1])*.5),outline):
			result.append(Vector2(cuts[i],cuts[i+1]))


static func surface_contains(surface: Dictionary, point: Vector2, margin: float = 0.0) -> bool:
	var bounds: Rect2 = surface["bounds"]
	if bounds.size.x <= 2.0*margin or bounds.size.y <= 2.0*margin or not bounds.grow(-margin).has_point(point):
		return false
	if not surface.has("outline"):
		return true
	var outline: PackedVector2Array = surface["outline"]
	if not Geometry2D.is_point_in_polygon(point,outline):
		return false
	if margin > 0.0:
		for i in outline.size():
			var edge := Geometry2D.get_closest_point_to_segment(point,outline[i],outline[(i+1)%outline.size()])
			if point.distance_squared_to(edge) < margin*margin:
				return false
	return true


func _support_interval(from: Vector2, delta: Vector2, bounds: Rect2) -> Vector2:
	return rect_interval(from,delta,bounds)


static func rect_interval(from:Vector2,delta:Vector2,bounds:Rect2)->Vector2:
	var entry := 0.0
	var exit := 1.0
	for axis in range(2):
		var origin: float = from[axis]
		var travel: float = delta[axis]
		var low: float = bounds.position[axis]
		var high: float = bounds.end[axis]
		if high <= low:
			return Vector2(1.0, 0.0)
		if absf(travel) <= EPSILON:
			if origin < low or origin >= high:
				return Vector2(1.0, 0.0)
			continue
		var first := (low - origin) / travel
		var last := (high - origin) / travel
		entry = maxf(entry, minf(first, last))
		exit = minf(exit, maxf(first, last))
		if entry > exit:
			return Vector2(1.0, 0.0)
	return Vector2(entry, exit)


func _update_anchor(point: Vector2, surfaces: Array[Dictionary]) -> void:
	if _has_support(point, elevation, surfaces, true) \
			and (not anchor_clearance.is_valid() or anchor_clearance.call(point, elevation)):
		_safe_position = point
		_safe_elevation = elevation


func _stationary_supported(point:Vector2,surfaces:Array[Dictionary])->bool:
	if _stationary_support_index>=0 and _stationary_support_index<surfaces.size():
		var hint:=surfaces[_stationary_support_index]
		if is_equal_approx(float(hint.height),elevation) and surface_contains(hint,point):
			return true
	_stationary_support_index=-1
	for i in surfaces.size():
		var surface:=surfaces[i]
		if is_equal_approx(float(surface.height),elevation) and surface_contains(surface,point):
			_stationary_support_index=i
			return true
	return false


func _has_support(point: Vector2, height: float, surfaces: Array[Dictionary],
		require_safe_anchor: bool) -> bool:
	for surface in surfaces:
		if require_safe_anchor and not surface.get("safe", true):
			continue
		if is_equal_approx(float(surface["height"]), height) \
				and surface_contains(surface, point, safe_margin if require_safe_anchor else 0.0):
			return true
	return false


func _is_finite_number(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value))
