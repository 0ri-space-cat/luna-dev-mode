extends RefCounted
## Directed flight and contained swimming use the same mounted spatial solids and height planes as
## native motion. Graph waypoints are only instructions to the physical body.
## A route never moves a body, changes its abilities or grants hidden support.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Motion=Body.ElevationMotion
const MAX_WAYPOINTS:=46
const MAX_PLANES:=22
const MAX_EXPANSIONS:=360
const CEILING:=330.
const EDGE_GAP:=4.
const HEIGHT_GAP:=9.
var world:Node
var body:Body
var scope:Dictionary
var outline:PackedVector2Array
var walls:Array[Dictionary]=[]
var decks:Array[Dictionary]=[]
var water:Array=[]
var radius:=0.
var footprint:=0.
var head:=0.
var low:=0.
var high:=CEILING
var expanded:=0
var swim_volume:Variant=null
var mouths:Array[Dictionary]=[]
var permitted_passage:=""

func setup(view:Node,entity:Body,medium:="AIR",selected_water:Variant=null,location:="",allowed_passage:="")->bool:
	world=view
	body=entity
	var address:String=body.location_id if location.is_empty() else location
	scope=world.spatial.regions.get(address,{})
	if scope.is_empty():return false
	outline=scope.deck.get("outline",PackedVector2Array())
	if medium=="SWIM":
		swim_volume=entity._current_water() if selected_water==null else selected_water
		# A route may be planned from a real future bank point, not just
		# the body's currently occupied water. Never accept invented water.
		if swim_volume==null or not body.water_volumes.has(swim_volume) or not swim_volume.deep_basin or not scope.bounds.intersects(swim_volume.bounds):return false
		outline=Motion.ramp_outline({"bounds":swim_volume.bounds})
		permitted_passage=allowed_passage
		for mouth:Dictionary in world.spatial.swim_passages.get(address,[]):
			if mouth.bounds==swim_volume.bounds:mouths.append(mouth)
		low=swim_volume.bottom
		high=swim_volume.surface
		# A normal unprotected saddle is physically safe only while the
		# passenger's head stays above water; use the very same limit
		# for planning, never create a new protection attribute from SWIM.
		if body.has_rider() and not body._protected_seat:
			low=maxf(low,high-body._attachment_height(false)-body._rider.body_height()+.05)
	if outline.size()<3:return false
	footprint=body.group_foot_radius()
	radius=footprint+EDGE_GAP
	head=body.group_height()+2.
	# Region boundary is checked against the exact authored contour below,
	# not against inflated sampling bands which may cover open air inside it.
	for wall:Dictionary in body.walls:
		if scope.bounds.intersects(wall.bounds) and not wall.get("native_boundary_band",false) and (body.has_passenger() or not body._ignores_wall_in_motion(wall)):walls.append(wall)
	for deck:Dictionary in body.surfaces:
		if scope.bounds.intersects(deck.bounds):decks.append(deck)
	for volume in body.water_volumes:
		if scope.bounds.intersects(volume.bounds):water.append(volume)
	return true

static func xy(at:Vector3)->Vector2:return Vector2(at.x,at.y)
static func xyz(p:Vector2,h:float)->Vector3:return Vector3(p.x,p.y,h)

func _inside(point:Vector2,margin:float)->bool:
	if not Geometry2D.is_point_in_polygon(point,outline):return false
	for i in outline.size():
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point,outline[i],outline[(i+1)%outline.size()]))<margin-.001:return false
	return true

func _boundary_segment(a:Vector2,b:Vector2,margin:float)->bool:
	if not _inside(a,margin) or not _inside(b,margin):return false
	if a.is_equal_approx(b):return true
	for i in outline.size():
		var p:=outline[i]
		var q:=outline[(i+1)%outline.size()]
		if Geometry2D.segment_intersects_segment(a,b,p,q)!=null:return false
		# In two dimensions the nearest distance of disjoint segments is
		# attained at an endpoint, including parallel and collinear cases.
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))<margin-.001 or q.distance_to(Geometry2D.get_closest_point_to_segment(q,a,b))<margin-.001:return false
	return true

func _volumes_clear(a:Vector3,b:Vector3,margin:float)->bool:
	var p:=xy(a)
	var q:=xy(b)
	var sweep:=Rect2(p,Vector2.ZERO).expand(q).grow(margin+.01)
	var z_low:=minf(a.z,b.z)
	var z_high:=maxf(a.z,b.z)+head
	for wall:Dictionary in walls:
		if z_low>=float(wall.height)-.01 or z_high<=float(wall.get("bottom",-100000.))+.01 or not sweep.intersects(wall.bounds):continue
		var box:Rect2=wall.bounds.grow(margin)
		var interval:=Motion.rect_interval(p,q-p,box)
		if interval.x>interval.y:continue
		var z1:=lerpf(a.z,b.z,interval.x)
		var z2:=lerpf(a.z,b.z,interval.y)
		if minf(z1,z2)<float(wall.height)-.01 and maxf(z1,z2)+head>float(wall.get("bottom",-100000.))+.01:return false
	for volume in water:
		if volume==swim_volume:continue
		if z_low>=volume.surface+1. or z_high<=volume.bottom or not sweep.intersects(volume.bounds):continue
		var interval:=Motion.rect_interval(p,q-p,volume.bounds.grow(margin))
		if interval.x>interval.y:continue
		var z1:=lerpf(a.z,b.z,interval.x)
		var z2:=lerpf(a.z,b.z,interval.y)
		if minf(z1,z2)<volume.surface+1. and maxf(z1,z2)+head>volume.bottom:return false
	return true

# A normal in-region path must not deliberately drive through a
# physical seam. This is path selection only; native impulses and manual
# input still obey the actual crossing law without artificial walls.
func _unplanned_crossing(a:Vector3,b:Vector3)->bool:
	for mouth:Dictionary in mouths:
		if mouth.id==permitted_passage:continue
		var normal:Vector2=mouth.normal
		var before:float=(xy(a)-mouth.point).dot(normal)
		var after:float=(xy(b)-mouth.point).dot(normal)
		if before>0. or after<=0. or after-before<.0001:continue
		var at:=a.lerp(b,clampf(-before/(after-before),0.,1.))
		# Allow a margin for the real feedback stroke's small variation
		# around each planned height and horizontal center.
		if at.z>=float(mouth.floor)-3. and at.z+body.group_height()<=float(mouth.ceiling)+3. and absf((xy(at)-mouth.point).dot(normal.orthogonal()))+footprint<=float(mouth.half_width)+3.:return true
	return false

# The flight graph has horizontal and vertical legs. A downward leg cannot
# pass through a one-way deck (upward flight may pass from underneath).
# The final native body solver remains authoritative on actual collisions.
func clear_leg(a:Vector3,b:Vector3,relaxed_start:=false)->bool:
	if not a.is_finite() or not b.is_finite() or a.z<low-.01 or b.z<low-.01 or a.z>high+.01 or b.z>high+.01:return false
	var vertical:=xy(a).is_equal_approx(xy(b))
	if not vertical and absf(a.z-b.z)>0.01:return false
	var margin:=maxf(.1,footprint-.15) if relaxed_start else radius
	if not _boundary_segment(xy(a),xy(b),margin) or not _volumes_clear(a,b,margin) or _unplanned_crossing(a,b):return false
	if vertical and b.z<a.z-.01:
		for deck:Dictionary in decks:
			if not Motion.surface_contains(deck,xy(a)):continue
			var h:=Motion.surface_height(deck,xy(a))
			if a.z>=h-.01 and b.z<h-.01:return false
	return true

func point_clear(at:Vector3)->bool:return clear_leg(at,at)

func _link(a:Vector3,b:Vector3,relaxed:=false)->Array[Vector3]:
	if a.is_equal_approx(b):return [b] if clear_leg(a,b,relaxed) else []
	if clear_leg(a,b,relaxed):return [b]
	for mid in [xyz(xy(a),b.z),xyz(xy(b),a.z)]:
		if mid.is_equal_approx(a) or mid.is_equal_approx(b):continue
		if clear_leg(a,mid,relaxed) and clear_leg(mid,b):return [mid,b]
	return []

func _append_plane(planes:Array[float],h:float)->void:
	if h<low or h>high or planes.any(func(x):return absf(x-h)<.75):return
	planes.append(h)

func _planes(a:Vector3,b:Vector3)->Array[float]:
	var planes:Array[float]=[a.z]
	_append_plane(planes,b.z)
	if swim_volume!=null:
		for h in [low+4.,lerpf(low,high,.5),high-6.]:_append_plane(planes,h)
	_append_plane(planes,10.)
	_append_plane(planes,28.)
	# These open-air candidates are a planning budget, not a physical
	# ceiling. Reserve room for a route above the tallest ordinary slabs.
	_append_plane(planes,240.)
	_append_plane(planes,310.)
	# Nearest solids supply the clearance heights, not a hardcoded level.
	var near:=walls.duplicate()
	near.sort_custom(func(x,y):return x.bounds.get_center().distance_to(xy(a).lerp(xy(b),.5))<y.bounds.get_center().distance_to(xy(a).lerp(xy(b),.5)))
	for wall:Dictionary in near:
		_append_plane(planes,float(wall.height)+HEIGHT_GAP)
		if wall.has("bottom"):_append_plane(planes,float(wall.bottom)-head-HEIGHT_GAP)
		if planes.size()>=MAX_PLANES-3:break
	for volume in water:
		if planes.size()>=MAX_PLANES-3:break
		_append_plane(planes,float(volume.surface)+HEIGHT_GAP)
	for deck in decks:
		if planes.size()>=MAX_PLANES-3:break
		if _visible_deck(deck):_append_plane(planes,Motion.surface_height(deck,deck.bounds.get_center())+HEIGHT_GAP)
	for h in [64.,112.,176.,240.,310.]:
		if planes.size()>=MAX_PLANES:break
		_append_plane(planes,h)
	planes.sort()
	return planes

func _visible_deck(deck:Dictionary)->bool:
	# Only ordinary raised surfaces contribute navigation hints. Hidden
	# geometry still physically intercepts a descending body.
	return deck.get("safe",true) and not deck.get("hidden_bridge",false) and not deck.has("outline") and float(deck.height)>0.

func _append_point(points:Array[Vector2],point:Vector2)->void:
	if points.size()>=MAX_WAYPOINTS or not _inside(point,radius) or points.any(func(v):return v.distance_squared_to(point)<1.):return
	points.append(point)

func _points(a:Vector3,b:Vector3)->Array[Vector2]:
	var points:Array[Vector2]=[xy(a),xy(b)]
	# Finite solids, current barriers and a concave outline contribute real
	# possible bend points. Extents are inflated for this body's footprint.
	var near:=walls.duplicate()
	near.sort_custom(func(x,y):return x.bounds.get_center().distance_to(xy(a).lerp(xy(b),.5))<y.bounds.get_center().distance_to(xy(a).lerp(xy(b),.5)))
	for wall:Dictionary in near:
		var box:Rect2=wall.bounds.grow(radius+3.)
		for point in [box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]:_append_point(points,point)
		if points.size()>=MAX_WAYPOINTS-8:break
	for deck in decks:
		if points.size()>=MAX_WAYPOINTS-4:break
		if not _visible_deck(deck):continue
		var box:Rect2=deck.bounds.grow(radius+3.)
		for point in [box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]:_append_point(points,point)
	for volume in water:
		var box:Rect2=volume.bounds.grow(radius+3.)
		for point in [box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]:_append_point(points,point)
	for i in outline.size():
		var vertex:=outline[i]
		for angle in 8:
			_append_point(points,vertex+Vector2.from_angle(float(angle)*TAU/8.)*(radius+5.)*1.6)
			if points.size()>=MAX_WAYPOINTS:break
		if points.size()>=MAX_WAYPOINTS:break
	return points

# Look first for inexpensive exact 1–3 leg paths. Only if the body needs to
# leave a tight pocket and change height somewhere else do a bounded graph.
func plan(a:Vector3,b:Vector3)->Array[Vector3]:
	expanded=0
	if not point_clear(b) or not a.is_finite() or not clear_leg(a,a,true):return []
	var simple:=_link(a,b,true)
	if not simple.is_empty():return simple
	var planes:=_planes(a,b)
	var candidates:Array[Array]=[]
	for h in planes:
		var p:=xyz(xy(a),h)
		var q:=xyz(xy(b),h)
		if clear_leg(a,p,true) and clear_leg(p,q) and clear_leg(q,b):
			candidates.append([p,q,b])
	if not candidates.is_empty():
		candidates.sort_custom(func(p,q):return a.distance_to(p[0])+p[0].distance_to(p[1])+p[1].distance_to(b)<a.distance_to(q[0])+q[0].distance_to(q[1])+q[1].distance_to(b))
		var result:Array[Vector3]=[]
		for v:Vector3 in candidates[0]:
			if not v.is_equal_approx(a) and (result.is_empty() or not v.is_equal_approx(result.back())):result.append(v)
		return result
	return _simplify(a,_graph(a,b,planes,_points(a,b)))

# Remove intermediate graph levels and collinear bends that the real
# clearance test proves unnecessary. This avoids stop/go wing beats at
# artificial graph samples without permitting a corner-cutting shortcut.
func _simplify(a:Vector3,path:Array[Vector3])->Array[Vector3]:
	var result:Array[Vector3]=[]
	var cursor:=0
	var at:=a
	while cursor<path.size():
		var chosen:=cursor
		for i in range(path.size()-1,cursor,-1):
			if clear_leg(at,path[i],result.is_empty()):chosen=i;break
		at=path[chosen]
		result.append(at)
		cursor=chosen+1
	return result

# Lazy A*: each expansion considers an exact same-level visibility edge or
# an adjacent vertical flight level. Body-sized clearance, not tile snapping.
func _graph(a:Vector3,b:Vector3,planes:Array[float],points:Array[Vector2])->Array[Vector3]:
	var z0:=planes.find(a.z)
	var z1:=planes.find(b.z)
	if z1<0:
		planes.append(b.z)
		planes.sort()
		z0=planes.find(a.z)
		z1=planes.find(b.z)
	if z0<0 or z1<0:return []
	var start:=Vector2i(0,z0)
	var goal:=Vector2i(1,z1)
	var open:Array[Vector2i]=[start]
	var cost:Dictionary={start:0.}
	var back:Dictionary={}
	var closed:Dictionary={}
	var clear_cache:Dictionary={}
	while not open.is_empty() and expanded<MAX_EXPANSIONS:
		var best:=0
		var score:=INF
		for i in open.size():
			var k:=open[i]
			var at:=xyz(points[k.x],planes[k.y])
			var f:=float(cost[k])+at.distance_to(b)
			if f<score:score=f;best=i
		var current:=open[best]
		open.remove_at(best)
		if current==goal:
			var result:Array[Vector3]=[]
			while current!=start:
				result.push_front(xyz(points[current.x],planes[current.y]))
				current=back[current]
			return result
		closed[current]=true
		expanded+=1
		var here:=xyz(points[current.x],planes[current.y])
		var neighbors:Array[Vector2i]=[]
		for j in points.size():
			if j!=current.x:neighbors.append(Vector2i(j,current.y))
		for d in [-1,1]:
			if current.y+d>=0 and current.y+d<planes.size():neighbors.append(Vector2i(current.x,current.y+d))
		for next in neighbors:
			if closed.has(next):continue
			var at:=xyz(points[next.x],planes[next.y])
			if not clear_cache.has(next):clear_cache[next]=point_clear(at)
			if not clear_cache[next] or not clear_leg(here,at,current==start):continue
			var g:=float(cost[current])+here.distance_to(at)
			if g>=float(cost.get(next,INF)):continue
			cost[next]=g
			back[next]=current
			if not open.has(next):open.append(next)
	return []
