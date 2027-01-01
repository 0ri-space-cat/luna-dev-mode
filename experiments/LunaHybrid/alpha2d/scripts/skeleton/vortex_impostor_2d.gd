extends Node2D
## Brief embodied scene at the origin of the R42 passage. The apparition
## borrows collision geometry and input, never a world registry ID or inventory.

signal ended

const Body = preload("res://alpha2d/scripts/skeleton/elevation_body_2d.gd")
const REVEAL := 3.0
const CAST := 4.35
const END := 7.0
const LINE := "Ну и где тебя носило? Ты всерьёз думал, что это я?"

var apparition: Body
var _original: Body
var _camera: Camera2D
var _home: Node
var _elapsed := 0.0
var _origin := Vector2.ZERO


func stage(home: Node, origin: Vector2, height: float) -> void:
	_home = home
	_original = home.actor
	_origin = origin
	apparition = Body.new()
	apparition.surfaces = _original.surfaces
	apparition.walls = _original.walls
	apparition.water_volumes = _original.water_volumes
	add_child(apparition)
	apparition.position = origin
	apparition.motion.reset_on_surface(origin, height)
	apparition._marker.color = _original._marker.color
	apparition._sync_projection()
	_original.hide()
	_original.direction = Vector2.ZERO
	_camera = Camera2D.new()
	_camera.position = origin
	_camera.zoom = Vector2.ONE * 1.55
	add_child(_camera)
	_camera.make_current()
	z_index = 5


func _physics_process(delta: float) -> void:
	if not is_instance_valid(apparition):
		return
	var before := _elapsed
	_elapsed = minf(END, before + delta)
	if _elapsed < REVEAL:
		var drive := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		drive.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		drive.y += float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		apparition.direction = drive.limit_length()
	elif before < REVEAL:
		apparition.direction = Vector2.ZERO
		_reveal_original()
	elif _elapsed < CAST:
		_walk_into_view(delta)
	if before < CAST and _elapsed >= CAST:
		apparition.hide()
	if _elapsed < CAST:
		_camera.position = _camera.position.lerp(apparition.position, 1.0 - exp(-8.0 * delta))
	queue_redraw()
	if _elapsed >= END:
		set_physics_process(false)
		ended.emit()


func _reveal_original() -> void:
	var height: float = _original.motion.elevation
	for offset in [Vector2(-95, 10), Vector2(90, 8), Vector2(0, -70), Vector2(0, 60)]:
		var entrance: Vector2 = _origin + offset
		if _home.can_return_traveler(entrance, height) and _original._clear_step(entrance, height):
			_original.position = entrance
			_original.motion.reset_on_surface(entrance, height)
			break
	_original.show()
	_original._sync_projection()


func _walk_into_view(delta: float) -> void:
	var height: float = _original.motion.elevation
	var target: Vector2 = apparition.position
	if _original.position.distance_squared_to(target) <= 56.0 * 56.0:
		return
	var step := _original.position.move_toward(target, delta * 86.0)
	if _home.can_return_traveler(step, height) and _original._clear_step(step, height):
		_original.position = step
		_original.motion.reset_on_surface(step, height)
		_original._sync_projection()


func _draw() -> void:
	if _elapsed < CAST:
		return
	var struck := apparition.position - Vector2(0, apparition.motion.elevation + 17.0)
	var source := _original.position - Vector2(0, _original.motion.elevation + 17.0)
	var since := _elapsed - CAST
	if since < 0.27:
		draw_line(source, struck, Color("#efdffa"), 4.0, true)
	var creature := struck + Vector2(185.0 * since, -80.0 * since - 44.0 * since * since)
	var flap := sin(since * 20.0) * 7.0
	draw_colored_polygon(PackedVector2Array([creature + Vector2(-16, flap), creature + Vector2(-4, 1),
		creature + Vector2(13, -9 - flap), creature + Vector2(9, 7), creature + Vector2(-2, 9)]),
		Color("#695384"))
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(LINE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 19).x
	var point := _camera.position + Vector2(-width * 0.5, 96.0)
	draw_string_outline(font, point, LINE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 19, 7, Color("#241b38"))
	draw_string(font, point, LINE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 19, Color("#f8edff"))
