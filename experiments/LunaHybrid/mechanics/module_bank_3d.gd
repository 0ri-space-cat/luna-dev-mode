extends RefCounted
## One finite shared stock of identity-bearing canonical module instances.
## EntityRecord owns the installed set; the scanner moves that exact token.
## No form, UI card, remote spawn or lake copy implicitly creates a module.
const Components=preload("res://scripts/core/component_registry.gd")
const Fox=preload("res://mechanics/fox_body.gd")
const REGENERATION:="REGENERATION"
const REGEN_TOKEN:="MEADOWS_AXOLOTL_REGENERATION"
const SLOTS:=4
const INTERVAL:=2.0
var game:Node
var _stock:Dictionary={}
var _seeded:=false
var phases:Dictionary={}
func setup(owner:Node):game=owner
static func supports(id:String)->bool:return id==REGENERATION
func stock()->Dictionary:return _stock.duplicate(true)
func instances(body:Node)->Dictionary:
	return body.record.get_component("ABILITY_SET").get("instances",{}) if is_instance_valid(body) and body is Fox else {}
func _body_valid(body:Node)->bool:
	return is_instance_valid(body) and body is Fox and not body.is_queued_for_deletion() and game.foxes.get(body.entity_id)==body
func _count(token:String)->int:
	var n:=1 if _stock.has(token) else 0
	for b in game.foxes.values():
		if _body_valid(b) and instances(b).has(token):n+=1
	return n
func seed_authored_axolotl(body:Node)->bool:
	if _seeded or not _body_valid(body) or body.species!="axolotl" or _count(REGEN_TOKEN)!=0:return false
	var set:Dictionary=body.record.get_component("ABILITY_SET")
	var modules:Dictionary=set.get("instances",{})
	modules[REGEN_TOKEN]={"ability_id":REGENERATION,"enabled":true,"protected":false};set["instances"]=modules
	if not body.record.set_component("ABILITY_SET",set):return false
	_seeded=true;return true
func _available(module:Dictionary)->bool:return not module.is_empty() and bool(module.get("enabled",false)) and not bool(module.get("protected",true)) and supports(str(module.get("ability_id","")))
func compatible(body:Node,id:String)->bool:
	return supports(id) and _body_valid(body) and not body.stored and not body.portal_pending() and bool(body.get_parameter("alive"))
func accepts(body:Node,id:String)->bool:
	if not compatible(body,id):return false
	var set:Dictionary=body.record.get_component("ABILITY_SET")
	var available:Array=set.get("ids",[])
	var installed:Dictionary=set.get("instances",{})
	if available.size()+installed.size()>=SLOTS or available.has(id):return false
	for module:Dictionary in installed.values():
		if module.get("ability_id")==id:return false
	return true
func can_extract(body:Node,token:String)->bool:
	return _body_valid(body) and not body.stored and not body.portal_pending() and _stock.size()<Components.MAX_BANK_INSTANCES and _count(token)==1 and _available(instances(body).get(token,{}))
func can_embed(body:Node,token:String)->bool:
	var module:Dictionary=_stock.get(token,{})
	return _available(module) and _count(token)==1 and accepts(body,str(module.get("ability_id","")))
func move_instance(body:Node,token:String,extracting:bool)->bool:
	# Only the active Scanner session may commit a permanent transfer. The
	# UI's earlier offer is not an authority receipt: recheck the actual body.
	if not is_instance_valid(game.scanner) or not game.scanner.can_transfer(body):return false
	if not (can_extract(body,token) if extracting else can_embed(body,token)):return false
	var set:Dictionary=body.record.get_component("ABILITY_SET")
	var installed:Dictionary=set.get("instances",{})
	var next_stock:Dictionary=_stock.duplicate(true)
	var source:Dictionary=installed if extracting else next_stock
	var dest:Dictionary=next_stock if extracting else installed
	var module:Dictionary=source[token];source.erase(token);dest[token]=module
	set["instances"]=installed
	# Validate both halves before the single committed record mutation.
	if not Components.validate("ABILITY_SET",set).ok or not Components.validate("ABILITY_BANK",{"instances":next_stock}).ok:return false
	if not body.record.set_component("ABILITY_SET",set):return false
	_stock=next_stock;phases.erase(body.entity_id);return true
func _has_regen(body:Node)->bool:
	return body.record.has_enabled_ability_instance(REGENERATION) or body.record.lists_ability(REGENERATION)
func tick(elapsed:float):
	# F6 canonical 1 HP per 2 simulation seconds, no precharged heals, no
	# resurrection. Stored/stasis/portal bodies preserve phase without ticking.
	for id in phases.keys():
		if not _body_valid(game.foxes.get(id)):phases.erase(id)
	for body in game.foxes.values():
		if not _body_valid(body):continue
		var id:String=body.entity_id
		var cap:int=int(body.get_parameter("max_health"))
		if not _has_regen(body) or not bool(body.get_parameter("alive")) or body.hp<=0 or body.hp>=cap:
			phases.erase(id);continue
		if elapsed<=0. or body.stored or body.portal_pending() or body.in_stasis():continue
		var progress:=float(phases.get(id,0.))+elapsed
		var missing:int=cap-body.hp
		var healed:=mini(missing,floori((progress+.000001)/INTERVAL))
		if healed>0:
			body.hp+=healed;body.record.set_parameter("health",body.hp)
			progress=maxf(0.,progress-healed*INTERVAL)
		if healed>=missing or progress<=0.:phases.erase(id)
		else:phases[id]=progress
