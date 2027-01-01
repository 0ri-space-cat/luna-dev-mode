extends RefCounted
## Discovered event IDs are independent of appearance, form and world objects.
## Profiles persist event IDs, never rendered text or artwork.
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
		},
		"LAKE_DISCOVERED": {
			"topic":"LAKE",
			"title":"Озеро дубликатов",
			"body":"Нашла озеро в пещере. Вода светится, словно кусочек неба!",
			"stickers":["water","stars","crystals","moon","tape_lilac"]
		},
		"LAKE_FIRST_COPY": {
			"topic":"LAKE",
			"title":"Озеро дубликатов",
			"body":"Из воды вылезла ещё одна я. Не отражение! Совсем настоящая.",
			"stickers":["moon","sparkles","water","stars","tape_pink"]
		},
		"LAKE_COPY_ROAMS": {
			"topic":"LAKE",
			"title":"Озеро дубликатов",
			"body":"Двойняшка гуляет сама по себе. У неё явно свои планы.",
			"stickers":["paw","star_trail","moon","sparkles","tape_lilac"]
		},
		"LAKE_COPY_IMITATES": {
			"topic":"LAKE",
			"title":"Озеро дубликатов",
			"body":"Одна копия пыталась повторять мои движения. Любопытная такая!",
			"stickers":["moon","heart","sparkles","stars","tape_pink"]
		},
		"LAKE_WAND_DUPLICATED": {
			"topic":"WAND_SECRETS",
			"title":"Секреты палочки",
			"body":"Вода скопировала даже мою палочку! Значит, не только живые существа.",
			"stickers":["wand","water","sparkles","stars","tape_lilac"]
		},
		"LAKE_WAND_HACKED": {
			"topic":"WAND_SECRETS",
			"title":"Секреты палочки",
			"body":"Одной палочкой изменила другую. С виду одинаковые, а возможности разные!",
			"stickers":["wand","stars","sparkles","rainbow","tape_pink"]
		},
		"SELF_REFLECTION_HACK": {
			"topic":"WAND_SECRETS",
			"title":"Секреты палочки",
			"body":"Сигнал отскочил от стены и попал в меня. Открылось окно моих параметров. Даже я — часть этого мира!",
			"stickers":["wand","moon","sparkles","star_trail","tape_lilac"]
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
	# An event stream remains the save format. Topic pages are a projection:
	# stable first-discovery order, paragraphs appended in actual discovery
	# order. Unseen facts (including their stickers) cannot leak onto a page.
	var list: Array[Dictionary] = []
	var topics := {}
	for fact in _pages:
		if fact.character != character: continue
		var template: Dictionary = TEMPLATES[character][fact.event]
		var topic: String = template.get("topic",fact.event)
		if not topics.has(topic):
			topics[topic] = list.size()
			list.append({"character":character,"topic":topic,"event":fact.event,"title":template.title,"minute":fact.minute,"paragraphs":[],"events":[],"body":"","stickers":[]})
		var page: Dictionary = list[topics[topic]]
		page.paragraphs.append(template.body)
		page.events.append(fact.event)
		page.body = "\n\n".join(page.paragraphs)
		for sticker in template.stickers:
			if not page.stickers.has(sticker):page.stickers.append(sticker)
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
