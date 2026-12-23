extends Control
## Astral sunrise wallpaper, approved four-icon rail, and the softly rounded light chrome from 01.
## This is entirely fictional: no host desktop, messages, file system or OS APIs.
const WALL: Texture2D = preload("res://assets/meadows_slice/ui/desktop/astral-sunrise.webp")
const ICONS: Array[Texture2D] = [preload("res://assets/meadows_slice/ui/desktop/icon-game.webp"),preload("res://assets/meadows_slice/ui/desktop/icon-notes.webp"),preload("res://assets/meadows_slice/ui/desktop/icon-messages.webp"),preload("res://assets/meadows_slice/ui/desktop/icon-settings.webp")]
const TEAR_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadows_slice/ui/desktop/tear/tear-00.png"),
	preload("res://assets/meadows_slice/ui/desktop/tear/tear-01.png"),
	preload("res://assets/meadows_slice/ui/desktop/tear/tear-02.png"),
	preload("res://assets/meadows_slice/ui/desktop/tear/tear-03.png"),
	preload("res://assets/meadows_slice/ui/desktop/tear/tear-04.png"),
	preload("res://assets/meadows_slice/ui/desktop/tear/tear-05.png"),
	preload("res://assets/meadows_slice/ui/desktop/tear/tear-06.png"),
	preload("res://assets/meadows_slice/ui/desktop/tear/tear-07.png")]
const NAMES := ["LUNA: DEV MODE","Заметки","Сообщения","Настройки"]
const Pixel = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const Prefs = preload("res://scripts/meadows/meadow_display_preferences.gd")
const INK := Color("#7650a8")
const PALE := Color("#fff0f8")
var host: Control
var buttons: Array[TextureButton] = []
var _frame_rect := Rect2()
var _overlay: Control
var _panel: PanelContainer
var _heading: Label
var _content: VBoxContainer
var _note: TextEdit
var _was_paused := false
var _open_app := -1
var _notes_path := Prefs.PATH
var tabs: Array[Button] = []
var menu_items: Array[Button] = []
var _menu_overlay: Control
var _menu_popup: PanelContainer
var _menu_list: VBoxContainer
var _menu_was_paused := false
var _active_tab := -1
var _last_minute := -1
var game_minimized := false
var game_closed := false
var interaction_enabled := false
var _tear_time := 0.0
var _tear_frame := 0
var _tear_view:=TextureRect.new()
var _window_chrome:=Control.new()

func setup(owner: Control,preferences_path: String) -> void:
	host = owner
	_notes_path = preferences_path
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_tear_view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_tear_view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_tear_view.stretch_mode=TextureRect.STRETCH_SCALE
	_tear_view.texture=TEAR_FRAMES[0]
	var material:=ShaderMaterial.new()
	material.shader=preload("res://assets/meadows_slice/ui/desktop/tear/tear-noise.gdshader")
	material.set_shader_parameter("wallpaper",WALL)
	_tear_view.material=material
	add_child(_tear_view)
	_window_chrome.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_window_chrome)
	_window_chrome.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_window_chrome.draw.connect(_paint_window_chrome)
	for i in ICONS.size():
		var button := TextureButton.new()
		button.texture_normal = ICONS[i]
		button.texture_disabled=ICONS[i]
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = NAMES[i]
		add_child(button)
		button.pressed.connect(_open.bind(i))
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)
		buttons.append(button)
	_make_panel()
	_make_menu_bar()

func present(rect: Rect2,windowed: bool,minimized: bool=false,closed: bool=false) -> void:
	_frame_rect = rect
	game_minimized=minimized or closed
	game_closed=closed
	visible = windowed
	if not windowed and is_app_open(): close_app()
	if not windowed and is_menu_open(): close_menu()
	if is_menu_open(): _place_menu()
	_tear_view.position=tear_rect().position
	_tear_view.size=tear_rect().size
	var side := clampf(size.y*.094,42,76)
	var gap := side*.20
	var x := maxf(14,(size.x*.18-side)*.5)
	var y := (size.y-(4*side+3*gap))*.5
	for i in buttons.size():
		buttons[i].position = Vector2(x,y+i*(side+gap)).round()
		buttons[i].size = Vector2.ONE*side
	queue_redraw()
	_window_chrome.queue_redraw()

static func rounded_style(fill: Color,rim: Color,radius: int,border: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=rim
	style.set_corner_radius_all(radius)
	style.set_border_width_all(border)
	style.anti_aliasing=true
	style.anti_aliasing_size=1.2
	return style

static func centered_baseline(center_y: float,font_size: int) -> float:
	return roundf(center_y+(Pixel.get_ascent(font_size)-Pixel.get_descent(font_size))*.5)

func _draw_menu_moon(center: Vector2) -> void:
	# A small, readable crescent silhouette rather than a scaled app illustration.
	var points:=PackedVector2Array()
	for i in range(25):
		var a:=lerpf(-1.0,-5.24,float(i)/24.0)
		points.append(center+Vector2(cos(a),sin(a))*10.0)
	# The inner contour is offset to the right, making both tips narrow.
	for i in range(1,24):
		var t:=float(i)/24.0
		points.append(center+Vector2(5.3-7.9*sin(PI*t),8.6*cos(PI*t)))
	draw_colored_polygon(points,Color("#624287"))
	points.append(points[0])
	draw_polyline(points,Color("#624287"),1.15,true)

func _rounded(r: Rect2,radius: int,fill: Color,rim: Color,border: int=2) -> void:
	draw_style_box(rounded_style(fill,rim,radius,border),r)

func tear_rect() -> Rect2:
	var extent:=Vector2(size.x*.18,size.x*.18*286.0/460.0)
	return Rect2(size*Vector2(.845,.64)-extent*.5,extent)

func tear_contains(point: Vector2) -> bool:
	var r:=tear_rect()
	# Only the stable white opening, not the broken RGB edge, is traversable.
	return ((point-r.get_center())/(r.size*Vector2(.34,.27))).length_squared()<1.0

func _draw() -> void:
	if not visible: return
	# Full wallpaper, cover-cropped without stretching the sunset illustration.
	var sw := Vector2(WALL.get_size())
	var scale_ := maxf(size.x/sw.x,size.y/sw.y)
	var source := Rect2((sw-size/scale_)*.5,size/scale_)
	draw_texture_rect_region(WALL,Rect2(Vector2.ZERO,size),source)
	# Fixed desktop coordinates; the ordinary window simply occludes it.
	# The original 01's pill-like top panel; no reduced copies of app icons.
	var bar := Rect2(26,11,size.x-52,36)
	_rounded(bar,18,Color(0.94,0.82,1,.87),Color("#d9b8f5"),2)
	_draw_menu_moon(Vector2(51,29))
	# Fictional desktop status shows the *world* clock, never host data.
	if is_instance_valid(host) and is_instance_valid(host.world):
		var minute: int=host.world.world_clock.minute_of_day()
		var status := "%02d:%02d"%[minute/60,minute%60]
		var at := Vector2(size.x-132,29)
		draw_arc(at,8,0,TAU,32,INK,1.8,true)
		draw_line(at,at+Vector2(0,-4),INK,1.7,true)
		draw_line(at,at+Vector2(4,2),INK,1.7,true)
		draw_string(Pixel,Vector2(at.x+16,centered_baseline(at.y,14)),status,HORIZONTAL_ALIGNMENT_LEFT,-1,14,INK)
	if not buttons.is_empty():
		var rail := Rect2(buttons[0].position-Vector2(9,10),Vector2(buttons[0].size.x+18,buttons[3].position.y+buttons[3].size.y-buttons[0].position.y+20))
		_rounded(rail,22,Color(0.95,0.87,1.0,.38),Color(0.98,0.90,1,.8),2)
		for i in buttons.size():
			if (i == 0 and not game_minimized) or buttons[i].is_hovered():
				var r := Rect2(buttons[i].position,buttons[i].size).grow(4)
				_rounded(r,18,Color(1.0,.98,.85,.58),Color("#fff4b7") if i==0 and not game_minimized else Color("#fef5ff"),2)
			if i==0 and not game_minimized:
				_rounded(Rect2(buttons[i].position+Vector2(-12,buttons[i].size.y*.3),Vector2(4,buttons[i].size.y*.4)),3,Color("#fff4b7"),Color("#fff4b7"),0)

func _paint_window_chrome() -> void:
	if not visible: return
	# Rounded cream window frame, with the thin darker edge of concept 01.
	# The game remains a true, unscaled subviewport inside the decorative frame.
	if not game_minimized:
		var f := _frame_rect.grow(9)
		f.position.y -= 30
		f.size.y += 30
		var shadow := rounded_style(Color("#fff0f8"),Color("#6d428f"),18,2)
		shadow.shadow_color=Color(0.25,0.12,0.42,.25)
		shadow.shadow_size=5
		shadow.shadow_offset=Vector2(0,3)
		_window_chrome.draw_style_box(shadow,f)

func _make_panel() -> void:
	_overlay = Control.new()
	_overlay.name = "DesktopApp"
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.hide()
	var shade := ColorRect.new()
	shade.color = Color(.22,.12,.34,.30)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(460,300)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#fff0fa")
	style.border_color = INK
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.content_margin_left=22
	style.content_margin_right=22
	style.content_margin_top=20
	style.content_margin_bottom=20
	_panel.add_theme_stylebox_override("panel",style)
	center.add_child(_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",16)
	_panel.add_child(stack)
	var row := HBoxContainer.new()
	stack.add_child(row)
	_heading = Label.new()
	_heading.add_theme_font_override("font",Pixel)
	_heading.add_theme_font_size_override("font_size",22)
	_heading.add_theme_color_override("font_color",INK)
	_heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(_heading)
	var close := Button.new()
	close.text="×"
	close.custom_minimum_size=Vector2(44,40)
	close.add_theme_font_size_override("font_size",27)
	close.add_theme_color_override("font_color",INK)
	close.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	close.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
	close.pressed.connect(close_app)
	row.add_child(close)
	_content=VBoxContainer.new()
	_content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stack.add_child(_content)

func is_app_open() -> bool:
	return is_instance_valid(_overlay) and _overlay.visible

func set_interaction_enabled(enabled: bool) -> void:
	interaction_enabled=enabled
	for button in buttons:
		button.disabled=not enabled
	for tab in tabs:
		tab.disabled=not enabled
	if not enabled and is_menu_open(): close_menu()
	if not enabled and is_app_open(): close_app()

func _open(index: int) -> void:
	if not visible or not interaction_enabled or not is_instance_valid(host.world): return
	if host.closed and index==0:
		host.reopen_window()
		return
	if is_app_open(): close_app()
	if index==0:
		host.restore_window()
		if get_tree().paused and host.world._pause_menu.visible: host.world._resume_meadows()
		host.frame.grab_focus()
		return
	if index==3:
		if host.closed: return
		host.restore_window()
		if not get_tree().paused: host.world._pause_meadows()
		if host.world._pause_menu.visible: host.world._pause_menu._show_settings(true)
		return
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_note=null
	_open_app=index
	_heading.text=NAMES[index]
	if index==1:
		_note=TextEdit.new()
		_note.text=Prefs.read_notes(_notes_path)
		_note.placeholder_text="Запиши свою мысль…"
		_note.custom_minimum_size=Vector2(410,205)
		_note.size_flags_vertical=Control.SIZE_EXPAND_FILL
		_note.add_theme_font_size_override("font_size",19)
		_note.add_theme_color_override("font_color",INK)
		_note.add_theme_color_override("caret_color",INK)
		var sheet := StyleBoxFlat.new()
		sheet.bg_color=Color("#fdfaff")
		sheet.set_corner_radius_all(8)
		sheet.content_margin_left=12
		sheet.content_margin_right=12
		sheet.content_margin_top=12
		_note.add_theme_stylebox_override("normal",sheet)
		_content.add_child(_note)
	else:
		var empty := Label.new()
		empty.text="Нет сообщений"
		empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		empty.size_flags_vertical=Control.SIZE_EXPAND_FILL
		empty.add_theme_font_size_override("font_size",20)
		empty.add_theme_color_override("font_color",INK)
		_content.add_child(empty)
	_was_paused=get_tree().paused
	if not host.outside: get_tree().paused=true
	_overlay.show()
	if is_instance_valid(_note): _note.grab_focus()

func confirm_close() -> void:
	if not interaction_enabled or host.closed: return
	if is_app_open(): close_app()
	if is_menu_open(): close_menu()
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_note=null
	_open_app=4
	_heading.text="Закрыть игру?"
	var description:=Label.new()
	description.text="Сохранить текущий мир и закрыть окно."
	description.add_theme_color_override("font_color",INK)
	description.add_theme_font_size_override("font_size",19)
	_content.add_child(description)
	var row:=HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",12)
	_content.add_child(row)
	for label in ["Отмена","Сохранить и закрыть"]:
		var button:=Button.new()
		button.text=label
		button.custom_minimum_size=Vector2(170,44)
		button.add_theme_color_override("font_color",INK)
		button.add_theme_color_override("font_hover_color",INK)
		button.add_theme_color_override("font_pressed_color",INK)
		button.add_theme_stylebox_override("normal",rounded_style(Color("#f7dffa"),Color("#cba0e6"),10,2))
		button.add_theme_stylebox_override("hover",rounded_style(Color("#ecd0fa"),Color("#ad81d0"),10,2))
		row.add_child(button)
		if label=="Отмена": button.pressed.connect(close_app)
		else: button.pressed.connect(func():
			if host.close_virtual_game():
				close_app()
			else: description.text="Сначала заверши действие или повтори сохранение.")
	_was_paused=get_tree().paused
	if not host.outside: get_tree().paused=true
	_overlay.show()

func close_app() -> void:
	if not is_app_open(): return
	if is_instance_valid(_note): Prefs.write_notes(_note.text,_notes_path)
	_overlay.hide()
	_open_app=-1
	get_tree().paused=_was_paused
	if host.closed or host.minimized: get_tree().paused=true
	if not game_minimized: host.frame.grab_focus()


func _process(_delta: float) -> void:
	if visible:
		_tear_time=fposmod(_tear_time+_delta,8.0/12.0)
		var next:=int(_tear_time*12.0)%8
		if next!=_tear_frame:
			_tear_frame=next
			_tear_view.texture=TEAR_FRAMES[next]
	if visible and is_instance_valid(host) and is_instance_valid(host.world):
		var minute: int=host.world.world_clock.minute_of_day()
		if minute!=_last_minute:
			_last_minute=minute
			queue_redraw()

func _make_menu_bar() -> void:
	for i in ["Игра","Вид","Окна"].size():
		var button := Button.new()
		button.text=["Игра","Вид","Окна"][i]
		button.toggle_mode=true
		button.position=Vector2(72+i*83,11)
		button.size=Vector2(78,36)
		button.focus_mode=Control.FOCUS_NONE
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font",Pixel)
		button.add_theme_font_size_override("font_size",14)
		button.add_theme_color_override("font_color",INK)
		button.add_theme_color_override("font_hover_color",INK)
		button.add_theme_color_override("font_pressed_color",INK)
		button.add_theme_color_override("font_focus_color",INK)
		button.add_theme_color_override("font_hover_pressed_color",INK)
		button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		button.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
		button.add_theme_color_override("font_disabled_color",Color("#987dbb"))
		button.add_theme_stylebox_override("hover",rounded_style(Color("#fff0f8"),Color("#fff0f8"),10,0))
		button.add_theme_stylebox_override("pressed",rounded_style(Color("#e9ccf9"),Color("#e9ccf9"),10,0))
		add_child(button)
		button.pressed.connect(_show_menu.bind(i))
		tabs.append(button)
	# A regular Control popup inside the game's viewport. Never a real system
	# window, and its transparent outside area intercepts clicks to the world.
	_menu_overlay=Control.new()
	_menu_overlay.name="DesktopMenu"
	_menu_overlay.process_mode=Node.PROCESS_MODE_ALWAYS
	_menu_overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	host.add_child(_menu_overlay)
	_menu_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.gui_input.connect(_menu_outside)
	_menu_popup=PanelContainer.new()
	_menu_popup.mouse_filter=Control.MOUSE_FILTER_STOP
	var style := rounded_style(Color("#fff1fa"),Color("#b18bd8"),12,2)
	style.shadow_color=Color(.25,.14,.4,.18)
	style.shadow_size=5
	style.shadow_offset=Vector2(0,3)
	style.content_margin_top=7
	style.content_margin_bottom=7
	style.content_margin_left=7
	style.content_margin_right=7
	_menu_popup.add_theme_stylebox_override("panel",style)
	_menu_overlay.add_child(_menu_popup)
	_menu_list=VBoxContainer.new()
	_menu_list.add_theme_constant_override("separation",3)
	_menu_popup.add_child(_menu_list)
	_menu_overlay.hide()

func is_menu_open() -> bool:
	return is_instance_valid(_menu_overlay) and _menu_overlay.visible

func _menu_outside(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		for i in tabs.size():
			if tabs[i].get_global_rect().has_point(event.position):
				if i==_active_tab: close_menu()
				else: _show_menu(i)
				return
		close_menu()

func _place_menu() -> void:
	if _active_tab<0 or _active_tab>=tabs.size(): return
	var rect:=tabs[_active_tab].get_global_rect()
	_menu_popup.position=Vector2(minf(rect.position.x,size.x-258),rect.end.y+4)

func _show_menu(index: int) -> void:
	if not visible or not interaction_enabled or not is_instance_valid(host.world) or host.closed: return
	if is_app_open(): close_app()
	if not is_menu_open():
		_menu_was_paused=get_tree().paused
		if not host.outside: get_tree().paused=true
	_active_tab=index
	for i in tabs.size(): tabs[i].set_pressed_no_signal(i==index)
	for child in _menu_list.get_children():
		_menu_list.remove_child(child)
		child.queue_free()
	menu_items.clear()
	var entries: Array = []
	match index:
		0: entries=[["Настройки","settings"],["Сохранить…","save"],["Загрузить…","load"],["Выход в меню","exit"]]
		1: entries=[["Полный экран","full"],["Оконный режим","window"],["Свернуть игру","minimize"]]
		2: entries=[["LUNA: DEV MODE","game"],["Заметки","notes"],["Сообщения","messages"],["Настройки","settings"]]
	for entry in entries:
		var row := Button.new()
		row.text=entry[0]
		if entry[1]=="window": row.text="✓  "+row.text
		row.alignment=HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size=Vector2(233,35)
		row.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		row.add_theme_font_size_override("font_size",16)
		row.add_theme_color_override("font_color",Color("#6d428f"))
		row.add_theme_color_override("font_hover_color",Color("#6d428f"))
		row.add_theme_color_override("font_pressed_color",Color("#6d428f"))
		row.add_theme_color_override("font_focus_color",Color("#6d428f"))
		row.add_theme_color_override("font_hover_pressed_color",Color("#6d428f"))
		var normal := rounded_style(Color(0,0,0,0),Color(0,0,0,0),8,0)
		normal.content_margin_left=10
		var hover := rounded_style(Color("#e9d0f9"),Color("#e9d0f9"),8,0)
		hover.content_margin_left=10
		row.add_theme_stylebox_override("normal",normal)
		row.add_theme_stylebox_override("hover",hover)
		row.add_theme_stylebox_override("pressed",hover)
		row.add_theme_stylebox_override("focus",hover)
		_menu_list.add_child(row)
		row.pressed.connect(_choose_menu.bind(String(entry[1])))
		menu_items.append(row)
	_menu_popup.reset_size()
	_place_menu()
	_menu_overlay.show()
	if not menu_items.is_empty(): menu_items[0].grab_focus()

func close_menu() -> void:
	if not is_menu_open(): return
	_menu_overlay.hide()
	_active_tab=-1
	for tab in tabs: tab.set_pressed_no_signal(false)
	get_tree().paused=_menu_was_paused
	if host.closed or host.minimized: get_tree().paused=true
	if not game_minimized: host.frame.grab_focus()

func _choose_menu(action: String) -> void:
	close_menu()
	match action:
		"continue","game": _open(0)
		"notes": _open(1)
		"messages": _open(2)
		"settings": _open(3)
		"full": host.set_display_mode("FULLSCREEN")
		"window": host.set_display_mode("WINDOWED")
		"minimize": host.minimize_window()
		"save","load","exit":
			host.restore_window()
			if not get_tree().paused: host.world._pause_meadows()
			if host.world._pause_menu.visible:
				if action=="save": host.world._save_from_menu()
				elif action=="load": host.world._pause_menu._show_load(true)
				else: host.world._pause_menu._show_exit(true)
