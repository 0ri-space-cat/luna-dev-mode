extends Control
## The drawn slot is also the footprint used when the real traveler enters it.

const Motion = preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const Entity = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const PAGE_SIZE := 9
const MAX_SLOTS := 27
const SLOT_SIZE := Vector2(64, 51)
const GRID := Vector2(10, 35)
const STRIDE := Vector2(69, 56)
const OPEN_SIZE := Vector2(220, 207)
const HEADER := Rect2(0, 0, 220, 30)
const SOLID_LAYER := 128
const SLOT_WALL_HEIGHT := 130.0
const CAPACITY_ID := "BACKPACK"
const SLOT_PREFIX := "BACKPACK_SLOT_"

var opened := false
var page := 0
var active_slot := -1
var items: Array[String] = []
var broken: Array[int] = []

var _home: Node2D
var _hud: CanvasLayer
var _cell := Rect2()
var _walls: Array[Dictionary] = []
var _wall_nodes: Array[StaticBody2D] = []
var _traveler: Entity
var _origin := {}
var _world_motion: Motion
var _world_dynamics: Dictionary
var _prior_zoom := Vector2.ONE
var _prior_smoothing := false
var _home_process: ProcessMode
var _traveler_process: ProcessMode
var _old_world_time_scale := 1.0
var _old_wind := Vector3.ZERO
var _old_gravity := 1.0
var _editing := false
var _jump_down := false
var _drag_hint := Vector2.INF
var _drag_color := Color.WHITE


func setup(home: Node2D, interface: CanvasLayer) -> void:
	_home = home
	_hud = interface
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	items.resize(PAGE_SIZE)
	items.fill("")
	_hud.add_child(self)
	get_viewport().size_changed.connect(_dock)
	_dock()


func _dock() -> void:
	if active_slot >= 0:
		return
	size = OPEN_SIZE if opened else Vector2(108, HEADER.size.y)
	position = Vector2(18, get_viewport_rect().size.y - size.y - 24)
	queue_redraw()


func show_contents(value: bool) -> void:
	if active_slot >= 0:
		return
	opened = value
	_dock()


func screen_local(point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * point


func slot_rect(index: int) -> Rect2:
	var on_page := index % PAGE_SIZE
	return Rect2(GRID + Vector2(on_page % 3, floori(float(on_page) / 3.0)) * STRIDE, SLOT_SIZE)


func slot_at(point: Vector2) -> int:
	if not opened:
		return -1
	var local := screen_local(point)
	for index in range(page * PAGE_SIZE, (page + 1) * PAGE_SIZE):
		if slot_rect(index).has_point(local):
			return index
	return -1


func set_capacity(count: int) -> bool:
	if count < PAGE_SIZE or count > MAX_SLOTS or count % PAGE_SIZE != 0:
		return false
	for index in range(count, items.size()):
		if not items[index].is_empty() or index in broken:
			return false
	var previous := items.size()
	items.resize(count)
	for index in range(previous, count):
		items[index] = ""
	page = mini(page, floori(float(count - 1) / PAGE_SIZE))
	queue_redraw()
	return true


func click_header(point: Vector2) -> bool:
	var local := screen_local(point)
	if not Rect2(Vector2.ZERO, Vector2(size.x, HEADER.size.y)).has_point(local):
		return false
	if opened and local.x >= 154.0 and local.x < 218.0:
		var pages := floori(float(items.size()) / PAGE_SIZE)
		page = posmod(page + (-1 if local.x < 184.0 else 1), pages)
		queue_redraw()
	else:
		show_contents(not opened)
	return true


func snapshot() -> Dictionary:
	return {"items": items.duplicate(), "broken": broken.duplicate()}


static func valid_state(state: Variant, entities: Variant, allows: Callable) -> bool:
	if not state is Dictionary or state.size() != 2 or not state.get("items") is Array \
			or not state.get("broken") is Array or not entities is Array:
		return false
	var count: int = state["items"].size()
	if count < PAGE_SIZE or count > MAX_SLOTS or count % PAGE_SIZE != 0 or state["broken"].size() > count:
		return false
	var taken := {}
	var fractures := {}
	for raw in state["broken"]:
		if typeof(raw) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(raw)) or float(raw) != floorf(float(raw)) \
				or float(raw) < 0.0 or float(raw) >= count or fractures.has(int(raw)):
			return false
		fractures[int(raw)] = true
	for index in count:
		var id: Variant = state["items"][index]
		if not id is String:
			return false
		if id.is_empty():
			continue
		if taken.has(id) or fractures.has(index):
			return false
		taken[id] = false
	for entry in entities:
		if not entry is Dictionary:
			continue
		var attachment: Variant = entry.get("attachment")
		if attachment is Dictionary and taken.has(attachment.get("carrier_id")):
			return false
		if not taken.has(entry.get("id")):
			continue
		if taken[entry["id"]] or not allows.call(entry):
			return false
		taken[entry["id"]] = true
	return not taken.values().has(false)


func restore(state: Dictionary) -> void:
	if state.is_empty():
		items.resize(PAGE_SIZE)
		items.fill("")
	else:
		items.assign(state["items"])
	broken.clear()
	for index in state.get("broken", []):
		broken.append(int(index))
	page = mini(page, floori(float(items.size() - 1) / PAGE_SIZE))
	for identity in items:
		if not identity.is_empty():
			var body := _host_body(identity)
			if body != null:
				body.set_stowed(true)
	queue_redraw()


func _host_body(identity: String) -> Entity:
	return _home.entities.get_entity(identity) as Entity


func slot_solid(index: int) -> bool:
	return index >= 0 and index < items.size() and index not in broken


func set_solid(index: int, solid: bool) -> bool:
	if index < 0 or index >= items.size() or not items[index].is_empty():
		return false
	if solid:
		# Repair outside the slot so new walls never enclose an exiting body.
		if active_slot == index:
			return false
		broken.erase(index)
	elif index not in broken:
		broken.append(index)
	if active_slot == index:
		_sync_walls()
	queue_redraw()
	return true


func show_drag(point: Vector2, color: Color = Color.WHITE) -> void:
	_drag_hint = screen_local(point) if point.is_finite() else Vector2.INF
	_drag_color = color
	queue_redraw()


func _draw() -> void:
	if active_slot >= 0:
		draw_rect(Rect2(-440, -300, 1120, 850), Color("#211b29"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#302941"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#827297"), false, 1.5)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(11, 20), "Рюкзак", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color("#f4eaff"))
	if not opened:
		return
	if active_slot < 0 and items.size() > PAGE_SIZE:
		draw_string(font, Vector2(154, 19), "‹   %d   ›" % (page + 1), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color("#e8d9f6"))
	for index in range(page * PAGE_SIZE, (page + 1) * PAGE_SIZE):
		var rect := slot_rect(index)
		var solid := slot_solid(index)
		draw_rect(rect, Color("#4c405e") if solid else Color("#211b2c"))
		if solid:
			draw_rect(rect, Color("#b09ac6"), false, 1.0)
		else:
			draw_polyline(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
				rect.end, Vector2(rect.position.x + rect.size.x * 0.62, rect.end.y)]), Color("#ad7c91"), 1.0)
		var body := _host_body(items[index])
		if body != null:
			var title: String = body.record.display_name
			while title.length() > 2 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11).x > rect.size.x - 8.0:
				title = title.left(title.length() - 2) + "…"
			draw_circle(rect.get_center() - Vector2(0, 8), 6.0, body.get_parameter("color"))
			draw_string(font, rect.position + Vector2(4, 42), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color("#eee5fa"))
	if _drag_hint.is_finite():
		draw_circle(_drag_hint, 7.0, _drag_color)
		draw_arc(_drag_hint, 10.0, 0.0, TAU, 22, Color("#f5ddaf"), 1.5, true)


func enter(index: int, traveler: Entity) -> bool:
	if active_slot >= 0 or not opened or not slot_solid(index) or not items[index].is_empty() \
			or not traveler.motion.grounded or traveler.is_attached() or traveler.has_passenger() \
			or traveler.root_remaining > 0.0 or traveler.sink_remaining > 0.0 \
			or not _home.can_return_traveler(traveler.position, traveler.motion.elevation) \
			or not traveler._is_dry(traveler.position, traveler.motion.elevation) \
			or traveler.foot_radius() >= SLOT_SIZE.y * 0.5 - 8.0:
		return false
	_traveler = traveler
	_origin = _home._body_snapshot(traveler)
	_origin["location_id"] = _home._entity_location(traveler.position)
	_origin["z_index"] = traveler.z_index
	_origin["gravity_scale"] = traveler.gravity_scale
	_world_motion = traveler.motion
	_world_dynamics = {"surfaces": traveler.surfaces, "walls": traveler.walls, "water": traveler.water_volumes,
		"step": traveler.step_obstacle, "secondary_step": traveler.secondary_step_obstacle}
	_old_world_time_scale = traveler.world_motion_scale
	_old_wind = traveler.environmental_wind
	_old_gravity = traveler.world_gravity_multiplier
	_home_process = _home.process_mode
	_traveler_process = traveler.process_mode
	_prior_zoom = _home._camera.zoom
	_prior_smoothing = _home._camera.position_smoothing_enabled
	active_slot = index
	var rect := slot_rect(index)
	reparent(_home, false)
	position = traveler.position - rect.get_center()
	_cell = Rect2(position + rect.position, rect.size)
	z_index = 55
	traveler.z_index = z_index + 1
	_build_walls()
	traveler.surfaces = [{"bounds": _cell.grow(42.0), "height": 0.0}]
	traveler.walls = []
	traveler.water_volumes = []
	traveler.step_obstacle = null
	traveler.secondary_step_obstacle = null
	traveler.motion = Motion.new()
	traveler.motion.safe_margin = _world_motion.safe_margin
	traveler.motion.reset_on_surface(_cell.get_center(), 0.0)
	traveler.direction = Vector2.ZERO
	traveler._impulse_velocity = Vector2.ZERO
	traveler.velocity = Vector2.ZERO
	traveler.gravity_scale = 1.0
	traveler.environmental_wind = Vector3.ZERO
	traveler.world_gravity_multiplier = 1.0
	traveler.world_motion_scale = 1.0
	_sync_walls()
	_hud.hide()
	_home._window_frame.hide()
	_home.process_mode = Node.PROCESS_MODE_DISABLED
	traveler.process_mode = Node.PROCESS_MODE_PAUSABLE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_home._camera.position_smoothing_enabled = false
	_home._camera.zoom = Vector2(4.5, 4.5)
	_home._camera.position = _cell.get_center()
	_home._camera.force_update_scroll()
	traveler._sync_projection()
	queue_redraw()
	return true


func editor_opening() -> void:
	_editing = true
	_traveler.process_mode = Node.PROCESS_MODE_INHERIT
	_traveler.direction = Vector2.ZERO


func editor_closed() -> void:
	_editing = false
	_traveler.process_mode = Node.PROCESS_MODE_PAUSABLE


func _build_walls() -> void:
	var a := _cell.position
	var b := _cell.end
	const THICKNESS := 3.0
	for rect: Rect2 in [
		Rect2(a, Vector2(_cell.size.x, THICKNESS)),
		Rect2(Vector2(a.x, b.y - THICKNESS), Vector2(_cell.size.x, THICKNESS)),
		Rect2(a, Vector2(THICKNESS, _cell.size.y)),
		Rect2(Vector2(b.x - THICKNESS, a.y), Vector2(THICKNESS, _cell.size.y)),
	]:
		_walls.append({"bounds": rect, "height": SLOT_WALL_HEIGHT, "layer": SOLID_LAYER})
		var body := StaticBody2D.new()
		body.position = rect.get_center() - position
		body.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
		body.collision_mask = 0
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collider.shape = shape
		body.add_child(collider)
		add_child(body)
		_wall_nodes.append(body)


func _sync_walls() -> void:
	var solid := slot_solid(active_slot)
	_traveler.walls.assign(_walls if solid else [])
	for body in _wall_nodes:
		body.collision_layer = SOLID_LAYER if solid else 0


func _physics_process(_delta: float) -> void:
	if active_slot < 0 or _editing:
		return
	if not slot_solid(active_slot) and not _cell.grow(2.0).has_point(_traveler.position):
		end_session(true)
		return
	if _home.keyboard:
		var drive := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		drive.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		drive.y += float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		_traveler.direction = drive.limit_length()
		var jumping := Input.is_physical_key_pressed(KEY_SPACE)
		if jumping and not _jump_down:
			_traveler.jump()
		_jump_down = jumping


func _unhandled_key_input(event: InputEvent) -> void:
	if active_slot < 0 or not _home.keyboard or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_TAB or (event.keycode == KEY_ESCAPE and _editing):
		_home._toggle_debug_editor("" if _editing else SLOT_PREFIX + str(active_slot))
		get_viewport().set_input_as_handled()


func keep_world_anchor(entries: Array, traveler_id: String) -> void:
	if active_slot < 0:
		return
	for entry in entries:
		if entry["id"] == traveler_id:
			for field in ["position", "motion", "location_id", "dynamics", "water", "gravity_scale"]:
				entry[field] = _origin[field]
			return


func end_session(restore_traveler: bool) -> void:
	if active_slot < 0:
		return
	active_slot = -1
	_editing = false
	_jump_down = false
	for body in _wall_nodes:
		body.collision_layer = 0
		body.queue_free()
	_wall_nodes.clear()
	_walls.clear()
	if restore_traveler and is_instance_valid(_traveler):
		_traveler.z_index = _origin["z_index"]
		_traveler.process_mode = _traveler_process
		_traveler.position = Vector2(_origin["position"][0], _origin["position"][1])
		_traveler.motion = _world_motion
		_traveler.surfaces = _world_dynamics["surfaces"]
		_traveler.walls = _world_dynamics["walls"]
		_traveler.water_volumes = _world_dynamics["water"]
		_traveler.step_obstacle = _world_dynamics["step"]
		_traveler.secondary_step_obstacle = _world_dynamics["secondary_step"]
		_traveler.gravity_scale = _origin["gravity_scale"]
		_traveler.environmental_wind = _old_wind
		_traveler.world_gravity_multiplier = _old_gravity
		_traveler.world_motion_scale = _old_world_time_scale
		_traveler.direction = Vector2.ZERO
		_traveler.velocity = Vector2.ZERO
		_traveler.load_dynamics(_origin["dynamics"])
		_traveler._sync_projection()
	_traveler = null
	_world_motion = null
	_world_dynamics.clear()
	_origin.clear()
	reparent(_hud, false)
	z_index = 0
	process_mode = Node.PROCESS_MODE_INHERIT
	_hud.show()
	_home._window_frame.show()
	_home.process_mode = _home_process
	_home._camera.zoom = _prior_zoom
	_home._camera.position_smoothing_enabled = _prior_smoothing
	_home._update_local_camera()
	_home._camera.reset_smoothing()
	_home._camera.force_update_scroll()
	_dock()
