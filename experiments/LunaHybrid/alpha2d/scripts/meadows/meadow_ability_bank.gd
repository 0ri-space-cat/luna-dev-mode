extends "res://alpha2d/scripts/core/ability_bank_service.gd"
## The four slots belong to the recipient, not to the shared stock.
const SLOTS := 4
const Runtime=preload("res://alpha2d/scripts/meadows/meadow_module_runtime.gd")
const PropForms=preload("res://alpha2d/scripts/meadows/meadow_prop_forms.gd")


func accepts(id: String, ability: String) -> bool:
	var body: Node = world.get_entity(id)
	if not is_instance_valid(body) or body.get("record") == null:
		return false
	if not Runtime.compatible(body,ability) or body.temporary_ability==ability:return false
	if PropForms.is_lamp(body) and ability != "GLOW":
		return false
	var installed: Dictionary = body.record.get_component("ABILITY_SET")
	var ids: Array = installed.get("ids", [])
	var modules: Dictionary = installed.get("instances", {})
	if ids.size() + modules.size() >= SLOTS or ids.has(ability):
		return false
	for module: Dictionary in modules.values():
		if module.ability_id == ability:
			return false
	return true


func inject(holder_id: String, recipient_id: String, ability_id: String) -> bool:
	if not accepts(recipient_id, ability_id):
		return _fail("Target unavailable, duplicate ability or four occupied slots")
	return super.inject(holder_id, recipient_id, ability_id)


func move_instance(holder_id: String, other_id: String, instance_id: String, extracting: bool) -> bool:
	if not extracting:
		var holder: Node = world.get_entity(holder_id)
		if not is_instance_valid(holder) or holder.get("record") == null:
			return _fail("Bank unavailable")
		var stock := instances(holder.record.get_components(), "ABILITY_BANK")
		if not stock.has(instance_id) or not stock[instance_id].enabled or not accepts(other_id, stock[instance_id].ability_id):
			return _fail("Module unavailable, duplicate ability or four occupied slots")
	else:
		var donor:Node=world.get_entity(other_id)
		if not is_instance_valid(donor):return _fail("Donor unavailable")
		var installed:=instances(donor.record.get_components(),"ABILITY_SET")
		if not installed.has(instance_id) or not installed[instance_id].enabled or not Runtime.supports(installed[instance_id].ability_id):
			return _fail("Module effect unavailable")
	return super.move_instance(holder_id, other_id, instance_id, extracting)

# The author's corrupted Scanner creates a new *real* module, independently
# of the player's stock. Ordinary transfer/extraction still conserves tokens.
# Derived token identities prevent re-minting one body/ability while its
# original gift is in another body, bank, or stamp. Bound global growth.
const RIFT_INSTANCE_LIMIT:=64
func grant_rift_instance(view:Node,source:Dictionary,recipient_id:String,ability:String)->bool:
	if source.get("id")!="scanner" or not view.rift.source_live(source) or view.utility_artifacts.module_bank!=self or not accepts(recipient_id,ability):return false
	var recipient:Node=world.get_entity(recipient_id)
	if not is_instance_valid(recipient) or not Runtime.living(recipient) or not view._hack_body_visible(recipient) or not view.rift.ground_line(source,recipient.position,recipient.motion.elevation):return false
	var token:="RIFT_MODULE_"+(recipient_id+"/"+ability).sha256_text().substr(0,24)
	var count:=0
	for id:String in world.list_ids():
		var body:Node=world.get_entity(id)
		if not is_instance_valid(body):continue
		for component in ["ABILITY_SET","ABILITY_BANK","STAMP_SLOT"]:
			for key:String in body.record.get_component(component).get("instances",{}):
				if key==token:return false
				if key.begins_with("RIFT_MODULE_"):count+=1
	if count>=RIFT_INSTANCE_LIMIT:return false
	var before:Dictionary=recipient.record.get_components()
	var installed:=instances(before,"ABILITY_SET")
	installed[token]={"ability_id":ability,"enabled":true,"protected":false}
	var after:=before.duplicate(true)
	_write_collection(after,"ABILITY_SET","instances",installed)
	var steps:Array[Dictionary]=[{"kind":"components","target":recipient,"entity_id":recipient_id,"before":before,"after":after}]
	return commands.execute_batch(steps,view.ENTITY_ID,"rift:scanner")


# Store the real template in the holder record, not a second untracked copy.
# Component history can therefore undo a transfer without minting a module.
func stamp_transfer(holder_id: String, token: String, loading: bool) -> bool:
	var holder: Node = world.get_entity(holder_id)
	if not is_instance_valid(holder):
		return false
	var before: Dictionary = holder.record.get_components()
	var stock := instances(before, "ABILITY_BANK")
	var slot := instances(before, "STAMP_SLOT")
	var source := stock if loading else slot
	var dest := slot if loading else stock
	if not source.has(token) or dest.has(token) or dest.size() >= (1 if loading else Components.MAX_BANK_INSTANCES):
		return false
	var module: Dictionary = source[token]
	if module.protected or not module.enabled or not Runtime.supports(module.ability_id):
		return false
	source.erase(token)
	dest[token] = module
	var after := before.duplicate(true)
	_write_collection(after,"ABILITY_BANK","instances",stock)
	_write_collection(after,"STAMP_SLOT","instances",slot)
	var steps: Array[Dictionary] = [{"kind":"components","target":holder,"entity_id":holder_id,"before":before,"after":after}]
	return commands.execute_batch(steps,holder_id,"stamp:template")


# Catalog selections are read-only until materialization. Check the exact
# instance identities twice, and move all chosen modules in one transaction.
func catalog_selection(holder_id: String, tokens: Array[String]) -> Dictionary:
	var holder: Node = world.get_entity(holder_id)
	if not is_instance_valid(holder) or tokens.size() > SLOTS:
		return {}
	var stock := instances(holder.record.get_components(), "ABILITY_BANK")
	var chosen := {}
	var types := {}
	for token: String in tokens:
		var module: Dictionary = stock.get(token,{})
		if module.is_empty() or chosen.has(token) or module.protected or not module.enabled:
			return {}
		var ability: String = module.ability_id
		# Only effects with real Meadows runtime behavior are installable.
		if not Runtime.supports(ability) or types.has(ability):
			return {}
		chosen[token] = module.duplicate(true)
		types[ability] = true
	return chosen


func catalog_install(holder_id: String, recipient_id: String, selected: Dictionary) -> bool:
	if selected.is_empty():
		return true
	var tokens: Array[String] = []
	tokens.assign(selected.keys())
	if catalog_selection(holder_id,tokens) != selected:
		return false
	var holder: Node = world.get_entity(holder_id)
	var recipient: Node = world.get_entity(recipient_id)
	if not _valid_pair(holder,recipient,holder_id,recipient_id,"CATALOG"):
		return false
	var holder_before: Dictionary = holder.record.get_components()
	var recipient_before: Dictionary = recipient.record.get_components()
	if not recipient_before.get("ABILITY_SET",{}).is_empty() or selected.values().any(func(module):return not Runtime.compatible(recipient,module.ability_id)):
		return false
	var stock := instances(holder_before,"ABILITY_BANK")
	for token: String in tokens:
		stock.erase(token)
	var holder_after := holder_before.duplicate(true)
	var recipient_after := recipient_before.duplicate(true)
	_write_collection(holder_after,"ABILITY_BANK","instances",stock)
	_write_collection(recipient_after,"ABILITY_SET","instances",selected)
	return _commit(holder,holder_id,holder_before,holder_after,recipient,recipient_id,recipient_before,recipient_after,"catalog:install")
