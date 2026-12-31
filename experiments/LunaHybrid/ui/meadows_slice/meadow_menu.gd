extends Control
## Shared title and pause presentation. Godot Buttons own keyboard focus and presses.
signal start_requested
signal resume_requested
signal exit_requested
signal save_requested
signal load_requested
var has_profile := false
var session_only:=false
var _status := ""
var _read_display_mode: Callable
var _change_display_mode: Callable

const Controls = preload("res://ui/meadows_slice/meadow_controls.gd")
const Pixel = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const TitleMotion = preload("res://ui/meadows_slice/meadow_title_motion.gd")
const TEXT := Color("#fff1ff")
const PALE := Color("#d2b7ec")
const PINK := Color("#f383ff")
const CYAN := Color("#8de8ff")
const PAUSE_BUTTON_ORIGIN := Vector2(61,293)
const PAUSE_GUIDE_RECT := Rect2(451,72,771,580)
const PAUSE_CARD_SIZE := Vector2(357,226)
const PAUSE_CARD_ORIGIN := Vector2(19,86)
const PAUSE_CARD_STEP := Vector2(375,242)
const PAUSE_ROW_ORIGIN := Vector2(16,62)
const PAUSE_ROW_STEP := 34
const PAUSE_COLUMN_WIDTH := 333
const PAUSE_KEY_WIDTH := 82
const PAUSE_GUIDE_FONT_SIZE := 16

var title_mode := false
var death_mode:=false
var virtual_title := false
var _settings := false
var _confirm_exit := false
var _confirm_load := false
var _stage := Control.new()
var _buttons: Array[Button] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	if title_mode:
		var art := TitleMotion.new()
		art.show_behind_parent = true
		_stage.add_child(art)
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
	draw_rect(Rect2(Vector2.ZERO,size),Color("#110b27") if title_mode else Color(0.055,0.038,0.11,0.45))

func _refresh() -> void:
	if not is_node_ready():
		return
	_layout()
	_build()

func _button(text_: String, at: Vector2, width: float, action: Callable) -> void:
	var b := Button.new()
	b.text = text_
	b.position = at
	b.size = Vector2(width,62 if title_mode else 51)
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
	var y := 332.0 if title_mode else PAUSE_BUTTON_ORIGIN.y
	var x := 65.0 if title_mode else PAUSE_BUTTON_ORIGIN.x
	if death_mode:
		if has_profile:_button("Загрузить",Vector2(x,y),278,func():load_requested.emit())
		_button("В главное меню",Vector2(x,y+(62 if has_profile else 0)),291,func():exit_requested.emit())
	elif _confirm_exit:
		_button("Назад",Vector2(x,y),208,_show_exit.bind(false))
		_button("Выход" if session_only else "В главное меню",Vector2(x,y+74),291,func():exit_requested.emit())
	elif _confirm_load:
		_button("Назад",Vector2(x,y),208,_show_load.bind(false))
		_button("Загрузить",Vector2(x,y+74),291,_load_confirmed)
	elif _settings:
		_button(_fullscreen_label(),Vector2(x,y),286,_toggle_fullscreen)
		_button("Назад",Vector2(x,y+72),256,_show_settings.bind(false))
	elif title_mode:
		var step := 76 if has_profile else 0
		if has_profile:
			_button("Продолжить",Vector2(x,y),305,func():load_requested.emit())
			_button("Новая игра",Vector2(x+12,y+76),280,func():start_requested.emit())
		else:
			_button("Начать игру",Vector2(x,y),305,func():start_requested.emit())
		_button("Настройки",Vector2(x+24,y+76+step),280,_show_settings.bind(true))
		_button("Выход",Vector2(x+48,y+152+step),200,_exit_title)
	else:
		_button("Продолжить",Vector2(x,y),278,func():resume_requested.emit())
		if not session_only:
			_button("Сохранить",Vector2(x+10,y+62),250,func():save_requested.emit())
			_button("Загрузить",Vector2(x+20,y+124),250,_show_load.bind(true))
		_button("Настройки",Vector2(x+30,y+(62 if session_only else 186)),250,_show_settings.bind(true))
		_button("Выход",Vector2(x+40,y+(124 if session_only else 248)),159,_show_exit.bind(true))
	for i in _buttons.size():
		var b := _buttons[i]
		b.focus_previous = b.get_path_to(_buttons[posmod(i-1,_buttons.size())])
		b.focus_next = b.get_path_to(_buttons[posmod(i+1,_buttons.size())])
		b.focus_neighbor_top = b.focus_previous
		b.focus_neighbor_bottom = b.focus_next
	if visible:
		_buttons.front().grab_focus()
	_stage.queue_redraw()

func _exit_title() -> void:
	if virtual_title: exit_requested.emit()
	else: get_tree().quit()

func _show_settings(on: bool) -> void:
	_settings = on
	_build()

func _show_exit(on: bool) -> void:
	_confirm_exit = on
	_build()

func _show_load(on: bool) -> void:
	_confirm_load=on
	_status=""
	_build()

func _load_confirmed() -> void:
	_show_load(false)
	load_requested.emit()

# The prototype shell supplies an in-game display setting independently of
# the actual system-window setting used by the legacy standalone scene.
func configure_virtual_display(read_mode: Callable, change_mode: Callable) -> void:
	_read_display_mode = read_mode
	_change_display_mode = change_mode
	if _settings and is_node_ready(): _build()

func _fullscreen_label() -> String:
	if _read_display_mode.is_valid():
		return "Экран: оконный" if _read_display_mode.call() == "WINDOWED" else "Экран: полный"
	return "Полный экран: да" if get_window().mode == Window.MODE_FULLSCREEN else "Полный экран: нет"

func _toggle_fullscreen() -> void:
	if _read_display_mode.is_valid() and _change_display_mode.is_valid():
		_change_display_mode.call("FULLSCREEN" if _read_display_mode.call() == "WINDOWED" else "WINDOWED")
	else:
		get_window().mode = Window.MODE_WINDOWED if get_window().mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	_buttons.front().text = _fullscreen_label()
	_stage.queue_redraw()

func set_status(value: String) -> void:
	_status = value
	_stage.queue_redraw()

func open_death(profile_exists:bool)->void:
	death_mode=true
	has_profile=profile_exists
	_status=""
	_settings=false
	_confirm_exit=false
	_confirm_load=false
	show()
	_build()

func open_pause() -> void:
	death_mode=false
	_status = ""
	_settings = false
	_confirm_exit = false
	_confirm_load = false
	show()
	_build()

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key != KEY_ESCAPE:
		return
	if death_mode:
		get_viewport().set_input_as_handled()
		return
	if _confirm_exit:
		_show_exit(false)
	elif _confirm_load:
		_show_load(false)
	elif _settings:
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
	if not title_mode:
		if _confirm_exit or _confirm_load or _settings:
			var rail := _step(Rect2(44,178,321,291),14)
			_stage.draw_colored_polygon(rail,Color("#201538f5"))
			_outline(rail,Color("#9860b8"),1)
		if death_mode:
			_label("КОНЕЦ ИГРЫ",Vector2(61,254),27,TEXT,true)
		elif _confirm_exit:
			_label("Выйти из игры?",Vector2(61,228),21,TEXT,true)
			_label("Текущий сеанс завершится",Vector2(61,257),17,PALE)
		elif _confirm_load:
			_label("Загрузить игру?",Vector2(61,228),21,TEXT,true)
			_label("Несохранённое будет потеряно",Vector2(61,257),16,PALE)
		else:
			_label("ПАУЗА",Vector2(61,254),37,TEXT,true)
		if not death_mode:_paint_pause_guide()
	elif _settings:
		_paint_guide()
	for i in _buttons.size():
		_paint_button(_buttons[i],i)
	if not _status.is_empty():
		var top := 636.0 if title_mode else 606.0
		var text_width := ThemeDB.fallback_font.get_string_size(_status,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		var plate := _step(Rect2(61,top,text_width+32,36),7)
		_stage.draw_colored_polygon(plate,Color("#302146f5"))
		_outline(plate,Color("#9f84bf"),1)
		_label(_status,Vector2(77,top+23),16,TEXT)

func _paint_button(b: Button, index: int) -> void:
	var pointer_over := _buttons.any(func(button: Button): return button.is_hovered())
	var active := b.is_hovered() or (not pointer_over and b.has_focus())
	var r := Rect2(b.position,b.size)
	var rim := Color("#ffa4ff") if active else Color("#b899db")
	var points := _step(r,10)
	# Flat fill; focus is a thin emission line, not a raised edge or shadow.
	if title_mode:
		if active:
			_outline(points,Color(0.94,0.27,1.0,0.16),10)
			_outline(points,Color(0.94,0.27,1.0,0.38),5)
		_stage.draw_colored_polygon(points,Color("#38195a") if active else Color("#211a44"))
	else:
		rim = Color("#edb0f4") if active else Color("#9f84bf")
		_stage.draw_colored_polygon(points,Color("#4b2b64") if active else Color("#251c3e"))
	_outline(points,rim,2.0 if title_mode or active else 1.0)
	var pos := r.position+Vector2(24,r.size.y*0.5)
	if not _settings and not _confirm_exit and not _confirm_load and b.text in ["Начать игру","Продолжить","Новая игра"]:
		_stage.draw_colored_polygon(PackedVector2Array([pos+Vector2(-5,-8),pos+Vector2(9,0),pos+Vector2(-5,8)]),rim)
	elif not _settings and not _confirm_exit and not _confirm_load and b.text == "Настройки":
		_stage.draw_arc(pos,6.6,0,TAU,24,rim,1.8,true)
		for j in 8:
			var spoke := Vector2.RIGHT.rotated(j*TAU/8.0)
			_stage.draw_line(pos+spoke*7,pos+spoke*10,rim,2,true)
	elif not _settings and not _confirm_exit and not _confirm_load and b.text == "Выход":
		_stage.draw_arc(pos,8,-PI*.21,PI*1.21,24,rim,2,true)
		_stage.draw_line(pos+Vector2(0,-11),pos,rim,2,true)
	elif not _settings and not _confirm_exit and not _confirm_load and b.text in ["Сохранить","Загрузить"]:
		var shift := -1.0 if b.text == "Сохранить" else 1.0
		_stage.draw_line(pos+Vector2(0,8*shift),pos-Vector2(0,6*shift),rim,2,true)
		var tip:=pos-Vector2(0,6*shift)
		_stage.draw_polyline(PackedVector2Array([tip+Vector2(-5,5*shift),tip,tip+Vector2(5,5*shift)]),rim,2,true)
		_stage.draw_polyline(PackedVector2Array([pos+Vector2(-9,-2*shift),pos+Vector2(-9,-10*shift),pos+Vector2(9,-10*shift),pos+Vector2(9,-2*shift)]),rim,1.8,true)
	else:
		_stage.draw_circle(pos,3,rim)
	var size_px := 20
	if title_mode and not _settings:
		# Pixel.ttf leaves a full cell for spaces and a small right bearing.
		var words := b.text.split(" ")
		var gap := 8.0
		var width := gap * (words.size()-1)
		for word in words:
			width += Pixel.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x
		var bearing := 0 if b.text.ends_with("д") else 1
		var at := (r.get_center()+Vector2(-width*0.5+bearing,10)).round()
		for word in words:
			_label(word,at,size_px,TEXT,true)
			at.x += Pixel.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x + gap
		return
	if not title_mode or _settings:
		while size_px > 12 and Pixel.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x > r.size.x-56:
			size_px -= 1
	_label(b.text,r.position+Vector2(44,r.size.y*0.5+size_px*0.36),size_px,TEXT,true)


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

const GUIDE_GROUPS := [
	["Движение", "#c4d9ff", [Controls.MOVE_GUIDE,"ЛКМ","2×ЛКМ","Пробел"]],
	["Действия", "#ffd0f4", [Controls.ITEM,Controls.EYES,"ПКМ"]],
	["Инструменты", "#d5bdff", ["Shift","⇧ + ЛКМ","E·иконка","Tab"]],
	["Мир и интерфейс", "#ffe2a3", ["ЛКМ/E","ЛКМ·HUD","Esc"]],
]

func _guide_star(center: Vector2, radius: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(center + Vector2.UP.rotated(i*PI/4.0)*radius*(0.32 if i%2 else 1.0))
	_stage.draw_colored_polygon(points,tint)

func _guide_header() -> void:
	var panel := _step(PAUSE_GUIDE_RECT,19)
	_stage.draw_colored_polygon(panel,Color("#241937"))
	_outline(panel,Color("#d3a2f4"),2)
	_outline(_step(PAUSE_GUIDE_RECT.grow(-7),14),Color("#604577"),1)
	var top:=PAUSE_GUIDE_RECT.position
	_stage.draw_circle(top+Vector2(53,46),18,Color("#ffcbff"),true,-1,true)
	_stage.draw_circle(top+Vector2(60,40),16,Color("#241937"),true,-1,true)
	_guide_star(top+Vector2(62,43),9,Color("#fff3ad"))
	_guide_star(top+Vector2(74,31),4,TEXT)
	_label("УПРАВЛЕНИЕ",top+Vector2(96,57),26,TEXT,true)
	_guide_star(top+Vector2(719,45),12,PINK)
	_guide_star(top+Vector2(698,36),5,CYAN)

func _guide_key(key: String, at: Vector2, tint: Color) -> void:
	var width := PAUSE_KEY_WIDTH if key.length()>2 else 44
	var cap := _step(Rect2(at-Vector2(0,14),Vector2(width,27)),6)
	_stage.draw_colored_polygon(cap,tint.darkened(.38))
	cap = _step(Rect2(at-Vector2(0,16),Vector2(width,25)),6)
	_stage.draw_colored_polygon(cap,tint)
	_outline(cap,tint.lightened(.7),1)
	var size_px := 14 if key.length()>5 else (16 if key.length()>3 else 18)
	var w := ThemeDB.fallback_font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x
	while w>width-6. and size_px>10:
		size_px-=1
		w=ThemeDB.fallback_font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x
	_label(key,at+Vector2(round((width-w)/2.0),2),size_px,Color("#27163e"))

# Rects returned here are the same geometry used by the painted menu;
# validate row clearances at either native viewport scale.
static func pause_card_rect(index:int)->Rect2:
	return Rect2(PAUSE_GUIDE_RECT.position+PAUSE_CARD_ORIGIN+Vector2((index%2)*PAUSE_CARD_STEP.x,floori(index/2.0)*PAUSE_CARD_STEP.y),PAUSE_CARD_SIZE)

static func pause_row_anchor(card_index:int,row_index:int)->Vector2:
	return pause_card_rect(card_index).position+PAUSE_ROW_ORIGIN+Vector2(0,row_index*PAUSE_ROW_STEP)

func _paint_pause_guide() -> void:
	_guide_header()
	var actions := {}
	for entry in Controls.guide():
		actions[entry[0]] = entry[1]
	var groups:Array=GUIDE_GROUPS
	if session_only:
		actions={"WASD":"Ходьба (+ стрелки)","ЛКМ":"Идти / взлом / синий портал","2×ЛКМ":"Бежать к точке","Пробел":"Прыжок","Z":"Бег (держать)","E":"Действие прибора","ПКМ":"Шлёпок / янтарный портал","Shift":"Магическая стойка","⇧ + ЛКМ":"Короткий / долгий каст","Tab":"Круг инструментов","M":"Карта мира","ЛКМ·HUD":"Рюкзак / выбор","Esc":"Назад / пауза","Q / X":"Портал: второй / закрыть","±":"Размер портала"}
		groups=[["Движение","#c4d9ff",["WASD","ЛКМ","2×ЛКМ","Пробел","Z"]],["Действия","#ffd0f4",["E","ПКМ","Q / X"]],["Инструменты","#d5bdff",["Shift","⇧ + ЛКМ","Tab","±"]],["Мир и интерфейс","#ffe2a3",["M","ЛКМ·HUD","Esc"]]]
	for i in groups.size():
		var group: Array = groups[i]
		var tint := Color(group[1])
		var card_rect:=pause_card_rect(i)
		var origin:=card_rect.position
		var card:=_step(card_rect,12)
		_stage.draw_colored_polygon(card,Color("#302146"))
		_outline(card,Color("#624c79"),1)
		_guide_star(origin+Vector2(26,28),10,tint)
		_label(group[0],origin+Vector2(48,34),16,tint,true)
		for j in group[2].size():
			var binding = group[2][j]
			var key: String = binding if binding is String else Controls.key_name(binding)
			var at:=pause_row_anchor(i,j)
			_guide_key(key,at,tint)
			_label(actions[key],at+Vector2(PAUSE_KEY_WIDTH+13,6),PAUSE_GUIDE_FONT_SIZE)
