extends Node2D
## Meadows-only floor pair. Acquisition, platform settings and address travel belong to the caller.
signal pair_changed(mask: int)
signal traversed(from_slot: int)

const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const PortalOptics = preload("res://alpha2d/scripts/meadows/meadow_portal_optics.gd")
const WallSurface=preload("res://alpha2d/scripts/meadows/meadow_portal_wall_surface.gd")
const PortalPresentation = preload("res://alpha2d/scripts/meadows/meadow_portal_presentation.gd")
const PortalFlow=preload("res://alpha2d/scripts/meadows/meadow_portal_flow.gd")
var flow:=PortalFlow.new()
const MOUTH := 24.0
const SPACING := 64.0
const MIN_SCALE := .20
const SUGGESTED_SMALL_SCALE:=.36
const FIT_GRACE := 1.15
const MAX_SCALE := 1.55
const WALL_MAX_SCALE := WallSurface.MAX_SCALE
const SCALE_STEP := 1.17
const CLOSE_LIMIT := 137.0
const CLOSE_SECONDS := .66
const WORLD_DISCONNECT := 6.0
const ALPHA_FALL_SECONDS := 12.0
# Previous fixed cliff coordinates are retained solely for old save
# migration; the actual current mouths are surface-authored.
const CLIFF_FOOT := WallSurface.LEGACY_FOOT
const CLIFF_ARRIVAL := WallSurface.LEGACY_ARRIVAL
const FLOOR_LAUNCH_SPEED := 224.0
const WALL_EXIT_SPEED := 118.0
const WALL_EXIT_LIFT := 76.0
const OPEN_SECONDS := .26
const FLOOR_FLIP_SECONDS := .73
const FLOOR_TOUCHDOWN_SECONDS := .15
const FLOOR_MOUTH_RADII := Vector2(PortalOptics.FLOOR_WIDTH,PortalOptics.FLOOR_HEIGHT)*.5*.953
const FLOOR_ENTRY_RADII:=Vector2(MOUTH*PortalOptics.FLOOR_WIDTH/94.,MOUTH)
enum Phase { READY, CROSSING, DISCONNECTED, FALL, FLOOR_FLIGHT, RETURN_PENDING }
var phase := Phase.READY
var elapsed := 0.0
var duration := 0.0
var near_pair := false
var view: Node
var _points: Array[Vector3] = [Vector3.INF,Vector3.INF]
var _art_points: Array[Vector3] = [Vector3.INF,Vector3.INF]
var aim_scale := 1.0
var _sizes: Array[float] = [1.,1.]
var _opening: Array[float]=[1.,1.]
var _aim: Dictionary = {}
var _last_world_aim:=Vector2.INF
var _last_aim_location:=""
var _size_press:=""
var _preview := Node2D.new()
const REJECT_SECONDS := .22
var _rejected_slot := -1
var _reject_time := 0.0
var _reject_at := Vector2.ZERO
var _wall_ends: Array[bool] = [false,false]
var _travelers: Dictionary = {}
# Non-observed bodies use independent cross-location transits; this is not
# a pocket or new entity, and unfinished transactions are not save points.
var _other_routes:Dictionary={}
var _optics: Array[Node] = []
var _presentation: Node
var _route: Dictionary = {}
var _flash := 0.0
var _clock := 0.0
var _touchdown := 0.0


func setup(owner_view: Node) -> void:
	view = owner_view
	for slot in 2:
		var window := PortalOptics.new()
		view.layer.add_child(window)
		_optics.append(window)
	_presentation = PortalPresentation.new()
	add_child(_presentation)
	_presentation.setup(view)
	flow.setup(view,self)
	_preview.z_index = -1
	_preview.draw.connect(_draw_preview)
	_preview.hide()
	add_child(_preview)


## Bit 0 = blue; bit 1 = amber. Both set means the link is ready.
func pair_mask() -> int:
	return int(_points[0].is_finite()) + 2 * int(_points[1].is_finite())


func clear_pair() -> void:
	_clear_rejection()
	_cancel_other_routes()
	var progress := elapsed / maxf(duration,.001)
	var can_echo := phase == Phase.CROSSING and near_pair \
		and progress >= .16 and progress <= (.97 if _floor_pair() else .84)
	if phase == Phase.CROSSING:
		if near_pair:
			var body := view.actor as Body
			var target: Vector3 = _route["exit"]
			if can_echo and _arrival_safe(body,_planar(target),target.z):
				_presentation.spawn_echo(_mouth_screen(_route["exit_art"]),Vector2.RIGHT)
			_restore_actor(false)
		else:
			phase = Phase.DISCONNECTED
			elapsed = 0.0
			_presentation.clear_split()
			_presentation.clear_floor_vault()
	_points = [Vector3.INF,Vector3.INF]
	_art_points = [Vector3.INF,Vector3.INF]
	_wall_ends = [false,false]
	_sizes = [1.,1.]
	_opening=[1.,1.]
	_travelers.clear()
	_flash = 0.0
	flow.clear()
	pair_changed.emit(0)
	_draw_windows()


func takes_input() -> bool:
	return phase != Phase.READY

func has_pending_routes()->bool:
	return takes_input() or not _other_routes.is_empty()


func handle_key(key: Key) -> void:
	if phase in [Phase.CROSSING,Phase.FLOOR_FLIGHT] and key == KEY_X:
		clear_pair()
	elif key == KEY_ESCAPE and phase != Phase.READY:
		# Falling after a broken pair retains its established emergency return.
		# Every other busy phase can open the same real pause menu without
		# committing, rewinding or destroying the in-flight transaction.
		if phase == Phase.FALL:
			_restore_actor(false)
			if phase == Phase.RETURN_PENDING:view._pause_meadows()
		else:view._pause_meadows()


static func delay_for(distance: float, separate_screen := false) -> float:
	if separate_screen:
		return lerpf(1.5,5.0,smoothstep(350.,3400.,distance))
	if distance <= CLOSE_LIMIT:
		return CLOSE_SECONDS
	return lerpf(1.0,1.5,smoothstep(CLOSE_LIMIT,340.,distance))


func _aim_active() -> bool:
	return phase == Phase.READY and is_instance_valid(view) and view._can_use_scene_controls() \
		and view.hud.active_tool() == "portal-gun" and view.tool_is_carried("portal-gun") \
		and view.hud.slot_selected < 0 and view._drag_id.is_empty() and not view.hud.bag_open


# The requested scale belongs to the gun, not the current surface.
# A small wall never silently changes the selected size.
func adjust_scale(steps:float)->bool:
	if not _aim_active() or not is_finite(steps):return false
	aim_scale=clampf(aim_scale*pow(SCALE_STEP,clampf(steps,-4.,4.)),MIN_SCALE,MAX_SCALE)
	view.hud.queue_redraw()
	return true

func adjust_aim(screen: Vector2, steps: float) -> bool:
	if not screen.is_finite() or not view.hud.hit(screen).is_empty() or not adjust_scale(steps):return false
	update_aim(screen)
	return true


func _clear_rejection() -> void:
	if _rejected_slot<0:return
	_rejected_slot = -1
	_reject_time = 0.0
	_preview.queue_redraw()


func route_size_control(event:InputEvent)->bool:
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT:
		if event is InputEventKey and event.pressed:_size_press=""
		return false
	var hit:String=view.hud.portal_size_hit(event.position)
	if event.pressed:
		_size_press=hit
		return not hit.is_empty()
	if _size_press.is_empty():return false
	var pressed:=_size_press
	_size_press=""
	if not event.canceled and pressed==hit and _aim_active():
		if pressed=="PORTAL_SIZE_DEC":adjust_scale(-1.)
		elif pressed=="PORTAL_SIZE_INC":adjust_scale(1.)
		update_aim(event.position)
	return true

func update_aim(screen: Vector2) -> void:
	if not _aim_active():
		_last_world_aim=Vector2.INF
		_last_aim_location=""
		_size_press=""
	elif not view.hud.portal_size_hit(screen).is_empty() and _last_world_aim.is_finite() and _last_aim_location==view.actor.location_id:
		screen=view.get_viewport().get_canvas_transform()*_last_world_aim
	elif screen.is_finite() and view.get_viewport_rect().has_point(screen) and view.hud.hit(screen).is_empty():
		_last_world_aim=view.get_viewport().get_canvas_transform().affine_inverse()*screen
		_last_aim_location=view.actor.location_id
	var candidate := _candidate(screen)
	if _rejected_slot>=0 and (candidate.is_empty() or screen.distance_to(_reject_at)>12.0 or candidate.slots[_rejected_slot]):
		_clear_rejection()
	if candidate == _aim:
		return
	_aim = candidate
	_preview.visible = not _aim.is_empty()
	_preview.z_index = 0 if _aim.get("wall",false) else -1
	_preview.queue_redraw()


func wall_surface_at(point:Vector2)->Dictionary:
	if not is_instance_valid(view.actor):return {}
	return WallSurface.at(view.actor.location_id,point)

# A visible face alone is insufficient: the real original solid bank
# must still exist behind the mouth, and its normal exit be supported.
func _surface_live(surface:Dictionary,x:float)->bool:
	var edge:=WallSurface.physical_edge(surface,x)
	if not edge.is_finite():return false
	var probe:=edge-Vector2(0.,8.)
	return view._walls.any(func(row):return row.get("bounds",Rect2()).has_point(probe) and float(row.get("height",0.))>=1.)

func _wall_at(point:Vector2)->bool:
	var surface:=wall_surface_at(point)
	return not surface.is_empty() and WallSurface.face_contains(surface,point) and _surface_live(surface,point.x)

func wall_mouth_id(point:Vector3,art:Vector3,size:float)->String:
	var location:String=view._entity_location(_planar(point))
	var id:=WallSurface.id_for(location,art,point,size)
	return id if not id.is_empty() and _surface_live(WallSurface.by_id(id),art.x) else ""

func _floor_aperture_supported(body:Body,point:Vector2,height:float,size:float,require_dry:=false)->bool:
	# The whole rim must be on its actual support, regardless of scale.
	# Shallow water may meet a normally placed rim; a dry center and the
	# separate current law still decide whether the portal takes in water.
	for i in 16:
		var edge:=point+Vector2.from_angle(i*TAU/16.)*FLOOR_MOUTH_RADII*size
		if not body.motion._has_support(edge,height,view._decks,true) or not body.fits_walls_at(edge,height,2.) or (require_dry and not body._is_dry(edge,height)):
			return false
	return true

func _candidate(screen: Vector2) -> Dictionary:
	if not _aim_active() or not screen.is_finite() \
			or not view.get_viewport_rect().has_point(screen) or not view.hud.hit(screen).is_empty():
		return {}
	var body := view.actor as Body
	if not _eligible(body):
		return {}
	var cursor := view.get_viewport().get_canvas_transform().affine_inverse() * screen
	var surface:=wall_surface_at(cursor)
	var wall:=not surface.is_empty()
	var height:=0. if wall else body.motion.elevation
	var size:=aim_scale
	var art:=Vector3(cursor.x,cursor.y+height,height)
	var point:=Vector2(art.x,art.y)
	var geometry_ok:=true
	if wall:
		art=WallSurface.anchor(surface,cursor.x)
		var arrived:=WallSurface.arrival(surface,cursor.x)
		# A click on a blocked painted part still gets a red outline, but
		# never a clamped, auto-shrunken or magically redirected shot.
		if not art.is_finite() or not arrived.is_finite():
			art=Vector3(cursor.x,cursor.y+PortalOptics.WALL_HEIGHT*size*.5,0.)
			point=cursor
			geometry_ok=false
		else:
			point=_planar(arrived)
			geometry_ok=WallSurface.face_contains(surface,cursor) and _surface_live(surface,art.x) and WallSurface.aperture_fits(surface,art,size)
	var valid:bool=geometry_ok and point.distance_to(body.position)>=MOUTH*size+body.foot_radius() \
			and view._can_drop_at(body,point,height,view.get_viewport_rect().size.length()/view.cam.zoom.x) and _arrival_safe(body,point,height) \
			and view.route.locations.has(body.location_id) and view._entity_location(point)==body.location_id
	if valid and not wall:valid=_floor_aperture_supported(body,point,height,size)
	var candidate:Dictionary={"art":art,"point":Vector3(point.x,point.y,height),"wall":wall,"size":size,"surface":surface.get("id",""),"geometry_ok":geometry_ok}
	if wall:candidate["cursor"]=cursor
	var slots:=[valid and _has_spacing(candidate,0),valid and _has_spacing(candidate,1)]
	candidate["slots"]=slots
	candidate["valid"]=slots[0] or slots[1]
	return candidate


func _has_spacing(candidate: Dictionary, slot: int) -> bool:
	var other := 1-slot
	if not _points[other].is_finite():
		return true
	return spacing_clear(candidate,_points[other],_art_points[other],_wall_ends[other],_sizes[other])


# Check the two proposed mouths without reading or mutating the installed pair.
func spacing_clear(candidate: Dictionary, other_point: Vector3, other_art: Vector3, other_wall: bool, other_size: float) -> bool:
	var size: float = candidate.size
	var clearance := maxf(SPACING*maxf(size,other_size),MOUTH*(size+other_size))
	var gap := PortalOptics.aperture_center(candidate.art,candidate.wall,size) \
		- PortalOptics.aperture_center(other_art,other_wall,other_size)
	var radii := (PortalOptics.aperture_size(candidate.wall,size) \
		+ PortalOptics.aperture_size(other_wall,other_size))*.5
	return _planar(candidate.point).distance_to(_planar(other_point)) >= clearance \
		and (gap/radii).length_squared() >= 1.0

func _draw_preview() -> void:
	if _aim.is_empty():
		return
	var radius := PortalOptics.aperture_size(_aim.wall,_aim.size)*.5*.953
	var center := _preview.to_local(PortalOptics.aperture_center(_aim.art,_aim.wall,_aim.size))
	var color := Color("#bafbe2") if _aim.valid else Color("#ff8e9e")
	if _aim.wall:
		var surface:=WallSurface.by_id(_aim.get("surface",""))
		if not surface.is_empty():
			var outline:=PackedVector2Array()
			for p:Vector2 in surface.face:outline.append(_preview.to_local(p))
			outline.append(outline[0])
			_preview.draw_polyline(outline,Color("#241b36",.75),3.0,true)
			_preview.draw_polyline(outline,Color("#a8e8f7",.88) if _aim.valid else Color("#ff8e9e",.92),1.6,true)
	# One color can be blocked while the other still fits. Mark the rejected
	# shot at the reticle without hiding the valid alternative underneath.
	if _rejected_slot>=0:
		var opacity := _reject_time / REJECT_SECONDS
		var r := 8.0 + 6.0*(1.0-opacity)
		_preview.draw_circle(center,r,Color("#302652",.85*opacity),true,-1.,true)
		_preview.draw_circle(center,r,Color(PortalOptics.COLORS[_rejected_slot],opacity),false,2.,true)
		for arm: Vector2 in [Vector2(4,4),Vector2(-4,4)]:
			_preview.draw_line(center-arm,center+arm,Color(color,opacity),2.,true)
	if _aim.valid:
		var disk := PackedVector2Array()
		for i in 48:
			disk.append(center+Vector2.from_angle(i*TAU/48.0)*radius)
		_preview.draw_colored_polygon(disk,Color(color,.115))
	for i in 16:
		var stroke := PackedVector2Array()
		for j in 5:
			stroke.append(center+Vector2.from_angle((i+.66*j/4.0)*TAU/16.0)*radius)
		_preview.draw_polyline(stroke,Color("#16222c66"),4.0,true)
		_preview.draw_polyline(stroke,Color(color,.38),2.8,true)
		_preview.draw_polyline(stroke,Color(Color.WHITE.lerp(color,.65),.94),1.5,true)
	if _aim.valid:
		for slot in 2:
			if _aim.slots[slot]:
				var dot := center+Vector2(-6.0+12.0*slot,radius.y+6.0)
				_preview.draw_circle(dot,3.8,Color("#302652a0"),true,-1.0,true)
				_preview.draw_circle(dot,2.7,PortalOptics.COLORS[slot],true,-1.0,true)
	else:
		var marker:Vector2=center
		if _aim.wall:
			var surface:=WallSurface.by_id(_aim.get("surface",""))
			if not surface.is_empty() and _aim.has("cursor"):marker=_preview.to_local(_aim.cursor)
		for arm: Vector2 in [Vector2(4,4),Vector2(-4,4)]:
			_preview.draw_line(marker-arm,marker+arm,Color(color,.92),1.9,true)


func place_at_screen(screen: Vector2, which: int) -> bool:
	var candidate := _candidate(screen)
	if which not in [0,1] or candidate.is_empty():
		return false
	_clear_rejection()
	if not candidate.slots[which]:
		update_aim(screen)
		_rejected_slot = which
		_reject_at = screen
		_reject_time = REJECT_SECONDS
		_preview.queue_redraw()
		return false
	return _commit_candidate(candidate,which)

func place_ground_corruption(source:Dictionary,point:Vector2,which:int,requested_size:=NAN)->bool:
	if which not in [0,1] or source.get("id")!="portal-gun" or not view.rift.source_live(source) or has_pending_routes() or not is_instance_valid(view.actor):return false
	var height:float=source.height
	var size:=clampf(requested_size if is_finite(requested_size) else aim_scale,MIN_SCALE,MAX_SCALE)
	if point.distance_to(Vector2(source.point))<MOUTH*size+8. or not view.rift.ground_drop_safe(source,point,height):return false
	if not _floor_aperture_supported(view.actor,point,height,size,true):return false
	var candidate:Dictionary={"art":Vector3(point.x,point.y,height),"point":Vector3(point.x,point.y,height),"wall":false,"size":size}
	return _has_spacing(candidate,which) and _commit_candidate(candidate,which)

# A corrupted gun may deliberately open a real floor mouth under a body
# already standing on it. It is not a trace fake or a teleport command:
# check both physical mouths and enter exactly the ordinary crossing route.
func place_under_corruption(source:Dictionary,body:Body,which:int)->bool:
	if which not in [0,1] or source.get("id")!="portal-gun" or not view.rift.source_live(source) or has_pending_routes() or not _eligible(body):return false
	var other:=1-which
	if not _points[other].is_finite() or _wall_ends[other] or endpoint_location(other)!=body.location_id or body.location_id!=source.location:return false
	var point:=body.position
	var height:=body.motion.elevation
	var size:=_sizes[other] # same aperture size; don't accidentally shrink a body
	if body.foot_radius()>MOUTH*size*FIT_GRACE or not view.rift.ground_line(source,point,height):return false
	var base_size:float=body.get_parameter("size")
	if not body.valid_precise_size(base_size) or not is_equal_approx(body._active_body_size(base_size),body.body_size):return false
	if not _arrival_safe(body,point,height) or not _arrival_safe(body,_planar(_points[other]),_points[other].z,1.,0.,body.location_id,true):return false
	if not _floor_aperture_supported(body,point,height,size,true):return false
	var at:=Vector3(point.x,point.y,height)
	var candidate:Dictionary={"art":at,"point":at,"wall":false,"size":size}
	if not _has_spacing(candidate,which):return false
	# The old entry remains intact unless the prospective pair is entirely
	# valid. Both mouth geometry, source and destination are already checked.
	if not _commit_candidate(candidate,which):return false
	if _arrival_size(body,which)<0.:return false
	if body==view.actor:_begin_route(body,point,height,which,true)
	else:_begin_other_route(body,point,height,which,true)
	return true


func _commit_candidate(candidate:Dictionary,which:int)->bool:
	_cancel_other_routes()
	_points[which] = candidate.point
	_art_points[which] = candidate.art
	_wall_ends[which] = candidate.wall
	_sizes[which] = candidate.size
	_opening[which]=0.
	reset_traveler_trace()
	pair_changed.emit(pair_mask())
	_draw_windows()
	flow.refresh(0.)
	return true


func reset_traveler_trace() -> void:
	# A placement or rewind is a jump in state, not a physical crossing.
	_travelers.clear()


func forget_traveler(body: Body) -> void:
	# A cursor placement has no physical path between its endpoints.
	_travelers.erase(body.get_instance_id())


func tick(delta: float) -> void:
	if delta <= 0.0 or not is_instance_valid(view):
		return
	if _rejected_slot>=0:
		_reject_time -= delta
		if _reject_time<=0.0:_clear_rejection()
		else:_preview.queue_redraw()
	_flash = maxf(0.0,_flash-delta)
	_clock = fposmod(_clock+delta * 1.50,TAU)
	for i in 2:
		if _points[i].is_finite():_opening[i]=minf(1.,_opening[i]+delta/OPEN_SECONDS)
	_tick_route(delta)
	_tick_other_routes(view.world_clock.sim_delta(delta))
	_draw_windows()
	flow.refresh(view.world_clock.sim_delta(delta))
	var mask := pair_mask()
	if mask != 3:
		_travelers.clear()
		return
	var current: Dictionary = {}
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if not _eligible(body) or (phase != Phase.READY and body == view.actor):
			continue
		var token := body.get_instance_id()
		var point := body.position
		var prior: Dictionary = _travelers.get(token,{})
		var latched: bool = prior.get("latched",false)
		if latched:
			latched = false
			for slot in 2:
				if ((point-_planar(_points[slot]))/(_entry_radii(slot)+Vector2.ONE*8.)).length_squared()<=1.:
					latched = true
		elif not prior.is_empty() and _step_through(body,prior["point"],prior["height"]):
			latched = true
		current[token] = {"point":body.position,"height":body.motion.elevation,"latched":latched}
	_travelers = current


func _step_through(body: Body, previous: Vector2, previous_height: float) -> bool:
	var point := body.position
	if previous.is_equal_approx(point) or view._entity_location(previous)!=body.location_id or view._entity_location(point)!=body.location_id:
		return false
	for slot: int in 2:
		var start := _points[slot]
		if endpoint_location(slot)!=body.location_id:continue
		if absf(body.motion.elevation-start.z) > 2.0 or absf(previous_height-start.z) > 2.0:
			continue
		var mouth := _planar(start)
		var radii:=_entry_radii(slot)
		var before:Vector2=(previous-mouth)/radii
		var after:Vector2=(point-mouth)/radii
		if before.length_squared()<=1. or Geometry2D.get_closest_point_to_segment(Vector2.ZERO,before,after).length_squared()>1.:
			continue
		var end := _points[1-slot]
		var exit := _planar(end)
		var size := _arrival_size(body,slot)
		if size < 0.0:
			continue
		if body == view.actor:
			_begin_route(body,previous,previous_height,slot)
			return false
		if endpoint_location(slot)!=endpoint_location(1-slot):
			_begin_other_route(body,previous,previous_height,slot)
			return false
		# Local floor crossing preserves existing immediate physics.
		view.module_runtime.release_contacts(body,"PORTAL")
		body.position = exit
		_apply_transfer_size(body,size)
		body.motion.reset_on_surface(exit,end.z)
		body.apply_placement_headroom(body.placement_headroom(exit,end.z,body.body_size,true))
		body.location_id = view._entity_location(exit)
		if _wall_ends[1-slot]:_launch_wall_outlet(body,end,_art_points[1-slot])
		body._sync_projection()
		_flash = .22
		traversed.emit(slot)
		return true
	return false


## The exit-to-entry ratio is the same rule used by the adventure portals.
## Match normalized clearance on both sides; a small grace band avoids pixel hunting.
func _arrival_size(body: Body, slot: int) -> float:
	var other := 1-slot
	var ratio := _sizes[other]/_sizes[slot]
	var old := float(body.get_parameter("size"))
	var target := old if is_equal_approx(ratio,1.0) else snappedf(old*ratio,.000000001)
	var exit_body_size := body._active_body_size(target)
	if not body.valid_precise_size(target) or not is_equal_approx(exit_body_size,body.body_size*ratio):
		return -1.0
	var end := _points[other]
	var dest_head:=body.placement_headroom(_planar(end),end.z,exit_body_size,true)
	if not is_finite(dest_head) or not _aperture_fits(body,slot,1.0) or not _aperture_fits(body,other,ratio,dest_head):
		return -1.0
	var destination:=endpoint_location(other)
	if endpoint_location(slot)!=body.location_id or destination.is_empty() or not _arrival_safe(body,_planar(end),end.z,ratio,0.0,destination,true):
		return -1.0
	return target


func _entry_radii(slot:int)->Vector2:
	return (Vector2.ONE*MOUTH if _wall_ends[slot] else FLOOR_ENTRY_RADII)*_sizes[slot]

func inlet_radius(slot:int,direction:Vector2)->float:
	var radii:=_entry_radii(slot)
	return minf(radii.x,radii.y) if direction.is_zero_approx() else 1./(direction.normalized()/radii).length()

func _aperture_fits(body: Body, slot: int, relative_size: float,head:=-1.) -> bool:
	if body.foot_radius()*relative_size > MOUTH*_sizes[slot]*FIT_GRACE:return false
	if not _wall_ends[slot]:return true
	# The art layer intentionally projects a human body much taller than
	# its ground-plane collision cylinder. A vertical door must match the
	# apparent standing body, not the small foot collider alone.
	var nominal:=body.body_height()*relative_size
	var art:Sprite2D=view._visual_for_target(body.entity_id,body)
	if body.record.category=="player":
		nominal=228.*body.body_size*relative_size
		if head>=0.:nominal*=clampf(head/maxf(.01,Body.BODY_HEIGHT*body.body_size*relative_size),0.,1.)
		elif body.body_height()<Body.BODY_HEIGHT*body.body_size:nominal*=body.visual_squeeze_ratio(body.body_size)
	elif is_instance_valid(art) and "visual_height" in art:
		nominal=float(art.visual_height)*body.body_size*relative_size
	elif is_instance_valid(art) and art.texture!=null:
		var bounds:Rect2=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(art)
		nominal=maxf(nominal,bounds.size.y*absf(art.global_scale.y)*relative_size)
	return nominal<=PortalOptics.WALL_HEIGHT*.95*_sizes[slot]*FIT_GRACE


func _apply_transfer_size(body: Body, target: float) -> void:
	if not is_equal_approx(float(body.get_parameter("size")),target):
		body.apply_precise_size(target)
	if body == view.actor:
		view.moon.body_visual_size = body.body_size


func _begin_route(body: Body, safe_entry: Vector2, height: float, slot: int,rift_open:=false) -> void:
	view.module_runtime.release_contacts(body,"PORTAL")
	var exit := _points[1-slot]
	var distance := _planar(_points[slot]).distance_to(_planar(exit))
	var separate:=endpoint_location(slot)!=endpoint_location(1-slot)
	near_pair = not separate and distance <= CLOSE_LIMIT
	duration = delay_for(distance,separate)
	elapsed = 0.0
	phase = Phase.CROSSING
	_route = {"entry":Vector3(safe_entry.x,safe_entry.y,height),"exit":exit,
		"entry_art":_art_points[slot],"exit_art":_art_points[1-slot],"slot":slot,
		"entry_wall":_wall_ends[slot],"exit_wall":_wall_ends[1-slot],
		"entry_size":_sizes[slot],"exit_size":_sizes[1-slot],
		"entry_location":body.location_id,"exit_location":endpoint_location(1-slot),
		"impulse":body._impulse_velocity,"layer":body.collision_layer,"mask":body.collision_mask,
		"physics":body.is_physics_processing(),"hud":view.hud.visible,"rift_open":rift_open}
	body.set_physics_process(false)
	body.collision_layer = 0
	body.collision_mask = 0
	body.hide()
	view.moon.hide()
	view.fire.cancel_windup()
	view._cancel_pointer_gesture()
	_paint_route()


func _tick_route(dt: float) -> void:
	if phase == Phase.READY:
		return
	elapsed += dt
	match phase:
		Phase.RETURN_PENDING:
			# The old link may have disappeared. Retry only the return point,
			# never the original crossing or its scale/impulse transaction.
			if elapsed>=.2:_restore_actor(false)
		Phase.CROSSING:
			if elapsed >= duration:
				var target: Vector3 = _route["exit"]
				var size := _arrival_size(view.actor,int(_route["slot"]))
				if size > 0.0 and _floor_pair():
					_launch_floor_body(target,size)
				else:
					if size > 0.0:
						_apply_transfer_size(view.actor,size)
					_restore_actor(size > 0.0)
			else:
				_paint_route()
		Phase.DISCONNECTED:
			if elapsed >= WORLD_DISCONNECT:
				phase = Phase.FALL
				elapsed = 0.0
				view.hud.hide()
				_presentation.show_fall(0.0)
		Phase.FALL:
			if elapsed >= ALPHA_FALL_SECONDS:
				_restore_actor(false)
			else:
				_presentation.show_fall(elapsed)
		Phase.FLOOR_FLIGHT:
			var body := view.actor as Body
			var ground: float = _route["exit"].z
			if elapsed > .32 and body.motion.grounded:
				if _touchdown == 0.0 and _loop_on_landing(body):
					return
				_touchdown += dt
				_presentation.show_floor_touchdown(body.position-Vector2(0.,body.motion.elevation),_touchdown/FLOOR_TOUCHDOWN_SECONDS)
				if _touchdown >= FLOOR_TOUCHDOWN_SECONDS:
					_end_floor_flight()
			elif elapsed >= FLOOR_FLIP_SECONDS + .18:
				_end_floor_flight() # Zero gravity must not lock input.
			else:
				var lead := .38 if near_pair else .19
				var p := lead + (1.0-lead)*elapsed/FLOOR_FLIP_SECONDS
				_presentation.show_floor_vault(body.position - Vector2(0.,ground),maxf(0.,body.motion.elevation-ground),p,_route["exit_size"])


## Landing in the mouth is a real new crossing. Once the player steers
## past the visible oval, ordinary ground contact wins and the loop ends.
func _loop_on_landing(body: Body) -> bool:
	if pair_mask() != 3 or body.squeeze_jammed() or _route.get("rift_open",false):
		return false
	var slot: int = 1-int(_route["slot"])
	var rim := _points[slot]
	if absf(body.motion.elevation-rim.z) > 2.0:
		return false
	if ((body.position-_planar(rim))/(FLOOR_MOUTH_RADII*_sizes[slot])).length_squared() > 1.0:
		return false
	if _arrival_size(body,slot) < 0.0:
		return false
	var safe_entry := body.position
	var ground := body.motion.elevation
	_presentation.clear_floor_vault()
	_begin_route(body,safe_entry,ground,slot)
	return true


func _floor_pair() -> bool:
	return not _route.is_empty() and not _route["entry_wall"] and not _route["exit_wall"]


func _launch_floor_body(target: Vector3, size: float) -> void:
	var body := view.actor as Body
	var old_location:=body.location_id
	body.position = _planar(target)
	_apply_transfer_size(body,size)
	body.motion.reset_on_surface(body.position,target.z)
	body.apply_placement_headroom(body.placement_headroom(body.position,target.z,body.body_size,true))
	body.location_id = view._entity_location(body.position)
	body._impulse_velocity = _route["impulse"]
	if _route.get("rift_open",false):
		var launch:Vector2=_planar(_route["entry"]).direction_to(_planar(target))
		body._impulse_velocity+=launch*68.
	body.collision_layer = _route["layer"]
	body.collision_mask = _route["mask"]
	body.set_physics_process(_route["physics"])
	body.show()
	if not body.squeeze_jammed():body.motion.add_impulse(FLOOR_LAUNCH_SPEED)
	body._sync_projection()
	_finish_player_arrival(body,old_location,target)
	_presentation.clear_split()
	if body.squeeze_jammed():
		var slot:int=_route["slot"]
		_end_floor_flight()
		_flash=.22
		traversed.emit(slot)
		return
	_presentation.show_floor_vault(_mouth_screen(target),0.,.38 if near_pair else .19,_route["exit_size"])
	phase = Phase.FLOOR_FLIGHT
	elapsed = 0.0
	_touchdown = 0.0
	_flash = .22
	traversed.emit(_route["slot"])


func _end_floor_flight() -> void:
	var body := view.actor as Body
	_presentation.clear_floor_vault()
	view.moon.show()
	view.hud.visible = _route["hud"]
	_route.clear()
	phase = Phase.READY
	elapsed = 0.0
	_travelers[body.get_instance_id()] = {"point":body.position,"height":body.motion.elevation,"latched":true}


func _paint_route() -> void:
	var entry := _mouth_screen(_route["entry_art"])
	var exit := _mouth_screen(_route["exit_art"])
	var t := clampf(elapsed / maxf(duration,.001),0.,1.)
	if _floor_pair() and near_pair:
		_presentation.show_linked_floor(entry,exit,t,_route["entry_size"],_route["exit_size"])
	elif _floor_pair():
		var entry_end := .27
		var exit_start := .82
		if t < entry_end:
			_presentation.show_split(entry,Vector2.INF,t/entry_end,false,false,_route["entry_size"])
		else:
			_presentation.clear_split()
			if t >= exit_start:
				_presentation.show_floor_vault(exit,0.,.19*inverse_lerp(exit_start,1.0,t),_route["exit_size"],float(_route["exit_size"])/float(_route["entry_size"]))
	else:
		# Mixed and wall apertures also use motion, not a held half-sprite.
		var entry_end := .53 if near_pair else .27
		var exit_start := .48 if near_pair else .78
		if t < entry_end:
			_presentation.show_split(entry,Vector2.INF,t/entry_end,_route["entry_wall"],false,_route["entry_size"])
		elif t >= exit_start:
			_presentation.show_split(Vector2.INF,exit,(t-exit_start)/(1.0-exit_start),false,_route["exit_wall"],_route["entry_size"],_route["exit_size"])
		else:
			_presentation.show_split(Vector2.INF,Vector2.INF,.5)

func _restore_actor(arrived: bool) -> void:
	if _route.is_empty():
		return
	var body := view.actor as Body
	var old_location:=body.location_id
	var anchor: Vector3 = _route["exit" if arrived else "entry"]
	if not arrived:
		anchor = _find_return(body,anchor)
	if not anchor.is_finite():
		# Do not re-enable collisions at the stale, now occupied entrance.
		phase=Phase.RETURN_PENDING
		elapsed=0.0
		return
	body.position = _planar(anchor)
	body.motion.reset_on_surface(body.position,anchor.z)
	body.apply_placement_headroom(body.placement_headroom(body.position,anchor.z,body.body_size,arrived or body.is_squeezed()))
	body.location_id = view._entity_location(body.position)
	body._impulse_velocity = _route["impulse"] if arrived else Vector2.ZERO
	body.collision_layer = _route["layer"]
	body.collision_mask = _route["mask"]
	body.set_physics_process(_route["physics"])
	body.show()
	if arrived and _route["exit_wall"]:_launch_wall_outlet(body,anchor,_route["exit_art"])
	body._sync_projection()
	_finish_player_arrival(body,old_location,anchor)
	view.moon.show()
	view.hud.visible = _route["hud"]
	_presentation.clear_split()
	_presentation.clear_fall()
	_presentation.clear_floor_vault()
	var slot: int = _route["slot"]
	phase = Phase.READY
	elapsed = 0.0
	_route.clear()
	_travelers[body.get_instance_id()] = {"point":body.position,"height":body.motion.elevation,"latched":true}
	if arrived:
		_flash = .22
		traversed.emit(slot)


func endpoint_location(slot:int)->String:
	if slot not in [0,1] or not _points[slot].is_finite():return ""
	var location:String=view._entity_location(_planar(_points[slot]))
	return location if view.route.locations.has(location) else ""

func _finish_player_arrival(body:Body,previous:String,anchor:Vector3)->void:
	view.reset_player_travel_trace()
	if previous!=body.location_id:
		view.sync_location_recovery(body)
		view.utility_artifacts.rewind_motion.discard_interval()
		if not view.duplication_lake.inside():view.duplication_lake._leave_camera()
		view.reset_camera_for_location()
	else:view.settle_travel_camera()

func _begin_other_route(body:Body,previous:Vector2,height:float,slot:int,rift_open:=false)->void:
	var token:=body.get_instance_id()
	if _other_routes.has(token):return
	view.module_runtime.release_contacts(body,"PORTAL")
	var end:=_points[1-slot]
	_other_routes[token]={"body":body,"slot":slot,"entry":Vector3(previous.x,previous.y,height),"exit":end,
		"entry_location":body.location_id,"exit_location":endpoint_location(1-slot),
		"remaining":delay_for(_planar(_points[slot]).distance_to(_planar(end)),endpoint_location(slot)!=endpoint_location(1-slot)),"rift_open":rift_open,
		"impulse":body._impulse_velocity,"velocity":body.velocity,"direction":body.direction,
		"physics":body.is_physics_processing(),"cancelled":false}
	body.set_stowed(true)

func _cancel_other_routes()->void:
	for token in _other_routes:
		var trip:Dictionary=_other_routes[token]
		trip.cancelled=true
		trip.remaining=0.0

func _tick_other_routes(dt:float)->void:
	if dt<=0.0:return
	for token in _other_routes.keys():
		var trip:Dictionary=_other_routes[token]
		var body:Body=trip.body
		if not is_instance_valid(body) or view.entities.get_entity(body.entity_id)!=body:
			_other_routes.erase(token)
			continue
		trip.remaining=maxf(0.0,float(trip.remaining)-dt)
		if trip.remaining>0.0:continue
		var slot:int=trip.slot
		var size:float=-1.0
		if not trip.cancelled and endpoint_location(slot)==trip.entry_location and endpoint_location(1-slot)==trip.exit_location and _points[1-slot]==trip.exit:
			size=_arrival_size(body,slot)
		var arrived:=size>0.0
		var anchor:Vector3=trip.exit if arrived else _find_return(body,trip.entry,trip.entry_location)
		if not anchor.is_finite():
			trip.cancelled=true
			trip.remaining=.2
			continue
		if arrived:_apply_transfer_size(body,size)
		body.position=_planar(anchor)
		body.location_id=view._entity_location(body.position)
		body.motion.reset_on_surface(body.position,anchor.z)
		body.apply_placement_headroom(body.placement_headroom(body.position,anchor.z,body.body_size,arrived or body.is_squeezed()))
		view.sync_location_recovery(body)
		body.autonomous_destination=Vector2.INF
		body.set_stowed(false)
		body.set_physics_process(trip.physics)
		body._impulse_velocity=trip.impulse if arrived else Vector2.ZERO
		body.velocity=trip.velocity if arrived else Vector2.ZERO
		body.direction=trip.direction if arrived else Vector2.ZERO
		if arrived and _wall_ends[1-slot]:_launch_wall_outlet(body,anchor,_art_points[1-slot])
		if arrived and trip.get("rift_open",false) and not body.squeeze_jammed():
			body.motion.add_impulse(FLOOR_LAUNCH_SPEED*.74)
			body._impulse_velocity+=_planar(trip.entry).direction_to(_planar(anchor))*72.
		body._sync_projection()
		_other_routes.erase(token)
		_travelers[token]={"point":body.position,"height":body.motion.elevation,"latched":true}
		if arrived:
			_flash=.22
			if trip.get("rift_open",false):view.rift.affected_body(body.entity_id,true)
			traversed.emit(slot)

func _find_return(body: Body, saved: Vector3, location:="",filter:=Callable(),clearance:=0.0) -> Vector3:
	var permitted:=func(point:Vector2,height:float)->bool:
		return (not filter.is_valid() or bool(filter.call(point))) and _arrival_safe(body,point,height,1.0,clearance,location,body.is_squeezed())
	if permitted.call(_planar(saved),saved.z):
		return saved
	for distance in [18.,34.,50.,64.]:
		for i in 12:
			var point := _planar(saved)+Vector2.from_angle(i*TAU/12.0)*float(distance)
			if permitted.call(point,saved.z):
				return Vector3(point.x,point.y,saved.z)
	var emergency := body.emergency_anchor
	if emergency.is_finite() and permitted.call(_planar(emergency),emergency.z):
		return emergency
	# Large creatures can cover every local candidate and the backup point.
	# Search outward in the same location before waiting for space.
	if not view._decks.is_empty():
		for distance:float in [88.,120.,160.,224.,320.,448.,640.,896.,1152.]:
			var samples:=ceili(TAU*distance/36.0)
			for i in samples:
				var point:=_planar(saved)+Vector2.from_angle(i*TAU/samples)*distance
				if permitted.call(point,saved.z):return Vector3(point.x,point.y,saved.z)
	return Vector3.INF


# The wall artwork sits at its actual foot; the validated arrival is
# slightly forward on real ground. Preserve tangential momentum but ensure
# a genuine outward push and a small physical lift, not a standing spawn.
func _launch_wall_outlet(body:Body,arrival:Vector3,art:Vector3)->void:
	var normal:=_planar(arrival).direction_to(_planar(art))*-1.
	if normal.is_zero_approx():normal=Vector2.DOWN
	var incoming:Vector2=body._impulse_velocity
	body._impulse_velocity=incoming.slide(normal)+normal*maxf(WALL_EXIT_SPEED,absf(incoming.dot(normal)))
	if not body.squeeze_jammed():
		body.motion.add_impulse(WALL_EXIT_LIFT)
		if body==view.actor and is_instance_valid(view.moon):view.moon.begin_wall_outlet_pose(body,normal)


func _mouth_screen(point: Vector3) -> Vector2:
	return Vector2(point.x,point.y-point.z)


func _draw_windows() -> void:
	for slot in _optics.size():
		_optics[slot].present(view,slot,_art_points[slot],_points[1-slot],_wall_ends[slot],pair_mask()==3,_clock,_flash,_wall_ends[1-slot],_sizes[slot],_sizes[1-slot],_opening[slot])


func _eligible(body: Body) -> bool:
	# A corrupted mouth must obey the same frozen-body boundary as
	# ordinary movement and portal flow. Do not start a stowing route
	# or overwrite a mouth under a body in personal stasis.
	return is_instance_valid(body) and body.is_visible_in_tree() and not body.stowed \
		and not body.vortex_captured and not body.ghost_phased and body.motion.grounded \
		and body.magic_stasis_remaining <= 0.0 \
		and not body.is_attached() and not body.has_passenger()


func _arrival_safe(body: Body, point: Vector2, height: float, ratio := 1.0, clearance := 0.0, destination_location:="",allow_compression:=false) -> bool:
	var support := body.motion
	if not is_equal_approx(ratio,1.0):
		support = Body.ElevationMotion.new()
		support.safe_margin = body.support_margin_for_size(body.body_size*ratio)
	var head:=body.placement_headroom(point,height,body.body_size*ratio,allow_compression)
	var expected:String=body.get_world_location_id() if destination_location.is_empty() else destination_location
	if not view.route.locations.has(expected) or expected != view._entity_location(point) \
			or not support._has_support(point,height,view._decks,true) or not body._is_dry(point,height) \
			or not is_finite(head):
		return false
	for id: String in view.entities.list_ids():
		var other := view.entities.get_entity(id) as Body
		if other != null and other != body and not other.stowed and not other.ghost_phased \
				and height < other.motion.elevation + other.body_height() \
				and other.motion.elevation < height + head \
				and other.position.distance_to(point) < other.foot_radius() + body.foot_radius()*ratio+clearance:
			return false
	return true


func _planar(p: Vector3) -> Vector2:
	return Vector2(p.x,p.y)
