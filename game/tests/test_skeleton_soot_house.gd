extends SceneTree
## Actual F3a, natural colony, unique gift and existing musical pavilion.
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const House = Island.SootHouse
var game: Node
var home: Island
var profile := "user://luna_soot_house_%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.time_scale = 2.0
	game = Scene.instantiate()
	game.profile_path = profile
	home = game.get_node("Home") as Island
	home.keyboard = false
	root.add_child(game)
	await physics_frame
	var address := Island.ForestBank.LOCATION_ID
	assert(not House.ROOM.intersects(Island.ForestDepths.GARDEN) and not House.ROOM.intersects(Island.ForestDepths.OLD_CLEARING))
	for wall in House.WALLS:
		assert(not wall["bounds"].intersects(Island.ForestDepths.GARDEN) and not wall["bounds"].intersects(Island.ForestDepths.OLD_CLEARING))
	assert(House.HOUSE_IDS.size() >= 15 and House.OUTSIDE_IDS.size() > 0)
	for identity: String in House.IDS:
		var body := home.get_natural_fauna(identity)
		assert(body != null and body.get_parameter("alive") and body.record.category == "soot_sprite")
	assert(home._ordinary_arrival_is_safe(address, House.APPROACH))
	home._move_home_travelers(House.APPROACH, address)
	assert(await _walk(House.CENTER))
	assert(home._room_view.bounds == House.ROOM and home.actor.location_id == address)
	assert(not home.soot_gift_position.is_finite() and home.entities.get_entity(House.GIFT_ID) == null)
	home.set_luna_eyes(true)
	for frame in 45:
		await physics_frame
	assert(not home.soot_gift_position.is_finite())
	assert(await _gaze_and_light())
	assert(await _independent_glow())
	assert(await _furniture_cover())
	# The actual Lumo source is sensed geometrically; no extra observation power.
	home.mia_experienced = true
	home.flask_state = 1
	assert(home._apply_alchemy("ALC-R08"))
	var probe := Vector3(home.actor.position.x, home.actor.position.y, home.actor.motion.elevation + 12.0)
	assert(home._nearest_local_light(probe, 76.0, home._active_local_lights()) == home.actor)
	assert(home._apply_alchemy("ALC-R09"))
	assert(home._nearest_local_light(probe, 76.0, home._active_local_lights()) == null)
	# Ordinary stationary closed-eye visit, no control or relocation of fauna.
	home.set_luna_eyes(false)
	var carried_once := false
	for frame in 480:
		await physics_frame
		if not carried_once and home.soot_delivery_origin.is_finite():
			var parcel := home.entities.get_entity(House.GIFT_ID) as Island.EntityBody
			assert(parcel != null and parcel.is_carried() and parcel._carrier.entity_id in House.HOUSE_IDS)
			var donor_id: String = parcel._carrier.entity_id
			var donor_position: Vector2 = parcel._carrier.position
			assert(game.save_game() and game.load_game())
			parcel = home.entities.get_entity(House.GIFT_ID) as Island.EntityBody
			assert(parcel.is_carried() and parcel._carrier.entity_id == donor_id and parcel._carrier.position.is_equal_approx(donor_position))
			assert(home.soot_delivery_origin.is_finite() and not home.soot_gift_position.is_finite())
			# Opening eyes interrupts the approach without deleting the parcel.
			home.set_luna_eyes(true)
			for pause_frame in 12:
				await physics_frame
			assert(not home.soot_gift_position.is_finite() and parcel.is_carried())
			home.set_luna_eyes(false)
			carried_once = true
		if home.soot_gift_position.is_finite():
			break
	assert(carried_once and home.soot_gift_position.is_finite(), "Colony did not deliver: trust=%s" % home._soot_trust_time)
	var position: Vector2 = home.soot_gift_position
	var treat := home.entities.get_entity(House.GIFT_ID) as Island.EntityBody
	assert(treat != null and treat.record.category == "food" and treat.get_parameter("portions") == 1 and not treat.is_attached())
	var population: int = home.entities.count_live()
	assert(game.save_game() and game.load_game())
	assert(home.soot_gift_position == position and home.entities.count_live() == population)
	# Exercise a real v5 snapshot with the old coordinates and one already
	# delivered gift. Reverse the layout offset, never reconstruct entities.
	var current: Dictionary = home.make_snapshot()
	var legacy := current.duplicate(true)
	legacy["quiet_regions_layout"] = 5
	legacy["soot_house_gift"][1] -= House.RELOCATION.y
	for entry in legacy["entities"]:
		var p := Vector2(float(entry["position"][0]), float(entry["position"][1]))
		if House.ROOM.has_point(p):
			assert(House.PREVIOUS_ROOM.has_point(p))
			entry["position"][1] -= House.RELOCATION.y
		var anchor: Array = entry["motion"]["anchor"]
		if House.PREVIOUS_ROOM.has_point(Vector2(float(anchor[0]), float(anchor[1]))):
			anchor[1] -= House.RELOCATION.y
	legacy.erase("phase_history")
	assert(home.apply_snapshot(legacy))
	assert(home.soot_gift_position == position and home.entities.count_live() == population)
	assert(home._room_view.bounds == House.ROOM)
	assert(home.entities.get_entity(House.GIFT_ID).get_parameter("portions") == 1)
	assert(home.apply_snapshot(current))
	home.set_luna_eyes(true)
	if home.actor.position.distance_to(position) > 30.0:
		assert(await _walk(position + (home.actor.position - position).normalized() * 25.0))
	assert(home._soot_note_text() == Island.Music.arrows(Island.Music.PHRASES["M01"]))
	assert(not home.perform_music(Island.Music.PHRASES["M01"]))
	assert(not home.social.prism_owned)
	assert(home._eat_nearby_food())
	treat = home.entities.get_entity(House.GIFT_ID)
	assert(treat.get_parameter("portions") == 0)
	assert(game.save_game() and game.load_game())
	assert(home.entities.get_entity(House.GIFT_ID).get_parameter("portions") == 0)
	assert(home.soot_gift_position == position)
	home.flute_owned = true
	var origin: Vector2 = home.actor.position
	assert(home.perform_music(Island.Music.PHRASES["M01"]))
	assert(home.actor.location_id == Island.MusicPavilion.ID)
	assert(await _walk(Island.MusicPavilion.EXIT) and home.interact())
	assert(House.ROOM.has_point(home.actor.position) and home.actor.position.distance_to(origin) <= 60.0)
	assert(home.actor.location_id == address)
	home.set_luna_eyes(false)
	for frame in 90:
		await physics_frame
	assert(home.soot_gift_position == position and home.entities.count_live() == population)
	assert(home.entities.get_entity(House.GIFT_ID).get_parameter("portions") == 0)
	home.set_luna_eyes(true)
	assert(await _walk(House.ENTRY) and await _walk(House.APPROACH))
	assert(not home._room_view.bounds.has_area() and home.actor.recoveries == 0)
	assert(home.social.meetings.is_empty() and home.access.wand_mode == home.AccessState.ORDINARY)
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	print("SOOT HOUSE PASS: physical visit, light query, closed-eye trust, saved unique gift, real M01 and exit")
	quit()


# Independent tests of physical gaze, looking away and light. The colony
# is never moved, frozen or reconfigured; only the real observer changes.
func _gaze_and_light() -> bool:
	var baseline: Dictionary = home.make_snapshot()
	var subject := home.get_natural_fauna("F3A_SOOT_10")
	assert(subject != null and home._soot_can_choose(subject))
	home.apply_player_input(Vector2.ZERO)
	home.set_luna_eyes(true)
	home.crystal_observer.facing = Vector2.LEFT
	for frame in 100:
		await physics_frame
	var start: float = subject.position.distance_to(home.actor.position)
	# The west resident has a familiar shade farther west than its
	# unobserved ring target. Look east with the eyes still open.
	home.crystal_observer.facing = Vector2.RIGHT
	for frame in 100:
		await physics_frame
		if subject.position.distance_to(home.actor.position) < start - 9.0:
			break
	var emerged: float = subject.position.distance_to(home.actor.position)
	assert(emerged < start - 9.0 and home.crystal_observer.luna_eyes_open,
		"SOOT gaze emergence: start=%s emerged=%s pos=%s target=%s" % [start, emerged, subject.position, subject.soot_destination])
	home.crystal_observer.facing = home.actor.position.direction_to(subject.position)
	for frame in 100:
		await physics_frame
		if subject.position.distance_to(home.actor.position) > emerged + 8.0:
			break
	assert(subject.position.distance_to(home.actor.position) > emerged + 8.0,
		"SOOT gaze retreat: emerged=%s now=%s pos=%s" % [emerged, subject.position.distance_to(home.actor.position), subject.position])
	assert(not home.soot_gift_position.is_finite() and not home.soot_delivery_origin.is_finite())
	print("SOOT GAZE PASS: open-eye emergence and renewed physical retreat")
	assert(home.apply_snapshot(baseline))
	# Closed eyes remain unchanged throughout the light comparison.
	home.set_luna_eyes(false)
	var nearby: Island.EntityBody
	for frame in 160:
		await physics_frame
		for identity in House.HOUSE_IDS:
			var body := home.get_natural_fauna(identity)
			if home._soot_can_choose(body) and body.position.distance_to(home.actor.position) <= 58.0:
				nearby = body
				break
		if nearby != null:
			break
	assert(nearby != null and not home.soot_gift_position.is_finite())
	var identity: String = nearby.entity_id
	var before: float = nearby.position.distance_to(home.actor.position)
	home.mia_experienced = true
	home.flask_state = 1
	home._fill_flask("ALC-R08")
	assert(home.drink_flask())
	home._tick_soot_colony(0.0)
	assert(nearby.soot_avoidance_source.is_equal_approx(home.actor.position))
	for frame in 45:
		await physics_frame
		if nearby.position.distance_to(home.actor.position) > before + 8.0:
			break
	assert(not home.crystal_observer.luna_eyes_open and nearby.position.distance_to(home.actor.position) > before + 8.0,
		"SOOT light retreat %s: before=%s now=%s" % [identity, before, nearby.position.distance_to(home.actor.position)])
	home._fill_flask("ALC-R09")
	assert(home.drink_flask())
	home._tick_soot_colony(0.0)
	assert(not nearby.soot_avoidance_source.is_finite() and nearby.soot_destination.is_finite())
	var escaped: float = nearby.position.distance_to(home.actor.position)
	for frame in 100:
		await physics_frame
		if nearby.position.distance_to(home.actor.position) < escaped - 5.0:
			break
	# Some ring slots are already near the escaped position. The local
	# stimulus must be absent and the ordinary destination remains active.
	assert(not nearby.soot_avoidance_source.is_finite() and nearby.soot_destination.is_finite())
	assert(home.apply_snapshot(baseline))
	assert(not home.soot_gift_position.is_finite() and not home.soot_delivery_origin.is_finite())
	print("SOOT LIGHT PASS: real light causes retreat independently of gaze; clear restores normal goals")
	return true


# The real neon lizard from Ori's shop owns the original GLOW module.
# Stage that existing body locally; the test does not mint a second module.
func _independent_glow() -> bool:
	var baseline: Dictionary = home.make_snapshot()
	var source := home.entities.get_entity(home.ORI_GLOW_DONOR) as Island.EntityBody
	assert(source != null and source.has_active_ability("GLOW"))
	var original_position := source.position
	var point := House.CENTER + Vector2(0, -50)
	assert(source.fits_walls_at(point, 0.0, source.foot_radius()))
	source.position = point
	source.motion.reset_on_surface(point, 0.0)
	source.location_id = Island.ForestBank.LOCATION_ID
	source._sync_projection()
	await physics_frame
	var sample := Vector3(House.CENTER.x, House.CENTER.y, 12.0)
	assert(home._alchemy_glow.remaining == 0.0 and source.emits_local_light())
	assert(home._nearest_local_light(sample, 76.0, home._active_local_lights()) == source)
	var remote := House.CENTER + Vector2(0, -120)
	source.position = remote
	source.motion.reset_on_surface(remote, 0.0)
	source._sync_projection()
	await physics_frame
	assert(source.emits_local_light() and home._nearest_local_light(sample, 76.0, home._active_local_lights()) == null)
	assert(home.apply_snapshot(baseline))
	source = home.entities.get_entity(home.ORI_GLOW_DONOR) as Island.EntityBody
	assert(source != null and source.position.is_equal_approx(original_position) and source.has_active_ability("GLOW"))
	print("SOOT MODULE GLOW PASS: actual unique ability, independent position and restoration")
	return true


# Real cover in the northern nook, keeping the previous room and scene ID.
func _furniture_cover() -> bool:
	var baseline: Dictionary = home.make_snapshot()
	var address := Island.ForestBank.LOCATION_ID
	var scene_id := "%s:%s" % [address, House.PREVIOUS_ROOM.position]
	var rest: Vector2 = House.REST_POINTS[0]
	assert(home._phase_scene(House.CENTER) == scene_id and home._phase_scene(rest) == scene_id)
	# A v6 body could stand on the old north wall top. The retained lintel
	# preserves that support without closing the new ground-level opening.
	var old_top := baseline.duplicate(true)
	for entry in old_top["entities"]:
		if entry["id"] == Island.ENTITY_ID:
			entry["position"] = [1860.0, -723.0]
			entry["motion"]["elevation"] = 96.0
			entry["motion"]["vertical_speed"] = 0.0
			entry["motion"]["grounded"] = true
	assert(home.apply_snapshot(old_top) and home.actor.motion.grounded and home.actor.motion.elevation == 96.0)
	assert(home.apply_snapshot(baseline))
	# Stage only the beginning of a native resident's route, not the result.
	var start := Vector2(1860, -689)
	home._move_home_travelers(Vector2(1860, -660), address)
	var subject := home.get_natural_fauna("F3A_SOOT_04")
	subject.position = start
	subject.motion.reset_on_surface(start, 0.0)
	subject.location_id = address
	subject.direction = Vector2.ZERO
	subject.velocity = Vector2.ZERO
	subject._sync_projection()
	home.set_luna_eyes(true)
	home.crystal_observer.facing = Vector2.UP
	var eyes := Vector3(home.actor.position.x, home.actor.position.y, 12.0)
	var sample := Vector3(start.x, start.y, subject.body_height() * 0.5)
	assert(Island.EntityBody.segment_clears_walls(eyes, sample, home._walls))
	for frame in 340:
		await physics_frame
		if subject.position.distance_to(rest) <= 5.0:
			break
	sample = Vector3(subject.position.x, subject.position.y, subject.body_height() * 0.5)
	var furniture: Array[Dictionary] = []
	furniture.assign(House.FURNITURE)
	assert(subject.position.distance_to(rest) <= 5.0 and subject.position.distance_to(start) > 100.0,
		"SOOT furniture retreat pos=%s target=%s" % [subject.position, subject.soot_destination])
	assert(subject.visible and subject.motion.grounded and not Island.EntityBody.segment_clears_walls(eyes, sample, furniture))
	for frame in 25:
		await physics_frame
	assert(subject.position.distance_to(rest) <= 5.0 and not home.soot_gift_position.is_finite())
	var hidden := subject.position
	assert(game.save_game() and game.load_game())
	subject = home.get_natural_fauna("F3A_SOOT_04")
	assert(subject.position.is_equal_approx(hidden) and subject.visible)
	home.set_luna_eyes(true)
	home.crystal_observer.facing = Vector2.DOWN
	for frame in 340:
		await physics_frame
		if subject.position.y > -710.0:
			break
	assert(subject.position.y > -710.0 and subject.motion.grounded and home.crystal_observer.luna_eyes_open,
		"SOOT furniture emergence pos=%s target=%s" % [subject.position, subject.soot_destination])
	assert(not home.soot_gift_position.is_finite())
	# Both collision and light use that exact furniture, not a local fake.
	home._move_home_travelers(Vector2(1860, -764), address)
	home.mia_experienced = true
	home.flask_state = 1
	assert(home._apply_alchemy("ALC-R08"))
	var shade_sample := Vector3(rest.x, rest.y, 8.0)
	assert(home.actor.position.distance_to(rest) < 76.0)
	assert(home._nearest_local_light(shade_sample, 76.0, home._active_local_lights()) == null)
	home.apply_player_input(Vector2.UP)
	for frame in 30:
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.position.y >= -779.0 + home.actor.foot_radius() - 0.5 and home.actor.recoveries == 0)
	assert(home._apply_alchemy("ALC-R09"))
	assert(await _walk(Vector2(1803, -764)) and await _walk(Vector2(1803, -835)) and await _walk(rest))
	assert(home.actor.motion.grounded and home.actor.recoveries == 0 and home.actor.location_id == address)
	assert(await _walk(Vector2(1803, -835)) and await _walk(Vector2(1803, -695)) and await _walk(House.CENTER))
	assert(home.apply_snapshot(baseline))
	print("SOOT FURNITURE PASS: physical retreat, real occlusion, emergence, saved body, lintel and ordinary return")
	return true


func _walk(point: Vector2) -> bool:
	for frame in 240:
		var gap: Vector2 = point - home.actor.position
		if gap.length() <= 3.0:
			home.apply_player_input(Vector2.ZERO)
			return true
		home.apply_player_input(gap.limit_length(5.8) / 5.8)
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	return false
