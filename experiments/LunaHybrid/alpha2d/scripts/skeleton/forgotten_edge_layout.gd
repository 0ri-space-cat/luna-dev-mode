extends RefCounted
## Chapter VIII. Separate L4 geography; no overlap with L0.
const ID := "ET_FORGOTTEN_EDGE"
const SERVICE := "ET_FORGOTTEN_SERVICE"
const BANK := "ET_WATERFALL_HIDDEN_BANK"
const REFUGE := "ET_PROTO_LUNA_REFUGE"
const D0 := Rect2(3200, 1015, 180, 175)
const D1 := Rect2(3430, 940, 190, 160)
const D2 := Rect2(3340, 1055, 265, 205)
const D3 := Rect2(3570, 1060, 250, 210)
const D4 := Rect2(3620, 1230, 185, 100)
const D4_DESK := Rect2(3620, 1390, 185, 100)
const D8 := Rect2(3315, 1230, 285, 250)
const D5_TRAIL := Rect2(3780, 1080, 225, 120)
const D5 := Rect2(3970, 1045, 140, 155)
# Q22 now lies north of the existing crystal cavern, in the waterfall region.
# Keep the old D5 as an ordinary dead end and preserve the old address IDs.
const REFUGE_OFFSET := Vector2(-1110, -1115)
const LEGACY_D6 := Rect2(4330, 1045, 165, 155)
const LEGACY_D7 := Rect2(4430, 1170, 160, 155)
const REFUGE_APPROACH := Rect2(2860, -70, 140, 155)
const REFUGE_PATH := Rect2(2875, 65, 110, 260)
const D6 := Rect2(3220, -70, 165, 155)
const D7 := Rect2(3320, 55, 160, 155)
const LEGACY_GROUND := [D0, D1, D2, D3, D4, D4_DESK, D8, D5_TRAIL, D5, LEGACY_D6, LEGACY_D7]
const GROUND := [D0, D1, D2, D3, D4, D4_DESK, D8, D5_TRAIL, D5, REFUGE_PATH, REFUGE_APPROACH, D6, D7]
const R07 := {"bounds": Rect2(2970, 1060, 250, 55), "height": 0.0, "safe": false, "feature_id": "BRIDGE_CAMERA_COAST_EDGE"}
const R07_RETREAT := Rect2(2966, 1052, 87, 90)
const R07_LOWER := {"bounds": R07_RETREAT, "height": -24.0, "safe": false}
const R07_STEPS := [
	{"bounds": Rect2(3002, 1101, 38, 31), "height": -18.0, "walk_up": true, "safe": false},
	{"bounds": Rect2(2987, 1101, 34, 31), "height": -12.0, "walk_up": true, "safe": false},
	{"bounds": Rect2(2972, 1101, 34, 31), "height": -6.0, "walk_up": true, "safe": false},
	{"bounds": Rect2(2945, 1101, 46, 31), "height": 0.0, "walk_up": true, "safe": false},
]
const REFUGE_RUNE_SOURCE := "GAME_MODE WINDOWED"
const Runes = preload("res://alpha2d/scripts/runtime2d/latin_runes_2d.gd")
const LEGACY_BRIDGE := Rect2(4090, 1080, 260, 65)
const BRIDGE := {"bounds": Rect2(2980, -35, 260, 65), "height": 0.0, "safe": false, "feature_id": "BRIDGE_III_FORGOTTEN"}
const CYCLE_SPAN := {"bounds": Rect2(3670, 1310, 85, 100), "height": 0.0, "safe": false}
# The rock outside the collapsing span is stable in either phase. Its treads
# return to the entrance without giving a second route to the Time Button.
const CYCLE_RETREAT := Rect2(3756, 1316, 49, 60)
const CYCLE_RETREAT_STEPS := [
	{"bounds": CYCLE_RETREAT, "height": -18.0, "walk_up": true, "draw_default": false},
	{"bounds": Rect2(3756, 1310, 49, 35), "height": -12.0, "walk_up": true, "draw_default": false},
	{"bounds": Rect2(3756, 1300, 49, 33), "height": -6.0, "walk_up": true, "draw_default": false},
	{"bounds": Rect2(3756, 1299, 49, 31), "height": 0.0, "walk_up": true, "draw_default": false},
]
const LEGACY_LOWER := Rect2(4075, 1130, 260, 100)
const LEGACY_WATER := Rect2(4100, 1045, 230, 85)
const LOWER := {"bounds": Rect2(2965, 15, 260, 100), "height": -48.0}
const WATER := Rect2(2990, -70, 230, 85)
const LEGACY_LOWER_STEPS := [
	{"bounds": Rect2(3970, 1145, 75, 90), "height": -6.0, "walk_up": true},
	{"bounds": Rect2(3990, 1160, 75, 90), "height": -12.0, "walk_up": true},
	{"bounds": Rect2(4010, 1180, 75, 70), "height": -18.0, "walk_up": true},
	{"bounds": Rect2(4030, 1190, 75, 70), "height": -24.0, "walk_up": true},
	{"bounds": Rect2(4050, 1200, 75, 70), "height": -30.0, "walk_up": true},
	{"bounds": Rect2(4070, 1200, 75, 70), "height": -36.0, "walk_up": true},
	{"bounds": Rect2(4090, 1180, 75, 70), "height": -42.0, "walk_up": true},
]
const LOWER_STEPS := [
	{"bounds": Rect2(2860, 30, 75, 90), "height": -6.0, "walk_up": true},
	{"bounds": Rect2(2880, 45, 75, 90), "height": -12.0, "walk_up": true},
	{"bounds": Rect2(2900, 65, 75, 70), "height": -18.0, "walk_up": true},
	{"bounds": Rect2(2920, 75, 75, 70), "height": -24.0, "walk_up": true},
	{"bounds": Rect2(2940, 85, 75, 70), "height": -30.0, "walk_up": true},
	{"bounds": Rect2(2960, 85, 75, 70), "height": -36.0, "walk_up": true},
	{"bounds": Rect2(2980, 65, 75, 70), "height": -42.0, "walk_up": true},
]
const ENTRY := Vector2(3480, 995)
const FALL_ENTRY := Vector2(3400, 1140)
const RETURN := Vector2(3235, 1145)
const COAST_RETURN := Vector2(2900, 1085)
const DESK := Vector2(3710, 1440)
const LEGACY_NOTE := Vector2(4520, 1260)
const NOTE := Vector2(3410, 145)
# Working D2 site, distinct from the relocated main refuge.
const ONI_RECORD := Vector2(3520, 1180)
const PORTAL_MOUTH_RADIUS := 18.0
const PORTAL_A := Vector2(3360, 1310)
const PORTAL_B := Vector2(3545, 1410)
const PORTAL_A_EXIT := Vector2(3395, 1310)
const PORTAL_B_EXIT := Vector2(3510, 1410)
const WORKSHOP_CONTROL := Vector2(3410, 1380)
const WORKSHOP_LAUNCH := Vector2(3458, 1382)
const WORKSHOP_PITCH := PI * 0.345
const WORKSHOP_DROP := {"bounds": Rect2(3320, 1245, 75, 47), "height": 54.0}
const WORKSHOP_SHELF := {"bounds": Rect2(3490, 1350, 90, 65), "height": 28.0}
const WORKSHOP_DECKS := [WORKSHOP_DROP, WORKSHOP_SHELF]
const PORTAL_GUN := Vector2(3550, 1382)
const WORKSHOP_REAIM := "Направить выход к полке"
const WORKSHOP_RESET := "Вернуть напольный выход"

const CYCLE_SECONDS := 72.0
const INTACT_SECONDS := 60.0
const WARNING_SECONDS := 3.0


static func legacy_refuge_point(point: Vector2) -> bool:
	if D5.has_point(point) or LEGACY_D6.has_point(point) or LEGACY_D7.has_point(point) or LEGACY_BRIDGE.has_point(point) or LEGACY_LOWER.has_point(point) or LEGACY_WATER.has_point(point):
		return true
	for surface in LEGACY_LOWER_STEPS:
		if surface["bounds"].has_point(point):
			return true
	return false


static func address(point: Vector2) -> String:
	if D7.has_point(point):
		return REFUGE
	if D6.has_point(point):
		return BANK
	if REFUGE_PATH.has_point(point) or REFUGE_APPROACH.has_point(point) or BRIDGE["bounds"].has_point(point) or LOWER["bounds"].has_point(point) or WATER.has_point(point):
		return "ET_WATERFALL_VALLEY"
	for surface in LOWER_STEPS:
		if surface["bounds"].has_point(point):
			return "ET_WATERFALL_VALLEY"
	if D4.has_point(point) or D4_DESK.has_point(point) or CYCLE_SPAN["bounds"].has_point(point) or CYCLE_RETREAT.has_point(point):
		return SERVICE
	for region in [D0, D1, D2, D3, D4, D4_DESK, D8, D5_TRAIL, D5]:
		if region.has_point(point):
			return ID
	if R07["bounds"].has_point(point) and point.x >= 2990.0:
		return ID
	return ""


static func address_v18(point: Vector2) -> String:
	if LEGACY_D7.has_point(point):
		return REFUGE
	if LEGACY_D6.has_point(point):
		return BANK
	if D4.has_point(point) or D4_DESK.has_point(point) or CYCLE_SPAN["bounds"].has_point(point):
		return SERVICE
	for region in LEGACY_GROUND:
		if region.has_point(point):
			return ID
	if LEGACY_BRIDGE.has_point(point) or LEGACY_LOWER.has_point(point) or LEGACY_WATER.has_point(point):
		return ID
	for surface in LEGACY_LOWER_STEPS:
		if surface["bounds"].has_point(point):
			return ID
	if R07["bounds"].has_point(point) and point.x >= 2990.0:
		return ID
	return ""


static func collapse_progress(elapsed: float) -> float:
	return clampf((elapsed - (INTACT_SECONDS - WARNING_SECONDS)) / WARNING_SECONDS, 0.0, 1.0)


static func draw_on(canvas: Node2D, elapsed: float, time_owned: bool, portal_owned: bool, workshop_aimed: bool,
		span_height: float, span_exposed: bool, refuge_runes: String = "") -> void:
	var font := ThemeDB.fallback_font
	for region in GROUND:
		canvas.draw_rect(region, Color("827b9c"))
		canvas.draw_rect(region.grow(-4), Color("b4a9c9"), false, 1.5)
	# The visible bottom of the coastal gap and its stairs have actual support.
	var retreat_view := Rect2(R07_RETREAT.position + Vector2(0, 24), R07_RETREAT.size)
	canvas.draw_rect(retreat_view, Color("546070"))
	canvas.draw_line(retreat_view.position, retreat_view.position + Vector2(retreat_view.size.x, 0), Color("7c8990"), 2.0)
	for step: Dictionary in R07_STEPS:
		var footprint: Rect2 = step["bounds"]
		footprint.position.y -= float(step["height"])
		canvas.draw_rect(footprint, Color("798183"))
		canvas.draw_rect(footprint, Color("a6a39c"), false, 1.0)
	# A worn crossing joins the two ordinary arrivals to the dry coastal exit.
	var return_path := PackedVector2Array([ENTRY, Vector2(3480, 1138), FALL_ENTRY, RETURN])
	canvas.draw_polyline(return_path, Color("9186a2"), 16.0, true)
	canvas.draw_polyline(return_path, Color("a498af"), 5.0, true)
	for p in [Vector2(3370, 1080), Vector2(3520, 960), Vector2(3620, 1100), Vector2(3740, 1180)]:
		canvas.draw_rect(Rect2(p, Vector2(45, 30)), Color("625d7d"))
		canvas.draw_rect(Rect2(p + Vector2(15, 9), Vector2(13, 12)), Color("e6c89b"))
	canvas.draw_string(font, Vector2(3220, 1040), "Скальные сады")
	canvas.draw_string(font, Vector2(3400, 1110), "Уцелевший двор")
	canvas.draw_string(font, Vector2(3600, 1085), "Покинутые улицы")
	canvas.draw_string(font, Vector2(3640, 1260), "Служебный карман")
	canvas.draw_string(font, Vector2(3990, 1070), "Тихая улица")
	canvas.draw_string(font, REFUGE_APPROACH.position + Vector2(20, 25), "Край водопадов")
	canvas.draw_string(font, D6.position + Vector2(20, 25), "Тихий берег")
	canvas.draw_string(font, D7.position + Vector2(20, 40), "Убежище")
	canvas.draw_rect(WATER, Color("597d9f"))
	for x in range(int(WATER.position.x) + 10, int(WATER.end.x) - 10, 18):
		canvas.draw_line(Vector2(x, WATER.position.y + 7), Vector2(x + 4, WATER.end.y - 7), Color("a4c9e0"), 2.0)
	_draw_cycle_span(canvas, elapsed, span_height, span_exposed)
	for step: Dictionary in CYCLE_RETREAT_STEPS:
		var bounds: Rect2 = step["bounds"]
		bounds.position.y -= float(step["height"])
		canvas.draw_rect(bounds.grow(2.0), Color("4e465a"))
		canvas.draw_rect(bounds, Color("837a8d"))
	canvas.draw_rect(Rect2(DESK - Vector2(22, 12), Vector2(44, 24)), Color("8e736d"))
	if not time_owned:
		canvas.draw_circle(DESK, 8.0, Color("dfc58d"))
	_draw_workshop(canvas, portal_owned, workshop_aimed)
	canvas.draw_rect(Rect2(NOTE - Vector2(25, 12), Vector2(50, 24)), Color("8e736d"))
	canvas.draw_rect(Rect2(NOTE - Vector2(9, 7), Vector2(18, 14)), Color("e3d6c6"))
	# An incomplete sketch, with footprints running past a drawn frame.
	var frame := Rect2(NOTE + Vector2(-7, -5), Vector2(9, 7))
	canvas.draw_rect(frame, Color("655d6b"), false, 1.0)
	for offset in [Vector2(-3, 0), Vector2(1, -2), Vector2(5, 0)]:
		canvas.draw_circle(NOTE + offset, 0.9, Color("655d6b"))
	if not refuge_runes.is_empty():
		Runes.draw_encoded(canvas, refuge_runes, NOTE + Vector2(-51, -29), Color("a3e0ff"), 0.48)
	# Technical map of broken relations on a sheet, not a portrait or address.
	canvas.draw_rect(Rect2(ONI_RECORD - Vector2(18, 12), Vector2(36, 24)), Color("d9d0bc"))
	for offset in [Vector2(-12, -6), Vector2(-12, 6), Vector2(12, -6)]:
		canvas.draw_line(ONI_RECORD + offset, ONI_RECORD + offset.normalized() * 4.0, Color("625d7d"), 1.5)
		canvas.draw_circle(ONI_RECORD + offset, 2.0, Color("625d7d"))


static func _draw_workshop(canvas: Node2D, portal_owned: bool, aimed: bool) -> void:
	var outlet := WORKSHOP_LAUNCH if aimed else PORTAL_B
	for point in [PORTAL_A, outlet]:
		canvas.draw_arc(point - Vector2(0, 18), 19.0, 0.0, TAU, 32, Color("b7d9ee"), 4.0)
	var signal_color := Color("b7d9ee") if aimed else Color("9085a2")
	canvas.draw_rect(Rect2(WORKSHOP_CONTROL - Vector2(10, 7), Vector2(20, 14)), signal_color)
	if aimed:
		var direction := Vector2(cos(WORKSHOP_PITCH), -sin(WORKSHOP_PITCH))
		canvas.draw_line(outlet - Vector2(0, 18), outlet + direction * 52.0, signal_color, 3.0, true)
	for support: Dictionary in WORKSHOP_DECKS:
		var bounds: Rect2 = support["bounds"]
		bounds.position.y -= float(support["height"])
		canvas.draw_rect(Rect2(bounds.position + Vector2(0, 6), bounds.size), Color("5e526e"))
		canvas.draw_rect(bounds, Color("9b90a9"))
		canvas.draw_rect(bounds.grow(-3), Color("bfb2ca"), false, 1.0)
	if not portal_owned:
		canvas.draw_rect(Rect2(PORTAL_GUN - Vector2(10, WORKSHOP_SHELF["height"] + 5.0),
			Vector2(20, 9)), Color("d9b5e6"))


static func _draw_cycle_span(canvas: Node2D, elapsed: float, height: float, exposed: bool) -> void:
	if not exposed:
		for piece in [Vector2(3690, 1340), Vector2(3730, 1370)]:
			canvas.draw_rect(Rect2(piece, Vector2(25, 17)), Color("5d526d"))
		return
	var bounds: Rect2 = CYCLE_SPAN["bounds"]
	bounds.position.y -= height
	canvas.draw_rect(bounds, Color("8f7e89"))
	var warning := collapse_progress(elapsed)
	for row in range(3):
		var y := bounds.position.y + 21.0 + row * 28.0
		var amount := warning * (2.0 + row)
		canvas.draw_line(Vector2(bounds.position.x + 5.0, y),
			Vector2(bounds.end.x - 5.0, y + amount), Color("6e5c70"), 5.0)
	if warning > 0.0:
		var crack := PackedVector2Array([Vector2(3697, 1326), Vector2(3714, 1347),
			Vector2(3704, 1361), Vector2(3722, 1394)])
		for index in crack.size():
			crack[index].y -= height
		canvas.draw_polyline(crack, Color(0.34, 0.26, 0.36, warning), 2.0 + warning, true)
