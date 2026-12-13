extends SceneTree

const Language = preload("res://scripts/runtime2d/yuki_script_language_v1.gd")


func _initialize() -> void:
	var lang := Language.new()
	var examples := [
		"WHEN SELF.DROPPED THEN SET FOX.IS_ASLEEP = ON",
		"WHEN PLATE.PRESSED IF FOX.IS_ALIVE = ON THEN SET FOX.MOVE_SPEED = 1.25",
		"WHEN SELF.LANDS THEN SET FOX.IS_ASLEEP = OFF",
		"EVERY 1 MIN THEN SPAWN CAT",
		"EVERY 2 MIN THEN MOVE SELF TO STATION",
		"  whEn\tSelf . dropped\r\n ThEn SET Fox . is_asleep=off ",
		"when actor . jumped then set actor.gravity_scale = 0",
		"EVERY 1440 MIN IF CAT.IS_ALIVE=ON THEN SET CAT.MOVE_SPEED=.25",
	]
	for e in examples:
		var result := lang.parse(e)
		assert(result.ok, e)
		assert(lang.parse(lang.format_program(result.program)) == result, e)
	var fox := lang.parse(examples[0])
	assert(fox.program.trigger == {"kind": "WHEN", "source": "SELF", "event": "DROPPED"})
	assert(fox.program.action == {"kind": "SET", "target": "FOX", "field": "IS_ASLEEP", "value": true})
	assert(lang.parse(examples[1]).program.condition.value == true)
	assert(lang.parse(examples[5]).program.action.value == false)
	assert(lang.parse("WHEN SELF.DROPPED THEN SET FOX.MOVE_SPEED = 0").program.action.value == 0.0)
	var invalid := [
		"WHEN ACTOR.JUMPED THEN SET ACTOR.GRAVITY_SCALE = 3.1",
		"", "WHEN SELF.DROPPED", "EVERY 0 MIN THEN SPAWN CAT", "EVERY 1441 MIN THEN SPAWN CAT",
		"EVERY 1 SEC THEN SPAWN CAT", "WHEN SELF.NEVER THEN MOVE FOX TO STATION",
		"WHEN SELF.DROPPED THEN TELEPORT FOX TO SECRET", "EVERY 1 MIN THEN SPAWN LUNA",
		"WHEN SELF.LANDS THEN SET FOX.COLOR = ON", "WHEN SELF.LANDS THEN SET FOX.IS_ASLEEP = 1",
		"WHEN SELF.LANDS IF FOX.IS_ALIVE = 0 THEN MOVE FOX TO STATION",
		"WHENSELF.DROPPED THEN SPAWN CAT", "WHEN SELF.LANDS THEN SET FOX.MOVE_SPEED = -1",
		"WHEN SELF.LANDS THEN SET FOX.MOVE_SPEED = 5.1", "WHEN SELF.LANDS THEN SET FOX.MOVE_SPEED = NAN",
		"EVERY 1 MIN THEN SPAWN CAT\nTHEN SPAWN CAT", "a".repeat(1025),
	]
	for e in invalid:
		assert(not lang.parse(e).ok, e)
	print("Notebook V1: %d parser/format checks passed." % (examples.size() + invalid.size() + 5))
	quit()
