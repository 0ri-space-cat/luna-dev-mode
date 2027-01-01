extends RefCounted
## Art register for tools available in the meadows sandbox.
## Neither membership nor a ground prop grants a campaign tool or ability.
const IDs: Array[String] = [
	"wand","prism","gravity-gun","portal-gun","compass","camera","laptop","hourglass",
	"time-button","mia-lab","catalog","luna-door","tamagotchi","tamagotchi-care","bestiary","stamp","flute","scanner",
]
const LABELS := {
	"remote":"Пульт",
	"wand":"Палочка Луны","prism":"Призма","gravity-gun":"Гравипушка","portal-gun":"Портал-ган",
	"compass":"Гравитационный компас","camera":"Камера наблюдения","laptop":"Ноутбук Юки",
	"hourglass":"Песочные часы","time-button":"Кнопка времени","mia-lab":"Лаборатория Мии",
	"catalog":"Каталог Ори","luna-door":"Дверь Луны",
	"tamagotchi":"Покебол","tamagotchi-care":"Тамагочи","bestiary":"Бестиарий","stamp":"Штамп реальности","flute":"Флейта","scanner":"Сканер",
}
const DoorAppearance = preload("res://alpha2d/scripts/meadows/meadow_door_appearance.gd")
const SmallArt = preload("res://alpha2d/scripts/meadows/meadow_small_art.gd")
const PRISM = preload("res://alpha2d/assets/meadows_slice/ui/tools/art/prism.webp")
const ROOT := "res://alpha2d/assets/meadows_slice/ui/tools/showcase/"
const GROUND_EDGE := {
	"remote":46.0,
	"prism":42.0,"gravity-gun":57.0,"portal-gun":62.0,"compass":44.0,
	"camera":54.0,"laptop":51.0,"hourglass":44.0,"time-button":38.0,
	"mia-lab":51.0,"catalog":63.0,"luna-door":DoorAppearance.WORLD_HEIGHT,
	"tamagotchi":45.0,"tamagotchi-care":47.0,"bestiary":47.0,"stamp":42.0,"flute":44.0,"scanner":44.0,
}

static var _visuals: Dictionary = {}


static func visual(id: String) -> Texture2D:
	if id == "wand" or not (IDs.has(id) or id == "remote"):
		return null
	if not _visuals.has(id):
		var source: Texture2D = PRISM if id == "prism" else load(ROOT + ("luna-door-compact" if id=="luna-door" else id) + ".webp")
		_visuals[id] = SmallArt.item_texture(source)
	return _visuals[id] as Texture2D
