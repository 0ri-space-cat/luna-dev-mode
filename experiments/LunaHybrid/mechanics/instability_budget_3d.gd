extends Node
## Single technical reservation pool. All future script batches must use the
## same `reserve_batch` preflight before committing any world mutation.
const LIMIT:=512.0
const NOVA_WORK:=288.0
const WARNING_WORK:=320.0
const WORK_DECAY:=80.0
const DURATION:=10.0
const HISTORY_LIMIT:=64
var reserved_work:=0.0
var remaining:=0.0
var active_seconds:=0.0
var serial:=0
var history:Array[Dictionary]=[]
var pending:=false
var active:=false
var label:Label
var gameplay:Node
func setup(g:Node):
	gameplay=g
	process_mode=Node.PROCESS_MODE_ALWAYS
	var overlay:=CanvasLayer.new();overlay.layer=73;add_child(overlay)
	label=Label.new();label.position=Vector2(28,152)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",preload("res://assets/meadows_slice/ui/font/Pixel.ttf"))
	label.add_theme_font_size_override("font_size",18)
	label.add_theme_color_override("font_color",Color("#d8bff7"))
	label.add_theme_color_override("font_outline_color",Color("#201832"))
	label.add_theme_constant_override("outline_size",4)
	overlay.add_child(label);label.hide()
func busy()->bool:return pending or active
func warning()->bool:return reserved_work>=WARNING_WORK
func reserve_supernova()->bool:
	if busy():return false
	var cost:=reserved_work+NOVA_WORK
	if cost>LIMIT:
		_incident(ceili(cost),0,"SUPERNOVA")
		return false
	reserved_work=cost
	return true
# Script batch work is validated and committed by its future consumer; only
# Nova reserves pressure. An otherwise accepted batch needn't consume it.
func reserve_batch(work:int,owners:int)->bool:
	if busy() or work<0 or owners<1 or owners>16:return false
	var cost:=reserved_work+float(work)
	if cost>LIMIT:
		_incident(ceili(cost),owners,"SCRIPTS")
		return false
	return true
func _incident(cost:int,owners:int,source:String):
	serial+=1
	history.append({"id":serial,"time":active_seconds,"cost":cost,"scripts":owners,"source":source})
	if history.size()>HISTORY_LIMIT:history.pop_front()
	reserved_work=0.
	pending=true
	call_deferred("_suspend")
func tick(dt:float):
	if busy() or get_tree().paused:return
	active_seconds+=dt
	reserved_work=maxf(0.,reserved_work-dt*WORK_DECAY)
func _suspend():
	if not pending or not is_instance_valid(gameplay):return
	if get_tree().paused:return
	pending=false;active=true;remaining=DURATION
	gameplay.cancel_pointer();gameplay.release_pull();gameplay.click_goal=Vector3.INF;gameplay.click_run=false
	gameplay.magic_held=false
	label.text="Simulation capacity exceeded\nUncommitted spell discarded\nWorld checkpoint retained\nSimulation suspended" if history.back().source=="SUPERNOVA" else "Script queue capacity exceeded\nUncommitted batch discarded\nWorld checkpoint retained\nSimulation suspended"
	label.show();get_tree().paused=true
func _process(dt:float):
	if pending and not get_tree().paused:_suspend()
	if not active:return
	remaining=maxf(0.,remaining-dt)
	if remaining<=.00001:
		active=false;label.hide();get_tree().paused=false
func _input(_event:InputEvent):
	if active:get_viewport().set_input_as_handled()
func snapshot()->Dictionary:
	return {"serial":serial,"active_seconds":active_seconds,"reserved_work":reserved_work,"history":history.duplicate(true)}
func restore(data:Dictionary)->bool:
	if busy():return false
	if data.is_empty():data={"serial":0,"active_seconds":0.,"reserved_work":0.,"history":[]}
	if not data.has_all(["serial","active_seconds","reserved_work","history"]):return false
	if not data.serial is int or data.serial<0 or not data.active_seconds is float or not is_finite(data.active_seconds) or data.active_seconds<0. or not data.reserved_work is float or not is_finite(data.reserved_work) or data.reserved_work<0. or data.reserved_work>LIMIT or not data.history is Array or data.history.size()!=mini(data.serial,HISTORY_LIMIT):return false
	var previous:=0.
	var expected:int=data.serial-data.history.size()
	for row in data.history:
		expected+=1
		if not row is Dictionary or not row.has_all(["id","time","cost","scripts","source"]):return false
		if row.id!=expected or not row.time is float or not is_finite(row.time) or row.time<previous or row.time>data.active_seconds or not row.cost is int or row.cost<=LIMIT or row.source not in ["SUPERNOVA","SCRIPTS"] or not row.scripts is int or (row.scripts!=0 if row.source=="SUPERNOVA" else row.scripts<1 or row.scripts>16):return false
		previous=row.time
	serial=data.serial;active_seconds=data.active_seconds;reserved_work=data.reserved_work;history.assign(data.history.duplicate(true));return true
func _exit_tree():
	if active and is_instance_valid(get_tree()):get_tree().paused=false
