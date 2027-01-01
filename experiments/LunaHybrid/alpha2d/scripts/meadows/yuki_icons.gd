extends RefCounted

const SmallArt = preload("res://alpha2d/scripts/meadows/meadow_small_art.gd")
const SHEET = preload("res://alpha2d/assets/meadows_slice/ui/notebook/glyphs.svg")
const Hud = preload("res://alpha2d/ui/meadows_slice/meadow_hud.gd")
const EMOT = preload("res://alpha2d/assets/meadows_slice/world/antimemetic/emot.webp")
const DEERFOX = preload("res://alpha2d/assets/meadows_slice/ui/bestiary/deerfox.png")
const FOX = preload("res://alpha2d/assets/meadows_slice/ui/minimap/stickers_02/fox.svg")
const TURTLE = preload("res://alpha2d/assets/meadows_slice/ui/minimap/stickers_02/turtle-gold.png")
const CAT = preload("res://alpha2d/assets/meadows_slice/ui/minimap/clean/cat.svg")
const KEYS := ["asleep", "size", "color", "gravity_scale", "alive", "health", "mass", "bounciness", "speed", "jump", "time", "cats", "ai_enabled", "control_source", "sense_range", "behavior_mode", "target_group", "follow_distance", "run_up_distance", "pounce_power", "luna_relation", "rideable", "pickable", "edible", "portions", "mana", "stamina", "zoom", "slot_capacity", "collision"]
var _cache := {}


func entity(world: Node, id: String) -> Texture2D:
	if id == world.actor.entity_id or id == "LUNA":
		return Hud.map_player_texture(world.active_character_key())
	if id == world.FOX_ID:
		return FOX
	if id == world.TURTLE_ID:
		return TURTLE
	var body: Node = world.entities.get_entity(id)
	if is_instance_valid(body) and body.record.category == "deerfox":
		return DEERFOX
	var item: String = world.hud.item_art_key(id)
	return world.hud.pocket_art(id) if item else null


static func species(key: String) -> Texture2D:
	match key:
		"LUNA", "player": return Hud.map_player_texture("LUNA")
		"fox": return FOX
		"turtle": return TURTLE
		"cat": return CAT
		"deerfox": return DEERFOX
		"emot": return EMOT
	return null


func parameter(key: String) -> Texture2D:
	if key == "max_health": key = "health"
	if not _cache.has(key):
		var i := KEYS.find(key)
		assert(i >= 0,key)
		var art := AtlasTexture.new()
		art.atlas = SHEET
		art.region = Rect2((i % 6)*192,floori(i/6.0)*192,192,192)
		art.filter_clip = true
		_cache[key] = SmallArt.sampling_texture(art)
	return _cache[key]
