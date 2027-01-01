extends RefCounted
## Display metadata in the approved atlas order, not an ability implementation.
const SHEETS := [
	preload("res://alpha2d/assets/meadows_slice/ui/scanner/properties-1.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/scanner/properties-2.webp"),
]
const Runtime=preload("res://alpha2d/scripts/meadows/meadow_module_runtime.gd")
const PER_SHEET := 18
const COLUMNS := 6
const CELL := 96
const ROWS := {
	"FLY":["Парение","Парит над землёй и пересекает разрывы."],
	"GLOW":["Свечение","Освещает пространство вокруг носителя."],
	"SHADOW":["Тень","Скрывает носителя в темноте."],
	"SEEKER":["Искатель","Позволяет находить предметы под землёй и в кустах."],
	"CALL_FOR_HELP":["Зов о помощи","При опасности носитель зовёт на помощь сородичей."],
	"CHAMELEON":["Хамелеон","Помогает сливаться с фоном и прятаться от врагов."],
	"SLOW_FALL":["Плавный спуск","Замедляет падение."],
	"STOMP":["Топот","Сбивает с ног и может ломать преграды."],
	"SLIDE":["Скольжение","Позволяет быстро скользить по поверхности."],
	"PARALYSIS":["Парализация","Ненадолго обездвиживает того, кто напал на носителя."],
	"STRONG_HUG":["Крепкие объятия","Удерживает одного противника до конца стычки."],
	"TURNING_RED":["Я краснею","В опасности носитель временно вырастает и становится сильнее."],
	"DUPLICATE":["Копирование","Создаёт двойника, который может отвлечь врага или занять кнопку."],
	"CLAW_GRIP":["Хватка клешнями","Носитель цепляется за цель и постепенно отнимает здоровье."],
	"INK_CLOUD":["Чернильное облако","Дезориентирует противников и даёт время сбежать."],
	"CRYSTAL_ARMOR":["Кристаллизация","При атаке покрывает носителя кристальной бронёй."],
	"AFTERIMAGE":["Раздвоение","Запаздывающий силуэт отвлекает противников от носителя."],
	"TIME_JUMP":["Временной прыжок","Возвращает носителя туда, где он был несколько секунд назад."],
	"FROM_ASHES":["Из пепла","После смертельного удара носитель может один раз восстать из пепла."],
	"WINGS":["Крылья","Позволяют носителю летать."],
	"FAIRY_MAGIC":["Магия феи","Уменьшает того, кого носитель атакует."],
	"PERCEPTION_FILTER":["Фильтр восприятия","Скрывает носителя от обычного восприятия."],
	"WATER_BUBBLE":["Водяной пузырь","Заключает противника в пузырь."],
	"GUST":["Ветер","Сдувает противника порывом ветра."],
	"FIRE_BREATH":["Огонь","Позволяет поджечь противника."],
	"STONE_BIND":["Каменная скала","На время заключает противника в камень."],
	"FROST":["Мороз","Охлаждает цели и может заморозить воду."],
	"ELECTRICITY":["Электричество","Бьёт электрическим разрядом."],
	"ABSORPTION":["Поглощение","Позволяет захватить противника и постепенно отнимать здоровье."],
	"BOUNCY_BACK":["Прыгучая спинка","Отбрасывает вверх тех, кто приземляется на носителя."],
	"STICKY_TONGUE":["Липкий язык","Подтягивает предметы и противников."],
	"WEB":["Паутина","Опутывает цель липкой паутиной."],
	"ECHOLOCATION":["Эхолокация","Помогает находить скрытое по звуку."],
	"WATER_STREAM":["Поток воды","Бьёт направленной струёй воды."],
	"STAR_BRIDGE":["Звёздный мост","Создаёт полупрозрачную звёздную опору через пропасть."],
	"SWIM":["Плавание","Позволяет двигаться и нырять в настоящей толще воды."],
	"BURROW":["Кроличья нора","Носитель сам уходит под поверхность и появляется в другом месте."],
	"REGENERATION":["Регенерация","Постепенно восстанавливает здоровье самого носителя."],
}
static var _textures := {}


static func icon(id: String) -> Texture2D:
	if id=="REGENERATION":
		return preload("res://alpha2d/assets/meadows_slice/ui/vitals/icons/health.webp")
	if id=="BURROW":
		# Temporary neutral animal-track sticker; do not shift atlas cells.
		return preload("res://alpha2d/assets/meadows_slice/ui/diary/luna/paw.webp")
	if id=="SWIM":
		# Existing neutral water-drop picture until the author approves a
		# dedicated swimming badge; never use the blank atlas cell.
		return preload("res://alpha2d/assets/meadows_slice/ui/diary/luna/water.webp")
	if id == "STAR_BRIDGE":
		return preload("res://alpha2d/assets/meadows_slice/ui/scanner/star-bridge.png")
	if _textures.has(id):
		return _textures[id]
	var index := ROWS.keys().find(id)
	if index < 0:
		return null
	var index_in_sheet := index % PER_SHEET
	var texture := AtlasTexture.new()
	@warning_ignore("integer_division")
	texture.atlas = SHEETS[index / PER_SHEET]
	@warning_ignore("integer_division")
	texture.region = Rect2((index_in_sheet % COLUMNS) * CELL, (index_in_sheet / COLUMNS) * CELL, CELL, CELL)
	texture.filter_clip = true
	_textures[id] = texture
	return texture


## Only called by the explicit Meadows review route. Other property mechanics
## are not granted by loading the art; their specimens are inspectable only.
static func review_bank() -> Dictionary:
	var instances := {}
	for id: String in ROWS:
		var implemented: bool = Runtime.supports(id)
		instances["QA_SCANNER_" + id] = {"ability_id":id,"enabled":implemented,"protected":not implemented}
	return {"instances":instances}
