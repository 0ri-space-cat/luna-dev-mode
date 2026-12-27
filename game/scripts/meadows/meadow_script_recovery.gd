extends Node
## The batch was rejected before its first mutation: the previous committed
## world is the checkpoint. This is not a Godot error or save-file rollback.
const Batch=preload("res://scripts/meadows/meadow_script_batch.gd")
const DURATION:=10.0
const HISTORY_LIMIT:=64
const MAX_SERIAL:=2147483647
const DECAY:=1.5/300.0
const PIXEL=preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
var view:Node
var serial:=0
var active_seconds:=0.0
var instability:=0.0
var history:Array[Dictionary]=[]
var _pending:=false
var active:=false
var remaining:=0.0
var _origin:=Vector2.ZERO
var _label:Label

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

func request(batch:RefCounted)->bool:
	if busy() or not batch.overflow or batch.cost<=Batch.LIMIT:return false
	if serial<MAX_SERIAL:
		serial+=1
		history.append({"id":serial,"time":active_seconds,"cost":batch.cost,"scripts":batch.owners.size()})
		if history.size()>HISTORY_LIMIT:history.pop_front()
	instability=minf(100.0,instability+20.0)
	_pending=true
	return true

func _can_suspend()->bool:
	return not get_tree().paused and not view.player_life.active() and not view.actor.stowed \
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
		remaining=maxf(0.0,remaining-dt)
		if remaining<=0.00001:
			active=false
			_label.hide()
			view.pause_world.finish()
		return true
	if _pending and _can_suspend():
		if not view.pause_world.begin(view.Pause.RECOVERY,view.layer,view.actor):return false
		_pending=false
		active=true
		remaining=DURATION
		view.click_walk.cancel()
		view.utility_artifacts.cancel_pull()
		view.utility_artifacts.time_forward.stop()
		view.fire.cancel_windup()
		view._cancel_pointer_gesture()
		view._clear_target_preview()
		view.apply_player_input(Vector2.ZERO)
		_origin=view.get_viewport().get_canvas_transform().affine_inverse()*Vector2(28,152)
		_label.text="Script queue capacity exceeded\nUncommitted batch discarded\nSource scripts suspended\nWorld checkpoint retained\nSimulation suspended"
		_label.show()
		present()
		return true
	if not _pending and view.pause_world.mode.is_empty() and not get_tree().paused and not view.actor.stowed \
		and (view.world_clock.scale()>0.0 or view.world_clock.luna_scale()>0.0):
		active_seconds+=dt
		instability=maxf(0.0,instability-dt*DECAY)
	return false

func present()->void:
	if active:_label.position=view.get_viewport().get_canvas_transform()*_origin

func snapshot()->Dictionary:
	return {"serial":serial,"active_seconds":active_seconds,"instability":instability,"history":history.duplicate(true)}

static func _number(v:Variant,minimum:float,maximum:float)->bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v)>=minimum and float(v)<=maximum
static func _integer(v:Variant,minimum:int,maximum:int)->bool:
	return _number(v,minimum,maximum) and floorf(float(v))==float(v)

static func valid(value:Variant)->bool:
	if not value is Dictionary:return false
	if value.is_empty():return true # earlier F6 profile
	if value.size()!=4 or not _integer(value.get("serial"),0,MAX_SERIAL) \
		or not _number(value.get("active_seconds"),0,1.0e12) or not _number(value.get("instability"),0,100) \
		or not value.get("history") is Array:return false
	var rows:Array=value.history
	var count:=int(value.serial)
	if rows.size()!=mini(count,HISTORY_LIMIT):return false
	var id:=count-rows.size()
	var previous_time:=0.0
	for row in rows:
		id+=1
		if not row is Dictionary or row.size()!=4 or not _integer(row.get("id"),id,id) \
			or not _number(row.get("time"),previous_time,float(value.active_seconds)) \
			or not _integer(row.get("cost"),Batch.LIMIT+1,1000000) or not _integer(row.get("scripts"),1,16):return false
		previous_time=float(row.time)
	return count>0 or float(value.instability)==0.0

func restore(value:Dictionary)->bool:
	if busy() or not valid(value):return false
	serial=int(value.get("serial",0))
	active_seconds=float(value.get("active_seconds",0.0))
	instability=float(value.get("instability",0.0))
	history.assign(value.get("history",[]).duplicate(true))
	return true
