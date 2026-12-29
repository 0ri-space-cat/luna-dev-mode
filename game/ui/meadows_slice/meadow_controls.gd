extends RefCounted

const RIDE := KEY_R
const CARRY := KEY_F
const ITEM := KEY_E
const TOOL := KEY_Q
const EYES := KEY_V
const BAG := KEY_I
const MAP := KEY_M
const ABILITY := KEY_G

static func key_name(key: Key) -> String:
	return OS.get_keycode_string(key)

static func guide() -> Array:
	return [
		["W A S D", "Ходьба"], ["Shift", "Бег"],
		["Пробел", "Прыжок"], ["ЛКМ", "Цель / идти"], ["ПКМ", "Идти / 2-й портал"],
		["Enter", "Окно инструмента"],
		[key_name(ITEM), "Использовать"], [key_name(TOOL), "Заклинание / инструмент"],
		[key_name(RIDE), "Сесть / слезть"], [key_name(CARRY), "Взять / отпустить"],
		[key_name(BAG), "Рюкзак"], [key_name(MAP), "Карта"],
		[key_name(EYES), "Закрыть глаза (удерживать)"],
	]
