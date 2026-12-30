extends Control
## Owns the virtual screen, not an operating-system window. The existing game
## remains a single world in its own viewport; only its presentation changes.
## Desktop art is supplied independently after the artistic direction is chosen.
const FULLSCREEN := "FULLSCREEN"
const WINDOWED := "WINDOWED"
signal display_mode_changed(mode: String)

class PointerFrame extends SubViewportContainer:
	# Native scoped mouse routing; keyboard is forwarded exactly once by the
	# shell, even when the paused GUI changes focus or the container resizes.
	func _propagate_input_event(event: InputEvent) -> bool:
		return not event is InputEventKey
var display_mode := FULLSCREEN
var world: Node
var frame: SubViewportContainer
var game_viewport: SubViewport
var title_bar: Control

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	frame = PointerFrame.new()
	frame.name = "GameFrame"
	frame.stretch = true
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.focus_mode = Control.FOCUS_ALL
	add_child(frame)
	game_viewport = SubViewport.new()
	game_viewport.name = "GameViewport"
	game_viewport.world_2d = World2D.new()
	game_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	game_viewport.process_mode = Node.PROCESS_MODE_ALWAYS
	frame.add_child(game_viewport)
	# The container handles scoped mouse input, while the shell owns a single
	# explicit keyboard route (including Esc while a game menu has focus).
	# The title bar is visual only until a desktop design is approved. It never
	# routes input to the game and is not an operating-system decoration.
	title_bar = Control.new()
	title_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(title_bar)
	title_bar.draw.connect(_paint_title_bar)
	frame.mouse_exited.connect(_leave_game_pointer)
	resized.connect(_layout)
	_layout()

func mount_game(scene: Node) -> bool:
	if not is_node_ready() or not is_instance_valid(scene) or scene.get_parent() != null or is_instance_valid(world):
		return false
	world = scene
	# Pausing the world does not disable the shell or the world's explicitly
	# always-processing pause menu. Global Input must not bypass the pause.
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	game_viewport.add_child(world)
	var menu: Variant = world.get("_pause_menu")
	if is_instance_valid(menu) and menu.has_method("configure_virtual_display"):
		menu.configure_virtual_display(func() -> String: return display_mode,set_display_mode)
	frame.grab_focus()
	return true

func set_display_mode(mode: String) -> bool:
	if mode not in [FULLSCREEN,WINDOWED] or not is_node_ready():
		return false
	if display_mode == mode:
		return true
	_leave_game_pointer()
	display_mode = mode
	_layout()
	frame.grab_focus()
	display_mode_changed.emit(display_mode)
	return true

func game_rect() -> Rect2:
	return Rect2(frame.position,frame.size) if is_instance_valid(frame) else Rect2()

func _layout() -> void:
	if not is_instance_valid(frame): return
	var extent := size.floor()
	if display_mode == WINDOWED:
		var available := (extent * Vector2(0.76,0.77)).floor()
		var header := 30.0
		frame.size = Vector2(maxf(2,available.x),maxf(2,available.y-header))
		frame.position = ((extent-frame.size)*0.5+Vector2(0,header*0.5)).floor()
		title_bar.position = frame.position-Vector2(0,header)
		title_bar.size = Vector2(frame.size.x,header)
		title_bar.show()
		title_bar.queue_redraw()
	else:
		frame.position = Vector2.ZERO
		frame.size = extent
		title_bar.hide()
	queue_redraw()

func _draw() -> void:
	# The fallback background is deliberately internal test presentation, not
	# an approved player-facing desktop or another operating system.
	draw_rect(Rect2(Vector2.ZERO,size),Color("#29233e"))

func _leave_game_pointer() -> void:
	if not is_instance_valid(world): return
	if world.has_method("cancel_shell_pointer"):
		world.call("cancel_shell_pointer")
	if world.has_method("_cancel_pointer_gesture"):
		world.call("_cancel_pointer_gesture")
	if world.has_method("_clear_target_preview"):
		world.call("_clear_target_preview")
	# Cursor aim is stored in viewport coordinates, not desktop coordinates.
	if world.get("_aim_pointer") != null:
		world.set("_aim_pointer",Vector2.INF)

func _input(event: InputEvent) -> void:
	if not is_instance_valid(world) or not event is InputEventKey:
		return
	var outer := get_viewport()
	game_viewport.push_input(event,true)
	if is_instance_valid(outer): outer.set_input_as_handled()

func _paint_title_bar() -> void:
	title_bar.draw_rect(Rect2(Vector2.ZERO,title_bar.size),Color("#6b5887"))
	title_bar.draw_string(ThemeDB.fallback_font,Vector2(12,21),"LUNA: Dev Mode",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#f5eaff"))
