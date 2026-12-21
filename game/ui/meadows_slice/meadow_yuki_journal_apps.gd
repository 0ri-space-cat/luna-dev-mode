extends PanelContainer
## Native read-only programs for Yuki's notes and private conversations.
signal dismissed

const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const BEVEL = preload("res://assets/meadows_slice/ui/notebook/desktop_bevel.svg")
const TITLE = preload("res://assets/meadows_slice/ui/notebook/desktop_title.svg")
const CLOSE = preload("res://assets/meadows_slice/ui/notebook/button_close.svg")
const BOOK = preload("res://assets/meadows_slice/ui/notebook/notes_app.svg")
const BIN = preload("res://assets/meadows_slice/ui/notebook/bin.svg")
const GALLERY_ART = preload("res://assets/meadows_slice/ui/notebook/restored/gallery.svg")
const PHOTOS := [
	preload("res://assets/meadows_slice/ui/notebook/restored/photo-1.webp"),
	preload("res://assets/meadows_slice/ui/notebook/restored/photo-2.webp"),
	preload("res://assets/meadows_slice/ui/notebook/restored/photo-3.webp"),
	preload("res://assets/meadows_slice/ui/notebook/restored/photo-4.webp"),
	preload("res://assets/meadows_slice/ui/notebook/restored/photo-5.webp"),
]
const PHOTO_NAMES := ["Призма у водопада","Аксолотль в воздухе","Озеро Дубликатов","Кот у старой консоли","Пончик не сработал"]
const ROCK_PHOTO = preload("res://assets/meadows_slice/ui/notebook/restored/rock-note.webp")
const CHAT = preload("res://assets/meadows_slice/ui/notebook/messages_app.svg")
const INK := Color("#48283c")
const WHITE := Color("#fffafd")
const EDGE := Color("#d28ba9")
const ROSE := Color("#f8dfec")
const PORTRAITS := {
	"Мия": preload("res://assets/meadows_slice/ui/minimap/heroes/miya.png"),
	"Они": preload("res://assets/meadows_slice/ui/minimap/heroes/oni.png"),
	"Юки": preload("res://assets/meadows_slice/ui/minimap/heroes/yuki.png"),
}
const NOTES := [
	{"title":"Пончик в лесу","body":"Пончик на земле — лиса спит.\nПодняла пончик — лиса всё ещё спит.\nСъела пончик — проснулась Мия.\n\nПовторить, когда Мии нет дома."},
	{"title":"Двойной всплеск","body":"Бросила в озеро камешек. Услышала два всплеска. Заметка на будущее, попробовать бросить туда Мию."},
	{"title":"Странное поведение лисички","body":"Видела на лугах, как лисичка играет сама с собой. Кажется, она прекрасно проводила время. Или это просто сильная и независимая лиса, или... она играла с кем-то невидимым."},
]
const THREADS := {
	"Мия":[
		{"speaker":"Мия","line":"Юки, если ты не прекратишь кидать пончики на землю, лиса уже никогда не проснется!"},
		{"speaker":"Юки","line":"Я проверяю сколько пончиков выдержит наука."},
		{"speaker":"Мия","line":"Наука то выдержит, а вот насчет лисички я бы не была так уверена"},
		{"speaker":"Юки","line":"Ой все."},
		{"speaker":"Мия","line":"Да хотя бы на время скрипт отключи! Мне ее жалко.","reaction":"😂"},
	],
	"Они":[
		{"speaker":"Они","line":"Юки, за скалой в Больших Лугах что-то очень странное. Взгляни как будет минутка"},
		{"speaker":"Юки","line":"так так так, что-то странное? На сколько баллов из десяти?"},
		{"speaker":"Они","line":"вычисляю."},
		{"speaker":"Они","line":"11 из 10."},
		{"speaker":"Юки","line":"вау. Держи меня в курсе, ладно?"},
		{"speaker":"Они","line":"принято, сообщу если что то еще узнаю."},
	],
}
# Render the tears-of-joy reaction consistently, regardless of the host's emoji font.
const REACTION := """<svg xmlns="http://www.w3.org/2000/svg" width="36" height="36" viewBox="0 0 36 36">
<circle cx="18" cy="17" r="13" fill="#ffd561" stroke="#dc983d" stroke-width="1.5"/>
<path d="M9 15q3-5 7 0m5 0q3-5 7 0" fill="none" stroke="#693b34" stroke-width="2.1" stroke-linecap="round"/>
<path d="M11 19h14q-1 8-7 8t-7-8z" fill="#6a3734"/>
<path d="M13 20h10l-2 2h-6z" fill="#fff7ed"/>
<path d="M7 16Q2 21 3 25q3 4 6 0 1-3-2-9m22 0q5 5 4 9-3 4-6 0-1-3 2-9" fill="#60bee9" stroke="#298ebd" stroke-width="1.1"/>
</svg>"""

var _mode := "notes"
var _note_index := 0
var _trash_index := 0
var _photo_index := 0
var _thread := "Мия"
var _shell: VBoxContainer
var _emoji: Texture2D


func _ready() -> void:
	custom_minimum_size = Vector2(382,270)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel",_atlas_skin(BEVEL,4,6,6))
	_rebuild()
	hide()


func show_notes(index := -1) -> void:
	_mode = "notes"
	if index >= 0 and index < NOTES.size():
		_note_index = index
	_rebuild()
	show()


func show_messages(peer := "") -> void:
	_mode = "messages"
	if THREADS.has(peer):
		_thread = peer
	_rebuild()
	show()


func show_gallery() -> void:
	_mode = "gallery"
	_rebuild()
	show()


func _select_photo(index: int) -> void:
	_photo_index = index
	_rebuild()


func show_trash() -> void:
	_mode = "trash"
	_rebuild()
	show()


func _select_trash(index: int) -> void:
	_trash_index = index
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_shell):
		remove_child(_shell)
		_shell.queue_free()
	_shell = VBoxContainer.new()
	_shell.add_theme_constant_override("separation",7)
	add_child(_shell)

	var titlebar := PanelContainer.new()
	titlebar.custom_minimum_size.y = 31
	var title_skin := StyleBoxFlat.new()
	title_skin.bg_color = Color("#f6d5e8")
	title_skin.set_corner_radius_all(8)
	title_skin.set_content_margin_all(5)
	titlebar.add_theme_stylebox_override("panel",title_skin)
	_shell.add_child(titlebar)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation",7)
	titlebar.add_child(title)
	var app: Array = {"notes":[BOOK,"Заметки"],"messages":[CHAT,"Сообщения"],"trash":[BIN,"Корзина"],"gallery":[GALLERY_ART,"Галерея"]}[_mode]
	_picture(title,app[0],20)
	var caption := _label(app[1],13,true,INK)
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_child(caption)
	var close := _button("", false)
	close.icon = CLOSE
	close.add_theme_constant_override("icon_max_width",16)
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.custom_minimum_size = Vector2(25,23)
	close.tooltip_text = "Закрыть"
	close.pressed.connect(func(): hide(); dismissed.emit())
	title.add_child(close)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	_shell.add_child(body)
	match _mode:
		"notes": _draw_notes(body)
		"trash": _draw_trash(body)
		"gallery": _draw_gallery(body)
		_: _draw_messages(body)


func _draw_gallery(body: HBoxContainer) -> void:
	var stage := VBoxContainer.new()
	stage.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(stage)
	var photo := TextureRect.new()
	photo.texture = PHOTOS[_photo_index]
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.custom_minimum_size = Vector2(220,205)
	photo.size_flags_vertical = SIZE_EXPAND_FILL
	stage.add_child(photo)
	var caption := _label(PHOTO_NAMES[_photo_index],14,false,INK)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(caption)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 168
	body.add_child(list)
	for i in PHOTOS.size():
		var tab := _button(PHOTO_NAMES[i],i == _photo_index)
		tab.icon = PHOTOS[i]
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.add_theme_constant_override("icon_max_width",28)
		tab.custom_minimum_size.y = 31
		tab.pressed.connect(_select_photo.bind(i),CONNECT_DEFERRED)
		list.add_child(tab)


func _draw_trash(body: HBoxContainer) -> void:
	var nav := VBoxContainer.new()
	nav.custom_minimum_size.x = 191
	nav.add_theme_constant_override("separation",7)
	body.add_child(nav)
	for i in 2:
		var file := _button(["Скала у водопада.jpg","Запретные команды.txt"][i],_trash_index == i)
		file.pressed.connect(_select_trash.bind(i))
		nav.add_child(file)
	var detail := PanelContainer.new()
	detail.size_flags_horizontal = SIZE_EXPAND_FILL
	detail.add_theme_stylebox_override("panel",_plate(Color("#fff0e0"),Color("#e9b5b3"),10,12))
	body.add_child(detail)
	if _trash_index == 0:
		var photo := TextureRect.new()
		photo.texture = ROCK_PHOTO
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		photo.custom_minimum_size.y = 245
		detail.add_child(photo)
		return
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation",12)
	detail.add_child(page)
	page.add_child(_label("Запретные команды",16,true,INK))
	page.add_child(_label("SPAWN CAT",15,false,INK))
	page.add_child(_label("Одного. Даже если он смотрит жалобно.",14,false,INK))
	page.add_child(_label("TIME_OF_DAY NIGHT",15,false,INK))
	page.add_child(_label("Проверять после того, как Они проснётся.",14,false,INK))
	var signature := _label("Юки",14,true,Color("#a55487"))
	signature.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	page.add_child(signature)


func _draw_notes(body: HBoxContainer) -> void:
	var nav := VBoxContainer.new()
	nav.custom_minimum_size.x = 158
	nav.add_theme_constant_override("separation",5)
	body.add_child(nav)
	for i: int in NOTES.size():
		var note_caption := str(NOTES[i]["title"])
		if i == 2:
			note_caption = "Странное\nповедение лисички"
		var tab := _button(note_caption, i == _note_index)
		tab.add_theme_font_size_override("font_size",8)
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tab.tooltip_text = str(NOTES[i]["title"])
		tab.custom_minimum_size.y = 33
		tab.pressed.connect(show_notes.bind(i),CONNECT_DEFERRED)
		nav.add_child(tab)

	var paper := PanelContainer.new()
	paper.size_flags_horizontal = SIZE_EXPAND_FILL
	paper.size_flags_vertical = SIZE_EXPAND_FILL
	paper.add_theme_stylebox_override("panel",_plate(Color("#fff3e1"), Color("#e6bcbb"),10,12))
	body.add_child(paper)
	var scroll := _scroll(paper)
	var entry := VBoxContainer.new()
	entry.size_flags_horizontal = SIZE_EXPAND_FILL
	entry.add_theme_constant_override("separation",11)
	scroll.add_child(entry)
	var data: Dictionary = NOTES[_note_index]
	var heading := _label(data["title"],14,true,Color("#713e5d"))
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.add_child(heading)
	var divider := ColorRect.new()
	divider.color = Color("#e8bfba")
	divider.custom_minimum_size.y = 1
	divider.mouse_filter = MOUSE_FILTER_IGNORE
	entry.add_child(divider)
	var prose := _label(data["body"],14)
	prose.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prose.add_theme_constant_override("line_spacing",5)
	entry.add_child(prose)


func _draw_messages(body: HBoxContainer) -> void:
	var nav := VBoxContainer.new()
	nav.custom_minimum_size.x = 100
	nav.add_theme_constant_override("separation",5)
	body.add_child(nav)
	for peer: String in THREADS:
		var tab := _button(peer,peer == _thread)
		tab.icon = PORTRAITS[peer]
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.add_theme_constant_override("icon_max_width",27)
		tab.custom_minimum_size.y = 37
		tab.pressed.connect(show_messages.bind(peer),CONNECT_DEFERRED)
		nav.add_child(tab)
	var page := PanelContainer.new()
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	page.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_theme_stylebox_override("panel",_plate(WHITE,Color("#e9cedd"),8,7))
	body.add_child(page)
	var scroll := _scroll(page)
	var transcript := VBoxContainer.new()
	transcript.size_flags_horizontal = SIZE_EXPAND_FILL
	transcript.add_theme_constant_override("separation",8)
	scroll.add_child(transcript)
	for entry: Dictionary in THREADS[_thread]:
		_message(transcript,entry)


func _message(parent: VBoxContainer, data: Dictionary) -> void:
	var speaker: String = data["speaker"]
	var own := speaker == "Юки"
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END if own else BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation",5)
	parent.add_child(row)
	if not own:
		_picture(row,PORTRAITS[speaker],29)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",2)
	row.add_child(stack)
	if own:
		_picture(row,PORTRAITS[speaker],29)
	var tag := _label(speaker,9,true,Color("#8d5975"))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if own else HORIZONTAL_ALIGNMENT_LEFT
	stack.add_child(tag)
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel",_plate(Color("#f7d8e8") if own else Color("#fff2f8"),Color("#e3b9ce"),8,6))
	bubble.size_flags_horizontal = SIZE_SHRINK_END if own else SIZE_EXPAND_FILL
	stack.add_child(bubble)
	var line := _label(data["line"],12)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if own:
		line.custom_minimum_size.x = minf(170.0, maxf(34.0, line.get_theme_font("font").get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x))
	bubble.add_child(line)
	if data.get("reaction","") == "😂":
		var badge := PanelContainer.new()
		badge.name = "YukiLaughReaction"
		badge.tooltip_text = "Юки 😂"
		badge.size_flags_horizontal = SIZE_SHRINK_BEGIN
		badge.add_theme_stylebox_override("panel",_plate(WHITE,EDGE,10,3))
		if _emoji == null:
			var emoji_image := Image.new()
			if emoji_image.load_svg_from_string(REACTION) == OK:
				_emoji = ImageTexture.create_from_image(emoji_image)
		_picture(badge,_emoji,15)
		stack.add_child(badge)


func _scroll(parent: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(scroll)
	return scroll


func _picture(parent: Control, art: Texture2D, edge: float) -> void:
	var icon := TextureRect.new()
	icon.texture = art
	icon.custom_minimum_size = Vector2.ONE * edge
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = SIZE_SHRINK_BEGIN
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)


func _label(words: String, pts: int, pixel := false, color := INK) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",color)
	if pixel:
		label.add_theme_font_override("font",PIXEL)
	return label


func _button(words: String, active: bool) -> Button:
	var button := Button.new()
	button.text = words
	button.add_theme_font_override("font",PIXEL)
	button.add_theme_font_size_override("font_size",9)
	for key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(key,INK)
	button.add_theme_stylebox_override("normal",_plate(ROSE if active else WHITE,EDGE if active else Color("#edcedd"),6,5))
	button.add_theme_stylebox_override("hover",_plate(Color("#f4cdde"),EDGE,6,5))
	button.add_theme_stylebox_override("pressed",_plate(Color("#edb7cf"),EDGE,6,5))
	button.add_theme_stylebox_override("focus",_plate(Color.TRANSPARENT,Color("#945980"),6,1))
	return button


static func _plate(fill: Color, rim: Color, radius: int, inset: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(inset)
	return style


static func _atlas_skin(art: Texture2D, slice: int, horizontal: int, vertical: int) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = art
	style.set_texture_margin_all(slice)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_bottom = vertical
	style.content_margin_top = vertical
	return style
