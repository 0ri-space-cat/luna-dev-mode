extends Node2D
## Optional pointer movement uses the same locomotion input and collision rules as keys.
const Multi=preload("res://alpha2d/scripts/meadows/meadow_multilevel_navigation.gd")
const Motion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Route=preload("res://alpha2d/scripts/meadows/meadow_autonomous_route.gd")
const CELL:=20.0
const WHITE=Color("#fffdf8")
const LILAC=Color("#cba0ff")
const VIOLET=Color("#8055c9")
const BLUE=Color("#68dcfa")
const PINK=Color("#ffa9e8")
var view:Node
var active:=false
var running:=false
var destination:=Vector2.INF
var path:=PackedVector2Array()
var _location:=""
var _height:=0.0
var _stair_path:=false
var _waypoints:Array[Vector3]=[]
var _destination_height:=0.
var _actor:Body
var _last:=Vector2.INF
var _stuck:=0.0
var _retry:=0
var _height_margin:=0.0
var _surfaces:Array[Dictionary]=[]
var _walls:Array[Dictionary]=[]
var _obstacles:Array[Body]=[]
var _age:=1.4
var boarding_target:Body
var boarding_time:=0.0

func setup(owner:Node):
	view=owner
	z_index=0
	var unlit:=CanvasItemMaterial.new()
	unlit.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material=unlit

func cancel(arrived := false):
	# A cancelled destination should stop pulsing, even on a short route.
	if not arrived and _age < 1.4:
		_age = 1.4
		queue_redraw()
	active=false
	running=false
	boarding_target=null
	boarding_time=0.0
	destination=Vector2.INF
	path.clear()
	_waypoints.clear()
	_stair_path=false
	_actor=null

# A single short step to a moving saddle. Normal input cancels this
# just like a ground click. Never chase around walls or across gaps.
func approach(body:Body,mount:Body,remaining:=0.85)->bool:
	cancel()
	if remaining<=0.0 or not body._clear_step(mount.position,body.motion.elevation,mount):
		return false
	var stop:=mount.position.move_toward(body.position,body.BOARD_RADIUS-7.0)
	var screen:Vector2=view.get_viewport().get_canvas_transform()*(stop-Vector2(0,body.motion.elevation))
	if not begin(screen,body) or _stair_path or path.size()!=1:
		cancel()
		return false
	boarding_target=mount
	boarding_time=remaining
	return true

func begin(screen:Vector2,body:Body,sprint:=false)->bool:
	cancel()
	if not screen.is_finite() or not is_instance_valid(body) or body.stowed or body.squeeze_jammed() or not body.motion.grounded or body.is_riding():
		return false
	_actor=body
	_location=view._entity_location(body.position)
	_height=body.motion.elevation
	_height_margin=maxf(2.0,body.motion.safe_margin*.70)
	var projection:Vector2=view.get_viewport().get_canvas_transform().affine_inverse()*screen
	if _try_stair_destination(projection,body):
		active=true
		running=sprint
		position=destination-Vector2(0,_destination_height)
		_age=0.0
		_last=body.position
		_retry=0
		_stuck=0.
		queue_redraw()
		return true
	var point:Vector2=projection+Vector2(0,_height)
	if view._entity_location(point)!=_location:
		cancel()
		return false
	_collect(body)
	if not _support(point) or not body.fits_walls_at(point,_height,body.foot_radius()):
		cancel()
		return false
	destination=point
	_retry=0
	if not _plan(body) and not _multi_path(body,point,_height):
		cancel()
		return false
	active=true
	running=sprint
	position=destination-Vector2(0,_destination_height if _stair_path else _height)
	_age=0.0
	_last=body.position
	_stuck=0
	queue_redraw()
	return true

# Higher/lower projected destinations use a bounded, reusable graph of
# visible floors and actual stair landings. Ordinary same-height movement
# keeps the existing knowing-player direct hidden-support rule.
func _try_stair_destination(projected:Vector2,body:Body)->bool:
	var region:Dictionary=view.spatial.regions.get(_location,{})
	if region.get("stair_runs",[]).is_empty() and region.get("ramp_runs",[]).is_empty():return false
	var nav:=Multi.new()
	if not nav.setup(view,body,_location):return false
	for option in nav.projected_candidates(projected):
		if is_equal_approx(option.z,_height) and Motion.ramp_at(body.position,body.motion.elevation,body.surfaces)==null:continue
		var route:=nav.plan(Vector3(body.position.x,body.position.y,body.motion.elevation),option)
		if not route.is_empty():
			_commit_multi(route,option)
			return true
	return false

func _multi_path(body:Body,target:Vector2,height:float)->bool:
	var nav:=Multi.new()
	if not nav.setup(view,body,_location):return false
	var end:=Vector3(target.x,target.y,height)
	var route:=nav.plan(Vector3(body.position.x,body.position.y,body.motion.elevation),end)
	if route.is_empty():return false
	_commit_multi(route,end)
	return true

func _commit_multi(route:Array[Vector3],end:Vector3)->void:
	destination=Vector2(end.x,end.y)
	_destination_height=end.z
	_stair_path=true
	_waypoints=route
	path.clear()
	for point in route:path.append(Vector2(point.x,point.y))


func _collect(body:Body):
	_surfaces.clear()
	_walls.clear()
	_obstacles.clear()
	var area:=Rect2()
	for s in body.surfaces:
		var b:Rect2=s.bounds
		if is_equal_approx(float(s.height),_height) and view._entity_location(b.get_center())==_location:
			_surfaces.append(s)
			area=b if not area.has_area() else area.merge(b)
	for wall in body.walls:
		if float(wall.height)>_height and area.intersects(wall.bounds):
			_walls.append(wall)
	for id in view.entities.list_ids():
		var other:=view.entities.get_entity(id) as Body
		if is_instance_valid(other) and other!=body and not other.stowed and other.is_inside_tree() and view._entity_location(other.position)==_location and absf(other.motion.elevation-_height)<maxf(body.body_height(),other.body_height()) and other.collision_layer!=0:
			_obstacles.append(other)

func _support(p:Vector2)->bool:
	for s in _surfaces:
		if Motion.surface_contains(s,p,_height_margin):return true
	return false

func _safe(p:Vector2,body:Body)->bool:
	if not _support(p) or not Body.clears_walls(p,_height,body.foot_radius(),_walls):return false
	for other in _obstacles:
		if is_instance_valid(other) and p.distance_to(other.position)<body.foot_radius()+other.foot_radius()+2.0:return false
	return true

func _supported_line(a:Vector2,b:Vector2,body:Body)->bool:
	var n:=maxi(1,ceili(a.distance_to(b)/9.0))
	for i in range(1,n+1):
		var p:=a.lerp(b,float(i)/n)
		if not _safe(p,body):return false
	return true

func _plan(body:Body)->bool:
	path.clear()
	# A knowing player can point along the real hidden support in a straight
	# line. But automated pathfinding must not reveal a winding secret route
	# just because its invisible polygon happens to exist in the physics.
	if _supported_line(body.position,destination,body) and body._clear_step(destination,_height):
		path.append(destination)
		return true
	if not view._underside_figure_active:
		_surfaces=_surfaces.filter(func(surface):return not surface.get("hidden_bridge",false))
	var bounds:=Rect2()
	for s in _surfaces:
		var r:Rect2=s.bounds
		bounds=r if not bounds.has_area() else bounds.merge(r)
	if not bounds.has_area():return false
	var offset:=bounds.position
	var size:=Vector2i(ceili(bounds.size.x/CELL),ceili(bounds.size.y/CELL))
	if size.x*size.y>12000:return false
	var grid:=AStarGrid2D.new()
	grid.region=Rect2i(Vector2i.ZERO,size)
	grid.cell_size=Vector2(CELL,CELL)
	grid.offset=offset+Vector2.ONE*CELL*.5
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y in size.y:
		for x in size.x:
			var id:=Vector2i(x,y)
			if not _safe(grid.get_point_position(id),body):grid.set_point_solid(id)
	var start:=_nearest(grid,body.position,offset,body,true)
	var end:=_nearest(grid,destination,offset,body,false)
	if start.x<0 or end.x<0:return false
	var ids:=grid.get_id_path(start,end)
	if ids.is_empty():return false
	for id in ids:
		path.append(grid.get_point_position(id))
	if _safe(destination,body) and _supported_line(path[-1],destination,body):
		path.append(destination)
	else:
		return false # Never silently walk to a different target.
	return true

func _nearest(grid:AStarGrid2D,p:Vector2,offset:Vector2,body:Body,from_actor:bool)->Vector2i:
	var cell:=Vector2i(floori((p.x-offset.x)/CELL),floori((p.y-offset.y)/CELL))
	var best:=Vector2i(-1,-1)
	var dist:=INF
	for y in range(-2,3):
		for x in range(-2,3):
			var id:=cell+Vector2i(x,y)
			if not grid.is_in_boundsv(id) or grid.is_point_solid(id):continue
			var q:=grid.get_point_position(id)
			if from_actor and not body._clear_step(q,_height):continue
			var d:=p.distance_squared_to(q)
			if d<dist:
				best=id
				dist=d
	return best

func drive(body:Body,dt:float)->Vector2:
	if not active:return Vector2.ZERO
	if body!=_actor or body.stowed or not body.accepts_player_input() or body.is_riding() or not body.motion.grounded or (not _stair_path and absf(body.motion.elevation-_height)>.1) or view._entity_location(body.position)!=_location:
		cancel()
		return Vector2.ZERO
	while not path.is_empty() and body.position.distance_to(path[0])<5.0:
		if _stair_path:
			if _waypoints.is_empty():
				cancel()
				return Vector2.ZERO
			if not Route.arrived(body,_waypoints[0]):
				if Motion.ramp_at(body.position,body.motion.elevation,body.surfaces)!=null:break
				cancel()
				return Vector2.ZERO
			_waypoints.pop_front()
		path.remove_at(0)
	if path.is_empty():
		cancel(true)
		return Vector2.ZERO
	# Stalled paths can be rebuilt around a creature that has moved in the way.
	if view.bridge_hesitation.waiting():
		_stuck=0.0
	elif body.position.distance_to(_last)<.15:
		_stuck+=dt
	else:
		_stuck=maxf(0.0,_stuck-dt*3)
	_last=body.position
	if _stuck>.55:
		_retry+=1
		_stuck=0
		var ok:=false
		if _stair_path:ok=_multi_path(body,destination,_destination_height)
		else:
			_collect(body)
			ok=_plan(body)
		if _retry>2 or not ok:
			cancel()
			return Vector2.ZERO
	# Skip a grid corner only if the real footprint can safely take the shortcut.
	while not _stair_path and path.size()>1 and _supported_line(body.position,path[1],body) and body._clear_step(path[1],_height):
		path.remove_at(0)
	var delta:=path[0]-body.position
	return Vector2(delta.x,delta.y/.72).normalized()*minf(1.0,delta.length()/12.0)

func _process(dt:float):
	if _age<1.4:
		_age+=dt
		queue_redraw()

func _ellipse(r:float,col:Color,width:float):
	var pts:=PackedVector2Array()
	for i in 45:
		var t:=TAU*float(i)/44
		pts.append(Vector2(cos(t)*r,sin(t)*r*.47))
	draw_polyline(pts,col,width,true)

func _draw():
	var t:=clampf(_age/1.26,0.0,1.0)
	var life:=1.0-smoothstep(.56,1.0,t)
	if life<=.01:return
	var ring:=8.0+18.0*ease(t,.55)
	_ellipse(ring,Color("#b28ae6",life*.97),2.65)
	_ellipse(ring-1.6,Color("#e5c7ff",life),1.45)
	for i in 12:
		var p:=clampf((t-float(i%4)*.045)/.83,0,1)
		if p<=0 or p>=1:continue
		var x:=sin(i*2.39)*(4.0+12.0*p)
		var y:=-sin(p*PI)*float(17+i%5*5)-2.0
		var s:=2.7+float(i%3)*1.55
		var c:Color=[WHITE,LILAC,BLUE,PINK][i%4]
		var pos:=Vector2(roundf(x),roundf(y))
		var rect:=Rect2(pos-Vector2.ONE*s/2,Vector2.ONE*s)
		var a:=life*(1.0-p*.22)
		draw_rect(rect.grow(.45),Color(VIOLET,a*.42))
		draw_rect(rect,Color(c,a))
