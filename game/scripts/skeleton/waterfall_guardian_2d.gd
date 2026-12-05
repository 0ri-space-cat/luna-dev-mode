extends Node2D
## The narrow span and alcove belong to the same optional encounter behind the waterfall.

const ID := "W4_WATERFALL_GUARDIAN"
const PLACE := "ET_WATERFALL_GUARDIAN"
const ENTRY := Vector2(2232, 349)
const RETURN_POINTS := [Vector2(2215, 356), Vector2(2184, 351), Vector2(2155, 357)]
const WEST := Rect2(8200, 3020, 270, 214)
const EAST := Rect2(8768, 3020, 220, 214)
const SPAN := Rect2(8455, 3080, 333, 50)
const RECESS := Rect2(8535, 3096, 110, 134)
const LOWER_LEDGE := Rect2(8618, 3037, 102, 127)
const POOL := Rect2(8470, 3020, 298, 214)
const BED := {"bounds": POOL, "height": -36.0, "safe": false}
const NICHE := Rect2(8830, 3218, 118, 108)
const NICHE_STEPS := [
	{"bounds": Rect2(8853, 3263, 68, 23), "height": 6.0, "walk_up": true},
	{"bounds": Rect2(8843, 3281, 88, 42), "height": 12.0, "walk_up": true},
]
const NICHE_SHELF := Vector2(8887, 3304)
const COMPASS_ID := "W4_GRAVITY_COMPASS"
const COMPASS_LABEL := "Гравитационный компас"
const COMPASS_HEIGHT := 12.0
## The shared editor uses six palette colors and a 0.1 size step.
## Keep the values already normalized in the first physical-reward saves.
const COMPASS_COLOR := Color("b790dd")
const COMPASS_SIZE := 0.7
const DECKS := [WEST, EAST, SPAN, RECESS, LOWER_LEDGE, NICHE]
const ARRIVAL := Vector2(8270, 3105)
const LEAVE := Vector2(8240, 3105)
const FAR_EXIT := Vector2(8954, 3105)
const DEN := Vector2(8585, 3193)
const CHOKE := Vector2(8585, 3105)
const ANCHOR := Vector2(8696, 3081)
const ANCHOR_WALL := {"bounds": Rect2(8685, 3058, 22, 25), "height": 43.0, "layer": 2}
const RING_RADIUS := 86.0
const DAMAGE := 25
const REACH := 25.0
const WINDUP := 1.25
const OPENING := 3.5

var home: Node
var initial_guard: Dictionary
var initial_compass: Dictionary
var _phase := "den"
var _elapsed := 0.0
var _hit := false
var _was_here := false
var _reward_alarm := false
var _bar: ProgressBar
var _name: Label


static func owns(point: Vector2) -> bool:
	return WEST.has_point(point) or EAST.has_point(point) or POOL.has_point(point) or SPAN.has_point(point) or NICHE.has_point(point)


func mount(world: Node) -> void:
	home = world
	var guard = home.spawn_entity({"id": ID, "label": "Гигантский аксолотль",
		"category": "giant_axolotl", "material": "FABRIC"}, DEN, 0.0)
	if guard == null:
		push_error("Could not place the waterfall guardian")
		return
	guard.set_parameter("size", 2.0)
	guard.set_parameter("speed", 3.0)
	guard.set_parameter("color", Color("f49fc9"))
	guard.set_parameter("luna_relation", "HOSTILE")
	guard.set_parameter("behavior_mode", "CHASE")
	guard.set_parameter("target_group", "LUNA")
	guard.set_parameter("sense_range", 2.5)
	for entity in home.make_snapshot()["entities"]:
		if entity["id"] == ID:
			initial_guard = entity.duplicate(true)
			break
	if home.observation_fixture:
		var compass = home.spawn_entity({"id": COMPASS_ID, "category": "prop", "label": COMPASS_LABEL,
			"material": "METAL"}, NICHE_SHELF, COMPASS_HEIGHT)
		if compass == null:
			push_error("Could not place the original Gravity Compass on its shelf")
		else:
			if not compass.set_parameter("size", COMPASS_SIZE) or not compass.set_parameter("color", COMPASS_COLOR) or not compass.set_parameter("pickable", true):
				push_error("Gravity Compass initialization rejected a shared parameter")
			for entity in home.make_snapshot()["entities"]:
				if entity["id"] == COMPASS_ID:
					initial_compass = entity.duplicate(true)
					break
	_bar = ProgressBar.new()
	_bar.max_value = guard.record.registry.get_spec(guard.record.category, "health")["default"]
	_bar.show_percentage = false
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_bar.offset_left = -132
	_bar.offset_right = 132
	_bar.offset_top = 80
	_bar.offset_bottom = 92
	_bar.hide()
	home.get_node("Interface").add_child(_bar)
	_name = Label.new()
	_name.text = "Гигантский аксолотль"
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_name.offset_left = -132
	_name.offset_right = 132
	_name.offset_top = 56
	_name.hide()
	home.get_node("Interface").add_child(_name)


func _can_take_compass() -> bool:
	if not home.observation_fixture or home.highland.compass_owned:
		return false
	var body = home.entities.get_entity(COMPASS_ID)
	var actor = home.actor
	if body == null or not _physical_reward(body) or body.has_passenger() or not actor.motion.grounded \
			or actor.is_attached() or actor.has_passenger() \
			or home._phase_scene(body.position) != home._phase_scene(actor.position) \
			or not home._within_reach(body.position, body.motion.elevation):
		return false
	return home.EntityBody.segment_clears_walls(
		Vector3(actor.position.x, actor.position.y, actor.motion.elevation + 12.0),
		Vector3(body.position.x, body.position.y, body.motion.elevation + 8.0), home._walls)


func _physical_reward(body: Node) -> bool:
	return body.visible and not body.stowed and not body.is_attached() and body.motion.grounded \
		and not body.vortex_captured and not body.ghost_phased and body.sink_remaining <= 0.0


func _take_compass() -> bool:
	if not _can_take_compass():
		return false
	var body = home.entities.get_entity(COMPASS_ID)
	home.entities.unregister_entity(COMPASS_ID)
	home._phase_history.forget(COMPASS_ID)
	body.hide()
	body.queue_free()
	home.highland.compass_owned = true
	home._sync_highland_forces()
	home.get_node("Interface/SaveNotice").text = "Гравитационный компас · F6: изменить силу гравитации"
	home.queue_redraw()
	return true


func familiar_reward_present() -> bool:
	# A recognizable physical shell is enough. Never use an original/copy
	# identifier or the ownership flag for the guardian's perception.
	for identity in home.entities.list_ids():
		var body = home.entities.get_entity(identity)
		if body == null or body.record.category != "prop" or body.record.display_name != COMPASS_LABEL:
			continue
		if _physical_reward(body) and NICHE_STEPS[1]["bounds"].has_point(body.position) \
				and is_equal_approx(body.motion.elevation, COMPASS_HEIGHT) \
				and body.get_parameter("color") == COMPASS_COLOR \
				and is_equal_approx(float(body.body_size), COMPASS_SIZE):
			return true
	return false


func action(point: Vector2) -> String:
	if _can_take_compass():
		return "Взять Гравитационный компас"
	if POOL.has_point(point) and home.actor.motion.elevation < -18.0:
		return "Выбраться на берег"
	if point.distance_squared_to(ENTRY) <= REACH * REACH:
		return "За водопад"
	if point.distance_squared_to(LEAVE) <= REACH * REACH:
		return "К речной тропе"
	if point.distance_squared_to(FAR_EXIT) <= REACH * REACH:
		return "К Озеру Дубликатов"
	return ""


func interact(point: Vector2) -> bool:
	if _can_take_compass():
		return _take_compass()
	if POOL.has_point(point) and home.actor.motion.elevation < -18.0:
		return _move(ARRIVAL)
	if point.distance_squared_to(ENTRY) <= REACH * REACH:
		return _move(ARRIVAL)
	if point.distance_squared_to(LEAVE) <= REACH * REACH:
		for target: Vector2 in RETURN_POINTS:
			if _move(target):
				return true
		return false
	for target: Vector2 in home.Lake.TUNNEL_ARRIVALS:
		if _move(target):
			return true
	return false


func _move(point: Vector2) -> bool:
	var address: String = home._entity_location(point)
	if not home._ordinary_arrival_is_safe(address, point):
		return false
	var visitor = _following_axolotl() if point == ARRIVAL or point in RETURN_POINTS else null
	home._move_home_travelers(point, address)
	if visitor != null:
		_place_visitor(visitor, point, address)
	return true


func _following_axolotl() -> Node:
	var player = home.actor
	var nearest: Node
	var distance := 62.0
	for identity: String in home.entities.query_ids({"category": "axolotl", "alive": true}):
		var animal = home.entities.get_entity(identity)
		var gap: float = animal.position.distance_to(player.position)
		if animal.location_id != player.location_id or gap >= distance or not animal._can_act() \
				or not animal.get_parameter("ai_enabled") or animal.get_parameter("control_source") != "NONE" \
				or animal.is_attached() or animal.has_passenger() or absf(animal.motion.elevation - player.motion.elevation) > 12.0:
			continue
		var heard: bool = animal.music_interest.is_finite() and animal.get_parameter("luna_relation") not in ["HOSTILE", "AFRAID"]
		if not heard and not animal.follows_luna():
			continue
		distance = gap
		nearest = animal
	return nearest


func _place_visitor(visitor: Node, point: Vector2, address: String) -> void:
	for offset: Vector2 in [Vector2(29, 21), Vector2(-29, 21), Vector2(0, -36), Vector2(0, 36)]:
		var arrival := point + offset
		if home._entity_location(arrival) != address or not visitor.motion._has_support(arrival, 0.0, home._decks, true) \
				or not visitor.fits_walls_at(arrival, 0.0, visitor.foot_radius()) or not visitor._is_dry(arrival, 0.0):
			continue
		if home.entities.list_ids().any(func(identity):
			return home._placement_overlaps(visitor, arrival, 0.0, home.entities.get_entity(identity))):
			continue
		home._place_friend(visitor, arrival, 0.0)
		return


func pull_to_anchor() -> bool:
	var actor = home.actor
	var offset: Vector2 = ANCHOR - actor.position
	if not owns(actor.position) or offset.length_squared() > 190.0 * 190.0 \
			or offset.length_squared() < 28.0 * 28.0 or not home._am_line_clear(ANCHOR):
		return false
	return actor.apply_impulse(offset.normalized() * 175.0, 315.0)


func restore() -> void:
	# Telegraphs restart after loading. The saved guardian retains its position,
	# health and parameters; the shared physics carries it back to its recess.
	var guard = home.entities.get_entity(ID)
	if is_instance_valid(guard):
		guard.clear_editor_roar()
	_phase = "return"
	_elapsed = 0.0
	_hit = false
	_reward_alarm = false


func schedule_editor_roar(editor: Control) -> void:
	var guard = home.entities.get_entity(ID)
	if guard == null or not _can_interrupt_editor(guard):
		return
	var window := editor.get_instance_id()
	var body: int = guard.get_instance_id()
	get_tree().create_timer(0.5, true, false, true).timeout.connect(func():
		if not is_instance_valid(home) or not is_instance_valid(home._debug_editor) \
				or home._debug_editor.get_instance_id() != window:
			return
		var current = home.entities.get_entity(ID)
		if current == null or current.get_instance_id() != body or not _can_interrupt_editor(current):
			return
		home._toggle_debug_editor()
		current.play_editor_roar()
		home.get_node("Interface/SaveNotice").text = "Гигантский аксолотль взревел.")


func _can_interrupt_editor(guard: Node) -> bool:
	if not _is_hostile(guard) or not guard.visible or not owns(home.actor.position) or not owns(guard.position):
		return false
	# A real spell hit can open the same editor beyond ordinary wand reach.
	# Its existing range must also apply to the guardian's response.
	var offset: Vector2 = guard.position - home.actor.position
	var height_gap: float = guard.motion.elevation - home.actor.motion.elevation
	var reach: float = home._wand_edit_reach(guard)
	return Vector3(offset.x, offset.y, height_gap).length_squared() <= reach * reach


func tick(delta: float) -> void:
	var guard = home.entities.get_entity(ID)
	if guard == null or _bar == null:
		return
	var actor = home.actor
	if guard.stowed or not owns(actor.position) or not owns(guard.position):
		if _was_here:
			_was_here = false
			_reward_alarm = false
			_bar.hide()
			_name.hide()
			if actor.secondary_step_obstacle == guard:
				actor.secondary_step_obstacle = home.entities.get_entity(home.AM.GIANT)
			guard.set_body_obstacle(false)
			guard.autonomous_destination = Vector2.INF
			_begin("return")
			queue_redraw()
		return
	_was_here = true
	var hostile := _is_hostile(guard)
	# When courtship would otherwise keep him calm, the missing physical
	# shell is a readable alarm. No extra damage, editor close or ownership
	# changes occur here. Replacing the shell restores the ordinary response.
	var alarm: bool = hostile and _mutual_attention(guard) and home.observation_fixture and not familiar_reward_present()
	if alarm and not _reward_alarm:
		guard.play_guard_roar()
	_reward_alarm = alarm
	_bar.visible = hostile
	_name.visible = hostile
	var health: int = guard.get_parameter("health")
	_bar.value = health
	if hostile:
		_name.text = "Гигантский аксолотль · %d HP" % health
	else:
		actor.secondary_step_obstacle = null
		guard.set_body_obstacle(false)
		guard.autonomous_destination = Vector2.INF
		if _mutual_attention(guard):
			var other = guard.attention
			var distance: float = guard.position.distance_to(other.position)
			var space: float = guard.foot_radius() + other.foot_radius() + 10.0
			guard.autonomous_destination = guard.position
			if distance > space:
				var towards: Vector2 = guard.position.direction_to(other.position)
				var approach: Vector2 = other.position - towards * space
				if guard._clear_step(guard.position + towards * 12.0, guard.motion.elevation) \
						and guard.motion._has_support(approach, guard.motion.elevation, home._decks, true):
					guard.autonomous_destination = approach
		if _phase != "den":
			_begin("den")
			queue_redraw()
		return
	actor.secondary_step_obstacle = guard
	guard.set_body_obstacle(_phase in ["charge", "opening"])
	_elapsed += delta * guard.local_time_scale()
	match _phase:
		"den":
			guard.autonomous_destination = DEN
			if actor.position.distance_squared_to(CHOKE) < 220.0 * 220.0:
				_begin("windup")
		"windup":
			guard.autonomous_destination = DEN
			if _elapsed >= WINDUP:
				_begin("charge")
		"charge":
			guard.autonomous_destination = CHOKE
			if guard.position.distance_squared_to(CHOKE) < 8.0 * 8.0:
				_begin("opening")
			elif _elapsed >= 4.0:
				_begin("return")
		"opening":
			guard.autonomous_destination = CHOKE
			_check_attack(actor, guard)
			if _elapsed >= OPENING:
				_begin("return")
		"return":
			guard.autonomous_destination = DEN
			if guard.position.distance_squared_to(DEN) < 10.0 * 10.0:
				_begin("den")
	queue_redraw()


func _is_hostile(guard: Node) -> bool:
	return guard.can_directly_harm(home.actor.entity_id) and guard._can_act() and guard.get_parameter("ai_enabled") and not guard.alchemy_pauses_pursuit() \
		and (not _mutual_attention(guard) or (home.observation_fixture and not familiar_reward_present())) \
		and guard.get_parameter("luna_relation") == "HOSTILE" and guard.get_parameter("behavior_mode") == "CHASE" \
		and guard.get_parameter("target_group") == "LUNA" and float(guard.get_parameter("speed")) > 0.0


func _mutual_attention(guard: Node) -> bool:
	var partner: Node = guard.attention
	return guard.emotion == "AFFECTION" and is_instance_valid(partner) \
		and partner.attention == guard and not partner.loves_luna() \
		and guard.can_court(partner) and partner.can_court(guard)


func _begin(next: String) -> void:
	_phase = next
	_elapsed = 0.0
	_hit = false


func _check_attack(actor: Node, guard: Node) -> void:
	if _hit or not guard.can_directly_harm(actor.entity_id) or _elapsed > 0.58 or actor.motion.elevation >= 19.0:
		return
	var distance: float = actor.position.distance_to(guard.position)
	if distance > lerpf(26.0, RING_RADIUS, clampf(_elapsed / 0.58, 0.0, 1.0)):
		return
	_hit = true
	var health := int(actor.get_parameter("health")) - int(actor.damage_from_impact(DAMAGE))
	if health <= 0 and _move(ARRIVAL):
		actor.record.set_parameter("health", 100)
		_begin("return")
		return
	actor.record.set_parameter("health", maxi(1, health))
	var direction: Vector2 = (actor.position - guard.position).normalized()
	actor.apply_impulse(direction * 92.0, 70.0)


func _draw() -> void:
	draw_arc(ENTRY - Vector2(0, 10), 17.0, PI, TAU, 20, Color("b9dddc"), 3.0, true)
	draw_rect(POOL, Color("385f70"))
	draw_rect(WEST, Color("698684"))
	draw_rect(EAST, Color("738788"))
	draw_rect(NICHE, Color("647f79"))
	for step: Dictionary in NICHE_STEPS:
		var bounds: Rect2 = step["bounds"]
		draw_rect(Rect2(bounds.position - Vector2(0, step["height"]), bounds.size), Color("8ba69a"))
	draw_rect(RECESS, Color("496f7d"))
	draw_rect(LOWER_LEDGE, Color("738788"))
	draw_rect(SPAN, Color("7a8e8d"))
	draw_rect(ANCHOR_WALL["bounds"], Color("a6a7a8"))
	for x in range(8473, 8765, 30):
		var y := 3154.0 + float(x % 3) * 8.0
		draw_line(Vector2(x, y), Vector2(x + 17, y + 4), Color("78a8ac"), 1.5, true)
	for point in [LEAVE, FAR_EXIT]:
		draw_arc(point - Vector2(0, 7), 12, PI, TAU, 18, Color("c3ddd2"), 2.0, true)
	if _phase == "windup":
		draw_arc(CHOKE, RING_RADIUS, 0.0, TAU, 40, Color("e3adba"), 2.0, true)
	elif _phase == "opening" and _elapsed <= 0.58:
		draw_arc(CHOKE, lerpf(26.0, RING_RADIUS, _elapsed / 0.58),
			0.0, TAU, 34, Color("e5e3ec"), 3.0, true)
