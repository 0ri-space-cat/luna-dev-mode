extends "res://scripts/core/ability_bank_service.gd"
## The four slots belong to the recipient, not to the shared stock.
const SLOTS := 4


func accepts(id: String, ability: String) -> bool:
	var body: Node = world.get_entity(id)
	if not is_instance_valid(body) or body.get("record") == null:
		return false
	if id == "MEADOWS_LAMP_DONOR" and ability != "GLOW":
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
		if not stock.has(instance_id) or not accepts(other_id, stock[instance_id].ability_id):
			return _fail("Module unavailable, duplicate ability or four occupied slots")
	return super.move_instance(holder_id, other_id, instance_id, extracting)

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
	if module.protected or not module.enabled or module.ability_id not in ["FLY","GLOW"]:
		return false
	source.erase(token)
	dest[token] = module
	var after := before.duplicate(true)
	_write_collection(after,"ABILITY_BANK","instances",stock)
	_write_collection(after,"STAMP_SLOT","instances",slot)
	var steps: Array[Dictionary] = [{"kind":"components","target":holder,"entity_id":holder_id,"before":before,"after":after}]
	return commands.execute_batch(steps,holder_id,"stamp:template")
