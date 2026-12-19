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
		["W A S D", "Движение"], ["Shift", "Бег"],
		["Пробел", "Прыжок"], [key_name(RIDE), "Сесть / слезть"],
		[key_name(CARRY), "Взять / отпустить"], [key_name(HACK), "Взлом"],
		[key_name(TOOL), "Применить инструмент"], ["Enter", "Окно инструмента"],
		[key_name(ITEM), "Использовать предмет"], ["ЛКМ", "Действие курсором"],
		[key_name(BAG), "Рюкзак"], [key_name(MAP), "Карта"],
		["1 — 4", "Выбор стихии"], [key_name(EYES), "Закрыть глаза"],
	]
