extends Node
## The batch was rejected before its first mutation: the previous committed
## world is the checkpoint. This is not a Godot error or save-file rollback.
const Batch=preload("res://alpha2d/scripts/meadows/meadow_script_batch.gd")
const SharedEvents=preload("res://alpha2d/scripts/core/event_bus.gd")
# Preserve Adventure's actual 72/128 reservation, 80/128 warning and
# 20/128 per-second recovery, scaled to Meadows' existing 512-work queue.
const NOVA_WORK:=72.0*Batch.LIMIT/SharedEvents.MAX_QUEUE
const WARNING_WORK:=80.0*Batch.LIMIT/SharedEvents.MAX_QUEUE
const WORK_DECAY:=SharedEvents.WORK_DECAY_PER_SECOND*Batch.LIMIT/SharedEvents.MAX_QUEUE
const DURATION:=10.0
const HISTORY_LIMIT:=64
const MAX_SERIAL:=2147483647
const DECAY:=1.5/300.0
const PIXEL=preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
var view:Node
var serial:=0
var active_seconds:=0.0
var instability:=0.0
var reserved_work:=0.0
var history:Array[Dictionary]=[]
var _pending:=false
var active:=false
var remaining:=0.0
var _origin:=Vector2.ZERO
var _label:Label
var _keys:Dictionary={}
var _checkpoint:Dictionary={}
var _exceptions:Array[StaticBody2D]=[]
var _last:=Vector2.ZERO
var _pace:=1.0

func setup(world:Node)->void:
	view=world
	var overlay:=CanvasLayer.new()
	overlay.layer=73
	add_child(overlay)
	_label=Label.new()
	_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font",PIXEL)
	_label.add_theme_font_size_override("font_size",18)
	_label.add_theme_color_override("font_color",Color("#d8bff7"))
	_label.add_theme_color_override("font_outline_color",Color("#201832"))
	_label.add_theme_constant_override("outline_size",4)
	overlay.add_child(_label)
	_label.hide()

func busy()->bool:
	return _pending or active

func warning()->bool:return reserved_work>=WARNING_WORK

func batch_over_limit(batch:RefCounted)->bool:
	return batch.overflow or float(batch.cost)+reserved_work>Batch.LIMIT

func request(batch:RefCounted)->bool:
	if busy() or not batch_over_limit(batch):return false
	return _incident(ceili(float(batch.cost)+reserved_work),batch.owners.size(),"SCRIPTS")

func reserve_supernova()->bool:
	if busy():return false
	var combined:=reserved_work+NOVA_WORK
	if combined>Batch.LIMIT:
		_incident(ceili(combined),0,"SUPERNOVA")
		return false # the over-budget spell never applies its impulse or mana
	reserved_work=combined
	return true

func _incident(cost:int,owners:int,source:String)->bool:
	if busy() or cost<=Batch.LIMIT:return false
	if serial<MAX_SERIAL:
		serial+=1
		var row:Dictionary={"id":serial,"time":active_seconds,"cost":cost,"scripts":owners}
		if source=="SUPERNOVA":row.source=source
		history.append(row)
		if history.size()>HISTORY_LIMIT:history.pop_front()
	instability=minf(100.0,instability+20.0)
	reserved_work=0.0
	_pending=true
	return true

func _can_suspend()->bool:
	return not get_tree().paused and not view.player_life.active() and not view.actor.stowed and not view.wand_projection.phantom_active() \
		and not view.bag_traveler.busy() and not view.superposition.escaping() and not view.white_void.active \
		and view.pause_world.mode.is_empty() and not view.luna_door.running() \
		and not view.utility_artifacts.portals.has_pending_routes() and not view.utility_artifacts.capsule.busy() \
		and not view.notebook.has_focus_mode() and (not is_instance_valid(view.remote) or not view.remote.has_focus_mode()) \
		and not view.ancient_console.visible and not view.utility_artifacts.has_window() \
		and view._drag_id.is_empty() and not view.hud.map_large and not view.hud.wheel_open \
		and not view.tool_window.visible and not view.hud.catalog_open and not view.map_drag.busy() \
		and (not is_instance_valid(view.meta_host) or not view.meta_host.cursor_drag_busy())

# Returns true while the frame is suspended. A pending incident waits for
# an existing transition to finish, but its offending scripts are disabled.
func tick(dt:float)->bool:
	if active:
		if view.pause_world.freed:
			if _crossed_unloaded_edge():
				_finish(true)
				return true
			var motion:=_movement()
			var a:Node=view.actor
			a.direction=motion
			var travel:float=a.position.distance_to(_last)
			_last=a.position
			view.moon.show_pose(motion,travel,false,a.motion.elevation)
			view.moon.advance_idle(dt,travel<.035)
			view._update_camera()
		remaining=maxf(0.0,remaining-dt)
		if remaining<=0.00001:_finish(false)
		return true
	if _pending and _can_suspend():
		if not view.pause_world.begin(view.Pause.RECOVERY,view.layer,view.actor):return false
		_pending=false
		active=true
		remaining=DURATION
		_keys.clear()
		_checkpoint=_safe_checkpoint()
		_last=view.actor.position
		_pace=view.actor.world_motion_scale
		view.click_walk.cancel()
		view.utility_artifacts.cancel_pull()
		view.utility_artifacts.time_forward.stop()
		view.fire.cancel_windup()
		view._cancel_pointer_gesture()
		view._clear_target_preview()
		view.apply_player_input(Vector2.ZERO)
		_origin=view.get_viewport().get_canvas_transform().affine_inverse()*Vector2(28,152)
		_label.text="Simulation capacity exceeded\nUncommitted spell discarded\nWorld checkpoint retained\nSimulation suspended" if not history.is_empty() and history.back().get("source","")=="SUPERNOVA" else "Script queue capacity exceeded\nUncommitted batch discarded\nSource scripts suspended\nWorld checkpoint retained\nSimulation suspended"
		_label.show()
		present()
		return true
	if not _pending and view.pause_world.mode.is_empty() and not get_tree().paused and not view.actor.stowed \
		and (view.world_clock.scale()>0.0 or view.world_clock.luna_scale()>0.0):
		active_seconds+=dt
		instability=maxf(0.0,instability-dt*DECAY)
		reserved_work=maxf(0.0,reserved_work-dt*WORK_DECAY)
	return false

func _safe_checkpoint()->Dictionary:
	var a:Node=view.actor
	if not a.accepts_player_input() or a.is_attached() or a.has_passenger() or not a.motion.grounded:return {}
	var room:String=a.location_id
	if not view.spatial.regions.has(room):return {}
	var anchor:Vector3=a.emergency_anchor
	var snapshot:Dictionary=a.motion.snapshot()
	var previous:=Vector3(snapshot.anchor[0],snapshot.anchor[1],snapshot.anchor[2])
	for candidate in [Vector3(a.position.x,a.position.y,a.motion.elevation),previous,anchor]:
		if not candidate.is_finite():continue
		var point:=Vector2(candidate.x,candidate.y)
		if view.utility_artifacts.portals._arrival_safe(a,point,candidate.z,1.0,0.0,room):
			return {"point":point,"height":candidate.z,"room":room}
	return {}

func _movement()->Vector2:
	var motion:=Vector2.ZERO
	for key in _keys:
		motion+=_direction(key)
	return motion.limit_length()

func _direction(key:Key)->Vector2:
	match key:
		KEY_W,KEY_UP:return Vector2.UP
		KEY_S,KEY_DOWN:return Vector2.DOWN
		KEY_A,KEY_LEFT:return Vector2.LEFT
		KEY_D,KEY_RIGHT:return Vector2.RIGHT
	return Vector2.ZERO

func clear_input()->void:
	_keys.clear()
	if active and view.pause_world.freed:view.actor.direction=Vector2.ZERO

func route(event:InputEvent)->void:
	if not active or _checkpoint.is_empty() or not event is InputEventKey:return
	var key:Key=view._event_key(event)
	var direction:=_direction(key)
	if direction.is_zero_approx():return
	if not event.pressed:
		_keys.erase(key)
		return
	if event.echo or _keys.has(key):return
	_keys[key]=true
	if not view.pause_world.freed and view.pause_world.resist(direction) and view.pause_world.freed:
		# Only the region's exterior collision is omitted for the liberated
		# traveler. Ordinary internal walls and all other bodies stay frozen.
		var a:Node=view.actor
		for edge in view.recovery_region_edges.get(_checkpoint.room,[]):
			if not is_instance_valid(edge) or edge in a.get_collision_exceptions():continue
			a.add_collision_exception_with(edge)
			_exceptions.append(edge)
		a.world_motion_scale=1.0

func _crossed_unloaded_edge()->bool:
	var a:Node=view.actor
	if _checkpoint.is_empty() or view.spatial.contains(a.position):return false
	if not a._is_dry(a.position,a.motion.elevation):return false
	if a.motion.elevation < -18.0:return true
	# Zero gravity/flight can leave a real contour without falling. Require
	# clearance beyond the same physical exterior, not a camera pixel.
	var region:Dictionary=view.spatial.regions[_checkpoint.room]
	var outline:PackedVector2Array=region.deck.outline
	var distance:=INF
	for i in outline.size():
		distance=minf(distance,a.position.distance_to(Geometry2D.get_closest_point_to_segment(a.position,outline[i],outline[(i+1)%outline.size()])))
	return distance>maxf(30.0,a.foot_radius()+8.0)

func _finish(escaped:bool)->void:
	var a:Node=view.actor
	var freed:bool=view.pause_world.freed
	for edge in _exceptions:
		if is_instance_valid(edge):a.remove_collision_exception_with(edge)
	_exceptions.clear()
	if freed and not _checkpoint.is_empty():
		# The safe pre-breakout contact is the return anchor. No special
		# visitor is ever left over an unloaded floor when suspension ends.
		a.position=_checkpoint.point
		a.motion.reset_on_surface(a.position,_checkpoint.height)
		a.location_id=_checkpoint.room
		a.velocity=Vector2.ZERO
		a._impulse_velocity=Vector2.ZERO
		a.direction=Vector2.ZERO
		a.world_motion_scale=_pace
		a._sync_projection()
		view.reset_player_travel_trace()
	_keys.clear()
	active=false
	remaining=0.0
	_label.hide()
	view.pause_world.finish()
	if escaped and freed and view.black_void.enter():
		if not history.is_empty() and history.back().id==serial:history.back()["escaped"]=true
	elif freed:
		view._update_camera()
		view.cam.reset_smoothing()
		view.cam.force_update_scroll()
	_checkpoint={}

func present()->void:
	if active:_label.position=view.get_viewport().get_canvas_transform()*_origin

func snapshot()->Dictionary:
	return {"serial":serial,"active_seconds":active_seconds,"instability":instability,"reserved_work":reserved_work,"history":history.duplicate(true)}

static func _number(v:Variant,minimum:float,maximum:float)->bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v)>=minimum and float(v)<=maximum
static func _integer(v:Variant,minimum:int,maximum:int)->bool:
	return _number(v,minimum,maximum) and floorf(float(v))==float(v)

static func valid(value:Variant)->bool:
	if not value is Dictionary:return false
	if value.is_empty():return true # earlier F6 profile
	if value.size() not in [4,5] or (value.size()==5 and not value.has("reserved_work")) or not _number(value.get("reserved_work",0.),0.,Batch.LIMIT) or not _integer(value.get("serial"),0,MAX_SERIAL) \
		or not _number(value.get("active_seconds"),0,1.0e12) or not _number(value.get("instability"),0,100) \
		or not value.get("history") is Array:return false
	var rows:Array=value.history
	var count:=int(value.serial)
	if rows.size()!=mini(count,HISTORY_LIMIT):return false
	var id:=count-rows.size()
	var previous_time:=0.0
	for row in rows:
		id+=1
		if not row is Dictionary or not row.keys().all(func(k):return k in ["id","time","cost","scripts","source","escaped"]) or (row.has("escaped") and row.escaped!=true) or not _integer(row.get("id"),id,id) \
			or not _number(row.get("time"),previous_time,float(value.active_seconds)) \
			or not _integer(row.get("cost"),Batch.LIMIT+1,1000000):return false
		if row.has("source"):
			if row.source!="SUPERNOVA" or not _integer(row.get("scripts"),0,0):return false
		elif not _integer(row.get("scripts"),1,16):return false
		previous_time=float(row.time)
	return count>0 or float(value.instability)==0.0

func restore(value:Dictionary)->bool:
	if busy() or not valid(value):return false
	serial=int(value.get("serial",0))
	active_seconds=float(value.get("active_seconds",0.0))
	instability=float(value.get("instability",0.0))
	reserved_work=float(value.get("reserved_work",0.0))
	history.assign(value.get("history",[]).duplicate(true))
	return true
