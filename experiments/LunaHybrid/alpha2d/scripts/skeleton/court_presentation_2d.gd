extends CanvasLayer
## An isolated, noninteractive view of the Black Void during a hearing.

var _speech: Label


func _init(line: String) -> void:
	layer = 12
	var frame := Control.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.draw.connect(_draw_hearing.bind(frame))
	frame.resized.connect(frame.queue_redraw)
	var text := VBoxContainer.new()
	frame.add_child(text)
	text.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	text.position.y -= 160.0
	text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var speaker := Label.new()
	speaker.text = "Администратор"
	speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speaker.modulate = Color("#cab5eb")
	text.add_child(speaker)
	_speech = Label.new()
	_speech.text = line
	_speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speech.add_theme_font_size_override("font_size", 22)
	text.add_child(_speech)


func _draw_hearing(frame: Control) -> void:
	frame.draw_rect(Rect2(Vector2.ZERO, frame.size), Color("#101019"))
	for index in 61:
		var point := frame.size * Vector2(float((index * 47 + 28) % 263) / 263.0,
			float((index * 71 + 13) % 287) / 287.0)
		frame.draw_circle(point, 1.0 + float(index % 3) * 0.45, Color("#6d648c"))
	var center := frame.size * Vector2(0.5, 0.54)
	_draw_figure(frame, center + Vector2(-72.0, 0.0), 24.0, Color("#a774d5"))
	_draw_figure(frame, center + Vector2(72.0, 0.0), 42.0, Color("#8d849f"))


func _draw_figure(frame: Control, feet: Vector2, height: float, color: Color) -> void:
	frame.draw_line(feet, feet - Vector2(0, height), color, 11.0, true)
	frame.draw_circle(feet - Vector2(0, height + 5.0), 8.0, color)
