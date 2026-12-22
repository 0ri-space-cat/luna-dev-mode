extends RefCounted
## Discovered event IDs are independent of appearance, form and world objects.
## The save pass will serialize this journal alongside other prototype state.
const VERSION := 1
const TEMPLATES := {
	"LUNA": {
		"MEADOWS_FIRST_VISIT": {
			"title":"Большие луга",
			"body":"Как же здесь красиво! Водопады шумят, цветы растут прямо у тропинки, а кристаллы сверкают даже днём. Хочу посмотреть, куда ведут эти тропинки.",
			"stickers":["island","flowers","crystals","moon","tape_lilac"]
		},
		"MEADOWS_FIRST_FOX": {
			"title":"Лисичка!",
			"body":"Встретила маленькую лисичку. У неё такие огромные уши и пушистый хвост! Интересно, можно ли с ней подружиться?",
			"stickers":["fox","paw","heart","sparkles","tape_pink"]
		}
	}
}
var _pages: Array[Dictionary] = []

func record(character: String, event_id: String, minute: int) -> bool:
	var voice: Dictionary = TEMPLATES.get(character,{})
	if not voice.has(event_id) or has(character,event_id): return false
	_pages.append({"character":character,"event":event_id,"minute":posmod(minute,1440)})
	return true

func has(character: String, event_id: String) -> bool:
	for page in _pages:
		if page.character == character and page.event == event_id: return true
	return false

func entries(character: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for page in _pages:
		if page.character != character: continue
		var copy: Dictionary = TEMPLATES[character][page.event].duplicate(true)
		copy.character = character
		copy.event = page.event
		copy.minute = page.minute
		list.append(copy)
	return list

func snapshot() -> Dictionary:
	return {"version":VERSION,"entries":_pages.duplicate(true)}

func restore(data: Dictionary) -> bool:
	if data.get("version") != VERSION or not data.get("entries") is Array: return false
	var copy: Array[Dictionary] = []
	var keys := {}
	for row in data.entries:
		if not row is Dictionary or not row.get("character") is String or not row.get("event") is String or typeof(row.get("minute")) not in [TYPE_INT,TYPE_FLOAT]: return false
		if not TEMPLATES.get(row.character,{}).has(row.event) or not (row.minute >= 0 and row.minute < 1440) or row.minute != int(row.minute): return false
		var id: String = row.character + "/" + row.event
		if keys.has(id): return false
		keys[id] = true
		copy.append({"character":row.character,"event":row.event,"minute":int(row.minute)})
	_pages = copy
	return true
