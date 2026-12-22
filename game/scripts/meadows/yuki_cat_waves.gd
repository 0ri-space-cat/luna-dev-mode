extends RefCounted
## One session's ledger. A reservation is consumed once even if placement fails.
const PER_ROOM := 6
const TOTAL := 24
var pending := {}
var created := {}
var serial := 0
var room := ""


func enter(address: String, place: Callable) -> void:
	room = address
	var waiting: Array = pending.get(room, [])
	pending.erase(room)
	for id in waiting:
		_materialize(room, id, place)


func _materialize(address: String, id: String, place: Callable) -> void:
	if place.call(id):
		created[id] = address


func advance(entry: Dictionary, minutes: float, current: String, router, doors: Array, place: Callable) -> void:
	if room != current:
		enter(current, place)
	if not entry.enabled:
		return
	entry.elapsed += minutes
	if entry.elapsed + 0.000001 < entry.program.trigger.minutes:
		return
	entry.elapsed = fposmod(maxf(0, entry.elapsed - entry.program.trigger.minutes), entry.program.trigger.minutes)
	var destinations := {current:true}
	for edge in doors:
		if edge.get("source","") != current or edge.get("hidden",false) or edge.get("locked",false) or edge.get("blocked",false):
			continue
		var resolved: Dictionary = router.resolve_door(edge.id)
		if resolved.ok:
			destinations[resolved.address] = true
	var count := created.size()
	for waiting in pending.values():
		count += waiting.size()
	for address in destinations:
		if count >= TOTAL:
			break
		for i in int(entry.program.get("action",{}).get("count",1)):
			if count >= TOTAL or created.values().count(address) + pending.get(address,[]).size() >= PER_ROOM:
				break
			serial += 1
			var id := "YUKI_CAT_%d" % serial
			if address == current:
				_materialize(address, id, place)
			else:
				if not pending.has(address):
					pending[address] = []
				pending[address].append(id)
			count += 1
