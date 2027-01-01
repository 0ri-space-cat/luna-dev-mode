extends RefCounted
## Catalogue rows are UI snapshots, never script bindings. Selectors contain only
## a species, a scope, and (for one member) a stable entity ID. Resolve at use time.
## "world" visits the live registry; an unloaded location is not simulated here.

const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const NAMES := {
	"player": ["Луна", "", "", "Луна"],
	"fox": ["Лисичка", "Все лисички в Этернии", "Все лисички на экране", "Одна лисичка"],
	"turtle": ["Черепашка", "Все черепашки в Этернии", "Все черепашки на экране", "Одна черепашка"],
	"cat": ["Кошка", "Все кошки в Этернии", "Все кошки на экране", "Одна кошка"],
}
# Always available in the authored Notebook: a featured local species and the
# species the existing Cat Apocalypse command creates. QA species stay opt-in.
const NOTEBOOK_SPECIES := ["player", "fox", "cat"]


static func _body(view: Node, id: String) -> Body:
	if not is_instance_valid(view) or id.is_empty():
		return null
	var body := view.entities.get_entity(id) as Body
	if not is_instance_valid(body) or body.is_queued_for_deletion() or body.record == null or body.stowed:
		return null
	return body


static func species_of(view: Node, id: String) -> String:
	var body := _body(view, id)
	return body.record.category if body != null else ""


static func _in_current_area(view: Node, body: Body) -> bool:
	var actor := view.actor as Body
	if not is_instance_valid(actor):
		return false
	var area := actor.get_world_location_id()
	return not area.is_empty() and body.get_world_location_id() == area


static func _visible_for_pick(view: Node, body: Body) -> bool:
	if not body.is_visible_in_tree() or not view.is_inside_tree():
		return false
	var visible := view.get_viewport().get_visible_rect()
	if view.has_method("_visual_for_target"):
		var art := view.call("_visual_for_target", body.entity_id) as Sprite2D
		if is_instance_valid(art) and art.texture != null and art.is_visible_in_tree():
			return visible.intersects(art.get_global_transform_with_canvas() * art.get_rect())
		# The active hero can be drawn outside its physics body in some scenes.
		# For anything else with a scene-specific hit test, missing art means
		# the player could not click it even if the body is geometrically here.
		if body != view.actor:
			return false
	return visible.has_point(body.get_global_transform_with_canvas().origin)


static func candidates(view: Node, species: String, scope := "world", accept := Callable()) -> Array[String]:
	var ids: Array[String] = []
	if not is_instance_valid(view) or species.is_empty() or scope not in ["world", "screen", "one"]:
		return ids
	for id: String in view.entities.list_ids():
		var body := _body(view, id)
		if body == null or body.record.category != species:
			continue
		if scope != "world" and not _in_current_area(view, body):
			continue
		if scope == "one" and not _visible_for_pick(view, body):
			continue
		if not accept.is_valid() or bool(accept.call(id)):
			ids.append(id)
	return ids


static func matches(view: Node, selector: Dictionary, id: String, accept := Callable()) -> bool:
	var body := _body(view, id)
	if body == null:
		return false
	var species := str(selector.get("species", ""))
	if species.is_empty() or body.record.category != species:
		return false
	match str(selector.get("scope", "")):
		"one":
			if id != str(selector.get("id", "")):
				return false
		"screen":
			if not _in_current_area(view, body):
				return false
		"world":
			pass
		_:
			return false
	return not accept.is_valid() or bool(accept.call(id))


static func resolve(view: Node, selector: Dictionary, accept := Callable()) -> Array[String]:
	var scope := str(selector.get("scope", ""))
	var ids: Array[String] = []
	if scope == "one":
		var id := str(selector.get("id", ""))
		if matches(view, selector, id, accept):
			ids.append(id)
		return ids
	if scope not in ["screen", "world"]:
		return ids
	return candidates(view, str(selector.get("species", "")), scope, accept)


static func _names(view: Node, species: String, sample := "") -> Array:
	if species == "player" and is_instance_valid(view) and is_instance_valid(view.actor) and view.actor.record != null:
		var hero: String = view.actor.record.display_name
		return [hero, "", "", hero]
	if NAMES.has(species):
		return NAMES[species]
	var single := sample if not sample.is_empty() else "Существо"
	return [single, "В Этернии · " + single, "На экране · " + single, "Выбрать · " + single]


static func catalog(view: Node, kind := "creatures", accept := Callable()) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not is_instance_valid(view) or kind not in ["creatures", "objects"]:
		return result
	var groups: Dictionary = {}
	if kind == "creatures":
		for species in NOTEBOOK_SPECIES:
			if not view.species_available(species): continue
			groups[species] = {"ids": [], "sample": ""}
	for id: String in view.entities.list_ids():
		var body := _body(view, id)
		if body == null or (accept.is_valid() and not bool(accept.call(id))):
			continue
		var species: String = body.record.category
		var creature: bool = NAMES.has(species) or body.record.has_role("CREATURE")
		if creature != (kind == "creatures"):
			continue
		# Objects are offered as real instances, not as phantom species or a
		# global "all food" command. Two foods sharing a category remain distinct.
		var group := species if creature else id
		if not groups.has(group):
			groups[group] = {"ids": [], "sample": body.record.display_name, "species": species}
		groups[group].ids.append(id)
	for group: String in groups:
		var data: Dictionary = groups[group]
		var species: String = data.get("species", group)
		var names := _names(view, species, data.sample)
		var one: Array[String] = []
		for id: String in data.ids:
			var body := _body(view, id)
			if body != null and _in_current_area(view, body) and _visible_for_pick(view, body):
				one.append(id)
		result.append({
			"species": species, "name": names[0], "all": names[1] if kind == "creatures" else "",
			"local": names[2] if kind == "creatures" else "", "pick": names[3],
			"one": one, "ids": data.ids,
		})
	return result


static func label(view: Node, selector: Dictionary) -> String:
	var species := str(selector.get("species", ""))
	var scope := str(selector.get("scope", ""))
	if scope == "one":
		var body := _body(view, str(selector.get("id", "")))
		if body != null and body.record.category == species:
			return body.record.display_name
	var ids := candidates(view, species)
	var sample := ""
	if not ids.is_empty():
		sample = _body(view, ids[0]).record.display_name
	var names := _names(view, species, sample)
	return names[1] if scope == "world" else (names[2] if scope == "screen" else names[0])
