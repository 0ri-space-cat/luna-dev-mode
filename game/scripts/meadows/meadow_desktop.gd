extends Control
## Astral sunrise wallpaper, approved four-icon rail, and the softly rounded light chrome from 01.
## This is entirely fictional: no host desktop, messages, file system or OS APIs.
const WALL: Texture2D = preload("res://assets/meadows_slice/ui/desktop/astral-sunrise.webp")
const ICONS: Array[Texture2D] = [preload("res://assets/meadows_slice/ui/desktop/icon-game.webp"),preload("res://assets/meadows_slice/ui/desktop/icon-notes.webp"),preload("res://assets/meadows_slice/ui/desktop/icon-messages.webp"),preload("res://assets/meadows_slice/ui/desktop/icon-settings.webp")]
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

func setup(owner: Control,preferences_path: String) -> void:
	host = owner
	_notes_path = preferences_path
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for i in ICONS.size():
		var button := TextureButton.new()
		button.texture_normal = ICONS[i]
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

func present(rect: Rect2,windowed: bool) -> void:
	_frame_rect = rect
	visible = windowed
	if not windowed and is_app_open(): close_app()
	var side := clampf(size.y*.094,42,76)
	var gap := side*.20
	var x := maxf(14,(rect.position.x-side)*.5)
	var y := (size.y-(4*side+3*gap))*.5
	for i in buttons.size():
		buttons[i].position = Vector2(x,y+i*(side+gap)).round()
		buttons[i].size = Vector2.ONE*side
	queue_redraw()

static func rounded_style(fill: Color,rim: Color,radius: int,border: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=rim
	style.set_corner_radius_all(radius)
	style.set_border_width_all(border)
	style.anti_aliasing=true
	style.anti_aliasing_size=1.2
	return style

func _rounded(r: Rect2,radius: int,fill: Color,rim: Color,border: int=2) -> void:
	draw_style_box(rounded_style(fill,rim,radius,border),r)

func _draw() -> void:
	if not visible: return
	# Full wallpaper, cover-cropped without stretching the sunset illustration.
	var sw := Vector2(WALL.get_size())
	var scale_ := maxf(size.x/sw.x,size.y/sw.y)
	var source := Rect2((sw-size/scale_)*.5,size/scale_)
	draw_texture_rect_region(WALL,Rect2(Vector2.ZERO,size),source)
	# The original 01's pill-like top panel; no reduced copies of app icons.
	var bar := Rect2(26,11,size.x-52,32)
	_rounded(bar,16,Color(0.94,0.82,1,.83),Color("#d9b8f5"),2)
	draw_string(Pixel,Vector2(48,32),"ETERNIA",HORIZONTAL_ALIGNMENT_LEFT,-1,14,INK)
	# Rounded cream window frame, with the thin darker edge of concept 01.
	# The game remains a true, unscaled subviewport inside the decorative frame.
	var f := _frame_rect.grow(9)
	f.position.y -= 30
	f.size.y += 30
	var shadow := rounded_style(Color("#fff0f8"),Color("#6d428f"),18,2)
	shadow.shadow_color=Color(0.25,0.12,0.42,.25)
	shadow.shadow_size=5
	shadow.shadow_offset=Vector2(0,3)
	draw_style_box(shadow,f)
	if not buttons.is_empty():
		var rail := Rect2(buttons[0].position-Vector2(9,10),Vector2(buttons[0].size.x+18,buttons[3].position.y+buttons[3].size.y-buttons[0].position.y+20))
		_rounded(rail,22,Color(0.95,0.87,1.0,.38),Color(0.98,0.90,1,.8),2)
		for i in buttons.size():
			if i == 0 or buttons[i].is_hovered():
				var r := Rect2(buttons[i].position,buttons[i].size).grow(4)
				_rounded(r,18,Color(1.0,.98,.85,.58),Color("#fff4b7") if i==0 else Color("#fef5ff"),2)
			if i==0:
				_rounded(Rect2(buttons[i].position+Vector2(-12,buttons[i].size.y*.3),Vector2(4,buttons[i].size.y*.4)),3,Color("#fff4b7"),Color("#fff4b7"),0)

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

func _open(index: int) -> void:
	if not visible or not is_instance_valid(host.world): return
	if is_app_open(): close_app()
	if index==0:
		if get_tree().paused and host.world._pause_menu.visible: host.world._resume_meadows()
		host.frame.grab_focus()
		return
	if index==3:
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
	get_tree().paused=true
	_overlay.show()
	if is_instance_valid(_note): _note.grab_focus()

func close_app() -> void:
	if not is_app_open(): return
	if is_instance_valid(_note): Prefs.write_notes(_note.text,_notes_path)
	_overlay.hide()
	_open_app=-1
	get_tree().paused=_was_paused
	host.frame.grab_focus()
