extends RefCounted
## Physical visible-floor routing, independent of the selected character.
## Ordinary plane routes connect through authored stair landings; transitions
## are checked by the same height solver that moves bodies at runtime.
const Motion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const CELL:=20.
const MAX_GRID_CELLS:=12000
const MAX_SEGMENT_SAMPLES:=512
var _body:Body
var _region:Dictionary
var _surfaces:Array[Dictionary]=[]
var _walls:Array[Dictionary]=[]
var _slabs:Array[Dictionary]=[]
var _obstacles:Array[Body]=[]
var _planes:Dictionary={}
var _heights:Dictionary={}
var _cells:=0
var _margin:=0.
var _radius:=0.
var _head:=0.

func setup(view:Node,body:Body,location:String,include_bodies:=true)->bool:
	_body=body
	_region=view.spatial.regions.get(location,{})
	if _region.is_empty():return false
	_radius=body.group_foot_radius()
	_head=body.group_height()
	_margin=maxf(2.,body.motion.safe_margin*.70)
	if body.has_passenger():_margin=maxf(_margin,_radius+2.)
	var area:Rect2=_region.bounds.grow(body.foot_radius()+20.)
	for surface:Dictionary in body.surfaces:
		if view._entity_location(surface.bounds.get_center())!=location or not surface.get("safe",true) or surface.get("hidden_bridge",false):continue
		_surfaces.append(surface)
		if not surface.has("ramp_axis"):_heights[_height_key(float(surface.height))]=float(surface.height)
	_walls.assign(body.walls.filter(func(wall):return area.intersects(wall.bounds)))
	_slabs.assign(body.solid_slabs.filter(func(slab):return area.intersects(slab.bounds)))
	if not include_bodies:return true
	for id:String in view.entities.list_ids():
		var other:=view.entities.get_entity(id) as Body
		if is_instance_valid(other) and other!=body and (not body.has_passenger() or other!=body._rider) and not other.stowed and other.is_inside_tree() and view._entity_location(other.position)==location and other.collision_layer!=0:_obstacles.append(other)
	return true

static func _xyz(p:Vector2,h:float)->Vector3:return Vector3(p.x,p.y,h)
static func _xy(p:Vector3)->Vector2:return Vector2(p.x,p.y)
static func _height_key(h:float)->int:return roundi(h*10000.)

func _canonical(h:float)->float:return float(_heights.get(_height_key(h),h))

func projected_candidates(projected:Vector2)->Array[Vector3]:
	var candidates:Array[Vector3]=[]
	var seen:Dictionary={}
	for surface in _surfaces:
		var candidate:=Motion.projected_point(surface,projected)
		var h:=float(candidate.z)
		var key:=_height_key(h)
		var p:=_xy(candidate)
		if seen.has(key) or not Motion.surface_contains(surface,p,_margin) or not _safe(p,h):continue
		seen[key]=true
		candidates.append(_xyz(p,h))
	candidates.sort_custom(func(a,b):return a.z>b.z)
	return candidates

func _supported(p:Vector2,h:float)->bool:
	for s in _surfaces:
		if is_equal_approx(Motion.surface_height(s,p),h) and Motion.surface_contains(s,p,_margin):return true
	return Motion.ramp_safe_anchor(p,h,_surfaces,_margin)

func _clearance(p:Vector2,h:float)->bool:
	# Vector3 stores single-precision coordinates; use the authored exact
	# tread elevation for height-vs-solid comparisons at a landing.
	h=_canonical(h)
	if not Body.clears_walls(p,h,_radius,_walls,_head) or not _body._is_dry(p,h):return false
	for other:Body in _obstacles:
		if h<other.motion.elevation+other.body_height() and other.motion.elevation<h+_head and p.distance_to(other.position)<_radius+other.group_foot_radius()+2.:return false
	return true

func _safe(p:Vector2,h:float)->bool:
	return _supported(p,h) and _clearance(p,h)

func _plane_line(a:Vector2,b:Vector2,h:float)->bool:
	if not _safe(a,h) or not _safe(b,h):return false
	var count:=maxi(1,ceili(a.distance_to(b)/6.))
	if count>MAX_SEGMENT_SAMPLES:return false
	var motion:=Motion.new()
	motion.reset_on_surface(a,_canonical(h))
	# Exact union coverage prevents a sub-cell gap from being skipped by an
	# otherwise safe point sample. Point samples include the whole body.
	if not motion._ramp_trace(a,b,_surfaces).is_empty() or motion._support_exit(a,b,_surfaces)<1.0:return false
	for i in range(1,count+1):
		if not _safe(a.lerp(b,float(i)/float(count)),h):return false
	return true

func _motion_line(a:Vector3,b:Vector3,edge_start:=false)->bool:
	# The same solver checks signed rise, both sides of finite ceilings,
	# and normal descending treads, rather than inventing virtual elevators.
	if not (_actual_edge_start(a) if edge_start else _safe(_xy(a),a.z)) or not _safe(_xy(b),b.z):return false
	var simulation:=Motion.new()
	simulation.reset_on_surface(_xy(a),_canonical(a.z))
	simulation.safe_margin=_body.motion.safe_margin
	simulation.fast_stationary=true
	var last:=_xy(a)
	var n:=maxi(1,ceili(last.distance_to(_xy(b))/6.))
	if n>MAX_SEGMENT_SAMPLES:return false
	for i in range(1,n+1):
		var point:=_xy(a).lerp(_xy(b),float(i)/float(n))
		var prior:=simulation.elevation
		simulation.landing_contact=Vector3.INF
		simulation.step(last,point,maxf(.001,last.distance_to(point)/Body.WALK_SPEED),-Body.GRAVITY,_surfaces,0.,_slabs,_radius,_head)
		if not simulation.grounded or simulation.landing_contact.is_finite() or absf(prior-simulation.elevation)>Motion.MAX_STEP_RISE+.001:return false
		if not _clearance(point,simulation.elevation):return false
		last=point
	return is_equal_approx(simulation.elevation,b.z)

func _grid_for(h:float)->Dictionary:
	var key:=_height_key(h)
	if _planes.has(key):return _planes[key]
	var bounds:=Rect2()
	for s in _surfaces:
		if not s.has("ramp_axis") and is_equal_approx(float(s.height),h):bounds=s.bounds if not bounds.has_area() else bounds.merge(s.bounds)
	if not bounds.has_area():return {}
	var size:=Vector2i(ceili(bounds.size.x/CELL),ceili(bounds.size.y/CELL))
	var total:=size.x*size.y
	if total<=0 or _cells+total>MAX_GRID_CELLS:return {}
	_cells+=total
	var astar:=AStar2D.new()
	var offset:=bounds.position+Vector2.ONE*CELL*.5
	for y in size.y:
		for x in size.x:
			var p:=offset+Vector2(x,y)*CELL
			if _safe(p,h):astar.add_point(y*size.x+x,p)
	for y in size.y:
		for x in size.x:
			var id:=y*size.x+x
			if not astar.has_point(id):continue
			for delta:Vector2i in [Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(-1,1)]:
				var next:Vector2i=Vector2i(x,y)+delta
				if next.x<0 or next.y<0 or next.x>=size.x or next.y>=size.y:continue
				var other:int=next.y*size.x+next.x
				if not astar.has_point(other):continue
				if _plane_line(astar.get_point_position(id),astar.get_point_position(other),h):astar.connect_points(id,other)
	var result:={"graph":astar,"offset":offset,"size":size,"total":total}
	_planes[key]=result
	return result

func _attach_grid(grid:Dictionary,id:int,point:Vector2,h:float)->void:
	var graph:AStar2D=grid.graph
	graph.add_point(id,point)
	var origin:Vector2=grid.offset
	var size:Vector2i=grid.size
	var center:=Vector2i(roundi((point.x-origin.x)/CELL),roundi((point.y-origin.y)/CELL))
	for y in range(-2,3):
		for x in range(-2,3):
			var cell:=center+Vector2i(x,y)
			if cell.x<0 or cell.y<0 or cell.x>=size.x or cell.y>=size.y:continue
			var other:=cell.y*size.x+cell.x
			if graph.has_point(other) and _plane_line(point,graph.get_point_position(other),h):graph.connect_points(id,other)

# The most common dry detour in a basin region needs only the real
# clearance corners around the cut-out. Try a tiny visibility graph
# before allocating a full raster grid. Every edge is still proved by
# the same physical support / obstacle check; complicated scenes fall
# back to the existing general graph.
func _bank_detour(a:Vector3,b:Vector3)->Array[Vector3]:
	if not is_zero_approx(a.z) or _region.get("basins",[]).is_empty():return []
	var nodes:Array[Vector2]=[_xy(a),_xy(b)]
	var choices:Array[Dictionary]=[]
	for basin:Dictionary in _region.basins:
		var padded:Rect2=basin.bounds.grow(maxf(_margin,_radius)+4.)
		var corners:Array[int]=[]
		for p:Vector2 in [padded.position,Vector2(padded.end.x,padded.position.y),padded.end,Vector2(padded.position.x,padded.end.y)]:
			var id:=-1
			if _safe(p,a.z):
				id=nodes.find(p)
				if id<0:
					id=nodes.size()
					nodes.append(p)
				choices.append({"ids":[id],"cost":_xy(a).distance_to(p)+p.distance_to(_xy(b))})
			corners.append(id)
		for index in 4:
			var i:=corners[index]
			var j:=corners[(index+1)%4]
			if i<0 or j<0:continue
			for pair:Array in [[i,j],[j,i]]:
				choices.append({"ids":pair,"cost":_xy(a).distance_to(nodes[pair[0]])+nodes[pair[0]].distance_to(nodes[pair[1]])+nodes[pair[1]].distance_to(_xy(b))})
	if nodes.size()<3:return []
	# Most routes only need one or two corners around one cut-out.
	# Prove the shortest few first. Avoid dozens of full sampled edges
	# in the visibility graph on every ordinary cycle of a patrol.
	choices.sort_custom(func(x,y):return float(x.cost)<float(y.cost))
	var memo:Dictionary={}
	var edge:=func(i:int,j:int)->bool:
		var key:=Vector2i(mini(i,j),maxi(i,j))
		if not memo.has(key):memo[key]=_plane_line(nodes[i],nodes[j],a.z)
		return bool(memo[key])
	for choice:Dictionary in choices.slice(0,12):
		var path:Array[Vector3]=[]
		var previous:=0
		var valid:=true
		for i:int in choice.ids:
			if not edge.call(previous,i):valid=false;break
			path.append(_xyz(nodes[i],a.z))
			previous=i
		if valid and edge.call(previous,1):
			path.append(b)
			return path
	var graph:=AStar2D.new()
	for i in nodes.size():graph.add_point(i,nodes[i])
	for i in nodes.size():
		for j in range(i+1,nodes.size()):
			if i==0 and j==1:continue # caller already proved direct leg blocked
			if edge.call(i,j):graph.connect_points(i,j)
	var points:=graph.get_point_path(0,1)
	var path:Array[Vector3]=[]
	for i in range(1,points.size()):path.append(_xyz(points[i],a.z))
	return path

func _planar(a:Vector3,b:Vector3)->Array[Vector3]:
	if not is_equal_approx(a.z,b.z):return []
	if _plane_line(_xy(a),_xy(b),a.z):return [b]
	if not _safe(_xy(a),a.z) or not _safe(_xy(b),b.z):return []
	var detour:=_bank_detour(a,b)
	if not detour.is_empty():return detour
	var grid:=_grid_for(a.z)
	if grid.is_empty():return []
	var graph:AStar2D=grid.graph
	var first:int=grid.total
	var second:=first+1
	_attach_grid(grid,first,_xy(a),a.z)
	_attach_grid(grid,second,_xy(b),b.z)
	var raw:=graph.get_point_path(first,second)
	graph.remove_point(first)
	graph.remove_point(second)
	if raw.size()<2:return []
	# Merge collinear/visible segments without changing floors.
	var path:Array[Vector3]=[]
	var at:=_xy(a)
	var index:=1
	while index<raw.size():
		var far:=index
		for j in range(mini(raw.size()-1,index+16),index,-1):
			if _plane_line(at,raw[j],a.z):
				far=j
				break
		path.append(_xyz(raw[far],a.z))
		at=raw[far]
		index=far+1
	return path

func _add_node(nodes:Array[Dictionary],point:Vector3,run:int=-1)->void:
	if not _safe(_xy(point),point.z):return
	nodes.append({"at":point,"run":run})

func _runs()->Array:
	return _region.get("stair_runs",[])+_region.get("ramp_runs",[])

func _run_of(point:Vector3)->int:
	var runs:=_runs()
	var stairs:Array=_region.get("stair_runs",[])
	for i in runs.size():
		if not runs[i].bounds.has_point(_xy(point)):continue
		if i<stairs.size():
			for tread in _region.stair_steps:
				if runs[i].bounds.has_point(tread.bounds.get_center()) and is_equal_approx(float(tread.height),point.z) and Motion.surface_contains(tread,_xy(point)):return i
		else:
			var ramp:Dictionary=_region.ramps[i-stairs.size()]
			if is_equal_approx(Motion.surface_height(ramp,_xy(point)),point.z) and Motion.surface_contains(ramp,_xy(point)):return i
	return -1

func _partial_node(nodes:Array[Dictionary],point:Vector3,run:int)->void:
	if run<0:return
	var stairs:Array=_region.get("stair_runs",[])
	if run>=stairs.size():
		var ramp:Dictionary=_region.ramps[run-stairs.size()]
		var axis:Vector2=ramp.ramp_axis
		var center:Vector2=ramp.bounds.get_center()
		var p:=center+axis*(_xy(point)-center).dot(axis)
		_add_node(nodes,_xyz(p,Motion.surface_height(ramp,p)),run)
		return
	for t in _region.stair_steps:
		if stairs[run].bounds.has_point(t.bounds.get_center()) and is_equal_approx(float(t.height),point.z) and Motion.surface_contains(t,_xy(point)):
			_add_node(nodes,_xyz(t.bounds.get_center(),point.z),run)
			return

# A body saved or displaced just over a stair edge is genuinely grounded,
# even though it lacks the planning margin used for new destinations.
# Only the live body's actual visible support can seed this recovery leg.
func _actual_edge_start(a:Vector3)->bool:
	if not _body.motion.grounded or _body.position.distance_to(_xy(a))>.01 or absf(_body.motion.elevation-a.z)>.1 or not _clearance(_xy(a),a.z):return false
	return _surfaces.any(func(s):return is_equal_approx(Motion.surface_height(s,_xy(a)),a.z) and Motion.surface_contains(s,_xy(a)))

func _edge_route(a:Vector3,b:Vector3)->Array[Vector3]:
	if not _actual_edge_start(a):return []
	var candidates:Array[Vector3]=[]
	# A tread's center is preferred; general ordinary-edge recovery
	# uses a small bounded set of points on the same visible surface.
	for s:Dictionary in _surfaces:
		if not is_equal_approx(Motion.surface_height(s,_xy(a)),a.z) or not Motion.surface_contains(s,_xy(a)):continue
		var r:Rect2=s.bounds
		if r.size.x>2.*(_margin+1.) and r.size.y>2.*(_margin+1.):
			var inner:=r.grow(-_margin-1.)
			var point:=_xy(a).clamp(inner.position,inner.end)
			var h:=Motion.surface_height(s,point)
			if _safe(point,h):candidates.append(_xyz(point,h))
		var center:=r.get_center()
		var center_h:=Motion.surface_height(s,center)
		if center.distance_to(_xy(a))<60. and _safe(center,center_h):candidates.append(_xyz(center,center_h))
	for radius in [12.,24.,40.]:
		for i in 8:
			var point:=_xy(a)+Vector2.from_angle(float(i)*TAU/8.)*float(radius)
			if _safe(point,a.z):candidates.append(_xyz(point,a.z))
	candidates.sort_custom(func(p,q):return p.distance_squared_to(a)<q.distance_squared_to(a))
	for i in mini(6,candidates.size()):
		var point:=candidates[i]
		if not _motion_line(a,point,true):continue
		var rest:=plan(point,b)
		if not rest.is_empty():
			rest.push_front(point)
			return rest
	return []

## Return physical waypoints with their required foot heights. No waypoint
## ever identifies a hidden surface, and the graph is bounded by the
## authored staircase count and visible floor cell budget.
func plan(a:Vector3,b:Vector3)->Array[Vector3]:
	if not a.is_finite() or not b.is_finite() or not _safe(_xy(b),b.z):return []
	if not _safe(_xy(a),a.z):return _edge_route(a,b)
	if _motion_line(a,b):return [b]
	var start_run:=_run_of(a)
	var end_run:=_run_of(b)
	var nodes:Array[Dictionary]=[{"at":a,"run":start_run},{"at":b,"run":end_run}]
	var runs:=_runs()
	for i in runs.size():
		var run:Dictionary=runs[i]
		_add_node(nodes,_xyz(run.entry,float(run.from_height)),i)
		_add_node(nodes,_xyz(run.exit,float(run.to_height)),i)
	_partial_node(nodes,a,start_run)
	_partial_node(nodes,b,end_run)
	var distances:Array[float]=[]
	var previous:Array[int]=[]
	var edges:Array=[]
	var visited:Dictionary={}
	for i in nodes.size():
		distances.append(INF)
		previous.append(-1)
		edges.append([])
	distances[0]=0.
	while true:
		var cur:=-1
		var best:=INF
		for i in nodes.size():
			if not visited.has(i) and distances[i]<best:
				cur=i
				best=distances[i]
		if cur<0:return []
		if cur==1:break
		visited[cur]=true
		var from:Vector3=nodes[cur].at
		for i in nodes.size():
			if i==cur or visited.has(i):continue
			var target:Vector3=nodes[i].at
			var segment:Array[Vector3]=[]
			if nodes[cur].run>=0 and nodes[cur].run==nodes[i].run and _motion_line(from,target):segment=[target]
			elif is_equal_approx(from.z,target.z):segment=_planar(from,target)
			if segment.is_empty():continue
			var cost:=best
			var p:=from
			for step in segment:
				cost+=p.distance_to(step)
				p=step
			if cost<distances[i]:
				distances[i]=cost
				previous[i]=cur
				edges[i]=segment
	var chain:Array[int]=[]
	var end:=1
	while end!=0:
		chain.push_front(end)
		end=previous[end]
		if end<0:return []
	var path:Array[Vector3]=[]
	for i in chain:path.append_array(edges[i])
	return path
