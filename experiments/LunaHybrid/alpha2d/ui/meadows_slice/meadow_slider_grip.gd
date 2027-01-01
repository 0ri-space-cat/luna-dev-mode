extends Control
## The rail still jumps to a position. Dragging its handle instead moves
## in deliberate logical steps, independent of how wide the value range is.
const PIXELS_PER_STEP := 2.0
const FAR_DRAG := 38.0

var slider: HSlider
var _dragging := false
var _changed := false
var _start_x := 0.0
var _start_value := 0.0


func _ready() -> void:
	slider = get_parent() as HSlider
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_HSIZE
	focus_mode = Control.FOCUS_NONE


func _has_point(point: Vector2) -> bool:
	if not is_instance_valid(slider) or not slider.editable:
		return false
	var half := slider.get_theme_icon("grabber").get_size() * .5
	var ratio := (1.0-slider.ratio) if slider.is_layout_rtl() else slider.ratio
	var center := Vector2(lerpf(half.x,size.x-half.x,ratio),size.y*.5)
	return Rect2(center-half,half*2.0).has_point(point)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not _dragging:
			_dragging = true
			_changed = false
			_start_x = event.position.x
			_start_value = slider.value
			slider.grab_focus()
			slider.drag_started.emit()
		elif not event.pressed:
			_end_drag()
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_end_drag()
			return
		# GUI events are local to the scaled editor. The same small physical
		# pointer motion should advance one dial step at every viewport size.
		var distance: float = (event.position.x - _start_x)*get_global_transform_with_canvas().x.length()
		if slider.is_layout_rtl():
			distance = -distance
		# Gentle motion is precise; a long sweep past the rail can reach
		# extremes without repeatedly grabbing the handle.
		var extra := maxf(absf(distance)-FAR_DRAG,0.0)
		var steps := floorf((absf(distance)+extra*extra*.035+.0001)/PIXELS_PER_STEP)
		var before := slider.value
		slider.value = _start_value + signf(distance)*steps*slider.step
		_changed = _changed or not is_equal_approx(before,slider.value)
		accept_event()


func _end_drag() -> void:
	if _dragging:
		_dragging = false
		slider.drag_ended.emit(_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_end_drag()
