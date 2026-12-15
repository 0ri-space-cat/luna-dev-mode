extends Node
## Alpha bridge to the canonical recipe table and ordinary backpack drinks.
signal prepared
const Recipes = preload("res://scripts/runtime2d/alchemy_recipes_2d.gd")
const HEALING := "ALC-R12"
const VIAL = preload("res://assets/meadows_slice/ui/inventory/items/potion.webp")
const CHOICES := [
	{"id":"Eterna","label":"Этерна","motif":"heart","ink":"#d9609d"},
	{"id":"Flora","label":"Флора","motif":"leaf","ink":"#31a77c"},
	{"id":"Lumo","label":"Люмо","motif":"spark","ink":"#d89739"},
	{"id":"Tempo","label":"Темпо","motif":"clock","ink":"#6c70bc"},
]
var view: Node
var panel: Control
var learned := {}
var _mix: Tween
var _serial := 0


func present() -> void:
	var entries: Array[Dictionary] = []
	entries.assign(CHOICES)
	panel.present(entries)


func refresh(elements: Array[String]) -> void:
	var recipe := Recipes.resolve(elements)
	var known := _is_live_recipe(elements,recipe)
	panel.set_result(Recipes.NAMES[recipe] if known else "",VIAL if known else null,known)
	panel.set_note("Лечит и постепенно восстанавливает здоровье" if known else 		("Нужна Этерна" if not elements.is_empty() and "Eterna" not in elements else ("Не сочетаются" if not elements.is_empty() and recipe.is_empty() else "")))


func _is_live_recipe(elements: Array[String], recipe: String) -> bool:
	return recipe == HEALING and elements.all(func(key): return CHOICES.any(func(e): return e.id == key))


func _free_slot() -> int:
	for i: int in view.hud.items.size():
		if view.backpack.slot_solid(i) and view.backpack.items[i].is_empty():
			return i
	return -1


func request(elements: Array[String]) -> void:
	if not held() or _mix != null or not panel.visible or elements != panel._picks \
			or not _is_live_recipe(elements,Recipes.resolve(elements)):
		return
	if _free_slot() < 0:
		panel.set_note("Рюкзак полон")
		return
	if view.entities.count_live() >= view._entity_limit():
		panel.set_note("На поляне тесно")
		return
	panel.set_mixing(true)
	_mix = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_mix.tween_method(panel.set_brew_progress,0.0,1.0,.62)
	_mix.tween_callback(_finish.bind(HEALING))


func held() -> bool:
	return is_instance_valid(view.actor) and view.hud.active_tool() == "mia-lab" and view.tool_is_carried("mia-lab")


func cancel() -> void:
	if _mix != null:
		_mix.kill()
		_mix = null
	panel.set_mixing(false)


func _finish(recipe: String) -> void:
	_mix = null
	panel.set_mixing(false)
	if not panel.visible or not held(): return
	var slot := _free_slot()
	if slot < 0:
		panel.set_note("Рюкзак полон")
		return
	var id := "BREWED_VIAL_%d" % (_serial+1)
	var drink: Node = view.create_meadow_consumable(id,recipe,view.actor.position,0.0,slot)
	if drink == null:
		panel.set_note("Не получилось")
		return
	_serial += 1
	learned[recipe] = true
	view.hud.bag_open = true
	view.hud.slot_selected = slot
	prepared.emit()
