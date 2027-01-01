extends Node2D
## Temporary, real top surfaces over actual water, not decorative platforms.
## Cell IDs are derived from world geometry; saves cannot introduce dry land.
signal changed(point:Vector2,frozen:bool)
const CELL:=72.0
const DURATION:=12.0
const LIMIT:=24
var world:Node
var cells:Dictionary={}

func setup(owner:Node)->void:
	world=owner
	z_index=-5

func water_at(point:Vector2,scope:String)->Vector3:
	if not point.is_finite() or world._entity_location(point)!=scope:return Vector3.INF
	for water in world._water_volumes:
		if water.bounds.has_point(point):return Vector3(point.x,point.y,water.surface)
	return Vector3.INF

func pointer(screen:Vector2,scope:String)->Vector3:
	var projected:Vector2=world.layer.get_global_transform_with_canvas().affine_inverse()*screen
	for water in world._water_volumes:
		var p:=projected+Vector2(0,water.surface)
		if water.bounds.has_point(p) and world._entity_location(p)==scope:return Vector3(p.x,p.y,water.surface)
	return Vector3.INF

func key(point:Vector2)->String:return "%d:%d"%[floori(point.x/CELL),floori(point.y/CELL)]

func _geometry(id:String)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var parts:=id.split(":")
	if parts.size()!=2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():return out
	var pos:=Vector2(int(parts[0]),int(parts[1]))*CELL
	if not pos.is_finite() or key(pos)!=id:return out
	var box:=Rect2(pos,Vector2.ONE*CELL)
	for water in world._water_volumes:
		var clip:Rect2=water.bounds.intersection(box)
		if clip.size.x<1.0 or clip.size.y<1.0:continue
		out.append({"bounds":clip,"height":water.surface,"safe":false,"ice_cell":id})
	return out

func freeze(point:Vector3,scope:String)->bool:
	var real:=water_at(Vector2(point.x,point.y),scope)
	if not real.is_finite() or absf(real.z-point.z)>.1:return false
	var id:=key(Vector2(point.x,point.y))
	if cells.has(id):
		cells[id].remaining=DURATION
		queue_redraw()
		return true
	if cells.size()>=LIMIT:return false
	var surfaces:=_geometry(id)
	if surfaces.is_empty() or surfaces.any(func(s):return world._entity_location(s.bounds.get_center())!=scope):return false
	_install(id,surfaces,DURATION)
	_notify(Vector2(point.x,point.y),true)
	return true

func frozen_at(point:Vector2)->bool:
	var row:Dictionary=cells.get(key(point),{})
	return not row.is_empty() and row.surfaces.any(func(s):return s.bounds.has_point(point))

func melt(point:Vector3,scope:String)->bool:
	var real:=water_at(Vector2(point.x,point.y),scope)
	if not real.is_finite() or absf(real.z-point.z)>.1 or not frozen_at(Vector2(point.x,point.y)):return false
	_remove(key(Vector2(point.x,point.y)),true)
	return true

func _install(id:String,surfaces:Array[Dictionary],seconds:float)->void:
	cells[id]={"surfaces":surfaces,"remaining":seconds}
	world._surfaces.append_array(surfaces)
	queue_redraw()

func _remove(id:String,notify:bool)->void:
	var row:Dictionary=cells[id]
	for surface in row.surfaces:world._surfaces.erase(surface)
	cells.erase(id)
	if notify:
		world.observation_surfaces._release_unsupported(row.surfaces)
		_notify(row.surfaces[0].bounds.get_center(),false)
	queue_redraw()

func _notify(point:Vector2,frozen:bool)->void:
	if is_instance_valid(world.click_walk):world.click_walk.cancel()
	if is_instance_valid(world.utility_artifacts):world.utility_artifacts.rewind_motion.discard_interval()
	changed.emit(point,frozen)

# A supplied wet patch uses the same temporary cell. If the water
# actually goes away, remove just its physical ice section. A cell shared
# with independent water keeps its remaining time and its real support.
func reconcile_water_geometry()->void:
	if cells.is_empty():return
	for id:String in cells.keys():
		var old:Dictionary=cells[id]
		var current:=_geometry(id)
		if current==old.surfaces:continue
		var removed:Array[Dictionary]=[]
		for surface:Dictionary in old.surfaces:
			if surface not in current:removed.append(surface)
			world._surfaces.erase(surface)
		if current.is_empty():cells.erase(id)
		else:
			old.surfaces=current
			world._surfaces.append_array(current)
		if not removed.is_empty():world.observation_surfaces._release_unsupported(removed)
		_notify(old.surfaces[0].bounds.get_center() if not old.surfaces.is_empty() else Vector2.ZERO,false)
	queue_redraw()

func tick(dt:float)->void:
	if dt<=0 or cells.is_empty():return
	for id in cells.keys():
		cells[id].remaining=maxf(0.0,float(cells[id].remaining)-dt)
		if cells[id].remaining<=0:_remove(id,true)
	queue_redraw()

func snapshot()->Dictionary:
	var data:Dictionary={}
	for id in cells:data[id]=cells[id].remaining
	return data

func restore(value:Variant)->bool:
	if not value is Dictionary or value.size()>LIMIT:return false
	var parsed:Dictionary={}
	for id in value:
		var time:Variant=value[id]
		if not id is String or not(time is int or time is float) or not is_finite(float(time)) or time<=0 or time>DURATION:return false
		var surfaces:=_geometry(id)
		if surfaces.is_empty():return false
		var scope:String=world._entity_location(surfaces[0].bounds.get_center())
		if surfaces.any(func(s):return world._entity_location(s.bounds.get_center())!=scope):return false
		parsed[id]=surfaces
	for id in cells.keys():_remove(id,false)
	for id in parsed:_install(id,parsed[id],float(value[id]))
	return true

func _draw()->void:
	# Only the clipped physical water footprint is painted; adjacent strips
	# remain continuous. This is a material cue, not a replacement backdrop.
	for row in cells.values():
		var opacity:=lerpf(.32,.82,smoothstep(0.0,2.0,float(row.remaining)))
		for surface in row.surfaces:
			var rect:Rect2=surface.bounds
			rect.position.y-=float(surface.height)
			draw_rect(rect,Color(.67,.88,1.0,opacity))
			draw_line(rect.position,Vector2(rect.end.x,rect.position.y),Color(.89,.97,1.0,opacity*.65),1.2,true)
			draw_line(Vector2(rect.position.x,rect.end.y),rect.end,Color(.89,.97,1.0,opacity*.6),1.2,true)
