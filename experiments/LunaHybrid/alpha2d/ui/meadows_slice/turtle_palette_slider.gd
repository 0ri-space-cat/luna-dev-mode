extends PanelContainer
## Test control, on the same HUD canvas as the alpha, opt-in with the turtle.
signal amount_changed(value: float)
signal apply_requested(value: float)
const Profile = preload("res://alpha2d/scripts/meadows/turtle_coat_profile.gd")
var slider := HSlider.new()
var readout := Label.new()
var swatch_preview := TextureRect.new()
var apply_button := Button.new()
var preview_material := ShaderMaterial.new()
const COAT = preload("res://alpha2d/assets/meadows_slice/characters/fauna_coat.gdshader")
var _owns_drag := false

func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#28223fed")
	style.border_color = Color("#7d6a9e")
	style.set_border_width_all(1)
	style.set_corner_radius_all(13)
	style.content_margin_top = 9
	style.content_margin_left = 15
	style.content_margin_right = 15
	style.content_margin_bottom = 9
	add_theme_stylebox_override(&"panel",style)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visibility_changed.connect(func() -> void: _owns_drag = false)
	custom_minimum_size = Vector2(392, 66)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation",10)
	add_child(row)
	swatch_preview.texture = preload("res://alpha2d/assets/meadows_slice/characters/turtle/turtle-0.webp")
	swatch_preview.custom_minimum_size = Vector2(63,47)
	swatch_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	swatch_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	swatch_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_material.shader = COAT
	preview_material.set_shader_parameter(&"coat_mask",Profile.MASKS[0])
	preview_material.set_shader_parameter(&"coat_mask_has_trim",true)
	swatch_preview.material = preview_material
	row.add_child(swatch_preview)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation",1)
	row.add_child(box)
	readout.text = "Предпросмотр окраса"
	readout.add_theme_font_size_override(&"font_size",14)
	readout.add_theme_color_override(&"font_color",Color("#f3e8ff"))
	readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(readout)
	var strip := Control.new()
	strip.custom_minimum_size.y = 25.0
	box.add_child(strip)
	var gradient := Gradient.new()
	var swatches := PackedColorArray()
	var offsets := PackedFloat32Array()
	for i in Profile.SPECTRUM.size():
		swatches.append(Color(Profile.PALETTES[Profile.SPECTRUM[i]][4]))
		offsets.append(float(i) / float(Profile.SPECTRUM.size()-1))
	gradient.offsets = offsets
	gradient.colors = swatches
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 380
	texture.height = 9
	var rail := TextureRect.new()
	rail.texture = texture
	rail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(rail)
	rail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rail.offset_left = 6.0
	rail.offset_right = -6.0
	rail.offset_top = 8.0
	rail.offset_bottom = -8.0
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.001
	slider.scrollable = false
	slider.value = 0.4 # Near emerald; only a deliberate edit repaints.
	var blank := StyleBoxEmpty.new()
	for state in [&"slider", &"grabber_area", &"grabber_area_highlight"]:
		slider.add_theme_stylebox_override(state,blank)
	var knob := _knob()
	for state in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		slider.add_theme_icon_override(state,knob)
	apply_button.text = "Применить"
	apply_button.disabled = true
	apply_button.focus_mode = Control.FOCUS_NONE
	apply_button.pressed.connect(func() -> void: apply_requested.emit(slider.value))
	row.add_child(apply_button)
	strip.add_child(slider)
	slider.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slider.value_changed.connect(func(value: float) -> void: amount_changed.emit(value))
	slider.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			# A click exactly at the current thumb also applies that swatch.
			amount_changed.emit(slider.value)
	)


func _knob() -> ImageTexture:
	var im := Image.create(18,18,false,Image.FORMAT_RGBA8)
	for y in 18:
		for x in 18:
			var r := Vector2(x,y).distance_to(Vector2(8.5,8.5))
			var tone := Color("#fff3fe") if r < 5.9 else Color("#211b35")
			tone.a = clampf(8.6-r,0.0,1.0)
			im.set_pixel(x,y,tone)
	return ImageTexture.create_from_image(im)


func show_preset(id: StringName) -> void:
	if id != &"original":
		var index := Profile.SPECTRUM.find(id)
		if index >= 0:
			slider.set_value_no_signal(float(index)/float(Profile.SPECTRUM.size()-1))
	if id == &"original":
		preview_material.set_shader_parameter(&"coat_enabled",false)
	else:
		show_blend(id,id,0.0)
	apply_button.disabled = true
	readout.text = "Окрас черепашки · " + str(Profile.LABELS.get(id,"Проба цвета"))


func show_blend(a: StringName, b: StringName, amount: float) -> void:
	var colors: Array[Color] = []
	for i in 9:
		colors.append(Color(Profile.PALETTES[a][i]).lerp(Color(Profile.PALETTES[b][i]),amount))
	var slots := [&"fur_shadow", &"fur_mid", &"fur_light", &"accent_shadow", &"accent_mid",
		&"accent_light", &"trim_shadow", &"trim_mid", &"trim_light"]
	for i in slots.size():
		preview_material.set_shader_parameter(slots[i],colors[i])
	preview_material.set_shader_parameter(&"coat_enabled",true)
	apply_button.disabled = false
	if amount < 0.002 or amount > 0.998:
		readout.text = "Окрас черепашки · " + str(Profile.LABELS[a if amount < .5 else b])
	else:
		readout.text = "%s → %s   %d%%" % [Profile.LABELS[a],Profile.LABELS[b],roundi(amount*100.0)]


func owns_pointer(event: InputEvent) -> bool:
	if not visible or not event is InputEventMouse:
		return false
	var inside := get_global_rect().has_point(event.position)
	var owned := _owns_drag
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_owns_drag = inside if event.pressed else false
	return inside or owned
