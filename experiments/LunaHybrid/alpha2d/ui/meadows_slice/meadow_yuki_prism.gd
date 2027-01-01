extends RefCounted
## Shared stationery for the Candy Prism desktop and its read-only apps.
const INK := Color("#392253")
const MUTED := Color("#71587b")
const PAPER := Color("#fff7fef7")
const EDGE := Color("#efd7ee")
const SELECTED := Color("#f1e2fb")
const VIOLET := Color("#bc8dec")


static func plate(fill: Color, rim: Color, radius: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_corner_detail(16)
	style.set_content_margin_all(margin)
	return style


static func window() -> StyleBoxFlat:
	var style := plate(PAPER, Color("#fffbff"), 28, 17)
	style.shadow_color = Color("#240a364b")
	style.shadow_size = 24
	style.shadow_offset = Vector2(0, 10)
	return style


static func glass(radius: int, margin: int) -> StyleBoxFlat:
	var style := plate(Color("#eac5eb44"), Color("#ffe4f9a0"), radius, margin)
	style.border_width_top = 2
	style.shadow_color = Color("#260d3b55")
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 4)
	return style


static func button(control: Button, fill := PAPER, rim := EDGE, radius := 13, margin := 8) -> void:
	control.add_theme_stylebox_override(&"normal", plate(fill,rim,radius,margin))
	control.add_theme_stylebox_override(&"hover", plate(fill.lerp(Color.WHITE,.28),VIOLET,radius,margin))
	control.add_theme_stylebox_override(&"pressed", plate(fill.lerp(VIOLET,.28),VIOLET,radius,margin))
	control.add_theme_stylebox_override(&"focus", plate(Color.TRANSPARENT,Color("#8e54bd"),radius,0))
	for state in [&"font_color",&"font_pressed_color",&"font_hover_color",&"font_focus_color"]:
		control.add_theme_color_override(state,INK)
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func heading(label: Label, pts := 25) -> void:
	var bold := FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = .55
	label.add_theme_font_override(&"font",bold)
	label.add_theme_font_size_override(&"font_size",pts)
	label.add_theme_color_override(&"font_color",INK)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


static func badge(parent: Control, art: Texture2D, color: Color, edge := 44) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2.ONE * edge
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skin := plate(color,Color("#fffaff"),roundi(edge*.29),roundi(edge*.19))
	skin.shadow_color = Color("#3d144d40")
	skin.shadow_size = 3
	skin.shadow_offset = Vector2(0,2)
	panel.add_theme_stylebox_override(&"panel",skin)
	parent.add_child(panel)
	var icon := TextureRect.new()
	icon.texture = art
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	panel.add_child(icon)
	return panel


static func sidebar() -> StyleBoxFlat:
	return plate(Color("#f2eaf5"),Color("#f8f2f9"),19,9)


static func preview_well() -> StyleBoxFlat:
	return plate(Color("#eee2f2"),Color("#f4eaf5"),21,12)


static func divider() -> ColorRect:
	var rule := ColorRect.new()
	rule.color = EDGE
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


static func photo(parent: Control, art: Texture2D, extent: Vector2, rounding := 16.0, cover := false) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = art
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.custom_minimum_size = extent
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://alpha2d/ui/meadows_slice/yuki_photo.gdshader")
	shader.set_shader_parameter("image_extent",art.get_size())
	shader.set_shader_parameter("rounded",rounding)
	shader.set_shader_parameter("cover",cover)
	picture.material = shader
	parent.add_child(picture)
	picture.resized.connect(func(): shader.set_shader_parameter("display_extent",picture.size))
	shader.set_shader_parameter("display_extent",picture.size)
	return picture
