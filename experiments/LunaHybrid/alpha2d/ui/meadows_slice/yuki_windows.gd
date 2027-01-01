extends Control
## Game-local notebook windows. The logical rectangle owns input; only the artwork leans.
signal app_focused(id: String)
signal app_closed(id: String)

const Prism = preload("res://alpha2d/ui/meadows_slice/meadow_yuki_prism.gd")

class AppWindow extends Control:
	var id := ""
	var visual: Control
	var body: VBoxContainer
	var footer: VBoxContainer
	var bar: HBoxContainer
	var floor := Vector2(446,280)
	var restore := Rect2()
	var maximized := false
	var parked := false
	var lean := 0.0
	var motion: Tween
	var geometry: Tween

var active := ""
var windows: Dictionary = {}
var _positions: Dictionary = {}
var _tracking: AppWindow
var _moving := false
var _mouse_origin := Vector2.ZERO
var _start := Rect2()
var _dock_inset := 83.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(_fit_all)


func _workspace() -> Rect2:
	return Rect2(Vector2(17,45),Vector2(maxf(2,size.x-34),maxf(2,size.y-45.0-_dock_inset)))


func reserve_dock(inset: float) -> void:
	var next:=maxf(83.0,inset)
	if is_equal_approx(next,_dock_inset): return
	_dock_inset=next
	_fit_all()


func window_for(id: String) -> AppWindow:
	return windows.get(id) as AppWindow


func is_open(id: String) -> bool:
	var win := window_for(id)
	return is_instance_valid(win) and win.visible and not win.parked


func spawn(id: String, title: String, art: Texture2D, tint: Color, preferred: Vector2, least: Vector2) -> AppWindow:
	if windows.has(id):
		focus_app(id)
		return window_for(id)
	var win := AppWindow.new()
	win.name = "Yuki_" + id
	win.id = id
	win.floor = least
	win.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(win)
	windows[id] = win

	var visual := Control.new()
	visual.mouse_filter = MOUSE_FILTER_IGNORE
	win.add_child(visual)
	visual.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	win.visual = visual
	visual.resized.connect(func(): visual.pivot_offset = visual.size * Vector2(.5,.1))

	var chrome := PanelContainer.new()
	var skin := Prism.window()
	skin.shadow_color = Color("#451f5034")
	skin.shadow_size = 21
	skin.shadow_offset = Vector2(0,8)
	chrome.add_theme_stylebox_override(&"panel",skin)
	visual.add_child(chrome)
	chrome.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation",10)
	chrome.add_child(stack)
	win.bar = HBoxContainer.new()
	win.bar.mouse_filter = MOUSE_FILTER_PASS
	win.bar.mouse_default_cursor_shape = CURSOR_MOVE
	win.bar.add_theme_constant_override(&"separation",8)
	stack.add_child(win.bar)
	Prism.badge(win.bar,art,tint,34)
	var caption := Label.new()
	caption.text = title
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	Prism.heading(caption,19)
	win.bar.add_child(caption)
	_window_button(win.bar,"−","Свернуть",minimize.bind(id))
	var expand := _window_button(win.bar,"","Увеличить / восстановить",maximize.bind(id))
	expand.draw.connect(func():
		var origin := (expand.size * .5).round()
		expand.draw_rect(Rect2(origin-Vector2(4,4),Vector2(8,8)),Prism.INK,false,1.3,true))
	_window_button(win.bar,"×","Закрыть окно",close_app.bind(id))
	stack.add_child(Prism.divider())

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	stack.add_child(scroll)
	var rail := scroll.get_v_scroll_bar()
	rail.add_theme_stylebox_override(&"scroll",Prism.plate(Color.TRANSPARENT,Color.TRANSPARENT,4,0))
	for state in [&"grabber",&"grabber_highlight",&"grabber_pressed"]:
		var thumb := Prism.plate(Color("#d4bedb"),Color.TRANSPARENT,4,0)
		thumb.content_margin_left = 3
		thumb.content_margin_right = 3
		rail.add_theme_stylebox_override(state,thumb)
	win.body = VBoxContainer.new()
	win.body.size_flags_horizontal = SIZE_EXPAND_FILL
	win.body.size_flags_vertical = SIZE_EXPAND_FILL
	win.body.add_theme_constant_override(&"separation",7)
	scroll.add_child(win.body)
	win.footer = VBoxContainer.new()
	win.footer.hide()
	stack.add_child(win.footer)

	var grip := Control.new()
	grip.mouse_filter = MOUSE_FILTER_STOP
	grip.mouse_default_cursor_shape = CURSOR_FDIAGSIZE
	visual.add_child(grip)
	grip.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	grip.offset_left = -20
	grip.offset_top = -20
	grip.offset_right = -5
	grip.offset_bottom = -5
	grip.draw.connect(func():
		grip.draw_line(Vector2(4,11),Vector2(11,4),Color("#c198c8"),1.4,true)
		grip.draw_line(Vector2(8,12),Vector2(12,8),Color("#c198c8"),1.4,true))
	var area := _workspace()
	var start := Rect2(area.get_center() - preferred*.5,preferred)
	if windows.size() > 1:
		start.position += Vector2(34,24) * mini(windows.size()-1,4)
	_set_rect(win,_positions.get(id,start))
	focus_app(id)
	_entrance(win)
	return win


func _window_button(parent: Control, glyph: String, hint: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = glyph
	button.tooltip_text = hint
	button.custom_minimum_size = Vector2(28,27)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	Prism.button(button,Color("#f8edf7"),Color("#eed7ed"),10,3)
	parent.add_child(button)
	button.pressed.connect(action,CONNECT_DEFERRED)
	return button


func focus_app(id: String) -> void:
	var win := window_for(id)
	if not is_instance_valid(win):
		return
	var was_hidden := not win.visible or win.parked
	win.parked = false
	win.show()
	move_child(win,get_child_count()-1)
	active = id
	if was_hidden:
		_entrance(win)
	app_focused.emit(id)


func _entrance(win: AppWindow) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if is_instance_valid(win.motion):
		win.motion.kill()
	win.visual.modulate.a = 0.0
	win.visual.scale = Vector2.ONE * .965
	win.motion = win.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	win.motion.tween_property(win.visual,"modulate:a",1.0,.17)
	win.motion.tween_property(win.visual,"scale",Vector2.ONE,.23)


func minimize(id: String) -> void:
	var win := window_for(id)
	if not is_instance_valid(win):
		return
	if _tracking == win:
		release_pointer()
	if is_instance_valid(win.motion):
		win.motion.kill()
	win.parked = true
	move_child(win,0)
	_focus_last()
	if DisplayServer.get_name() == "headless":
		win.hide()
		return
	win.motion = win.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	win.motion.tween_property(win.visual,"modulate:a",0.0,.13)
	win.motion.tween_property(win.visual,"scale",Vector2.ONE * .96,.15)
	win.motion.chain().tween_callback(win.hide)


func close_app(id: String) -> void:
	var win := window_for(id)
	if not is_instance_valid(win):
		return
	if _tracking == win:
		release_pointer()
	_positions[id] = win.restore if win.maximized else win.get_rect()
	windows.erase(id)
	app_closed.emit(id)
	_focus_last()
	if DisplayServer.get_name() == "headless" or not win.visible:
		remove_child(win)
		win.queue_free()
		return
	# Closing art is inert while it fades, and sits behind living windows.
	for child in win.find_children("*","Control",true,false):
		child.mouse_filter = MOUSE_FILTER_IGNORE
	move_child(win,0)
	if is_instance_valid(win.motion):
		win.motion.kill()
	win.motion = win.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	win.motion.tween_property(win.visual,"modulate:a",0.0,.15)
	win.motion.tween_property(win.visual,"scale",Vector2.ONE * .96,.15)
	win.motion.chain().tween_callback(win.queue_free)


func _focus_last() -> void:
	for i in range(get_child_count()-1,-1,-1):
		var win := get_child(i) as AppWindow
		if win != null and windows.has(win.id) and win.visible and not win.parked:
			focus_app(win.id)
			return
	active = ""
	app_focused.emit("")


func maximize(id: String) -> void:
	var win := window_for(id)
	if not is_instance_valid(win):
		return
	focus_app(id)
	if is_instance_valid(win.geometry):
		win.geometry.kill()
	if not win.maximized:
		win.restore = win.get_rect()
	win.maximized = not win.maximized
	var goal := _workspace() if win.maximized else _inside_workspace(win,win.restore)
	if DisplayServer.get_name() == "headless":
		_set_rect(win,goal)
		return
	win.geometry = win.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	win.geometry.tween_property(win,"position",goal.position,.23)
	win.geometry.tween_property(win,"size",goal.size,.23)


func _inside_workspace(win: AppWindow, requested: Rect2) -> Rect2:
	var area := _workspace()
	var extent := requested.size.clamp(win.floor.min(area.size),area.size).round()
	return Rect2(requested.position.clamp(area.position,area.end-extent).round(),extent)


func _set_rect(win: AppWindow, requested: Rect2) -> void:
	var r := _inside_workspace(win,requested)
	win.size = r.size
	win.position = r.position


func _fit_all() -> void:
	for value in windows.values():
		var win := value as AppWindow
		if is_instance_valid(win.geometry):
			win.geometry.kill()
		_set_rect(win,_workspace() if win.maximized else win.get_rect())


func release_pointer() -> void:
	_tracking = null
	_moving = false


func pointer(event: InputEventMouse) -> bool:
	var local := get_global_transform_with_canvas().affine_inverse() * event.position
	if is_instance_valid(_tracking):
		if event is InputEventMouseMotion:
			var delta := local - _mouse_origin
			if _moving:
				_set_rect(_tracking,Rect2(_start.position+delta,_start.size))
				_tracking.lean = clampf((event as InputEventMouseMotion).velocity.x * .000032,-.033,.033)
			else:
				var available := _workspace().end - _start.position
				_set_rect(_tracking,Rect2(_start.position,(_start.size+delta).min(available)))
			return true
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			release_pointer()
			return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		for i in range(get_child_count()-1,-1,-1):
			var win := get_child(i) as AppWindow
			if win == null or not win.visible or win.parked or not windows.has(win.id) or not win.get_rect().has_point(local):
				continue
			focus_app(win.id)
			var corner := win.get_rect().end - local
			var grip := corner.x < 23 and corner.y < 23
			var drag_bar := win.bar.get_global_rect()
			drag_bar.size.x = maxf(0,drag_bar.size.x-116)
			var drag := drag_bar.has_point(event.position)
			if drag and event.double_click:
				maximize(win.id)
				return true
			if not win.maximized and (drag or grip):
				if is_instance_valid(win.geometry):
					win.geometry.kill()
				_tracking = win
				_moving = drag
				_mouse_origin = local
				_start = win.get_rect()
				return true
			return false
	return false


func _process(delta: float) -> void:
	for value in windows.values():
		var win := value as AppWindow
		if absf(win.lean) > .0001 or absf(win.visual.rotation) > .0001:
			win.visual.rotation = lerpf(win.visual.rotation,win.lean,1.0-exp(-17.0*delta))
			win.lean *= exp(-11.0*delta)
		elif not is_zero_approx(win.visual.rotation):
			win.visual.rotation = 0.0
