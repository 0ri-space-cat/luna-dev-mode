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
			entry["position"][1] -= House.RELOCATION.y
		var anchor: Array = entry["motion"]["anchor"]
		if House.ROOM.has_point(Vector2(float(anchor[0]), float(anchor[1]))):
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
