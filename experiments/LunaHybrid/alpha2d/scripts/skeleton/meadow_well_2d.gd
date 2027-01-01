extends Node2D
## RE67: one ordinary well, one authoritative traveler and visual time echoes.
## A recorded path never restores or duplicates world entities or inventory.
const Meadows = preload("res://alpha2d/scripts/skeleton/meadows_layout.gd")
const Profiles = preload("res://alpha2d/scripts/skeleton/hero_profile_2d.gd")
const Access = preload("res://alpha2d/scripts/runtime2d/access_state_2d.gd")
const TRIGGER := Vector2(1320, 735)
const APPEAR := Vector2(1360, 735)
const WELL := Rect2(1292, 1052, 96, 96)
const BOTTOM := -24.0
const CENTER := Vector2(1340, 1100)
const APPROACH := Vector2(1340, 1026)
const RETURN_POINTS := [APPEAR, Vector2(1360, 702), Vector2(1320, 700), Vector2(1280, 735)]
const EXIT_POINTS := [APPROACH, Vector2(1268, 1100), Vector2(1415, 1100), Vector2(1340, 1172),
	Vector2(1340, 970), Vector2(1285, 970), Vector2(1400, 970)]
const AREA := Rect2(1195, 585, 300, 625)
# Outside the former ground, overlapping the existing meadow by 30px.
const GROUND := [Rect2(1240, 1000, 205, 52), Rect2(1240, 1052, 52, 96),
	Rect2(1388, 1052, 57, 96), Rect2(1240, 1148, 205, 42)]
const FLOOR := {"bounds": WELL, "height": BOTTOM}
# Dedicated elevation mask: a low rim must not share distant tall walls.
const RIM_LAYER := 524288
const RIM := [
	{"bounds": Rect2(1286, 1046, 108, 6), "height": 12.0, "layer": RIM_LAYER},
	{"bounds": Rect2(1286, 1148, 108, 6), "height": 12.0, "layer": RIM_LAYER},
	{"bounds": Rect2(1286, 1052, 6, 96), "height": 12.0, "layer": RIM_LAYER},
	{"bounds": Rect2(1388, 1052, 6, 96), "height": 12.0, "layer": RIM_LAYER},
]
const WINDOW := 90.0
const SAMPLE := 0.25
const LIMIT := 362
const RIPPLE := 0.85
const WARNING := "Не прыгай в колодец!"
const START := {"seed": 67, "stage": "unseen", "elapsed": 0.0, "replay": 0.0,
	"trail": [], "profile": "", "tint": [1.0, 1.0, 1.0, 1.0],
	"scale": 1.0, "wand": "", "armed": false, "outcome": ""}

var home: Node
var state := START.duplicate(true)


func mount(world: Node) -> void:
	home = world
	z_index = 1
	queue_redraw()


func snapshot() -> Dictionary:
	return state.duplicate(true)


static func _number(value: Variant, low: float, high: float) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) \
		and float(value) >= low and float(value) <= high


static func valid_snapshot(raw: Variant) -> bool:
	if not raw is Dictionary or raw.size() != START.size() or not _number(raw.get("seed"), 67, 67):
		return false
	for key in START:
		if not raw.has(key):
			return false
	var stage: Variant = raw.get("stage")
	if stage not in ["unseen", "open", "replay", "ripple", "closed"]:
		return false
	if not _number(raw.get("elapsed"), 0.0, WINDOW) or not _number(raw.get("replay"), 0.0, WINDOW):
		return false
	if not raw.get("armed") is bool or not _number(raw.get("scale"), 0.1, 10.0):
		return false
	var tint: Variant = raw.get("tint")
	if not tint is Array or tint.size() != 4:
		return false
	for channel in tint:
		if not _number(channel, 0.0, 1.0):
			return false
	var trail: Variant = raw.get("trail")
	if not trail is Array or trail.size() > LIMIT:
		return false
	var previous := -1.0
	for sample in trail:
		if not sample is Array or sample.size() not in [5, 10]:
			return false
		if not _number(sample[0], 0.0, float(raw["elapsed"])) or float(sample[0]) <= previous \
				or not _number(sample[1], AREA.position.x, AREA.end.x) \
				or not _number(sample[2], AREA.position.y, AREA.end.y) \
				or not _number(sample[3], -96.0, 1000.0) or not _number(sample[4], 0.1, 10.0):
			return false
		if sample.size() == 10:
			for channel in range(5, 9):
				if not _number(sample[channel], 0.0, 1.0):
					return false
			if not _valid_wand(sample[9]):
				return false
		previous = float(sample[0])
	if stage in ["open", "replay"]:
		if trail.is_empty() or float(trail[0][0]) != 0.0 or raw.get("profile") not in Profiles.ORDER \
				or not _valid_wand(raw.get("wand")) or raw.get("outcome") != "":
			return false
		if stage == "open" and float(raw["replay"]) != 0.0:
			return false
		if stage == "replay":
			var last: Array = trail.back()
			if raw["armed"] or float(raw["replay"]) > float(last[0]) or trail.size() < 2 \
					or not WELL.has_point(Vector2(last[1], last[2])) or not is_equal_approx(float(last[3]), BOTTOM):
				return false
	else:
		if not trail.is_empty() or raw["armed"]:
			return false
		if stage == "unseen" and (float(raw["elapsed"]) != 0.0 or float(raw["replay"]) != 0.0
				or raw.get("profile") != "" or raw.get("wand") != "" or raw.get("outcome") != ""):
			return false
		if stage in ["ripple", "closed"] and raw.get("outcome") not in ["followed", "declined"]:
			return false
		if stage == "ripple" and float(raw["replay"]) > RIPPLE:
			return false
	return true


static func _valid_wand(value: Variant) -> bool:
	return value in ["", Access.ORDINARY, Access.PLAYFUL, Access.DEVELOPER]


func _wand_appearance() -> String:
	return home.access.wand_mode if home.projection.carried else ""


func restore(raw: Dictionary) -> void:
	state = raw.duplicate(true)
	queue_redraw()


func _eligible() -> bool:
	return home.actor != null and home.active_luna_body() == home.actor \
		and home.actor.get_parameter("alive") and not home.actor.is_attached()


func _local() -> bool:
	return AREA.has_point(home.actor.position) and home._entity_location(home.actor.position) == Meadows.LOCATION_ID


func _begin() -> void:
	state = START.duplicate(true)
	state["stage"] = "open"
	state["profile"] = home.hero_profile.active
	state["wand"] = _wand_appearance()
	state["scale"] = home.actor.body_size
	var tint: Color = home.actor.get_parameter("color")
	state["tint"] = [tint.r, tint.g, tint.b, tint.a]
	_record()
	queue_redraw()


func _record() -> void:
	var trail: Array = state["trail"]
	var time: float = state["elapsed"]
	if not trail.is_empty() and time <= float(trail.back()[0]):
		return
	if trail.size() >= LIMIT:
		return
	var point: Vector2 = home.actor.position
	var height: float = home.actor.motion.elevation
	var size: float = home.actor.body_size
	if not AREA.has_point(point) or not _number(height, -96.0, 1000.0) or not _number(size, 0.1, 10.0):
		return
	var tint: Color = home.actor.get_parameter("color")
	trail.append([time, point.x, point.y, height, size, tint.r, tint.g, tint.b, tint.a, _wand_appearance()])


# Called only after the actual player input successfully started a jump.
func note_jump() -> void:
	if state["stage"] == "open" and _eligible() and _local() \
			and home.actor.position.distance_to(CENTER) <= 120.0 \
			and home.actor.motion.elevation >= 0.0:
		state["armed"] = true


# Non-physical moves can never finish a jump lease. A local teleport can
# still be recorded as a discontinuity; leaving the region closes the role.
# Hosted scenes pause the ordinary map, so this transition cannot wait for
# tick(). Prepare a detached snapshot without mutating the live episode:
# the caller publishes it only after committing the guest departure.
static func guest_departure(raw: Dictionary) -> Dictionary:
	var next := raw.duplicate(true)
	next["armed"] = false
	if next["stage"] in ["open", "replay"]:
		next["outcome"] = "followed" if next["stage"] == "replay" else "declined"
		next["stage"] = "ripple"
		next["trail"] = []
		next["replay"] = 0.0
	return next


func on_travel(point: Vector2, address: String) -> void:
	state["armed"] = false
	if state["stage"] in ["open", "replay"] and (address != Meadows.LOCATION_ID or not AREA.has_point(point)):
		_finish("followed" if state["stage"] == "replay" else "declined", true)


func tick(delta: float) -> void:
	if delta <= 0.0 or home.actor == null:
		return
	var player = home.actor
	match state["stage"]:
		"unseen":
			if player.position.distance_to(TRIGGER) <= 52.0 and player.motion.grounded \
					and is_zero_approx(player.motion.elevation) and _eligible() and _local():
				_begin()
		"open":
			if not _eligible() or not _local() or home.hero_profile.active != state["profile"]:
				_finish("declined", true)
				return
			state["elapsed"] = minf(WINDOW, float(state["elapsed"]) + delta)
			var trail: Array = state["trail"]
			if trail.is_empty() or float(state["elapsed"]) - float(trail.back()[0]) >= SAMPLE:
				_record()
			if state["armed"] and player.motion.grounded:
				state["armed"] = false
				if WELL.has_point(player.position) and is_equal_approx(player.motion.elevation, BOTTOM):
					_record()
					if _close_loop():
						return
					_finish("declined", true)
					return
			if float(state["elapsed"]) >= WINDOW:
				_finish("declined", true)
		"replay":
			var trail: Array = state["trail"]
			if not _eligible() or not _local() or home.hero_profile.active != state["profile"]:
				_finish("followed", true)
				return
			state["replay"] = minf(float(trail.back()[0]), float(state["replay"]) + delta)
			if float(state["replay"]) >= float(trail.back()[0]):
				_finish("followed", player.position.distance_to(CENTER) > 85.0)
		"ripple":
			state["replay"] = minf(RIPPLE, float(state["replay"]) + delta)
			if float(state["replay"]) >= RIPPLE:
				state["stage"] = "closed"
	queue_redraw()


func _close_loop() -> bool:
	for point: Vector2 in RETURN_POINTS:
		if not home._ordinary_arrival_is_safe(Meadows.LOCATION_ID, point):
			continue
		home._move_home_travelers(point, Meadows.LOCATION_ID)
		state["stage"] = "replay"
		state["replay"] = 0.0
		state["armed"] = false
		home.get_node("Interface/SaveNotice").text = "Луна: " + WARNING
		queue_redraw()
		return true
	return false


func _finish(outcome: String, ripple: bool) -> void:
	state["stage"] = "ripple" if ripple else "closed"
	state["outcome"] = outcome
	state["trail"] = []
	state["armed"] = false
	state["replay"] = 0.0
	queue_redraw()


func action() -> String:
	var point: Vector2 = home.actor.position
	if point.distance_to(CENTER) > 85.0 or not home.actor.motion.grounded or not _eligible():
		return ""
	if WELL.has_point(point) and is_equal_approx(home.actor.motion.elevation, BOTTOM):
		return "Подняться из колодца"
	if point.distance_to(CENTER) <= 85.0 and is_zero_approx(home.actor.motion.elevation):
		return "Заглянуть в колодец"
	return ""


func interact() -> bool:
	match action():
		"Заглянуть в колодец":
			home.get_node("Interface/SaveNotice").text = "Старый каменный колодец."
			return true
		"Подняться из колодца":
			for point: Vector2 in EXIT_POINTS:
				if home._ordinary_arrival_is_safe(Meadows.LOCATION_ID, point):
					home._move_home_travelers(point, Meadows.LOCATION_ID)
					return true
	return false


func draw_geometry(canvas: Node2D) -> void:
	# Draw the well behind real bodies. Only the temporal echo is an overlay.
	canvas.draw_rect(WELL, Color("454957"))
	canvas.draw_rect(WELL.grow(-6), Color("555d6d"))
	canvas.draw_rect(WELL.grow(-14), Color("374653"))
	canvas.draw_rect(WELL.grow(6), Color("b0a796"), false, 6.0)
	canvas.draw_line(WELL.position + Vector2(8, 7), WELL.position + Vector2(8, 84), Color("c1a17f"), 3.0)
	canvas.draw_line(WELL.position + Vector2(19, 7), WELL.position + Vector2(19, 84), Color("c1a17f"), 3.0)
	for y in range(12, 85, 13):
		canvas.draw_line(WELL.position + Vector2(8, y), WELL.position + Vector2(19, y), Color("c1a17f"), 2.0)


func _draw() -> void:
	if home == null or not is_instance_valid(home.actor):
		return
	if state["stage"] == "open":
		var time: float = state["elapsed"]
		if time <= 4.6:
			var foot := APPEAR.lerp(Vector2(1360, 985), smoothstep(1.7, 4.6, time))
			foot.y -= 86.0 * (1.0 - smoothstep(0.0, 0.7, time))
			_draw_echo(foot, float(state["scale"]), state["tint"], state["wand"], 0.82)
			if time >= 0.65 and time <= 2.5:
				_draw_warning(foot)
	elif state["stage"] == "replay":
		var trail: Array = state["trail"]
		var index := 0
		var time: float = state["replay"]
		while index + 1 < trail.size() and float(trail[index + 1][0]) <= time:
			index += 1
		var first: Array = trail[index]
		var second: Array = trail[mini(index + 1, trail.size() - 1)]
		var fraction := clampf((time - float(first[0])) / maxf(0.001, float(second[0]) - float(first[0])), 0.0, 1.0)
		var a := Vector2(first[1], float(first[2]) - float(first[3]))
		var b := Vector2(second[1], float(second[2]) - float(second[3]))
		# Do not invent a walk across space when the recorded traveler warped.
		if a.distance_to(b) > 180.0:
			fraction = 0.0
		var tint: Array = first.slice(5, 9) if first.size() == 10 else state["tint"]
		var wand: String = first[9] if first.size() == 10 else state["wand"]
		_draw_echo(a.lerp(b, fraction), lerpf(float(first[4]), float(second[4]), fraction), tint, wand, 0.48)
		if time <= 2.5:
			_draw_warning(home.actor.position - Vector2(0, home.actor.motion.elevation))
	elif state["stage"] == "ripple":
		var amount := float(state["replay"]) / RIPPLE
		var point: Vector2 = home.actor.position - Vector2(0, home.actor.motion.elevation)
		for index in 3:
			draw_arc(point, 12.0 + index * 9.0 + amount * 38.0, 0, TAU, 28,
				Color(0.78, 0.68, 0.94, 0.5 * (1.0 - amount)), 2.0, true)


func _draw_echo(foot: Vector2, scale_factor: float, tint: Array, wand: String, opacity: float) -> void:
	var vertices := PackedVector2Array()
	for vertex: Vector2 in home.actor._marker.polygon:
		vertices.append(foot + vertex * scale_factor)
	draw_colored_polygon(vertices, Color(tint[0], tint[1], tint[2], opacity * float(tint[3])))
	if wand.is_empty():
		return
	var wand_color := Color("f1d8ae") if wand == Access.ORDINARY else Color("c5a6ec")
	wand_color.a = opacity
	draw_line(foot + Vector2(7, -13) * scale_factor, foot + Vector2(20, -23) * scale_factor,
		wand_color, 2.0, true)


func _draw_warning(foot: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(WARNING, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x
	draw_string(font, foot + Vector2(-width * 0.5, -54), WARNING,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("fff1d8"))
