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
		_button("Настройки",Vector2(x+12,y+76),272,_show_settings.bind(true))
		_button("Выход",Vector2(x+12,y+152),258,func():get_tree().quit())
	else:
		_button("Продолжить",Vector2(x,y),292,func():resume_requested.emit())
		_button("Карта",Vector2(x,y+74),264,func():map_requested.emit())
		_button("Настройки",Vector2(x,y+148),264,_show_settings.bind(true))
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
	if title_mode:
		_paint_title_button(b,index,active)
		return
	var r := Rect2(b.position,b.size)
	var points := _step(r,12)
	if active:
		_outline(points,Color(0.96,0.29,1.0,0.20),15)
		_outline(points,Color(0.96,0.29,1.0,0.53),7)
	_stage.draw_colored_polygon(points,Color("#43236b") if active else Color("#211a44"))
	_outline(points,PINK if active else Color("#b499df"),3 if active else 2)
	var mark := r.position+Vector2(24,28)
	var mark_tint := TEXT if active else PALE
	if index==0 and not _settings:
		_stage.draw_colored_polygon(PackedVector2Array([mark+Vector2(-5,-9),mark+Vector2(9,0),mark+Vector2(-5,9)]),mark_tint)
	elif not _settings and ((title_mode and index==1) or (not title_mode and index==2)):
		_stage.draw_arc(mark,7,0,TAU,24,mark_tint,2,true)
		for j in 8:
			var spoke := Vector2.RIGHT.rotated(j*TAU/8.0)
			_stage.draw_line(mark+spoke*7,mark+spoke*11,mark_tint,3,true)
		_stage.draw_circle(mark,2,mark_tint)
	elif title_mode and index==2 and not _settings:
		_stage.draw_arc(mark,8,-PI*.21,PI*1.21,24,mark_tint,2.5,true)
		_stage.draw_line(mark+Vector2(0,-11),mark+Vector2(0,0),mark_tint,2.5,true)
	else:
		_stage.draw_circle(mark,3,CYAN if active else PALE)
	var size_px := 22
	while size_px > 12 and Pixel.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x > r.size.x-65:
		size_px -= 1
	_label(b.text,r.position+Vector2(47,28+size_px*0.36),size_px,TEXT,true)


func _paint_title_button(b: Button, index: int, active: bool) -> void:
	var r := Rect2(b.position,b.size)
	var rim := Color("#ffc5ff") if active else Color("#bc9de4")
	var flare := Color("#f03cff") if active else Color("#9871db")
	# Layered, separate shadows: no surface shared with the other buttons.
	for j in range(13,1,-2):
		var shadow := r.grow(j*0.56)
		shadow.position += Vector2(0,7)
		_stage.draw_colored_polygon(_step(shadow,11),Color(0.06,0.015,0.16,0.11))
	var silhouette := _step(r.grow(2),11)
	_stage.draw_colored_polygon(silhouette,Color("#120d31"))
	if active:
		for j in range(9,1,-2):
			_outline(_step(r.grow(j*0.26),10),Color(flare,0.14),float(j))
	var face := _step(r,10)
	var colors := PackedColorArray()
	for p in face:
		var t := (p.y-r.position.y)/r.size.y
		var top := Color("#66368a") if active else Color("#342453")
		var bottom := Color("#26134e") if active else Color("#151533")
		colors.append(top.lerp(bottom,t))
	_stage.draw_polygon(face,colors)
	_outline(face,rim,1.8)
	var inner := _step(r.grow(-5),7)
	_outline(inner,Color(flare,0.55 if active else 0.30),1.0)
	var pos := r.position+Vector2(27,r.size.y*0.50)
	if index==0 and not _settings:
		_stage.draw_colored_polygon(PackedVector2Array([pos+Vector2(-5,-8),pos+Vector2(9,0),pos+Vector2(-5,8)]),rim)
	elif index==1 and not _settings:
		_stage.draw_arc(pos,7,0,TAU,24,rim,2,true)
		for j in 8:
			var spoke := Vector2.RIGHT.rotated(j*TAU/8.0)
			_stage.draw_line(pos+spoke*7,pos+spoke*10,rim,2,true)
	elif index==2 and not _settings:
		_stage.draw_arc(pos,8,-PI*.21,PI*1.21,24,rim,2,true)
		_stage.draw_line(pos+Vector2(0,-11),pos,rim,2,true)
	else:
		_stage.draw_circle(pos,3,rim)
	var size_px := 22
	while size_px > 12 and Pixel.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x > r.size.x-66:
		size_px -= 1
	_label(b.text,r.position+Vector2(48,r.size.y*0.5+size_px*0.36),size_px,TEXT,true)


func _paint_guide() -> void:
	var panel := _step(Rect2(438,112,792,486),16)
	_stage.draw_colored_polygon(panel,Color("#170f2bee"))
	_outline(panel,Color("#a96ac8"),2)
	_label("УПРАВЛЕНИЕ",Vector2(471,170),30,TEXT,true)
	_stage.draw_line(Vector2(471,187),Vector2(1197,187),Color("#715087"),1)
	var entries := Controls.guide()
	for i in entries.size():
		var column := int(i/7.0)
		var origin := Vector2(471+column*363,206+(i%7)*51)
		var key: String = entries[i][0]
		var key_rect := Rect2(origin,Vector2(108,34))
		_stage.draw_colored_polygon(_step(key_rect,5),Color("#362350"))
		_outline(_step(key_rect,5),Color("#805ba7"),1)
		var w := ThemeDB.fallback_font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		_label(key,origin+Vector2((108-w)*0.5,23),17,CYAN)
		_label(entries[i][1],origin+Vector2(120,23),17,TEXT)
