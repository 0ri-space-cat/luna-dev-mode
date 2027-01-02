extends Node
## Single technical reservation pool. All future script batches must use the
## same `reserve_batch` preflight before committing any world mutation.
const LIMIT:=512.0
const POPULATION_LIMIT:=48 # working 3D solver load guard; count real active bodies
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
var report:Node3D
var incident_date:=""
var gameplay:Node
func setup(g:Node):
	gameplay=g
	process_mode=Node.PROCESS_MODE_ALWAYS
	report=preload("res://mechanics/eternia_os_report_3d.gd").new()
	add_child(report);report.setup(gameplay.world.camera)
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
func population_count()->int:
	var count:=0
	for b in gameplay.foxes.values():
		if is_instance_valid(b) and not b.is_queued_for_deletion() and not b.stored and not b.portal_pending():count+=1
	if is_instance_valid(gameplay.world.lake):
		for b in gameplay.world.lake.clones.values():
			if is_instance_valid(b) and not b.is_queued_for_deletion() and not b.portal_in_transit:count+=1
	return count
func permit_population_spawn()->bool:
	if busy():return false
	var cost:=population_count()+1
	if cost>POPULATION_LIMIT:_incident(cost,0,"POPULATION");return false
	return true
func show_editor_access(id:String):
	if not busy() and is_instance_valid(gameplay.hud.editor) and gameplay.hud.editor.visible and gameplay.hud.editor.id==id and gameplay.wands.hack_wand_developer():report.show_access(id,gameplay.direct_hack.self_lease_valid() or gameplay.hidden_hack.self_lease_valid())
func close_editor_access():
	if is_instance_valid(report):report.access_closed()
func _incident(cost:int,owners:int,source:String):
	serial+=1
	incident_date=report.local_date()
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
	report.show_overload(history.back(),POPULATION_LIMIT if history.back().source=="POPULATION" else int(LIMIT),incident_date)
	get_tree().paused=true
func _process(dt:float):
	if pending and not get_tree().paused:_suspend()
	if not active:return
	remaining=maxf(0.,remaining-dt)
	if remaining<=.00001:
		active=false;report.dismiss();get_tree().paused=false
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
		if row.id!=expected or not row.time is float or not is_finite(row.time) or row.time<previous or row.time>data.active_seconds or not row.cost is int or row.cost<=(POPULATION_LIMIT if row.source=="POPULATION" else LIMIT) or row.source not in ["SUPERNOVA","SCRIPTS","POPULATION"] or not row.scripts is int or (row.scripts!=0 if row.source in ["SUPERNOVA","POPULATION"] else row.scripts<1 or row.scripts>16):return false
		previous=row.time
	serial=data.serial;active_seconds=data.active_seconds;reserved_work=data.reserved_work;history.assign(data.history.duplicate(true));return true
func _exit_tree():
	if active and is_instance_valid(get_tree()):get_tree().paused=false
