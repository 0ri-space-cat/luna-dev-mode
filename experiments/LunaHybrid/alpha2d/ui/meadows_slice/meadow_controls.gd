extends RefCounted

const RIDE := KEY_R
const CARRY := KEY_F
const ITEM := KEY_E
const TOOL := KEY_Q
const HACK := KEY_H # Deliberate keyboard alternative for advanced targets.
const RUN := KEY_Z
const MAGIC := KEY_SHIFT
const WHEEL := KEY_TAB
const CLEAR := KEY_X
const EYES := KEY_V
const BAG := KEY_I
const MAP := KEY_M
const ABILITY := ITEM
const MOVE_GUIDE := "WASD"

static func key_name(key: Key) -> String:
	return OS.get_keycode_string(key)

# Only the basic interaction grammar. Alternate legacy shortcuts stay
# functional, but the normal guide no longer asks players to memorize them.
static func guide() -> Array:
	return [
		[MOVE_GUIDE, "Ходьба (+ стрелки)"], ["ЛКМ", "Идти / взлом / действие"],
		["2×ЛКМ", "Бежать к точке"], ["Пробел", "Прыжок"],
		[key_name(ITEM), "Действие / взять / ехать"],
		[key_name(EYES), "Закрыть глаза (держать)"], ["ПКМ", "Шлёпнуть (E при атаке)"],
		["Shift", "Магическая стойка"], ["⇧ + ЛКМ", "Короткий / долгий каст"],
		["E·иконка", "Окно / действие прибора"], [key_name(WHEEL), "Круг инструментов"],
		["ЛКМ/E", "Синий / оранжевый портал"], ["ЛКМ·HUD", "Карта / рюкзак / выбор"],
		["Esc", "Назад / пауза"],
	]
