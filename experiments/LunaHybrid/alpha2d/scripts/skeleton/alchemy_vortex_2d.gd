extends Node2D
## A thrown field temporarily holds the same bodies in place and out of play.

const Fauna = preload("res://alpha2d/scripts/skeleton/fauna_body_2d.gd")
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Profile = preload("res://alpha2d/scripts/runtime2d/consumable_profile_2d.gd")
const RADIUS := 126.0
const CAPTURE_RADIUS := 23.0
const MAX_CAPTURED := 4

var home: Node
var center := Vector2.ZERO
var height := 0.0
var remaining := 0.0
var captured: Array[String] = []


func has_origin_support(point: Vector2, feet: float) -> bool:
	for deck: Dictionary in home._decks:
		if deck.get("safe", true) and is_equal_approx(float(deck["height"]), feet) \
				and deck["bounds"].grow(-14.0).has_point(point):
			return true
	return false


func open_at(point: Vector2, feet: float, seconds: float) -> void:
	center = point
	height = feet
	remaining = seconds
	queue_redraw()


func tick(delta: float, identities: Array[String]) -> void:
	if remaining <= 0.0 or delta <= 0.0:
		return
	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0:
		release()
		return
	if captured.size() >= MAX_CAPTURED:
		return
	for identity in identities:
		if captured.size() >= MAX_CAPTURED:
			break
		var body := home.entities.get_entity(identity) as Fauna
		if body == null or not body.visible or not body.get_parameter("alive") or not body.motion.grounded \
				or body.is_attached() or body.has_passenger() or body.body_obstacle_enabled \
				or body.sink_remaining > 0.0 or body.root_remaining > 0.0 \
				or body.record.category == "giant_axolotl" or body._current_water() != null:
			continue
		var distance := body.position.distance_to(center)
		if distance > RADIUS or not is_equal_approx(body.motion.elevation, height) \
				or home._phase_scene(body.position) != home._phase_scene(center):
			continue
		if not Body.segment_clears_walls(Vector3(center.x, center.y, height + 8.0),
				Vector3(body.position.x, body.position.y, height + 8.0), home._walls):
			continue
		if distance <= CAPTURE_RADIUS and body.motion._has_support(body.position, height, body.surfaces, true):
			captured.append(identity)
			body.set_vortex_captured(true)
		elif distance > 0.01:
			var direction := body.position.direction_to(center)
			if body._dry_landing_height(body.position + direction * 18.0, height) == height:
				body.apply_impulse(direction * minf(210.0 * delta, 85.0 * body._total_mass()))
	queue_redraw()


func release() -> void:
	for identity in captured:
		var body := home.entities.get_entity(identity) as Body
		if body != null:
			body.set_vortex_captured(false)
	captured.clear()
	remaining = 0.0
	queue_redraw()


func snapshot() -> Dictionary:
	return {} if remaining <= 0.0 else {"point": [center.x, center.y], "height": height,
		"remaining": remaining, "captured": captured.duplicate()}


func valid_snapshot(raw: Variant, bodies: Array) -> bool:
	if not raw is Dictionary:
		return false
	if raw.is_empty():
		return true
	if raw.size() != 4 or not raw.get("point") is Array or raw["point"].size() != 2 \
			or not raw.get("captured") is Array or raw["captured"].size() > MAX_CAPTURED:
		return false
	for number in [raw["point"][0], raw["point"][1], raw.get("height"), raw.get("remaining")]:
		if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)) or absf(float(number)) > 100000.0:
			return false
	if float(raw["remaining"]) <= 0.0 or float(raw["remaining"]) > Profile.VORTEX_LIMIT:
		return false
	var point := Vector2(float(raw["point"][0]), float(raw["point"][1]))
	if not has_origin_support(point, float(raw["height"])):
		return false
	var seen := {}
	for identity in raw["captured"]:
		if not identity is String or seen.has(identity):
			return false
		seen[identity] = true
		if not bodies.any(func(entry):
			return entry is Dictionary and entry.get("id") == identity and entry.get("life") is Dictionary \
				and entry["life"].get("alive") == true and entry.get("motion") is Dictionary \
				and entry["motion"].get("grounded") == true and entry.get("attachment") is Dictionary \
				and entry["attachment"].get("carrier_id") == "" and home.get_natural_fauna(identity) != null):
			return false
	return true


func restore(raw: Dictionary) -> void:
	release()
	if raw.is_empty():
		return
	open_at(Vector2(float(raw["point"][0]), float(raw["point"][1])), float(raw["height"]), float(raw["remaining"]))
	for identity in raw["captured"]:
		var body := home.entities.get_entity(identity) as Fauna
		if body != null:
			captured.append(identity)
			body.set_vortex_captured(true)


func _draw() -> void:
	if remaining <= 0.0:
		return
	var point := center - Vector2(0, height)
	draw_circle(point, 19.0, Color("171327"))
	for ring in range(3):
		var start := float(ring) * 2.1 + remaining * 0.8
		draw_arc(point, 23.0 + ring * 8.0, start, start + 4.5, 26, Color("9273c4"), 2.0, true)
