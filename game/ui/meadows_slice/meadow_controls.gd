extends RefCounted

const RIDE := KEY_R
const CARRY := KEY_F
const ITEM := KEY_E
const TOOL := KEY_Q
const HACK := KEY_Z
const WHEEL := KEY_TAB
const CLEAR := KEY_X
const EYES := KEY_V
const BAG := KEY_I
const MAP := KEY_M
const ABILITY := ITEM

static func key_name(key: Key) -> String:
	return OS.get_keycode_string(key)

static func guide() -> Array:
	return [
		["W A S D", "Ходьба"], ["ЛКМ", "Идти к курсору"],
		["Shift", "Бег"], ["Пробел", "Прыжок"],
		[key_name(ITEM), "Действие / способность"],
		[key_name(CARRY), "Захват / отпустить"], [key_name(RIDE), "Сесть / слезть"],
		[key_name(EYES), "Закрыть глаза (держать)"],
		[key_name(TOOL), "Заклинание"], [key_name(HACK), "Взлом"],
		["Enter", "Окно инструмента"], ["Tab", "Выбор инструмента"],
		["1–4", "Выбор заклинания"], ["ЛКМ/ПКМ", "Синий / оранжевый портал"],
		[key_name(CLEAR), "Убрать порталы / дверь"], [key_name(BAG), "Рюкзак"],
		[key_name(MAP), "Карта"], ["Esc", "Назад / пауза"],
	]
