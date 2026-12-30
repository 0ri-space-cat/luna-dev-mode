extends RefCounted
## Runtime IDs and weak references. No gameplay rule retains a stale Node.
## Scene ownership remains in Main/WorldManager, never here.

var _entries: Dictionary = {}
const MAX_TOMBSTONES := 128
var _tombstones: Dictionary = {}
# F6 opts into a stable sorted registry order. Cache the ordered weak
# references with their keys, never resolved nodes. Every reader still
# resolves and validates every reference; no frame lease for a stale body.
var cache_sorted_ids:=false
var _sorted_ids:Array[String]=[]
var _sorted_refs:Array[WeakRef]=[]
var _order_dirty:=true

func _invalidate_live_ids()->void:
	_order_dirty=true

func _ordered_keys()->Array[String]:
	if cache_sorted_ids and not _order_dirty:return _sorted_ids
	var keys:Array[String]=[]
	keys.assign(_entries.keys())
	keys.sort()
	if cache_sorted_ids:
		_sorted_ids=keys
		_sorted_refs.clear()
		for identity:String in keys:_sorted_refs.append(_entries[identity]["ref"])
		_order_dirty=false
	return keys

func live_entities_in_order()->Array[Node]:
	var result:Array[Node]=[]
	if cache_sorted_ids:
		var keys:=_ordered_keys()
		for i in keys.size():
			var live:Object=_sorted_refs[i].get_ref()
			if is_instance_valid(live):
				result.append(live as Node)
			else:
				_entries.erase(keys[i])
				_invalidate_live_ids()
		return result
	for identity:String in _ordered_keys():
		var body:=get_entity(identity)
		if is_instance_valid(body):result.append(body)
	return result


func register_entity(entity_id: String, entity: Node, group: String) -> bool:
	if entity_id.is_empty() or not is_instance_valid(entity):
		return false
	if _entries.has(entity_id) and get_entity(entity_id) != null:
		return false
	_entries[entity_id] = {"ref": weakref(entity), "group": group}
	_invalidate_live_ids()
	_tombstones.erase(entity_id)
	return true


func unregister_entity(entity_id: String) -> void:
	_entries.erase(entity_id)
	_invalidate_live_ids()


## An explicit deletion is a gameplay fact. Unregister alone is only a
## runtime cleanup; test teardown and unloading must not become deletions.
func retire_entity(entity_id: String) -> bool:
	if get_entity(entity_id) == null or (_tombstones.size() >= MAX_TOMBSTONES and not _tombstones.has(entity_id)):
		return false
	_entries.erase(entity_id)
	_invalidate_live_ids()
	_tombstones[entity_id] = true
	return true


func was_deleted(entity_id: String) -> bool:
	return _tombstones.has(entity_id)


func deleted_ids() -> Array[String]:
	var result: Array[String] = []
	for key in _tombstones.keys():
		result.append(str(key))
	result.sort()
	return result


func validate_deleted_ids(values: Variant) -> bool:
	if typeof(values) != TYPE_ARRAY or values.size() > MAX_TOMBSTONES:
		return false
	var seen := {}
	for value in values:
		if typeof(value) != TYPE_STRING or not str(value).is_valid_identifier() or str(value).length() > 96 or seen.has(value):
			return false
		seen[value] = true
	return true


func restore_deleted_ids(values: Variant) -> bool:
	if not validate_deleted_ids(values):
		return false
	var loaded := {}
	for value in values:
		loaded[str(value)] = true
	_tombstones = loaded
	return true


func get_entity(entity_id: String) -> Node:
	if not _entries.has(entity_id):
		return null
	var ref: WeakRef = _entries[entity_id]["ref"]
	var result: Object = ref.get_ref()
	if not is_instance_valid(result):
		_entries.erase(entity_id)
		_invalidate_live_ids()
		return null
	return result as Node


func candidates(origin_id: String, position: Vector3, target_group: String, sensing_distance: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var max_squared := sensing_distance * sensing_distance
	for entity_id in _entries.keys():
		if entity_id == origin_id:
			continue
		var target: Node = get_entity(str(entity_id))
		if target == null or not (target is Node3D):
			continue
		var record: Variant = target.get("record")
		if record != null and record.has_component("PICKUP"):
			if not str(record.get_component("PICKUP").get("holder_id", "")).is_empty():
				continue # Carried entities have no physical presence.
		var entry: Dictionary = _entries.get(entity_id, {})
		if entry.is_empty():
			continue
		var group: String = str(entry["group"])
		if target_group != "ANY" and target_group != group:
			continue
		var where: Vector3 = (target as Node3D).global_position
		if position.distance_squared_to(where) > max_squared:
			continue
		found.append({"id": str(entity_id), "position": where, "group": group})
	return found


## Separate native 2D spatial selector; existing 3D callers remain untouched.
## Used by future spells, local AI, hack targeting and authored physical rules.
## Does not return entities inactive in another location or held in inventory.
func candidates_2d(origin_id: String, position: Vector2, target_group: String,
		sensing_distance: float, location_id: String = "", limit: int = 24) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if sensing_distance < 0.0 or sensing_distance > 100000.0 or limit < 1 or limit > 24:
		return result
	var range_sq: float = sensing_distance * sensing_distance
	for entity_id in (_ordered_keys() if cache_sorted_ids else list_ids()):
		if entity_id == origin_id:
			continue
		if cache_sorted_ids and target_group!="ANY" and _entries.get(entity_id,{}).get("group","")!=target_group:continue
		var target: Node = get_entity(entity_id)
		if not (target is Node2D):
			continue
		if target.has_method("is_stowed") and target.call("is_stowed"):
			continue
		if not location_id.is_empty():
			if not target.has_method("get_world_location_id") or str(target.call("get_world_location_id")) != location_id:
				continue
		var record: Variant = target.get("record")
		if record != null and record.has_component("PICKUP"):
			if not str(record.get_component("PICKUP").get("holder_id", "")).is_empty():
				continue
		var entry: Dictionary = _entries.get(entity_id, {})
		var group: String = str(entry.get("group", ""))
		if target_group != "ANY" and group != target_group:
			continue
		var where: Vector2 = (target as Node2D).global_position
		if position.distance_squared_to(where) > range_sq:
			continue
		result.append({"id": entity_id, "position": where, "group": group})
		if result.size() >= limit:
			break
	return result


func count_live() -> int:
	var count := 0
	if cache_sorted_ids:
		var keys:=_ordered_keys()
		for i in keys.size():
			if is_instance_valid(_sorted_refs[i].get_ref()):count+=1
			else:
				_entries.erase(keys[i])
				_invalidate_live_ids()
		return count
	for entity_id in _entries.keys():
		if get_entity(str(entity_id)) != null:
			count += 1
	return count


func list_ids() -> Array[String]:
	var result:Array[String]=[]
	if cache_sorted_ids:
		var keys:=_ordered_keys()
		for i in keys.size():
			if is_instance_valid(_sorted_refs[i].get_ref()):result.append(keys[i])
			else:
				_entries.erase(keys[i])
				_invalidate_live_ids()
		return result
	for entity_id in _entries.keys():
		if get_entity(str(entity_id)) != null:
			result.append(str(entity_id))
	result.sort()
	return result


## Deterministic, bounded classification search. New systems (magic, rules,
## factions and discoveries) can share this selector rather than adding
## custom species-by-species loops.
func query_ids(selector: Dictionary, limit: int = 16) -> Array[String]:
	var result: Array[String] = []
	if limit < 1 or limit > 24:
		return result
	for key in selector.keys():
		if str(key) not in ["category", "role", "tag", "alive", "include_player"]:
			return result
		if str(key) in ["alive", "include_player"]:
			if typeof(selector[key]) != TYPE_BOOL:
				return result
		elif typeof(selector[key]) != TYPE_STRING or str(selector[key]).is_empty():
			return result
	for entity_id in list_ids():
		# Preserve legacy selectors that searched only world actors; Luna has
		# an editable record in V3, but should not suddenly match old AI queries.
		if entity_id == "luna" and not bool(selector.get("include_player", false)):
			continue
		var actor: Node = get_entity(entity_id)
		if actor == null or not actor.has_method("get_parameter"):
			continue
		if actor.has_method("is_stowed") and actor.call("is_stowed"):
			continue
		var record: Variant = actor.get("record")
		if record == null:
			continue
		if selector.has("category") and str(record.category) != str(selector["category"]):
			continue
		if selector.has("role") and not record.has_role(str(selector["role"])):
			continue
		if selector.has("tag") and not record.has_tag(str(selector["tag"])):
			continue
		if selector.has("alive") and bool(actor.call("get_parameter", "alive")) != bool(selector["alive"]):
			continue
		result.append(entity_id)
		if result.size() >= limit:
			break
	return result
