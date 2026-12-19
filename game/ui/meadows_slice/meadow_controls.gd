extends RefCounted

const HACK := KEY_TAB
const RIDE := KEY_R
const CARRY := KEY_F
const ITEM := KEY_E
const TOOL := KEY_Q
const EYES := KEY_V
const BAG := KEY_I
const MAP := KEY_M

static func key_name(key: Key) -> String:
	return OS.get_keycode_string(key)

static func guide() -> Array:
	return [
		["W A S D", "Ходьба"], ["Shift", "Бег"],
		["Пробел", "Прыжок"], ["ЛКМ", "Действие курсором"],
		["Enter", "Окно инструмента"], [key_name(HACK), "Взлом"],
		[key_name(ITEM), "Использовать предмет"], [key_name(TOOL), "Применить инструмент"],
		[key_name(RIDE), "Сесть / слезть"], [key_name(CARRY), "Взять / отпустить"],
		[key_name(BAG), "Рюкзак"], [key_name(MAP), "Карта"],
		[key_name(EYES), "Закрыть глаза"],
	]
