extends Control
## Shared title and pause presentation. Godot Buttons own keyboard focus and presses.
signal start_requested
signal resume_requested
signal map_requested

const Controls = preload("res://ui/meadows_slice/meadow_controls.gd")
const Pixel = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const TitleArt = preload("res://assets/meadows_slice/ui/menu/luna-title.jpg")
const INK := Color("#17122e")
const TEXT := Color("#fff1ff")
const PALE := Color("#d2b7ec")
const PINK := Color("#f383ff")
const CYAN := Color("#8de8ff")

var title_mode := false
var _settings := false
var _stage := Control.new()
var _buttons: Array[Button] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_stage.draw.connect(_paint)
	resized.connect(_layout)
	visibility_changed.connect(_refresh)
	_refresh()

func _layout() -> void:
	var basis := Vector2(1280,720)
	var ratio := minf(size.x/basis.x, size.y/basis.y)
	_stage.size = basis
	_stage.scale = Vector2.ONE * ratio
	_stage.position = ((size-basis*ratio)*0.5).round()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#110b27") if title_mode else Color(0.055,0.038,0.11,0.55))

func _refresh() -> void:
	if not is_node_ready():
		return
	_layout()
	_build()

func _button(text_: String, at: Vector2, width: float, action: Callable) -> void:
	var b := Button.new()
	b.text = text_
	b.position = at
	b.size = Vector2(width,62 if title_mode else 56)
	b.modulate.a = 0.0 # Native hit area, focus and press; paint is shared below.
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_stage.add_child(b)
	b.mouse_entered.connect(_stage.queue_redraw)
	b.mouse_exited.connect(_stage.queue_redraw)
	b.focus_entered.connect(_stage.queue_redraw)
	b.focus_exited.connect(_stage.queue_redraw)
	b.button_down.connect(_stage.queue_redraw)
	b.button_up.connect(_stage.queue_redraw)
	b.pressed.connect(action)
	_buttons.append(b)

func _build() -> void:
	for b in _buttons:
		_stage.remove_child(b)
		b.queue_free()
	_buttons.clear()
	var y := 332 if title_mode else 214
	var x := 65 if title_mode else 64
	if _settings:
		_button(_fullscreen_label(),Vector2(x,y),286,_toggle_fullscreen)
		_button("Назад",Vector2(x,y+72),256,_show_settings.bind(false))
	elif title_mode:
		_button("Начать игру",Vector2(x,y),305,func():start_requested.emit())
		_button("Настройки",Vector2(x+24,y+76),260,_show_settings.bind(true))
		_button("Выход",Vector2(x+48,y+152),157,func():get_tree().quit())
	else:
		_button("Продолжить",Vector2(x,y),292,func():resume_requested.emit())
		_button("Карта",Vector2(x,y+74),171,func():map_requested.emit())
		_button("Настройки",Vector2(x,y+148),255,_show_settings.bind(true))
	for i in _buttons.size():
		var b := _buttons[i]
		b.focus_previous = b.get_path_to(_buttons[posmod(i-1,_buttons.size())])
		b.focus_next = b.get_path_to(_buttons[posmod(i+1,_buttons.size())])
		b.focus_neighbor_top = b.focus_previous
		b.focus_neighbor_bottom = b.focus_next
	if visible:
		_buttons.front().grab_focus()
	_stage.queue_redraw()

func _show_settings(on: bool) -> void:
	_settings = on
	_build()

func _fullscreen_label() -> String:
	return "Полный экран: да" if get_window().mode == Window.MODE_FULLSCREEN else "Полный экран: нет"

func _toggle_fullscreen() -> void:
	get_window().mode = Window.MODE_WINDOWED if get_window().mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	_buttons.front().text = _fullscreen_label()
	_stage.queue_redraw()

func open_pause() -> void:
	_settings = false
	show()
	_build()

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key != KEY_ESCAPE:
		return
	if _settings:
		_show_settings(false)
	elif not title_mode:
		resume_requested.emit()
	get_viewport().set_input_as_handled()

func _step(rect: Rect2, notch: float) -> PackedVector2Array:
	var p := rect.position
	var e := rect.end
	return PackedVector2Array([p+Vector2(notch,0),Vector2(e.x-notch,p.y),Vector2(e.x,p.y+notch),
		Vector2(e.x,e.y-notch),Vector2(e.x-notch,e.y),Vector2(p.x+notch,e.y),Vector2(p.x,e.y-notch),Vector2(p.x,p.y+notch)])

func _outline(points: PackedVector2Array, tint: Color, width: float) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	_stage.draw_polyline(closed,tint,width,true)

func _label(words: String, at: Vector2, point_size: int, tint: Color = TEXT, pixel: bool = false) -> void:
	_stage.draw_string(Pixel if pixel else ThemeDB.fallback_font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size,tint)

func _paint() -> void:
	if title_mode:
		_stage.draw_texture_rect(TitleArt,Rect2(0,0,1280,720),false)

	else:
		var rail := _step(Rect2(44,118,328,366),16)
		_stage.draw_colored_polygon(rail,Color("#201538ef"))
		_outline(rail,Color("#9860b8"),2)
		_label("ПАУЗА",Vector2(67,180),34,TEXT,true)
	if not title_mode or _settings:
		_paint_guide()
	for i in _buttons.size():
		_paint_button(_buttons[i],i)

func _paint_button(b: Button, index: int) -> void:
	var pointer_over := _buttons.any(func(button: Button): return button.is_hovered())
	var active := b.is_hovered() or (not pointer_over and b.has_focus())
	var r := Rect2(b.position,b.size)
	var rim := Color("#ffa4ff") if active else Color("#b899db")
	var points := _step(r,10)
	# Flat fill; focus is a thin emission line, not a raised edge or shadow.
	if active:
		_outline(points,Color(0.94,0.27,1.0,0.16),10)
		_outline(points,Color(0.94,0.27,1.0,0.38),5)
	_stage.draw_colored_polygon(points,Color("#38195a") if active else Color("#211a44"))
	_outline(points,rim,2.0)
	var pos := r.position+Vector2(24,r.size.y*0.5-5)
	if not _settings and index==0:
		_stage.draw_colored_polygon(PackedVector2Array([pos+Vector2(-5,-8),pos+Vector2(9,0),pos+Vector2(-5,8)]),rim)
	elif not _settings and not title_mode and index==1:
		_paint_map_icon(pos,rim)
	elif not _settings and ((title_mode and index==1) or (not title_mode and index==2)):
		_stage.draw_arc(pos,6.6,0,TAU,24,rim,1.8,true)
		for j in 8:
			var spoke := Vector2.RIGHT.rotated(j*TAU/8.0)
			_stage.draw_line(pos+spoke*7,pos+spoke*10,rim,2,true)
	elif not _settings and title_mode and index==2:
		_stage.draw_arc(pos,8,-PI*.21,PI*1.21,24,rim,2,true)
		_stage.draw_line(pos+Vector2(0,-11),pos,rim,2,true)
	else:
		_stage.draw_circle(pos,3,rim)
	var size_px := 22
	while size_px > 12 and Pixel.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x > r.size.x-56:
		size_px -= 1
	_label(b.text,r.position+Vector2(44,r.size.y*0.5+size_px*0.36),size_px,TEXT,true)


func _paint_map_icon(center: Vector2, tint: Color) -> void:
	# A folded paper map with two seams and a contrasting waypoint.
	var p := PackedVector2Array()
	for corner in [Vector2(-11,-5),Vector2(-4,-9),Vector2(4,-5),Vector2(11,-9),
			Vector2(11,7),Vector2(4,11),Vector2(-4,7),Vector2(-11,11)]:
		p.append(center+corner-Vector2(0,1))
	_outline(p,tint,1.5)
	_stage.draw_line(p[1],p[6],tint,1.2,true)
	_stage.draw_line(p[2],p[5],tint,1.2,true)
	_stage.draw_circle(center+Vector2(0,1),2,CYAN)


func _paint_guide() -> void:
	var panel := _step(Rect2(438,112,792,463),16)
	_stage.draw_colored_polygon(panel,Color("#170f2bee"))
	_outline(panel,Color("#a96ac8"),2)
	_label("УПРАВЛЕНИЕ",Vector2(471,170),30,TEXT,true)
	_stage.draw_line(Vector2(471,187),Vector2(1197,187),Color("#715087"),1)
	var entries := Controls.guide()
	for i in entries.size():
		var column := int(i/8.0)
		var origin := Vector2(471+column*363,206+(i%8)*44)
		var key: String = entries[i][0]
		var key_rect := Rect2(origin,Vector2(108,34))
		_stage.draw_colored_polygon(_step(key_rect,5),Color("#362350"))
		_outline(_step(key_rect,5),Color("#805ba7"),1)
		var w := ThemeDB.fallback_font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		_label(key,origin+Vector2((108-w)*0.5,23),17,CYAN)
		_label(entries[i][1],origin+Vector2(120,23),17,TEXT)
