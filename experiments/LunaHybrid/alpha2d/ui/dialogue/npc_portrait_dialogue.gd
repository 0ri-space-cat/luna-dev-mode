extends RefCounted
## Compact pager for existing scripted NPC dialogue. A single original-scale
## pixel portrait is visible per line; this renderer does not own quest state.
const PORTRAITS := {
	"LUNA": preload("res://alpha2d/assets/dialogue/stickers-large/luna-chibi.png"),
	"LUNA_CHIBI": preload("res://alpha2d/assets/dialogue/stickers-large/luna-chibi.png"),
	"ONI": preload("res://alpha2d/assets/dialogue/stickers-large/oni.png"),
	"YUKI": preload("res://alpha2d/assets/dialogue/stickers-large/yuki.png"),
	"TOFFI": preload("res://alpha2d/assets/dialogue/stickers-large/toffi.png"),
	"MIA": preload("res://alpha2d/assets/dialogue/stickers-large/miya.png"),
	"ORI": preload("res://alpha2d/assets/dialogue/stickers-large/ori.png"),
	"LEIA": preload("res://alpha2d/assets/dialogue/stickers-large/leya.png"),
}
const CAPTIONS := {
	"LUNA":"Луна","LUNA_CHIBI":"Луна","ONI":"Они","YUKI":"Юки",
	"TOFFI":"Тоффи","MIA":"Мия","ORI":"Ори","LEIA":"Лея",
}

static func build(lines: Array[Dictionary]) -> VBoxContainer:
	var view := VBoxContainer.new()
	view.name = "NpcPortraitDialogue"
	view.add_theme_constant_override("separation", 10)
	if lines.is_empty():
		return view
	var words := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#302049")
	bg.border_color = Color("#7655a1")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(10)
	bg.content_margin_left = 12.0
	bg.content_margin_right = 14.0
	bg.content_margin_top = 10.0
	bg.content_margin_bottom = 10.0
	words.add_theme_stylebox_override("panel", bg)
	view.add_child(words)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	words.add_child(row)
	var portrait := TextureRect.new()
	portrait.name = "SpeakerPortrait"
	portrait.custom_minimum_size = Vector2(176,176)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.custom_minimum_size.x = 275.0
	copy.add_theme_constant_override("separation", 12)
	row.add_child(copy)
	var speaker := Label.new()
	speaker.name = "SpeakerName"
	speaker.add_theme_color_override("font_color", Color("#e3b8ff"))
	speaker.add_theme_font_size_override("font_size", 22)
	copy.add_child(speaker)
	var text := Label.new()
	text.name = "Line"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_color_override("font_color", Color("#f8edff"))
	copy.add_child(text)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_END
	controls.add_theme_constant_override("separation", 12)
	view.add_child(controls)
	var prev := Button.new()
	prev.name = "PreviousLine"
	prev.text = "Назад"
	controls.add_child(prev)
	var page := Label.new()
	page.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.custom_minimum_size.x = 72.0
	controls.add_child(page)
	var next := Button.new()
	next.name = "NextLine"
	next.text = "Далее"
	controls.add_child(next)
	controls.visible = lines.size() > 1
	var state := [0]
	var render := func() -> void:
		var i: int = state[0]
		var line: Dictionary = lines[i]
		var id := str(line.get("speaker", "")).to_upper()
		portrait.texture = PORTRAITS.get(id)
		portrait.visible = portrait.texture != null
		speaker.text = str(CAPTIONS.get(id,""))
		speaker.visible = not speaker.text.is_empty()
		text.text = str(line.get("text", ""))
		page.text = "%d / %d" % [i + 1, lines.size()]
		prev.disabled = i == 0
		next.disabled = i == lines.size() - 1
	prev.pressed.connect(func() -> void:
		state[0] = maxi(0, state[0] - 1)
		render.call())
	next.pressed.connect(func() -> void:
		state[0] = mini(lines.size() - 1, state[0] + 1)
		render.call())
	render.call()
	return view
