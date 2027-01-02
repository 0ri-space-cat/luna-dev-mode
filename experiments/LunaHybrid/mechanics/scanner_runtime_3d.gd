extends Node
## Actual F6 scanner panel with native 3D portraits and permanent token moves.
const PanelUI=preload("res://ui/meadows_slice/meadow_scanner_panel.gd")
const Props=preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
var game:Node
var bank:RefCounted
var panel:Control
var target:RigidBody3D
var offered:Array[Dictionary]=[{},{}]
var owns_pause:=false
var former_hud:=true
var stage_id:=0
func setup(owner:Node,service:RefCounted):
	game=owner;bank=service;process_mode=Node.PROCESS_MODE_ALWAYS
	panel=PanelUI.new();panel.name="ScannerPanel";game.hud.add_child(panel);game.hud.scanner_panel=panel
	panel.extract_requested.connect(_move.bind(0));panel.embed_requested.connect(_move.bind(1));panel.canceled.connect(_closed)
func _valid(body:Node)->bool:
	return is_instance_valid(body) and body is RigidBody3D and "entity_id" in body and game.foxes.get(body.entity_id)==body and not body.stored and not body.portal_pending() and not body.is_queued_for_deletion() and body.is_visible_in_tree() and (body.global_position.x>20.)==(game.world.player.global_position.x>20.)
func _custody()->bool:
	return game.active_tool=="scanner" and game.tool_is_carried("scanner") and game.eyes_open() and not game.portals.player_transit.active()
func open_target(body:RigidBody3D)->bool:
	if not _custody() or game.modal() or game.get_tree().paused or not _valid(body) or not game._near(body):return false
	var native:Dictionary=game.hud._hybrid_portrait(body.portrait_key())
	if native.is_empty():return false
	game.cancel_pointer();game.magic_held=false;game.click_goal=Vector3.INF;game.show_tool(body.global_position+Vector3.UP*.4)
	target=body;stage_id=game.world.stage.get_instance_id();former_hud=game.hud.hud.visible
	_present()
	if not panel.visible:target=null;return false
	game.hud.hud.hide();owns_pause=true;game.get_tree().paused=true
	return true
func can_transfer(body:Node)->bool:
	return owns_pause and panel.visible and game.get_tree().paused and body==target and _custody() and _valid(body) and stage_id==game.world.stage.get_instance_id() and game._near(body)
func _rows(data:Dictionary,side:int)->Array[Dictionary]:
	var result:Array[Dictionary]=[];var counts:Dictionary={}
	for token:String in data:
		var module:Dictionary=data[token];var id:String=module.ability_id
		counts[id]=counts.get(id,0)+1
		var allowed:bool=bank.can_extract(target,token) if side==0 else bank.can_embed(target,token)
		if allowed and not offered[side].has(id):offered[side][id]=token
	for id:String in counts:
		var copy:Array=Props.ROWS.get(id,[id,""])
		var caption:String=copy[0]
		if counts[id]>1:caption+=" × %d"%counts[id]
		result.append({"id":id,"label":caption,"description":copy[1],"available":offered[side].has(id)})
	return result
func _present():
	if not _valid(target):return
	offered=[{},{}]
	var art:Dictionary=game.hud._hybrid_portrait(target.portrait_key())
	panel.present(target.entity_id,target.species_label,art.get("art"),_rows(bank.instances(target),0),_rows(bank.stock(),1),art.get("mask"),target.paint_color,target.remote_hue>=0.)
func _move(id:String,ability:String,side:int):
	if not is_instance_valid(target) or target.entity_id!=id or not offered[side].has(ability) or not can_transfer(target):return
	var token:String=offered[side][ability]
	var source:Dictionary=bank.instances(target) if side==0 else bank.stock()
	if source.get(token,{}).get("ability_id","")!=ability:return
	bank.move_instance(target,token,side==0)
	_present() # revision invalidates stale drags even on rejected transfer
func _closed():
	target=null;offered=[{},{}]
	if is_instance_valid(game.hud.hud):game.hud.hud.visible=former_hud
	if owns_pause:owns_pause=false;game.get_tree().paused=false
func _process(_dt:float):
	# While UI owns the pause, ordinary world input cannot leak through.
	if owns_pause and (not _valid(target) or not _custody() or stage_id!=game.world.stage.get_instance_id()):panel.close()
