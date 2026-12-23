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

func _ready() -> void:
	super._ready()
	desktop=Desktop.new()
	add_child(desktop)
	move_child(desktop,0)
	desktop.setup(self,display_path)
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
	desktop.present(game_rect(),display_mode==WINDOWED)

func _paint_title_bar() -> void:
	if not is_instance_valid(title_bar): return
	var r := Rect2(Vector2.ZERO,title_bar.size)
	var fill := Desktop.rounded_style(Color("#fff0f8"),Color("#fff0f8"),11,0)
	fill.corner_radius_bottom_left=0
	fill.corner_radius_bottom_right=0
	title_bar.draw_style_box(fill,r)
	title_bar.draw_line(Vector2(0,r.size.y-1),Vector2(r.size.x,r.size.y-1),Color("#d9b5ed"),1.2,true)
	# One readable title, no shrunken duplicate moon/star/app icon.
	title_bar.draw_string(Pixel,Vector2(16,21),"LUNA: DEV MODE",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#71469e"))

func _input(event: InputEvent) -> void:
	if is_instance_valid(desktop) and desktop.is_app_open():
		if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode)==KEY_ESCAPE:
			desktop.close_app()
			get_viewport().set_input_as_handled()
		return # TextEdit receives normal input; the game does not.
	super._input(event)
