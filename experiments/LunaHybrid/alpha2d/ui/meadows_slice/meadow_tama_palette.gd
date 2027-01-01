extends Panel

signal chosen(part: String, palette: String)

const Warm = preload("res://alpha2d/ui/meadows_slice/meadow_tamagotchi_theme.gd")
const Colors = preload("res://alpha2d/scripts/meadows/meadow_tool_colors.gd")
const TITLES := ["Покебол","Корпус","Окно"]

var _states: Dictionary = {}
var _tool_art: Array[TextureRect] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for row: int in Colors.PARTS.size():
		var id: String = Colors.PARTS[row]
		var y := 17.0+row*68.0
		var preview := TextureRect.new()
		preview.position = Vector2(21,y+7)
		preview.size = Vector2(39,39)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(preview)
		_tool_art.append(preview)
		var label := Label.new()
		label.text = TITLES[row]
		label.position = Vector2(76,y)
		label.size = Vector2(190,53)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font",Warm.PIXEL)
		label.add_theme_font_size_override("font_size",12)
		label.add_theme_color_override("font_color",Warm.INK)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		var line: Dictionary = {}
		for i: int in Colors.IDS.size():
			var palette: String = Colors.IDS[i]
			var sample: Color = Colors.SWATCHES[i]
			var b := Button.new()
			b.position = Vector2(261+i*52,y+5)
			b.size = Vector2(42,44)
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.tooltip_text = Colors.NAMES[i]
			b.toggle_mode = true
			b.add_theme_stylebox_override("normal",Warm.plate(sample,Color("#84614d"),8))
			b.add_theme_stylebox_override("hover",Warm.plate(sample.lightened(.16),Color("#54321e"),8,2))
			b.add_theme_stylebox_override("pressed",Warm.plate(sample,Color("#54321e"),8,4))
			b.add_theme_stylebox_override("hover_pressed",Warm.plate(sample.lightened(.11),Color("#54321e"),8,4))
			b.add_theme_stylebox_override("focus",Warm.plate(Color.TRANSPARENT,Color("#ffffff"),8,2))
			b.pressed.connect(func(): chosen.emit(id,palette))
			line[palette] = b
			add_child(b)
		_states[id] = line


func refresh(colors: Colors, occupied: bool) -> void:
	for key: String in _states:
		var buttons: Dictionary = _states[key]
		for id: String in buttons:
			buttons[id].disabled = not colors.available(key,id)
			buttons[id].visible = not buttons[id].disabled
			buttons[id].set_pressed_no_signal(colors.selected(key) == id)
	_tool_art[0].texture = colors.ball_texture(occupied)
	_tool_art[1].texture = colors.handheld_texture(occupied)
	var i := Colors.IDS.find(colors.selected("window"))
	_tool_art[2].texture = null
	add_theme_stylebox_override("panel",Warm.plate(
		Colors.SWATCHES[maxi(i,0)].lerp(Color("#fff9ea"),.82),Color("#85573e"),10,2))
	queue_redraw()


func _draw() -> void:
	var sample := get_theme_stylebox("panel") as StyleBoxFlat
	if sample == null:
		return
	var card := Rect2(23,162,34,25)
	draw_style_box(Warm.plate(sample.bg_color,Color("#85573e"),4,2),card)
	draw_line(card.position+Vector2(3,8),card.position+Vector2(31,8),Color("#85573e"))
