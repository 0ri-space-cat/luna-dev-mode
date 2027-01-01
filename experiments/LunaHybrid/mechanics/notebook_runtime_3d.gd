extends Node
## Up to sixteen session-local V2 documents. Binding is a concrete live body,
## never an alias resolved again by species. No host files or console commands.
const PanelUI=preload("res://ui/meadows_slice/meadow_notebook_3d.gd")
var game:Node
var panel:Control
var owns_pause:=false
var old_hud:=true
var stage_id:=0
var program:Dictionary={}
var executions:=0
var last_result:=""
const Language=preload("res://mechanics/notebook_language_3d.gd")
var programs:Dictionary={}
var next_id:=1
var selected_id:=0
var observations:Dictionary={}
var luna_ground:=false
var pending_jump:=false
func has_programs()->bool:
	for p in programs.values():
		if p.enabled:return true
	return false
func setup(owner:Node):
	game=owner;process_mode=Node.PROCESS_MODE_ALWAYS
	panel=PanelUI.new();panel.name="YukiNotebook";game.hud.add_child(panel);game.hud.notebook_panel=panel
	panel.dismissed.connect(close);panel.install_requested.connect(install);panel.stop_requested.connect(stop);panel.resume_requested.connect(resume);panel.new_requested.connect(new_draft);panel.program_selected.connect(select_program);panel.program_toggled.connect(toggle_program);panel.program_deleted.connect(delete_program)
	game.world.luna_jumped.connect(on_jump)
func _custody()->bool:
	return game.active_tool=="laptop" and game.tool_is_carried("laptop") and game.eyes_open() and not game.portals.player_transit.active() and not game.camera_runtime.released_luna and not game.phantom_wand.active() and not game.door_runtime.busy()
func eligible(body:Node)->bool:
	return is_instance_valid(body) and not body.is_queued_for_deletion() and not body.stored and not body.held and not body.hand_carried and not body.mounted and not body.portal_pending() and not body.in_stasis() and bool(body.get_parameter("alive"))
func rows()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for id in game.foxes:
		var b:Node3D=game.foxes[id]
		if not eligible(b) or not b.is_visible_in_tree() or not game._near(b) or game.world.camera.is_position_behind(b.global_position):continue
		if not game.world.get_viewport().get_visible_rect().has_point(game.world.camera.unproject_position(b.global_position+Vector3.UP*.3)):continue
		result.append({"id":id,"name":b.species_label,"size":b.get_parameter("size"),"speed":b.get_parameter("speed"),"gravity":b.get_parameter("gravity_scale"),"health":b.get_parameter("health")})
	return result
func open()->bool:
	if not _custody() or game.modal() or game.get_tree().paused:return false
	game.cancel_pointer();game.click_goal=Vector3.INF;game.click_run=false
	game.show_tool(game.world.player.global_position+game.world.girl.global_basis.z)
	old_hud=game.hud.hud.visible;stage_id=game.world.stage.get_instance_id()
	panel.present(rows(),program,executions,last_result,game.world_clock.minute_of_day());panel.refresh_programs(programs,selected_id)
	# F6 keeps the live HUD behind the physical opening until desktop fade completes.
	if panel.opening_t<0.:game.hud.hud.hide()
	owns_pause=true;game.get_tree().paused=true
	return true
func close():
	panel.close_session()
	if owns_pause:owns_pause=false;game.hud.hud.visible=old_hud;game.get_tree().paused=false
func _process(_dt:float):
	if owns_pause and (not _custody() or stage_id!=game.world.stage.get_instance_id()):close()
	elif owns_pause and panel.opening_t<0.:game.hud.hud.hide()
func _input(e:InputEvent):
	if not owns_pause:return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
		close();get_viewport().set_input_as_handled()
	if e is InputEventMouse and panel.visible and panel.route_pointer(e):get_viewport().set_input_as_handled()
func install(source:String):
	if not owns_pause or not _custody():return
	var available:Dictionary={}
	for row in rows():available[row.id]=game.foxes[row.id]
	var parsed:=Language.parse(source,available)
	if not parsed.ok:panel.result(parsed.reason);return
	if selected_id==0 and programs.size()>=16:panel.result("Достигнут предел программ");return
	var subjects:Dictionary={}
	for alias in parsed.bindings:
		var b:Node=available[parsed.bindings[alias]];subjects[alias]={"id":b.entity_id,"uid":b.get_instance_id()}
	for rule in parsed.rules:
		for action in rule.actions:
			var body:Node=available[subjects[action.target].id]
			if action.op!="HEAL":
				if action.op=="=":
					var n:Dictionary=body.parameters.normalize(body.species,action.field,action.value)
					if not n.get("ok",false) or (n.value!=action.value and (typeof(action.value)==TYPE_BOOL or not is_equal_approx(float(n.value),float(action.value)))):panel.result("Значение вне диапазона");return
				elif typeof(body.get_parameter(action.field)) not in [TYPE_INT,TYPE_FLOAT]:panel.result("Недопустимая операция");return
			if not action.condition.is_empty() and body.get_parameter(action.condition.field)==null:panel.result("Недоступное условие");return
	if selected_id==0:selected_id=next_id;next_id+=1
	parsed["subjects"]=subjects;parsed["stage"]=stage_id;parsed["enabled"]=programs.get(selected_id,{}).get("enabled",true);parsed["executions"]=0;parsed["last"]="Ожидает события";parsed["timers"]={}
	# Preserve legacy single-binding observer API; authoritative records are programs.
	if subjects.size()==1:parsed["id"]=subjects.values()[0].id
	programs[selected_id]=parsed;_select(selected_id);panel.refresh_programs(programs,selected_id)
func _select(id:int):
	selected_id=id;program=programs.get(id,{})
	executions=int(program.get("executions",0));last_result=str(program.get("last",""))
	panel.installed(program,executions,last_result)
func new_draft():
	if not owns_pause:return
	_select(0);panel.refresh_programs(programs,0);panel.load_draft()
func select_program(id:int):
	if not owns_pause or not programs.has(id):return
	_select(id);panel.open_document(program.source);panel.refresh_programs(programs,id)
func stop():
	if not owns_pause or not programs.has(selected_id):return
	program.enabled=false;program.last="Программа остановлена";_select(selected_id);panel.refresh_programs(programs,selected_id)
func resume():
	if not owns_pause or not programs.has(selected_id):return
	program.enabled=true;program.last="Ожидает события";_select(selected_id);panel.refresh_programs(programs,selected_id)
func _body(p:Dictionary,alias:String)->Node:
	var ref:Dictionary=p.subjects.get(alias,{})
	var b:Node=game.foxes.get(ref.get("id",""))
	return b if eligible(b) and b.get_instance_id()==ref.get("uid",0) and b.is_visible_in_tree() else null
func _compare(b:Node,c:Dictionary)->bool:
	if c.is_empty():return true
	var v:Variant=b.get_parameter(c.field);if v==null:return false
	match c.op:
		"=":return v==c.value or (typeof(v) in [TYPE_INT,TYPE_FLOAT] and is_equal_approx(float(v),float(c.value)))
		"!=":return not _compare(b,{"field":c.field,"op":"=","value":c.value})
		"<":return v<c.value
		">":return v>c.value
		"<=":return v<=c.value
		">=":return v>=c.value
	return false
func _run(p:Dictionary,rule:Dictionary):
	var applied:=false
	for a in rule.actions:
		var b:=_body(p,a.target)
		if b==null or not _compare(b,a.condition):continue
		if a.op=="HEAL":applied=b.heal_body(int(a.value)) or applied;continue
		var v:Variant=a.value
		if a.op!="=":
			var current:=float(b.get_parameter(a.field));var operand:=float(a.value)
			match a.op:
				"+":v=current+operand
				"-":v=current-operand
				"*":v=current*operand
				"/":v=current/operand
			if not is_finite(v):continue
		applied=b.apply_changes({a.field:v}) or applied
	if applied:p.executions+=1;p.last="Выполнено"
func on_jump():pending_jump=true
func advance(dt:float):
	# Called from the ordinary simulation tick only, never while the desktop owns pause.
	var events:Array=[]
	var ground:bool=game.world.player.is_on_floor()
	if pending_jump:events.append(["LUNA","JUMP"])
	if ground and not luna_ground and not pending_jump:events.append(["LUNA","LAND"])
	pending_jump=false;luna_ground=ground
	var next:Dictionary={}
	for b:Node in game.foxes.values():
		if not eligible(b) or not b.is_visible_in_tree():continue
		var uid:=b.get_instance_id();var sample:Dictionary={"hp":b.hp,"sleep":b.get_parameter("asleep"),"ground":b.grounded}
		if observations.has(uid):
			var old:Dictionary=observations[uid]
			if sample.hp<old.hp:events.append([uid,"HURT"])
			if sample.hp>old.hp:events.append([uid,"HEAL"])
			if sample.sleep!=old.sleep:events.append([uid,"SLEEP" if sample.sleep else "WAKE"])
			if sample.ground and not old.ground:events.append([uid,"LAND"])
		next[uid]=sample
	observations=next
	if not game.tool_is_carried("laptop"):return
	for id in programs:
		var p:Dictionary=programs[id]
		if not p.enabled or p.stage!=game.world.stage.get_instance_id():continue
		for i in p.rules.size():
			var rule:Dictionary=p.rules[i]
			if rule.event=="TIMER":
				var elapsed:=float(p.timers.get(i,0.))+dt
				if elapsed>=rule.period:_run(p,rule);elapsed=fmod(elapsed,rule.period)
				p.timers[i]=elapsed;continue
			var source:Variant="LUNA"
			if rule.source!="LUNA":
				var b:=_body(p,rule.source);if b==null:continue
				source=b.get_instance_id()
			if [source,rule.event] in events:_run(p,rule)
	if programs.has(selected_id):program=programs[selected_id];executions=program.executions;last_result=program.last

func toggle_program(id:int):
	if not owns_pause or not programs.has(id):return
	var p:Dictionary=programs[id];p.enabled=not p.enabled;p.last="Ожидает события" if p.enabled else "Программа остановлена"
	if selected_id==id:_select(id)
	panel.refresh_programs(programs,selected_id)
func delete_program(id:int):
	if not owns_pause or not programs.has(id):return
	programs.erase(id)
	if selected_id==id:_select(0)
	panel.refresh_programs(programs,selected_id)
