extends RefCounted
## Presentation preferences are per player, independent of world checkpoints.
const PATH := "user://luna_meadows_display.cfg"

static func read_mode(path := PATH) -> String:
	var config := ConfigFile.new()
	if config.load(path) != OK: return "FULLSCREEN"
	var mode: Variant = config.get_value("display","mode","FULLSCREEN")
	return String(mode) if mode in ["FULLSCREEN","WINDOWED"] else "FULLSCREEN"

static func write_mode(mode: String,path := PATH) -> bool:
	if mode not in ["FULLSCREEN","WINDOWED"]: return false
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("display","mode",mode)
	return config.save(path) == OK

static func read_notes(path := PATH) -> String:
	var config := ConfigFile.new()
	if config.load(path) != OK: return ""
	var value: Variant = config.get_value("desktop","notes","")
	return value if value is String else ""

static func write_notes(value: String,path := PATH) -> bool:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("desktop","notes",value)
	return config.save(path) == OK
