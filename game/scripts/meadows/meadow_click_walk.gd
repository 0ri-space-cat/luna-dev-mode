extends Node2D
## Optional pointer movement uses the same locomotion input and collision rules as keys.
const Motion=preload("res://scripts/skeleton/elevation_motion_2d.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const CELL:=20.0
const WHITE=Color("#fffdf8")
const LILAC=Color("#cba0ff")
const VIOLET=Color("#8055c9")
const BLUE=Color("#68dcfa")
const PINK=Color("#ffa9e8")
var view:Node
var active:=false
var destination:=Vector2.INF
var path:=PackedVector2Array()
var _location:=""
var _height:=0.0
var _stair_path:=false
var _destination_height:=0.
var _actor:Body
var _last:=Vector2.INF
var _stuck:=0.0
var _retry:=0
var _height_margin:=0.0
var _surfaces:Array[Dictionary]=[]
var _walls:Array[Dictionary]=[]
var _obstacles:Array[Body]=[]
var _age:=1.0

func setup(owner:Node):
	view=owner
	z_index=0
	var unlit:=CanvasItemMaterial.new()
	unlit.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material=unlit

func cancel():
	active=false
	destination=Vector2.INF
	path.clear()
	_stair_path=false
	_actor=null

func begin(screen:Vector2,body:Body)->bool:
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
	if not _plan(body):
		cancel()
		return false
	active=true
	position=destination-Vector2(0,_height)
	_age=0.0
	_last=body.position
	_stuck=0
	queue_redraw()
	return true

# Try visible higher/lower supports only on a real ordinary stair route.
# This is a conservative direct path: the motion solver itself walks the
# samples. It never uses hidden bridges or jumps to solve a knowledge puzzle.
func _try_stair_destination(projected:Vector2,body:Body)->bool:
	var region:Dictionary=view.spatial.regions.get(_location,{})
	if region.get("stair_runs",[]).is_empty():return false
	var supports:Array[Dictionary]=[]
	var candidates:Array[Dictionary]=[]
	for surface:Dictionary in view._decks:
		if view._entity_location(surface.bounds.get_center())!=_location or not surface.get("safe",true) or surface.get("hidden_bridge",false):continue
		supports.append(surface)
		var h:=float(surface.height)
		if is_equal_approx(h,_height):continue
		var point:=projected+Vector2(0,h)
		if Motion.surface_contains(surface,point,_height_margin):
			candidates.append({"point":point,"height":h})
	candidates.sort_custom(func(a,b):return float(a.height)>float(b.height))
	for option in candidates:
		if _stair_line(body,option.point,float(option.height),supports):
			destination=option.point
			_destination_height=float(option.height)
			_stair_path=true
			path.append(destination)
			return true
	return false


func _stair_line(body:Body,target:Vector2,target_height:float,supports:Array[Dictionary]=[])->bool:
	if supports.is_empty():
		for surface:Dictionary in view._decks:
			if view._entity_location(surface.bounds.get_center())==_location and surface.get("safe",true) and not surface.get("hidden_bridge",false):supports.append(surface)
	var simulation:=Motion.new()
	simulation.reset_on_surface(body.position,body.motion.elevation)
	simulation.safe_margin=body.motion.safe_margin
	var last:=body.position
	var sweep:=Rect2(last,Vector2.ZERO).expand(target).grow(body.foot_radius()+20.)
	var walls:Array[Dictionary]=body.walls.filter(func(wall):return sweep.intersects(wall.bounds))
	var slabs:Array[Dictionary]=body.solid_slabs.filter(func(slab):return sweep.intersects(slab.bounds))
	var obstacles:Array[Body]=[]
	for id:String in view.entities.list_ids():
		var other:=view.entities.get_entity(id) as Body
		if is_instance_valid(other) and other!=body and not other.stowed and other.is_inside_tree() and view._entity_location(other.position)==_location and other.collision_layer!=0 and sweep.grow(other.foot_radius()).has_point(other.position):
			obstacles.append(other)
	var n:=maxi(1,ceili(last.distance_to(target)/6.))
	if n>512:return false
	var changed:=false
	for i in range(1,n+1):
		var point:=body.position.lerp(target,float(i)/float(n))
		var prior:=simulation.elevation
		simulation.landing_contact=Vector3.INF
		simulation.step(last,point,maxf(.001,last.distance_to(point)/Body.WALK_SPEED),-Body.GRAVITY,supports,0.,slabs,body.foot_radius(),body.body_height())
		if not simulation.grounded or simulation.landing_contact.is_finite() or absf(prior-simulation.elevation)>Motion.MAX_STEP_RISE+.001:
			return false
		if not is_equal_approx(prior,simulation.elevation):changed=true
		if not Body.clears_walls(point,simulation.elevation,body.foot_radius(),walls,body.body_height()):return false
		for other:Body in obstacles:
			if simulation.elevation<other.motion.elevation+other.body_height() and other.motion.elevation<simulation.elevation+body.body_height() and point.distance_to(other.position)<body.foot_radius()+other.foot_radius()+2.:
				return false
		last=point
	return is_equal_approx(simulation.elevation,target_height) and (changed or _stair_path)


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
		if _stair_path and absf(body.motion.elevation-_destination_height)>.1:
			cancel()
			return Vector2.ZERO
		path.remove_at(0)
	if path.is_empty():
		cancel()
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
		if _stair_path:ok=_stair_line(body,destination,_destination_height)
		else:
			_collect(body)
			ok=_plan(body)
		if _retry>2 or not ok:
			cancel()
			return Vector2.ZERO
	# Skip a grid corner only if the real footprint can safely take the shortcut.
	while path.size()>1 and _supported_line(body.position,path[1],body) and body._clear_step(path[1],_height):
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
