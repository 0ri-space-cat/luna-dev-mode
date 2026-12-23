extends "res://scripts/meadows/meadow_display_shell.gd"
## Public prototype entry. The direct world scene remains the independent
## simulation fixture for existing mechanics QA; normal play uses this host.
const Prefs = preload("res://scripts/meadows/meadow_display_preferences.gd")
const Desktop = preload("res://scripts/meadows/meadow_desktop.gd")
const Pixel = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const WORLD := "res://scenes/meadows/interface_demo.tscn"
@export var profile_path := "user://luna_meadows_prototype.json"
@export var display_path := Prefs.PATH
var desktop: Desktop
var minimized := false
var _minimize_previous_pause := false
var window_buttons: Array[Button] = []

func _ready() -> void:
	super._ready()
	desktop=Desktop.new()
	add_child(desktop)
	move_child(desktop,0)
	desktop.setup(self,display_path)
	_setup_window_buttons()
	var scene: Node=load(WORLD).instantiate()
	scene.profile_path=profile_path
	mount_game(scene)
	set_display_mode(Prefs.read_mode(display_path))
	display_mode_changed.connect(func(mode: String): Prefs.write_mode(mode,display_path))
	_layout()

func _layout() -> void:
	super._layout()
	if not is_instance_valid(desktop): return
	if display_mode==WINDOWED:
		# Reserve space for the four meaningful icons. The actual world viewport
		# stays at the same size, with a small rightward offset.
		frame.position.x=roundf(size.x-frame.size.x-size.x*.06)
		title_bar.position.x=frame.position.x
		title_bar.queue_redraw()
	if minimized:
		frame.hide()
		title_bar.hide()
	else:
		frame.show()
	for i in window_buttons.size():
		window_buttons[i].position=Vector2(7+i*27,0)
		window_buttons[i].size=Vector2(27,30)
	desktop.present(game_rect(),display_mode==WINDOWED,minimized)

func _paint_title_bar() -> void:
	if not is_instance_valid(title_bar): return
	var r := Rect2(Vector2.ZERO,title_bar.size)
	var fill := Desktop.rounded_style(Color("#fff0f8"),Color("#fff0f8"),11,0)
	fill.corner_radius_bottom_left=0
	fill.corner_radius_bottom_right=0
	title_bar.draw_style_box(fill,r)
	title_bar.draw_line(Vector2(0,r.size.y-1),Vector2(r.size.x,r.size.y-1),Color("#d9b5ed"),1.2,true)
	# One readable title, no shrunken duplicate moon/star/app icon.
	title_bar.draw_string(Pixel,Vector2(100,Desktop.centered_baseline(r.size.y*.5,16)),"LUNA: DEV MODE",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#71469e"))

func _input(event: InputEvent) -> void:
	if is_instance_valid(desktop) and desktop.is_menu_open():
		if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode)==KEY_ESCAPE:
			desktop.close_menu()
			get_viewport().set_input_as_handled()
		return # The menu's GUI has focus; never forward its keys into the game.
	if is_instance_valid(desktop) and desktop.is_app_open():
		if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode)==KEY_ESCAPE:
			desktop.close_app()
			get_viewport().set_input_as_handled()
		return # TextEdit receives normal input; the game does not.
	if minimized:
		if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode)==KEY_ESCAPE:
			restore_window()
			get_viewport().set_input_as_handled()
		return
	super._input(event)


func _setup_window_buttons() -> void:
	# Three familiar colored circles, entirely fictional actions inside Eternia.
	var actions: Array[Callable]=[_confirm_close,minimize_window,func():set_display_mode("FULLSCREEN")]
	var labels := ["В главное меню","Свернуть","Развернуть"]
	for i in 3:
		var button:=Button.new()
		button.tooltip_text=labels[i]
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.focus_mode=Control.FOCUS_NONE
		for state in ["normal","hover","pressed","focus"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		title_bar.add_child(button)
		button.draw.connect(_paint_window_button.bind(button,i))
		button.mouse_entered.connect(button.queue_redraw)
		button.mouse_exited.connect(button.queue_redraw)
		button.pressed.connect(actions[i])
		window_buttons.append(button)

func _paint_window_button(button: Button,index: int) -> void:
	var c:=button.size*.5
	var colors := [Color("#f08ca7"),Color("#ffd574"),Color("#88dfbd")]
	var rims := [Color("#c46c8e"),Color("#c9a653"),Color("#56b394")]
	var ink:=Color("#6f487d")
	button.draw_circle(c,9.5,rims[index],true,-1,true)
	button.draw_circle(c,8.5,colors[index],true,-1,true)
	if not button.is_hovered() and not button.is_pressed(): return
	match index:
		0:
			button.draw_line(c-Vector2(3.0,3.0),c+Vector2(3.0,3.0),ink,1.8,true)
			button.draw_line(c+Vector2(-3.0,3.0),c+Vector2(3.0,-3.0),ink,1.8,true)
		1: button.draw_line(c-Vector2(4,0),c+Vector2(4,0),ink,1.8,true)
		2: button.draw_rect(Rect2(c-Vector2(3.5,3.5),Vector2(7,7)),ink,false,1.5)

func minimize_window() -> void:
	if minimized or display_mode!=WINDOWED or not is_instance_valid(world): return
	if desktop.is_menu_open(): desktop.close_menu()
	if desktop.is_app_open(): desktop.close_app()
	_leave_game_pointer()
	_minimize_previous_pause=get_tree().paused
	get_tree().paused=true
	minimized=true
	_layout()

func restore_window() -> void:
	if not minimized: return
	minimized=false
	get_tree().paused=_minimize_previous_pause
	_layout()
	frame.grab_focus()

func set_display_mode(mode: String) -> bool:
	if mode not in [FULLSCREEN,WINDOWED]: return false
	if minimized: restore_window()
	return super.set_display_mode(mode)

func _confirm_close() -> void:
	restore_window()
	if not get_tree().paused: world._pause_meadows()
	if world._pause_menu.visible: world._pause_menu._show_exit(true)
