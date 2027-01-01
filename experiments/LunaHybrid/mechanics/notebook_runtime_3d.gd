extends Node
## Up to sixteen session-local V2 documents. Binding is a concrete live body,
## never an alias resolved again by species. No host files or console commands.
const PanelUI=preload("res://ui/meadows_slice/meadow_notebook_3d.gd")
var game:Node
var panel:Control
var terminal:=preload("res://mechanics/eternia_terminal_3d.gd").new()
var owns_pause:=false
var old_hud:=true
var stage_id:=0
var program:Dictionary={}
var executions:=0
var last_result:=""
const Language=preload("res://mechanics/notebook_language_3d.gd")
const ScriptBatch=preload("res://scripts/meadows/meadow_script_batch.gd")
const MAX_WAITING:=16*5*24
var waiting:Dictionary={}
# One live dispatch ticket is shared by every real recipient of a rule.
# Its logical serial is portable; the recipient and source UIDs are not.
var dispatch_serial:=0
var profile_contacts:Dictionary={}
var profile_luna_contact:=false
var runs:=0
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
	terminal.setup(self);panel=PanelUI.new();panel.runtime_owner=self;panel.name="YukiNotebook";game.hud.add_child(panel);game.hud.notebook_panel=panel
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
func console_eligible(console:Control)->bool:
	if not is_instance_valid(console) or console.is_queued_for_deletion() or not console.is_visible_in_tree() or not owns_pause or not get_tree().paused or not _custody() or game.world.player_outside or game.health<=0. or not game.world.player.is_on_floor():return false
	if not panel.visible or panel.opening_t>=0. or panel.wm.active!="console" or not panel.wm.is_open("console") or panel.console!=console or not pick_species.is_empty() or stage_id!=game.world.stage.get_instance_id():return false
	# The original console requires quiet custody. Its own desktop pause
	# is not a transient world action; all other native leases remain real.
	if game.hand_carry.busy() or game.ride.busy() or game.script_recovery.busy() or game.time_forward.active() or game.luna_nap.active() or game.direct_hack.busy() or game.world.window_slide.transient_active() or game.world.magnetic_slide.active():return false
	if game.cast_button or game.cast_channel or game.pending_spell>=0 or game.magic_held or game.pull_held or not game.projectiles.is_empty() or not game.capsule_flight.is_empty() or not game.portals.other_routes.is_empty() or not game.portals.reservations.is_empty() or not game.portals.fired.is_empty():return false
	if not game.inventory.dragging_id.is_empty() or not game.inventory.candidate_id.is_empty() or game.hud.map_drag.busy() or game.pockets.busy() or not game.catalog.pending.is_empty() or game.alchemy.mix!=null or not game.world.lake.births.is_empty():return false
	return true
func close():
	terminal.end_session()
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
	var action_error:=validate_actions(parsed,available,subjects)
	if not action_error.is_empty():panel.result(action_error);return
	if selected_id==0:selected_id=next_id;next_id+=1
	var old_program:Dictionary=programs.get(selected_id,{})
	var same:bool=not old_program.is_empty() and old_program.get("rules",[])==parsed.rules and old_program.get("carrier","NOTEBOOK")==parsed.carrier and old_program.get("subjects",{})==subjects
	if not same:_cancel_waits(selected_id)
	if parsed.carrier!="NOTEBOOK":parsed["carrier_icon"]=game.hud.hud.pocket_art(parsed.bindings[parsed.carrier])
	parsed["subjects"]=subjects;parsed["stage"]=stage_id;parsed["enabled"]=programs.get(selected_id,{}).get("enabled",true);parsed["executions"]=int(old_program.get("executions",0)) if same else 0;parsed["last"]=str(old_program.get("last","Ожидает события")) if same else "Ожидает события";parsed["timers"]=old_program.get("timers",{}).duplicate(true) if same else {}
	# Preserve legacy single-binding observer API; authoritative records are programs.
	if subjects.size()==1:parsed["id"]=subjects.values()[0].id
	programs[selected_id]=parsed;panel.commit_reference();_select(selected_id);panel.refresh_programs(programs,selected_id)
func validate_actions(parsed:Dictionary,available:Dictionary,subjects:Dictionary)->String:
	for rule in parsed.rules:
		for action in rule.actions+rule.get("otherwise",[]):
			if action.op=="WAIT":continue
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
					if current==null:return "Недоступное свойство"
					# An arithmetic operand is a delta/factor, not a physical size or mass.
					# Validate the actual result through apply_changes at execution.
					if action.op=="=":
						var n:Dictionary=body.parameters.normalize(body.species,action.field,action.value)
						if not n.get("ok",false) or not _in_original_bounds(body,action.field,action.value):return "Значение вне диапазона"
					elif typeof(current) not in [TYPE_INT,TYPE_FLOAT]:return "Недопустимая операция"
				for condition in Language.guards(rule):
					if _guard_read(body,condition.field)==null or not _in_original_bounds(body,condition.field,condition.value,true):return "Недоступное условие"
	return ""
func _select(id:int):
	selected_id=id;program=programs.get(id,{})
	executions=int(program.get("executions",0));last_result=str(program.get("last",""))
	panel.installed(program,executions,last_result)
func new_draft():
	if not owns_pause:return
	panel.known=rows();_select(0);panel.refresh_programs(programs,0);panel.load_draft()
func select_program(id:int):
	if not owns_pause or not programs.has(id):return
	var known:Array[Dictionary]=rows()
	var p:Dictionary=programs[id]
	for alias in p.subjects:
		var body:=_body(p,alias);var key:String=p.subjects[alias].id
		if body==null or known.any(func(row):return row.id==key):continue
		if p.subjects[alias].get("carrier",false):
			var rr:Dictionary=game.pockets.records[key];known.append({"id":key,"carrier":true,"name":"Пончик" if key=="DONUT" else ("Зелье" if rr.kind=="drink" else "Предмет"),"species":"item","icon":game.hud.hud.pocket_art(key)})
		else:known.append({"id":key,"name":body.species_label,"size":body.get_parameter("size"),"speed":body.get_parameter("speed"),"gravity":body.get_parameter("gravity_scale"),"health":body.get_parameter("health"),"species":body.species})
	panel.known=known;_select(id);panel.open_document(program.source);panel.refresh_programs(programs,id)
func stop():
	if not owns_pause or not programs.has(selected_id):return
	program.enabled=false;_cancel_waits(selected_id);program.last="Программа остановлена";_select(selected_id);panel.refresh_programs(programs,selected_id)
func resume():
	if not owns_pause or not programs.has(selected_id):return
	program.enabled=true;program.last="Ожидает события";_select(selected_id);panel.refresh_programs(programs,selected_id)
func _body(p:Dictionary,alias:String)->Node:
	var ref:Dictionary=p.subjects.get(alias,{})
	var b:Node=_item(ref.get("id","")) if ref.get("carrier",false) else game.foxes.get(ref.get("id",""))
	return b if ((ref.get("carrier",false) and b!=null) or (not ref.get("carrier",false) and eligible(b))) and b.get_instance_id()==ref.get("uid",0) else null
func _in_original_bounds(b:Node,field:String,value:Variant,guard:=false)->bool:
	if guard and field=="airborne":return value is bool
	if guard and field=="health":return typeof(value) in [TYPE_INT,TYPE_FLOAT] and float(value)>=0. and float(value)<=100000. and float(value)==floorf(float(value))
	var spec:Dictionary=b.parameters.get_spec(b.species,field)
	if spec.is_empty():return false
	if spec.kind=="bool":return value is bool
	if spec.kind not in ["float","int"] or typeof(value) not in [TYPE_INT,TYPE_FLOAT]:return false
	return float(value)>=float(spec.min) and float(value)<=float(spec.max) and (spec.kind!="int" or float(value)==floorf(float(value)))
func _guard_read(b:Node,field:String)->Variant:
	return not b.grounded if field=="airborne" else b.get_parameter(field)
func _compare(b:Node,c:Dictionary)->bool:
	if c.is_empty():return true
	var v:Variant=_guard_read(b,c.field);if v==null or not _in_original_bounds(b,c.field,c.value,true):return false
	var expected:Variant=c.value
	if c.field not in ["health","airborne"]:
		var normalized:Dictionary=b.parameters.normalize(b.species,c.field,expected)
		if not normalized.ok:return false
		expected=normalized.value
	var equal:bool=v==expected or (typeof(v) in [TYPE_INT,TYPE_FLOAT] and is_equal_approx(float(v),float(expected)))
	match c.op:
		"=":return equal
		"!=":return not equal
		"<":return v<expected
		">":return v>expected
		"<=":return v<=expected
		">=":return v>=expected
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
func _origin(p:Dictionary,source:Variant)->Variant:
	var origin_lake:bool=game.world.player.global_position.x>20.
	if typeof(source)==TYPE_STRING and source=="TIMER" and p.get("carrier","NOTEBOOK")!="NOTEBOOK":
		var host:=_body(p,p.carrier)
		if host!=null and game.pockets.records[p.bindings[p.carrier]].slot<0:origin_lake=host.global_position.x>20.
	if typeof(source)==TYPE_INT:
		var actor:=instance_from_id(source) as Node3D
		if not is_instance_valid(actor):return null
		if not actor.has_meta("pocket_id") or game.pockets.records[actor.get_meta("pocket_id")].slot<0:origin_lake=actor.global_position.x>20.
	return origin_lake
func _wait_key(id:int,index:int,body:Node)->String:return "%d/%d/%d"%[id,index,body.get_instance_id()]
func _cancel_waits(id:int):
	for key in waiting.keys():
		if int(waiting[key].id)==id:waiting.erase(key)
func _queue(batch:RefCounted,id:int,index:int,source:Variant):
	var p:Dictionary=programs[id];var rule:Dictionary=p.rules[index];var origin:Variant=_origin(p,source)
	if origin==null:return
	dispatch_serial+=1
	var ticket:Dictionary={"counted":false,"serial":dispatch_serial}
	var cost:=1+Language.guards(rule).size()+maxi(Language.expanded(rule,true).size(),Language.expanded(rule,false).size())
	for body:Node in _targets(p,rule.actions[0].target,origin):
		if waiting.has(_wait_key(id,index,body)):continue
		batch.admit(str(id),{"id":id,"index":index,"source":source,"ticket":ticket},body,cost)
func _wait_live(state:Dictionary)->bool:
	var p:Dictionary=programs.get(state.id,{})
	var body:Node=state.body
	if p.is_empty() or not p.enabled or state.index>=p.rules.size() or not eligible(body) or game.foxes.get(body.entity_id)!=body:return false
	if p.get("carrier","NOTEBOOK")!="NOTEBOOK" and _body(p,p.carrier)==null:return false
	if typeof(state.source)==TYPE_INT:
		var ref:=instance_from_id(state.source)
		if not is_instance_valid(ref) or ref.is_queued_for_deletion():return false
		if not ref.has_meta("pocket_id") and (not eligible(ref) or game.foxes.get(ref.entity_id)!=ref):return false
	return true
func _collect_waits(batch:RefCounted,dt:float):
	for key in waiting.keys():
		var state:Dictionary=waiting[key]
		if not _wait_live(state):waiting.erase(key);continue
		state.remaining=maxf(0.,float(state.remaining)-dt)
		if dt<=0. or state.remaining>0.000001:continue
		var rule:Dictionary=programs[state.id].rules[state.index]
		batch.admit(str(state.id),{"id":state.id,"index":state.index,"source":state.source,"ticket":state.ticket,"resume":key},state.body,1+Language.expanded(rule,state.passed).size()-int(state.next))
func _commit_batch(batch:RefCounted):
	if batch.owners.is_empty():return
	if not game.script_recovery.reserve_batch(batch.cost,batch.owners.size()):
		# The shared approved simulation overload report is authoritative.
		# Never apply an overflowing batch's prefix or stop unrelated scripts.
		if game.script_recovery.pending:
			for owner in batch.owners:
				var id:=int(owner)
				if programs.has(id):programs[id].enabled=false;programs[id].last="Программа остановлена";_cancel_waits(id)
		return
	for job:Dictionary in batch.jobs:
		var data:Dictionary=job.entry;var p:Dictionary=programs.get(data.id,{})
		if p.is_empty() or not p.enabled or not eligible(job.body):continue
		var rule:Dictionary=p.rules[data.index]
		if data.has("resume"):
			var key:String=data.resume;var state:Dictionary=waiting.get(key,{})
			if state.is_empty():continue
			waiting.erase(key)
			if _wait_live(state):_execute(p,rule,data.id,data.index,job.body,data.source,data.ticket,state.passed,state.next,state.counted)
		else:
			var passed:=true;var supported:=true
			for cond in Language.guards(rule):
				if _guard_read(job.body,cond.field)==null:supported=false;break
				if not _compare(job.body,cond):passed=false
			if supported:_execute(p,rule,data.id,data.index,job.body,data.source,data.ticket,passed,0,false)
func _execute(p:Dictionary,rule:Dictionary,id:int,index:int,b:Node,source:Variant,ticket:Dictionary,passed:bool,start:int,counted:bool):
	var branch:=Language.expanded(rule,passed);var applied:=false
	var key:=_wait_key(id,index,b)
	if branch.any(func(a):return a.op=="WAIT") and (waiting.has(key) or waiting.size()>=MAX_WAITING):return
	for i in range(start,branch.size()):
		if not eligible(b) or game.foxes.get(b.entity_id)!=b:break
		var a:Dictionary=branch[i]
		if a.op=="WAIT":
			if applied and not counted:runs+=1;_note_success(p,ticket)
			waiting[key]={"id":id,"index":index,"body":b,"source":source,"ticket":ticket,"passed":passed,"next":i+1,"remaining":float(a.value),"counted":counted or applied};return
		if a.field!="alive" and not b.get_parameter("alive"):continue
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
	if applied and not counted:runs+=1;_note_success(p,ticket)
func _note_success(p:Dictionary,ticket:Dictionary):
	if not ticket.counted:p.executions+=1;ticket.counted=true
	p.last="Выполнено"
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
func has_profile_state()->bool:
	return not programs.is_empty() or not waiting.is_empty() or next_id>1 or runs>0 or not panel.used_references.is_empty()
func profile_quiet()->bool:
	if owns_pause or not pick_species.is_empty():return false
	if not has_profile_state():return true
	if pending_jump or not item_events.is_empty() or not item_landings.is_empty():return false
	# The 3D event poll is one physics step behind changes. Do not lose a
	# genuine pending event by taking a disk checkpoint in that gap.
	if has_programs():
		if game.world.player.is_on_floor()!=luna_ground and not profile_luna_contact:return false
		for b:Node in game.foxes.values():
			if not eligible(b):continue
			var uid:=b.get_instance_id()
			if not observations.has(uid):continue
			var old:Dictionary=observations[uid]
			if old.hp!=b.hp or old.sleep!=b.get_parameter("asleep") or (not profile_contacts.has(uid) and old.ground!=b.grounded):return false
	return true
func _native_ground(b:Node)->bool:
	# Only the post-load observer bridge uses this exact native body contact
	# test. Normal play keeps the original event polling and solver order.
	var query:=PhysicsRayQueryParameters3D.create(b.global_position+Vector3.UP*.09,b.global_position-Vector3.UP*.13,1)
	query.exclude=[b.get_rid()]
	return not b.get_world_3d().direct_space_state.intersect_ray(query).is_empty() and absf(b.sim_velocity().y)<.8
func profile_seed_observers():
	observations.clear();profile_contacts.clear()
	for b:Node in game.foxes.values():
		if not eligible(b):continue
		var uid:=b.get_instance_id()
		observations[uid]={"hp":b.hp,"sleep":b.get_parameter("asleep"),"ground":_native_ground(b)}
		profile_contacts[uid]=true
	# The portable core admits grounded Luna only. A stale fresh-scene
	# contact flag is not an extra LAND event; an actual Space jump still is.
	luna_ground=true;profile_luna_contact=true;pending_jump=false;item_events.clear();item_landings.clear()
func advance(dt:float):
	if game.script_recovery.busy():return
	# Called from the ordinary simulation tick only, never while the desktop owns pause.
	var events:Array=_collect_item_events()
	var ground:bool=game.world.player.is_on_floor()
	if profile_luna_contact:
		if ground or pending_jump:profile_luna_contact=false
		else:ground=true
	if pending_jump:events.append(["LUNA","JUMP"])
	if ground and not luna_ground and not pending_jump:events.append(["LUNA","LAND"])
	pending_jump=false;luna_ground=ground
	var next:Dictionary={}
	for b:Node in game.foxes.values():
		if not eligible(b)  :continue
		var uid:=b.get_instance_id();var sample:Dictionary={"hp":b.hp,"sleep":b.get_parameter("asleep"),"ground":b.grounded}
		if profile_contacts.has(uid):
			sample.ground=_native_ground(b)
			if b._world_restore_pending.is_empty() and sample.ground==b.grounded:profile_contacts.erase(uid)
		if observations.has(uid):
			var old:Dictionary=observations[uid]
			if sample.hp<old.hp:events.append([uid,"HURT"])
			if sample.hp>old.hp:events.append([uid,"HEAL"])
			if sample.sleep!=old.sleep:events.append([uid,"SLEEP" if sample.sleep else "WAKE"])
			if sample.ground and not old.ground:events.append([uid,"LAND"])
		next[uid]=sample
	observations=next
	for uid in profile_contacts.keys():
		if not next.has(uid):profile_contacts.erase(uid)
	var batch:=ScriptBatch.new();_collect_waits(batch,dt)
	for id in programs.keys():
		var p:Dictionary=programs[id]
		if p.get("carrier","NOTEBOOK")!="NOTEBOOK" and _body(p,p.carrier)==null:
			_cancel_waits(id);programs.erase(id);if selected_id==id:selected_id=0;program={};executions=0
			continue
		if not p.enabled:continue
		for i in p.rules.size():
			var rule:Dictionary=p.rules[i]
			if rule.event!="TIMER":continue
			var elapsed:=float(p.timers.get(i,0.))+dt
			if elapsed>=rule.period:_queue(batch,id,i,"TIMER");elapsed=fmod(elapsed,rule.period)
			p.timers[i]=elapsed
	_commit_batch(batch)
	# The original physical release dispatches THROW first, then DROP and
	# LAND on the real landing. Event order is independent of card order.
	for event in events:
		if game.script_recovery.busy():break
		batch=ScriptBatch.new()
		for id in programs.keys():
			var p:Dictionary=programs[id]
			if not p.enabled:continue
			for i in p.rules.size():
				var rule:Dictionary=p.rules[i]
				if rule.event!=event[1] or rule.event=="TIMER":continue
				var source:Variant="LUNA"
				if rule.source!="LUNA":
					var b:=_body(p,rule.source);if b==null:continue
					source=b.get_instance_id()
				if [source,rule.event]==event:_queue(batch,id,i,source)
		_commit_batch(batch)
	if programs.has(selected_id):program=programs[selected_id];executions=program.executions;last_result=program.last
func toggle_program(id:int):
	if not owns_pause or not programs.has(id):return
	var p:Dictionary=programs[id];p.enabled=not p.enabled;if not p.enabled:_cancel_waits(id)
	p.last="Ожидает события" if p.enabled else "Программа остановлена"
	if selected_id==id:_select(id)
	panel.refresh_programs(programs,selected_id)
func delete_program(id:int):
	if not owns_pause or not programs.has(id):return
	_cancel_waits(id);programs.erase(id)
	if selected_id==id:_select(0)
	panel.refresh_programs(programs,selected_id)

func begin_pick(species:String,slot:String):
	if not owns_pause or not _custody():return
	pick_species=species;pick_slot=slot;panel.begin_world_pick()
func finish_pick(id:String=""):
	pick_species="";pick_slot="";panel.finish_world_pick(id)
