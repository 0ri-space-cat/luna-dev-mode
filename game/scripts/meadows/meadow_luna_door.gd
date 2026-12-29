extends Node
## One portable door and a temporary, isolated sandbox room. The registered
## player and the original door remain the same objects; the far-side image
## is not a second tool or a story destination.
const ID := "luna-door"
const ROOM_ID := "MEADOWS_DOOR_TEST_SESSION"
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const WaterVolume = preload("res://scripts/skeleton/water_volume_2d.gd")
const FONT = preload("res://assets/meadows_slice/ui/font/CodeMono.ttf")
const OPEN = preload("res://assets/meadows_slice/ui/tools/showcase/luna-door-compact-open.webp")
const ROOM := Rect2(3960,3960,900,620)
const ROOM_ART := Rect2(3340,3340,2140,1860)
const RETURN_DOOR := Vector2(4485,4280)
const DoorAppearance = preload("res://scripts/meadows/meadow_door_appearance.gd")
const DOOR_HEIGHT := DoorAppearance.WORLD_HEIGHT
const HALF_THRESHOLD := 52.0
const PHASE_SECONDS := .23
const REACH := 105.0
enum Phase { IDLE, LEAVING, IN_ROOM, RETURNING }

const AddressDoors=preload("res://scripts/meadows/meadow_address_doors.gd")
var addresses:=AddressDoors.new()
var view: Node
var phase: Phase = Phase.IDLE
var in_room := false
var _phase_age := 0.0
var _transition_committed := false
var _return_position := Vector2.ZERO
var _return_height := 0.0
var _return_location := ""
var _return_surfaces: Array[Dictionary] = []
var _return_walls: Array[Dictionary] = []
var _return_water: Array[WaterVolume] = []
var _return_emergency := Vector3.ZERO
var _return_camera: Dictionary = {}
var _return_hud := true
var _return_actor_physics := true
var _frozen := {}
var _home_icon: Sprite2D
var _home_texture: Texture2D
var _home_icon_scale := Vector2.ONE
var _room_art := Node2D.new()
var _room_door := Sprite2D.new()
var _room_threshold := DoorAppearance.new()
var _fade_layer := CanvasLayer.new()
var _fade := ColorRect.new()
var _hint := Label.new()
var _room_clock := 0.0


func setup(owner: Node, overlay: CanvasLayer) -> void:
	view = owner
	addresses.setup(self,view)
	# A neutral, softly lit test space, not either canonical Void.
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#37264d"),Color("#171329")])
	var backdrop := GradientTexture2D.new()
	backdrop.gradient = gradient
	backdrop.width = 512
	backdrop.height = 512
	backdrop.fill = GradientTexture2D.FILL_RADIAL
	backdrop.fill_from = Vector2(.53,.48)
	backdrop.fill_to = Vector2(.94,.94)
	var background := Sprite2D.new()
	background.texture = backdrop
	background.centered = false
	background.position = ROOM_ART.position
	background.scale = ROOM_ART.size / Vector2(512,512)
	background.z_index = -25
	_room_art.add_child(background)
	_room_door.texture = OPEN
	_room_door.scale = DoorAppearance.open_scale(OPEN)
	_room_door.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_room_door.position = RETURN_DOOR - Vector2(0,DOOR_HEIGHT*.5+9)
	_room_art.add_child(_room_door)
	_room_threshold.position=RETURN_DOOR
	_room_art.add_child(_room_threshold)
	view.layer.add_child(_room_art)
	_room_art.hide()
	_fade_layer.layer = 68
	view.add_child(_fade_layer)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = Color("#181226")
	_fade_layer.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.modulate.a = 0.0
	_fade.hide()
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#fff5fff3")
	plate.border_color = Color("#b985e2")
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(10)
	plate.content_margin_left = 10
	plate.content_margin_right = 10
	plate.content_margin_top = 5
	plate.content_margin_bottom = 5
	_hint.add_theme_stylebox_override("normal",plate)
	_hint.add_theme_font_override("font",FONT)
	_hint.add_theme_font_size_override("font_size",14)
	_hint.add_theme_color_override("font_color",Color("#47295e"))
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_hint)
	_hint.hide()


func running() -> bool:
	return phase != Phase.IDLE or addresses.busy()


func moving_between_rooms() -> bool:
	return phase == Phase.LEAVING or phase == Phase.RETURNING or addresses.busy()


func owns_point(point: Vector2) -> bool:
	return in_room and ROOM_ART.has_point(point)


func held() -> bool:
	return view.hud.active_tool() == ID and view.tool_is_carried(ID)


func ground_door() -> Dictionary:
	return view._showcase_ground.get(ID,{})


func _available() -> bool:
	return phase == Phase.IDLE and view._can_use_scene_controls() and not view.get_tree().paused \
		and not view.hud.bag_open and not view.hud.catalog_open \
		and not view.actor.is_attached() and not view.actor.has_passenger() \
		and not view.utility_artifacts.capsule.busy() and not view.utility_artifacts.portals.takes_input() \
		and not view._underside_figure_active \
		and (not is_instance_valid(view.notebook) or not view.notebook.has_focus_mode()) \
		and (not is_instance_valid(view.remote) or not view.remote.has_focus_mode())


func may_place_at(point: Vector2, height: float) -> bool:
	if view.actor.position.distance_to(point) < view.actor.foot_radius()+30.0:
		return false
	return threshold_supported(point,height)

func threshold_supported(point: Vector2,height: float,half_width := HALF_THRESHOLD) -> bool:
	# Both sides of the actual narrow threshold stand on the same plane.
	for dx: float in [-half_width,half_width]:
		var edge := point + Vector2(dx,0)
		if not view.spatial.contains(edge) or not view.actor.motion._has_support(edge,height,view._decks,true) \
			or not view.actor.fits_walls_at(edge,height,7.0) or not view.actor._is_dry(edge,height):
			return false
	var support:=Body.ElevationMotion.new()
	support.elevation=height
	return support._support_exit(point-Vector2(half_width,0),point+Vector2(half_width,0),view._decks)>=1.0


func place_from_cursor(screen: Vector2) -> bool:
	if not held():
		return false
	if not _available() or not screen.is_finite() or not view.hud.hit(screen).is_empty():
		return true # Own the action while selected, even on an invalid target.
	# Direct E placement uses the chosen location, not the drag's
	# automatic reach clamp. An invalid target must not place elsewhere.
	var raw:Vector3=view._projected_drop_address(screen)
	if not raw.is_finite() or view.actor.position.distance_to(Vector2(raw.x,raw.y))>view.WandPolicy.REACH_PX:return true
	var at:Vector3=view._tool_floor_address(ID,screen)
	if at.is_finite():
		view._place_showcase_tool(ID,Vector2(at.x,at.y),at.z)
	return true


func near_home() -> bool:
	var item := ground_door()
	if item.is_empty() or not item["drop"].grounded or (item.has("appearance") and not item["appearance"].ready_to_use()):
		return false
	return view.actor.motion.grounded and is_equal_approx(view.actor.motion.elevation,item["drop"].elevation) and view._ground_tool_reachable(item["point"],item["drop"].elevation) \
		and view.actor.position.distance_to(item["point"]) <= REACH + view.actor.foot_radius() \
		and view.actor.motion._support_exit(view.actor.position,item["point"],view._decks)>=1.0


func enter(restoring := false) -> bool:
	if not restoring and addresses.owns_near():return addresses.use(addresses.nearest())
	if (not restoring and not _available()) or not near_home():
		return false
	# A valid real return footpoint is required before committing the trip.
	if not _safe_home(view.actor.position,view.actor.motion.elevation):
		return false
	if not restoring:view.utility_artifacts.clear_camera_target()
	var item := ground_door()
	_home_icon = item["icon"]
	_home_texture = _home_icon.texture
	_home_icon_scale = _home_icon.scale
	_return_position = view.actor.position
	_return_height = view.actor.motion.elevation
	_return_location = view.actor.location_id
	_return_surfaces = view.actor.surfaces
	_return_walls = view.actor.walls
	_return_water = view.actor.water_volumes
	_return_emergency = view.actor.emergency_anchor
	_return_actor_physics = view.actor.is_physics_processing()
	_return_hud = view.hud.visible
	_return_camera = {"left":view.cam.limit_left,"right":view.cam.limit_right,"top":view.cam.limit_top,
		"bottom":view.cam.limit_bottom,"position":view.cam.position,"locked":view.utility_artifacts.camera_locked}
	# Freeze the exterior's bodies and world tick, leaving the same registered
	# objects (including the deployed door and all pocket items) in place.
	_frozen.clear()
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if is_instance_valid(body) and body != view.actor:
			_frozen[id] = body.is_physics_processing()
			body.set_physics_process(false)
	view.fire.cancel_windup()
	view._clear_target_preview()
	view._cancel_pointer_gesture()
	view._clear_fox_tremor()
	view.utility_artifacts.rewind_motion.discard_interval()
	view.utility_artifacts.portals.reset_traveler_trace()
	if is_instance_valid(view.flute):
		view.flute.cancel()
		view.flute._hint.hide()
	view._prism_glass.hide()
	view._portal_hint.hide()
	if is_instance_valid(view._turtle_palette_panel):
		view._turtle_palette_panel.hide()
	view.hud.hide()
	_stop_actor()
	_show_home_open()
	_transition(Phase.LEAVING)
	return true


func _show_home_open() -> void:
	if not is_instance_valid(_home_icon):
		return
	_home_icon.texture = OPEN
	_home_icon.scale = DoorAppearance.open_scale(OPEN)


func _close_home() -> void:
	if is_instance_valid(_home_icon):
		_home_icon.texture = _home_texture
		_home_icon.scale = _home_icon_scale


func _stop_actor() -> void:
	view.apply_player_input(Vector2.ZERO)
	view.actor.velocity = Vector2.ZERO
	view.actor._impulse_velocity = Vector2.ZERO
	view.actor.motion.vertical_speed = 0.0
	view.actor.set_physics_process(false)


func _transition(next: Phase) -> void:
	phase = next
	_phase_age = 0.0
	_transition_committed = false
	_fade.show()
	_fade.modulate.a = 0.0
	_hint.hide()


func _arrive_room() -> void:
	in_room = true
	_room_art.show()
	_room_clock = 0.0
	var entry := RETURN_DOOR - Vector2(maxf(156.0,view.actor.foot_radius()+42.0),0)
	view.actor.location_id = ROOM_ID
	# The Meadow bodies share the world arrays. Replace the actor's
	# references instead of mutating those shared arrays in place.
	var room_surfaces: Array[Dictionary] = [{"bounds":ROOM,"height":0.0}]
	var room_walls: Array[Dictionary] = []
	var room_water: Array[WaterVolume] = []
	view.actor.surfaces = room_surfaces
	view.actor.walls = room_walls
	view.actor.water_volumes = room_water
	view.actor.emergency_anchor = Vector3(entry.x,entry.y,0)
	_set_actor_at(entry,0.0)
	view.cam.limit_left = int(ROOM_ART.position.x)
	view.cam.limit_top = int(ROOM_ART.position.y)
	view.cam.limit_right = int(ROOM_ART.end.x)
	view.cam.limit_bottom = int(ROOM_ART.end.y)
	view.utility_artifacts.camera_locked = false
	update_camera()
	view.cam.reset_smoothing()
	_close_home()


func _set_actor_at(point: Vector2, height: float) -> void:
	view.actor.position = point
	view.actor.motion.reset_on_surface(point,height)
	view.actor.velocity = Vector2.ZERO
	view.actor._impulse_velocity = Vector2.ZERO
	view.actor.direction = Vector2.ZERO
	view.actor._sync_projection()
	view.reset_player_travel_trace()


func _safe_home(point: Vector2, height: float) -> bool:
	var location:String=_return_location if in_room else view.actor.location_id
	if view._entity_location(point)!=location:return false
	if not point.is_finite() or not view.spatial.contains(point) \
		or not view.actor.motion._has_support(point,height,view._decks,true) \
		or not view.actor._is_dry(point,height):
		return false
	if in_room:
		for volume: WaterVolume in _return_water:
			if volume.submerged_fraction(point,height,view.actor.body_height()) > 0.0:
				return false
	var walls: Array[Dictionary] = _return_walls if in_room else view.actor.walls
	if not Body.clears_walls(point,height,view.actor.foot_radius(),walls):
		return false
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if is_instance_valid(body) and body != view.actor and not body.stowed \
			and absf(body.motion.elevation-height) < maxf(view.actor.body_height(),body.body_height()) \
			and point.distance_to(body.position) < view.actor.foot_radius()+body.foot_radius():
			return false
	return true


func _choose_return() -> Vector2:
	if _safe_home(_return_position,_return_height):
		return _return_position
	# An alternate nearby supported footpoint if external state changed while
	# the player was away. Never place inside another body or out on the ledge.
	for radius: float in [32,64,96,132,180]:
		for i: int in 16:
			var candidate := _return_position+Vector2.from_angle(i*TAU/16)*radius
			if _safe_home(candidate,_return_height):
				return candidate
	# Recovery is a last resort, not a way to travel to a new address.
	# The original room is frozen, so ordinary return always uses its anchor.
	var resolved:Dictionary=view.spatial.resolve_entry(view.route,_return_location,view.access.avatar_access_level)
	var entrance:Vector2=resolved.get("position",Vector2.INF)
	if resolved.get("ok",false) and is_equal_approx(float(resolved.height),_return_height) and _safe_home(entrance,_return_height):
		return entrance
	var region:Dictionary=view.spatial.regions.get(_return_location,{})
	if region.is_empty():return Vector2.INF
	var bounds:Rect2=region.deck.bounds
	for x: int in range(int(bounds.position.x)+30,int(bounds.end.x)-30,42):
		for y: int in range(int(bounds.position.y)+30,int(bounds.end.y)-30,42):
			var candidate := Vector2(x,y)
			if _safe_home(candidate,_return_height):
				return candidate
	return Vector2.INF


func leave(emergency := false) -> bool:
	if phase != Phase.IN_ROOM or (not emergency and not near_exit()):
		return false
	if not _choose_return().is_finite():
		return false # Keep the open return endpoint, never strand a half-travel.
	_stop_actor()
	_transition(Phase.RETURNING)
	return true


func _arrive_home() -> bool:
	var chosen := _choose_return()
	if not chosen.is_finite():
		return false
	view.actor.location_id = _return_location
	view.actor.surfaces = _return_surfaces
	view.actor.walls = _return_walls
	view.actor.water_volumes = _return_water
	view.actor.emergency_anchor = _return_emergency
	_set_actor_at(chosen,_return_height)
	in_room = false
	_room_art.hide()
	_close_home()
	view.cam.limit_left = _return_camera.left
	view.cam.limit_top = _return_camera.top
	view.cam.limit_right = _return_camera.right
	view.cam.limit_bottom = _return_camera.bottom
	view.utility_artifacts.camera_locked = _return_camera.locked
	if _return_camera.locked:
		view.cam.position = _return_camera.position
	else:
		view._update_camera()
	view.cam.reset_smoothing()
	view.utility_artifacts.rewind_motion.discard_interval()
	view.utility_artifacts.portals.reset_traveler_trace()
	view.hud.visible = _return_hud
	return true


func _resume_exterior() -> void:
	for id: String in _frozen:
		var body := view.entities.get_entity(id) as Body
		if is_instance_valid(body):
			body.set_physics_process(_frozen[id])
	_frozen.clear()
	view.actor.set_physics_process(_return_actor_physics)


func near_exit() -> bool:
	return in_room and view.actor.position.distance_to(RETURN_DOOR) <= REACH+view.actor.foot_radius() \
		and view.actor.motion.elevation < 65.0


func route(event: InputEvent) -> bool:
	if addresses.busy():return true
	if not running():
		return false
	if moving_between_rooms():
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		match view._event_key(event):
			KEY_E:
				leave()
			KEY_HOME:
				leave(true)
			KEY_ESCAPE:
				view._pause_meadows()
			KEY_V:
				if not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:view._begin_eye_hold()
			KEY_SPACE:
				if view.actor.motion.grounded: view.apply_player_input(view.actor.direction,true)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if view.observer.luna_eyes_open:view.click_walk.begin(event.position,view.actor)
	return true # Only the local movement/jump/pause/return are live in this room.


func tick(dt: float) -> void:
	if addresses.busy():
		addresses.tick(dt)
		return
	if moving_between_rooms():
		_phase_age += dt
		if not _transition_committed and _phase_age >= PHASE_SECONDS:
			_transition_committed = true
			if phase == Phase.LEAVING:
				_arrive_room()
			elif not _arrive_home():
				phase = Phase.IN_ROOM
				_fade.hide()
				view.actor.set_physics_process(_return_actor_physics)
				return
		_fade.modulate.a = smoothstep(0.0,1.0,clampf(_phase_age/PHASE_SECONDS,0.0,1.0)) if not _transition_committed \
			else 1.0-smoothstep(0.0,1.0,clampf((_phase_age-PHASE_SECONDS)/PHASE_SECONDS,0.0,1.0))
		if _phase_age >= PHASE_SECONDS*2:
			_fade.hide()
			phase = Phase.IN_ROOM if in_room else Phase.IDLE
			if in_room: view.actor.set_physics_process(_return_actor_physics)
			else: _resume_exterior()
		return
	if phase != Phase.IN_ROOM:
		return
	var radius := maxf(view.actor.motion.safe_margin+4.0,20.0)
	var safe := ROOM.grow(-minf(radius,ROOM.size.y*.4))
	var clamped: Vector2 = view.actor.position.clamp(safe.position,safe.end)
	if clamped.distance_to(view.actor.position)>.01 or absf(view.actor.motion.elevation)>150.0:
		_set_actor_at(clamped,0.0) # Real room boundary; Home is always a recovery option.
	_room_clock += dt
	_room_threshold.tick(dt)
	_room_door.position = RETURN_DOOR-Vector2(0,DOOR_HEIGHT*.5+10.0+sin(_room_clock*1.6)*5.0)


func update_camera() -> void:
	view.cam.position = view.actor.position-Vector2(0,88)


func present(dt:=0.0) -> void:
	if not addresses.busy():addresses.tick(dt)
	if moving_between_rooms():
		_hint.hide()
		return
	var item := ground_door()
	var address_id:=addresses.nearest() if not in_room else ""
	var address_row:=addresses.row_for(address_id)
	var show := near_exit() if in_room else (_available() and (not address_row.is_empty() or (not item.is_empty() and near_home())))
	_hint.visible = show
	if not show:
		return
	var label := "E  ·  Вернуться" if in_room else "E  ·  Войти"
	if not in_room and addresses.active() and view.hud.active_tool()!="portal-gun":label+="   X · Закрыть"
	if _hint.text != label:
		_hint.text = label
		_hint.reset_size()
	var sprite: Sprite2D = _room_door if in_room else (address_row.icon if not address_row.is_empty() else item["icon"])
	var origin: Vector2 = sprite.get_global_transform_with_canvas().origin
	var half_width: float = sprite.texture.get_width()*sprite.get_global_transform_with_canvas().get_scale().x*.5
	var size := _hint.get_combined_minimum_size()
	var viewport: Vector2 = view.get_viewport_rect().size
	_hint.position = Vector2(clampf(origin.x+half_width+10.0,8.0,viewport.x-size.x-8.0),
		clampf(origin.y-8.0,8.0,viewport.y-size.y-8.0))

func restore_room(point: Vector2,motion: Dictionary) -> bool:
	if not ROOM.has_point(point) or not enter(true): return false
	tick(PHASE_SECONDS*2.0+.001)
	if not in_room: return false
	_set_actor_at(point,0.0)
	if not view.actor.motion.load_snapshot(motion,point,view.actor.surfaces,0.0) or view.actor.motion.elevation>150.0:
		return false
	view.actor._sync_projection()
	update_camera()
	view.cam.reset_smoothing()
	return true
