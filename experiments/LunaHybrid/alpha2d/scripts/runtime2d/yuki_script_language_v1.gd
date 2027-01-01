extends RefCounted
## Pure parser for the in-world Notebook. No program is executed here.
## The host, live aliases, event support and permission checks belong to the game.
const VERSION := 1
const MAX_SOURCE := 1024
const EVENTS := ["DROPPED", "JUMPED", "LANDS", "PRESSED"]
const FIELDS := {"IS_ALIVE": "bool", "IS_ASLEEP": "bool", "MOVE_SPEED": "number"}

var _form := RegEx.new()


func _init() -> void:
	var word := "[A-Z_][A-Z_0-9]{0,31}"
	var atom := "(?:ON|OFF|[+-]?(?:[0-9]+(?:\\.[0-9]{1,3})?|\\.[0-9]{1,3}))"
	_form.compile(
		"^(?:WHEN (?<source>%s)\\s*\\.\\s*(?<event>%s)|EVERY (?<period>[0-9]{1,4}) MIN)" % [word, word]
		+ "(?: IF (?<guard>%s)\\s*\\.\\s*(?<check>%s)\\s*=\\s*(?<expect>%s))?" % [word, word, atom]
		+ " THEN (?:SET (?<target>%s)\\s*\\.\\s*(?<field>%s)\\s*=\\s*(?<value>%s)" % [word, word, atom]
		+ "|MOVE (?<mover>%s) TO (?<point>%s)|(?<spawn>SPAWN CAT))$" % [word, word]
	)


func parse(source: String) -> Dictionary:
	if source.length() > MAX_SOURCE:
		return {"ok": false, "error": "SCRIPT_TOO_LONG"}
	# Dedicated case/whitespace normalisation. No typo guessing or implicit retargeting.
	# Punctuation can touch its operands. Reserved words still need separators.
	var clean := " ".join(source.to_upper().replace("\t", " ").replace("\r", " ").replace("\n", " ").split(" ", false))
	var m := _form.search(clean)
	if m == null:
		return {"ok": false, "error": "INCOMPLETE_OR_UNKNOWN_FORM"}
	var trigger: Dictionary
	if not m.get_string("period").is_empty():
		var minutes := int(m.get_string("period"))
		if minutes < 1 or minutes > 1440:
			return {"ok": false, "error": "TIMER_RANGE"}
		trigger = {"kind": "EVERY", "minutes": minutes}
	else:
		var event := m.get_string("event")
		if event not in EVENTS:
			return {"ok": false, "error": "UNKNOWN_EVENT", "token": event}
		trigger = {"kind": "WHEN", "source": m.get_string("source"), "event": event}
	var guard := {}
	if not m.get_string("guard").is_empty():
		var field := m.get_string("check")
		var value: Variant = _typed(field, m.get_string("expect"))
		if value == null:
			return {"ok": false, "error": "INVALID_CONDITION", "token": field}
		guard = {"target": m.get_string("guard"), "field": field, "value": value}
	var action: Dictionary
	if not m.get_string("spawn").is_empty():
		action = {"kind": "SPAWN", "species": "CAT"}
	elif not m.get_string("mover").is_empty():
		action = {"kind": "MOVE", "target": m.get_string("mover"), "point": m.get_string("point")}
	else:
		var field := m.get_string("field")
		var value: Variant = _typed(field, m.get_string("value"))
		if value == null:
			return {"ok": false, "error": "INVALID_VALUE_OR_FIELD", "token": field}
		action = {"kind": "SET", "target": m.get_string("target"), "field": field, "value": value}
	return {"ok": true, "program": {"version": VERSION, "trigger": trigger, "condition": guard, "action": action}}


static func _typed(field: String, raw: String) -> Variant:
	if field == "GRAVITY_SCALE" and raw.is_valid_float():
		var catalog := preload("res://alpha2d/scripts/skeleton/entity_parameters_2d.gd").new()
		var spec := catalog.get_spec("player","gravity_scale")
		var number := float(raw)
		return number if number >= spec.min and number <= spec.max else null
	match FIELDS.get(field, ""):
		"bool":
			if raw in ["ON", "OFF"]:
				return raw == "ON"
		"number":
			if raw.is_valid_float():
				var n := float(raw)
				if is_finite(n) and n >= 0.0 and n <= 5.0:
					return n
	return null


static func format_program(program: Dictionary) -> String:
	## Only for valid, parsed/validated v1 AST, not for untrusted save data.
	var trigger: Dictionary = program["trigger"]
	var condition: Dictionary = program["condition"]
	var action: Dictionary = program["action"]
	var result := "EVERY %d MIN" % trigger["minutes"] if trigger["kind"] == "EVERY" else "WHEN %s.%s" % [trigger["source"], trigger["event"]]
	if not condition.is_empty():
		result += "\n   IF %s.%s = %s" % [condition["target"], condition["field"], _value_text(condition["value"])]
	match action["kind"]:
		"SET":
			return result + "\n   THEN SET %s.%s = %s" % [action["target"], action["field"], _value_text(action["value"])]
		"MOVE":
			return result + "\n   THEN MOVE %s TO %s" % [action["target"], action["point"]]
	return result + "\n   THEN SPAWN CAT"


static func _value_text(value: Variant) -> String:
	return ("ON" if value else "OFF") if value is bool else str(value)
