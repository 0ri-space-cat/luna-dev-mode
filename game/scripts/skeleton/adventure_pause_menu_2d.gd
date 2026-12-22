extends CanvasLayer
## The ordinary game menu. The recoverable in-world pauses remain separate.

var _root: Control
var _menu: Control
var _status: Label
var _continue: Button
var _frame: CheckButton
var _save: Callable
var _load: Callable
var _set_mode: Callable
var _select_wallpaper: Callable
var _get_wallpaper: Callable
var _wallpaper_button: Button
var _wallpaper_preview: Control
var _wallpaper_image: TextureRect
var _wallpaper_toggle: CheckButton
var _wallpaper_status: Label


func setup(save: Callable, load_game: Callable, set_mode: Callable, select_wallpaper := Callable(), get_wallpaper := Callable()) -> void:
	_save = save
	_load = load_game
	_set_mode = set_mode
	_select_wallpaper = select_wallpaper
	_get_wallpaper = get_wallpaper
	layer = 8
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED

	_root = Control.new()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.06, 0.13, 0.65)
	_root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_menu = center
	_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 24)
	panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.custom_minimum_size.x = 250
	stack.add_theme_constant_override("separation", 10)
	margin.add_child(stack)

	_continue = _button(stack, "Продолжить", close)
	_button(stack, "Сохранить", _save_pressed)
	_button(stack, "Загрузить", _load_pressed)
	_frame = CheckButton.new()
	_frame.text = "Игровая рамка"
	_frame.toggled.connect(_frame_pressed)
	stack.add_child(_frame)
	_wallpaper_button = _button(stack, "Бонусные обои", _show_wallpaper)
	_wallpaper_button.hide()
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_status)
	_build_wallpaper_preview()
	_root.hide()


func open(mode: String, can_toggle_mode: bool, wallpaper_available := false, wallpaper_enabled := false) -> void:
	_frame.set_pressed_no_signal(mode == "WINDOWED")
	_frame.disabled = not can_toggle_mode
	_wallpaper_button.visible = wallpaper_available and _get_wallpaper.is_valid() and _select_wallpaper.is_valid()
	_wallpaper_toggle.set_pressed_no_signal(wallpaper_enabled)
	_wallpaper_preview.hide()
	_wallpaper_image.texture = null
	_menu.show()
	_status.text = ""
	get_tree().paused = true
	_root.show()
	_continue.grab_focus()


func close() -> void:
	_wallpaper_preview.hide()
	_wallpaper_image.texture = null
	_menu.show()
	_root.hide()
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	if not _root.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_action_pressed("ui_cancel"):
		if _wallpaper_preview.visible: _close_wallpaper()
		else: close()
		get_viewport().set_input_as_handled()


func _button(parent: Control, label: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _save_pressed() -> void:
	_status.text = "Сохранено" if _save.call() else "Сохранение недоступно"


func _load_pressed() -> void:
	get_tree().paused = false
	if _load.call():
		_root.hide()
	else:
		get_tree().paused = true
		_status.text = "Загрузка недоступна"


func _frame_pressed(enabled: bool) -> void:
	if not _set_mode.call("WINDOWED" if enabled else "FULLSCREEN"):
		_frame.set_pressed_no_signal(not enabled)


func _build_wallpaper_preview() -> void:
	_wallpaper_preview = ColorRect.new()
	(_wallpaper_preview as ColorRect).color = Color("#34204e")
	_root.add_child(_wallpaper_preview)
	_wallpaper_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	_wallpaper_preview.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 24
	layout.offset_right = -24
	layout.offset_top = 18
	layout.offset_bottom = -18
	layout.add_theme_constant_override("separation",12)
	var title := Label.new()
	title.text = "Лиловый рассвет"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",22)
	layout.add_child(title)
	_wallpaper_image = TextureRect.new()
	_wallpaper_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wallpaper_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_wallpaper_image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(_wallpaper_image)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(controls)
	_wallpaper_toggle = CheckButton.new()
	_wallpaper_toggle.text = "Использовать на рабочем столе"
	_wallpaper_toggle.toggled.connect(_wallpaper_pressed)
	controls.add_child(_wallpaper_toggle)
	_button(controls,"Назад",_close_wallpaper)
	_wallpaper_status = Label.new()
	_wallpaper_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(_wallpaper_status)
	_wallpaper_preview.hide()


func _show_wallpaper() -> void:
	if not _wallpaper_button.visible or not _get_wallpaper.is_valid(): return
	var art: Texture2D = _get_wallpaper.call()
	if art == null: return
	_wallpaper_image.texture = art
	_wallpaper_status.text = ""
	_menu.hide()
	_wallpaper_preview.show()
	_wallpaper_toggle.grab_focus()


func _close_wallpaper() -> void:
	_wallpaper_preview.hide()
	_wallpaper_image.texture = null
	_menu.show()
	_wallpaper_button.grab_focus()


func _wallpaper_pressed(enabled: bool) -> void:
	if not _wallpaper_preview.visible or not _select_wallpaper.is_valid() or not _select_wallpaper.call(enabled):
		_wallpaper_toggle.set_pressed_no_signal(not enabled)
		_wallpaper_status.text = "Не удалось изменить обои"
	else:
		_wallpaper_status.text = ""
