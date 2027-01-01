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
var pick_species:=""
var pick_slot:=""
var item_events:Array=[]
var item_landings:Dictionary={}
func has_programs()->bool:
	for p in programs.values():
		if p.enabled:return true
	return false
func setup(owner:Node):
	game=owner;process_mode=Node.PROCESS_MODE_ALWAYS
	panel=PanelUI.new();panel.name="YukiNotebook";game.hud.add_child(panel);game.hud.notebook_panel=panel
	panel.dismissed.connect(close);panel.install_requested.connect(install);panel.stop_requested.connect(stop);panel.resume_requested.connect(resume);panel.new_requested.connect(new_draft);panel.program_selected.connect(select_program);panel.program_toggled.connect(toggle_program);panel.program_deleted.connect(delete_program);panel.world_pick_requested.connect(begin_pick)
	game.world.luna_jumped.connect(on_jump)
func _custody()->bool:
	return game.active_tool=="laptop" and game.tool_is_carried("laptop") and game.eyes_open() and not game.portals.player_transit.active() and not game.camera_runtime.released_luna and not game.phantom_wand.active() and not game.door_runtime.busy()
func eligible(body:Node)->bool:
	return is_instance_valid(body) and not body.is_queued_for_deletion() and not body.stored and not body.held and not body.hand_carried and not body.mounted and not body.portal_pending() and not body.in_stasis()
func _item(id:String)->RigidBody3D:
	if not is_instance_valid(game.pockets):return null
	var r:Dictionary=game.pockets.records.get(id,{})
	if r.is_empty() or not is_instance_valid(r.body) or r.body.is_queued_for_deletion() or r.body.get_meta("pocket_id","")!=id:return null
	return r.body
func rows()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for id in game.foxes:
		var b:Node3D=game.foxes[id]
		if not eligible(b) or not b.is_visible_in_tree() or (b.global_position.x>20.)!=(game.world.player.global_position.x>20.) or game.world.camera.is_position_behind(b.global_position):continue
		if not game.world.get_viewport().get_visible_rect().has_point(game.world.camera.unproject_position(b.global_position+Vector3.UP*.3)):continue
		result.append({"id":id,"name":b.species_label,"size":b.get_parameter("size"),"speed":b.get_parameter("speed"),"gravity":b.get_parameter("gravity_scale"),"health":b.get_parameter("health"),"species":b.species})
	for id in game.pockets.records:
		var b:=_item(id);var r:Dictionary=game.pockets.records[id]
		if b==null:continue
		var on_screen:bool=r.slot>=0 or ((b.global_position.x>20.)==(game.world.player.global_position.x>20.) and game.world.get_viewport().get_visible_rect().has_point(game.world.camera.unproject_position(b.global_position)))
		if on_screen:result.append({"id":id,"carrier":true,"name":"Пончик" if id=="DONUT" else ("Зелье" if r.kind=="drink" else "Предмет"),"species":"item","icon":game.hud.hud.pocket_art(id)})
	return result
func open()->bool:
	if not _custody() or game.modal() or game.get_tree().paused:return false
	game.cancel_pointer();game.click_goal=Vector3.INF;game.click_run=false
	game.show_tool(game.world.player.global_position+game.world.girl.global_basis.z)
	old_hud=game.hud.hud.visible;stage_id=game.world.stage.get_instance_id()
	panel.present(rows(),program,executions,last_result,game.world_clock.minute_of_day());panel.refresh_programs(programs,selected_id)
	# Keep the world HUD visible through the physical F6 notebook boot.
	if panel.opening_t<0.:game.hud.hud.hide()
	owns_pause=true;game.get_tree().paused=true
	return true
func close():
	if not pick_species.is_empty():pick_species="";pick_slot="";panel.finish_world_pick()
	panel.close_session()
	if owns_pause:owns_pause=false;game.hud.hud.visible=old_hud;game.get_tree().paused=false
func _process(_dt:float):
	if owns_pause and (not _custody() or stage_id!=game.world.stage.get_instance_id()):close()
	elif owns_pause and panel.opening_t<0.:game.hud.hud.hide()
func _input(e:InputEvent):
	if not owns_pause:return
	if not pick_species.is_empty():
		if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:finish_pick();get_viewport().set_input_as_handled();return
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			if pick_species=="ITEM":
				var id:String=game.pockets.pointed(e.position)
				if not id.is_empty() and _item(id)!=null:finish_pick(id)
				get_viewport().set_input_as_handled();return
			var b:Node=game.target_fox(e.position)
			if eligible(b) and str(b.species).to_upper()==pick_species and rows().any(func(row):return row.id==b.entity_id):finish_pick(b.entity_id)
		get_viewport().set_input_as_handled();return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
		close();get_viewport().set_input_as_handled()
	if e is InputEventMouse and panel.visible and panel.route_pointer(e):get_viewport().set_input_as_handled()
func install(source:String):
	if not owns_pause or not _custody():return
	var available:Dictionary={}
	for row in rows():available[row.id]=_item(row.id) if row.get("carrier",false) else game.foxes[row.id]
	for alias in program.get("subjects",{}):
		var old:=_body(program,alias)
		if old!=null:available[program.subjects[alias].id]=old
	var parsed:=Language.parse(source,available)
	if not parsed.ok:panel.result(parsed.reason);return
	if selected_id==0 and programs.size()>=16:panel.result("Достигнут предел программ");return
	var subjects:Dictionary={}
	for alias in parsed.bindings:
		var b:Node=available[parsed.bindings[alias]]
		var prior:Dictionary=program.get("subjects",{}).get(alias,{})
		var id:String=parsed.bindings[alias]
		if prior.get("id","")==id and prior.get("uid",0)!=b.get_instance_id():panel.result("Прежний участник больше недоступен");return
		subjects[alias]={"id":id,"uid":b.get_instance_id(),"carrier":Language.carrier_value(b)}
	for rule in parsed.rules:
		for action in rule.actions:
			var targets:=Language.selector(action.target,parsed.bindings)
			var bodies:Array=[]
			for alias in targets.aliases:bodies.append(available[subjects[alias].id])
			for scope in targets.scopes:
				var species:String=scope.get_slice("(",1).trim_suffix(")").to_lower()
				for body in game.foxes.values():
					if eligible(body) and body.species==species and body not in bodies:bodies.append(body)
			for body:Node in bodies:
				if action.op!="HEAL":
					var current:Variant=body.get_parameter(action.field)
					if current==null:panel.result("Недоступное свойство");return
					# An arithmetic operand is a delta/factor, not a physical size or mass.
					# Validate the actual result through apply_changes at execution.
					if action.op=="=":
						var n:Dictionary=body.parameters.normalize(body.species,action.field,action.value)
						if not n.get("ok",false) or (n.value!=action.value and (typeof(action.value)==TYPE_BOOL or not is_equal_approx(float(n.value),float(action.value)))):panel.result("Значение вне диапазона");return
					elif typeof(current) not in [TYPE_INT,TYPE_FLOAT]:panel.result("Недопустимая операция");return
				if not action.condition.is_empty() and body.get_parameter(action.condition.field)==null:panel.result("Недоступное условие");return
	if selected_id==0:selected_id=next_id;next_id+=1
	if parsed.carrier!="NOTEBOOK":parsed["carrier_icon"]=game.hud.hud.pocket_art(parsed.bindings[parsed.carrier])
	parsed["subjects"]=subjects;parsed["stage"]=stage_id;parsed["enabled"]=programs.get(selected_id,{}).get("enabled",true);parsed["executions"]=0;parsed["last"]="Ожидает события";parsed["timers"]={}
	# Preserve legacy single-binding observer API; authoritative records are programs.
	if subjects.size()==1:parsed["id"]=subjects.values()[0].id
	programs[selected_id]=parsed;panel.commit_reference();_select(selected_id);panel.refresh_programs(programs,selected_id)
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
	var b:Node=_item(ref.get("id","")) if ref.get("carrier",false) else game.foxes.get(ref.get("id",""))
	return b if ((ref.get("carrier",false) and b!=null) or (not ref.get("carrier",false) and eligible(b))) and b.get_instance_id()==ref.get("uid",0) else null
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
func _targets(p:Dictionary,raw:String,origin_lake:bool)->Array:
	var selection:=Language.selector(raw,p.bindings);var bodies:Array=[]
	for alias in selection.get("aliases",[]):
		var b:=_body(p,alias)
		if b!=null and (b.global_position.x>20.)==origin_lake and b not in bodies:bodies.append(b)
	for scope in selection.get("scopes",[]):
		var species:String=scope.get_slice("(",1).trim_suffix(")").to_lower()
		for b:Node in game.foxes.values():
			if not eligible(b) or b.species!=species or b in bodies:continue
			if scope.begins_with("SCREEN") and (b.global_position.x>20.)!=origin_lake:continue
			bodies.append(b)
	return bodies
func _run(p:Dictionary,rule:Dictionary,source:Variant):
	var applied:=false
	# F6 event origin determines SCREEN and named targets; only WORLD
	# may cross a screen boundary. Timer originates at the carried notebook.
	var origin_lake:bool=game.world.player.global_position.x>20.
	if typeof(source)==TYPE_STRING and source=="TIMER" and p.get("carrier","NOTEBOOK")!="NOTEBOOK":
		var host:=_body(p,p.carrier)
		if host!=null and game.pockets.records[p.bindings[p.carrier]].slot<0:origin_lake=host.global_position.x>20.
	if typeof(source)==TYPE_INT:
		var actor:=instance_from_id(source) as Node3D
		if not is_instance_valid(actor):return
		if not actor.has_meta("pocket_id") or game.pockets.records[actor.get_meta("pocket_id")].slot<0:origin_lake=actor.global_position.x>20.
	for b:Node in _targets(p,rule.actions[0].target,origin_lake):
		if not _compare(b,rule.actions[0].condition):continue
		for a in rule.actions:
			if typeof(source)==TYPE_INT and source==b.get_instance_id() and ((rule.event=="HEAL" and a.op=="HEAL") or (rule.event in ["SLEEP","WAKE"] and a.field=="asleep")):continue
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
func on_player_item_drop(id:String,b:RigidBody3D):
	if _item(id)==b and game.pockets.records[id].slot<0:
		item_landings[b.get_instance_id()]={"id":id,"body":b};item_events.append([b.get_instance_id(),"THROW"])
func on_player_item_pickup(id:String,b:RigidBody3D):
	if _item(id)==b and game.pockets.records[id].slot>=0:
		item_landings.erase(b.get_instance_id());item_events.append([b.get_instance_id(),"PICKUP"])
func _collect_item_events()->Array:
	var result:Array=item_events.duplicate();item_events.clear()
	for uid in item_landings.keys():
		var witness:Dictionary=item_landings[uid];var b:=_item(witness.id)
		if b==null or b!=witness.body or game.pockets.records[witness.id].slot>=0:item_landings.erase(uid);continue
		if b.freeze or b.get_contact_count()==0 or not b.get_colliding_bodies().any(func(n):return n is StaticBody3D and (n.collision_layer&1)!=0):continue
		var q:=PhysicsRayQueryParameters3D.create(b.global_position,b.global_position-Vector3.UP*(game.pockets.records[witness.id].collider.shape.size.length()*.5+.10),1)
		q.exclude=[b.get_rid()];var hit:=b.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or (hit.normal as Vector3).y<.65:continue
		item_landings.erase(uid);result.append([uid,"DROP"]);result.append([uid,"LAND"])
	return result
func advance(dt:float):
	# Called from the ordinary simulation tick only, never while the desktop owns pause.
	var events:Array=_collect_item_events()
	var ground:bool=game.world.player.is_on_floor()
	if pending_jump:events.append(["LUNA","JUMP"])
	if ground and not luna_ground and not pending_jump:events.append(["LUNA","LAND"])
	pending_jump=false;luna_ground=ground
	var next:Dictionary={}
	for b:Node in game.foxes.values():
		if not eligible(b)  :continue
		var uid:=b.get_instance_id();var sample:Dictionary={"hp":b.hp,"sleep":b.get_parameter("asleep"),"ground":b.grounded}
		if observations.has(uid):
			var old:Dictionary=observations[uid]
			if sample.hp<old.hp:events.append([uid,"HURT"])
			if sample.hp>old.hp:events.append([uid,"HEAL"])
			if sample.sleep!=old.sleep:events.append([uid,"SLEEP" if sample.sleep else "WAKE"])
			if sample.ground and not old.ground:events.append([uid,"LAND"])
		next[uid]=sample
	observations=next
	for id in programs.keys():
		var p:Dictionary=programs[id]
		if p.get("carrier","NOTEBOOK")!="NOTEBOOK" and _body(p,p.carrier)==null:
			programs.erase(id);if selected_id==id:selected_id=0;program={};executions=0
			continue
		if not p.enabled:continue
		for i in p.rules.size():
			var rule:Dictionary=p.rules[i]
			if rule.event!="TIMER":continue
			var elapsed:=float(p.timers.get(i,0.))+dt
			if elapsed>=rule.period:_run(p,rule,"TIMER");elapsed=fmod(elapsed,rule.period)
			p.timers[i]=elapsed
	# The original physical release dispatches THROW first, then DROP and
	# LAND on the real landing. Event order is independent of card order.
	for event in events:
		for id in programs.keys():
			var p:Dictionary=programs[id]
			if not p.enabled:continue
			for rule:Dictionary in p.rules:
				if rule.event!=event[1] or rule.event=="TIMER":continue
				var source:Variant="LUNA"
				if rule.source!="LUNA":
					var b:=_body(p,rule.source);if b==null:continue
					source=b.get_instance_id()
				if [source,rule.event]==event:_run(p,rule,source)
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

func begin_pick(species:String,slot:String):
	if not owns_pause or not _custody():return
	pick_species=species;pick_slot=slot;panel.begin_world_pick()
func finish_pick(id:String=""):
	pick_species="";pick_slot="";panel.finish_world_pick(id)
