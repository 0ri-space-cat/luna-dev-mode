extends Node
## One session-local, validated V2 reaction. Binding is a concrete live body,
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
var rule_pattern:=RegEx.create_from_string('^NAME "[^"\\n]{1,60}"\\nBIND FOX = "([A-Z0-9_]+)"\\nON NOTEBOOK\\n\\nWHEN LUNA\\.JUMP\\n\\s+FOX\\.(SIZE|SPEED|GRAVITY_SCALE) = ([+-]?[0-9]+(?:\\.[0-9]+)?)\\nEND$')
func setup(owner:Node):
	game=owner;process_mode=Node.PROCESS_MODE_ALWAYS
	panel=PanelUI.new();panel.name="YukiNotebook";game.hud.add_child(panel);game.hud.notebook_panel=panel
	panel.dismissed.connect(close);panel.install_requested.connect(install);panel.stop_requested.connect(stop)
	game.world.luna_jumped.connect(on_jump)
func _custody()->bool:
	return game.active_tool=="laptop" and game.tool_is_carried("laptop") and game.eyes_open() and not game.portals.player_transit.active() and not game.camera_runtime.released_luna and not game.phantom_wand.active() and not game.door_runtime.busy()
func eligible(body:Node)->bool:
	return is_instance_valid(body) and not body.is_queued_for_deletion() and not body.stored and not body.held and not body.portal_pending() and not body.in_stasis() and bool(body.get_parameter("alive"))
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
	panel.present(rows(),program,executions,last_result,game.world_clock.minute_of_day());game.hud.hud.hide();owns_pause=true;game.get_tree().paused=true
	return true
func close():
	panel.hide()
	if owns_pause:owns_pause=false;game.hud.hud.visible=old_hud;game.get_tree().paused=false
func _process(_dt:float):
	if owns_pause and (not _custody() or stage_id!=game.world.stage.get_instance_id()):close()
func _input(e:InputEvent):
	if not owns_pause:return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
		close();get_viewport().set_input_as_handled()
	if e is InputEventMouse and panel.visible and panel.route_pointer(e):get_viewport().set_input_as_handled()
func install(source:String):
	if not owns_pause or not _custody():return
	if source.length()>1024:panel.result("Слишком длинная программа.");return
	var m:=rule_pattern.search(source.strip_edges())
	if m==null:panel.result("Проверьте синтаксис программы.");return
	var id:=m.get_string(1);var body:Node=game.foxes.get(id)
	var available:=false
	for row in rows():
		if row.id==id:available=true;break
	if not available:panel.result("Цель больше недоступна.");return
	var field:=m.get_string(2).to_lower();var value:=float(m.get_string(3))
	if not is_finite(value):panel.result("Недопустимое число.");return
	var n:Dictionary=body.parameters.normalize(body.species,field,value)
	if not n.get("ok",false) or not is_equal_approx(float(n.value),value):panel.result("Значение вне допустимого диапазона.");return
	program={"id":id,"uid":body.get_instance_id(),"stage":stage_id,"field":field,"value":value,"source":source.strip_edges()}
	executions=0;last_result="Ожидает прыжка Луны";panel.installed(program,executions,last_result)
func stop():
	if not owns_pause:return
	program.clear();last_result="Программа остановлена";panel.installed(program,executions,last_result)
func on_jump():
	if program.is_empty():return
	var body:Node=game.foxes.get(program.id)
	if not eligible(body) or body.get_instance_id()!=program.uid or game.world.stage.get_instance_id()!=program.stage:
		last_result="Цель недоступна";return
	if not game.tool_is_carried("laptop"):last_result="Ноутбук недоступен";return
	if body.apply_changes({program.field:program.value}):
		executions+=1;last_result="Выполнено"
	else:last_result="Изменение не применено"
