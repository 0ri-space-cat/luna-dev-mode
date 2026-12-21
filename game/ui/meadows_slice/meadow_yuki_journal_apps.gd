extends PanelContainer
## Native read-only programs for Yuki's notes and private conversations.
signal dismissed

var embedded := false

const Prism = preload("res://ui/meadows_slice/meadow_yuki_prism.gd")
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
const INK := Prism.INK
const WHITE := Prism.PAPER
const EDGE := Prism.EDGE
const ROSE := Prism.SELECTED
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
	add_theme_stylebox_override("panel",StyleBoxEmpty.new() if embedded else Prism.window())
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
	_shell.add_theme_constant_override("separation",13)
	add_child(_shell)

	if not embedded:
		var titlebar := HBoxContainer.new()
		titlebar.add_theme_constant_override("separation",11)
		_shell.add_child(titlebar)
		var app: Array = {
			"notes":[BOOK,"Заметки",Color("#ffe6bd")],
			"messages":[CHAT,"Сообщения",Color("#ffcee8")],
			"trash":[BIN,"Корзина",Color("#ffdaef")],
			"gallery":[GALLERY_ART,"Галерея",Color("#ccf6e8")],
		}[_mode]
		Prism.badge(titlebar,app[0],app[2],38)
		var caption := _label(app[1],22,true)
		caption.size_flags_horizontal = SIZE_EXPAND_FILL
		titlebar.add_child(caption)
		var close := _button("×",false)
		close.custom_minimum_size = Vector2(32,32)
		close.size_flags_vertical = SIZE_SHRINK_CENTER
		close.tooltip_text = "Закрыть"
		close.pressed.connect(func(): hide(); dismissed.emit())
		titlebar.add_child(close)
		_shell.add_child(Prism.divider())

	match _mode:
		"gallery": _draw_gallery(_shell)
		_:
			var body := HBoxContainer.new()
			body.add_theme_constant_override("separation",15)
			body.size_flags_vertical = SIZE_EXPAND_FILL
			_shell.add_child(body)
			match _mode:
				"notes": _draw_notes(body)
				"trash": _draw_trash(body)
				_: _draw_messages(body)


func _sidebar(parent: Control, width: float) -> VBoxContainer:
	var background := PanelContainer.new()
	background.custom_minimum_size.x = width
	background.add_theme_stylebox_override(&"panel",Prism.sidebar())
	parent.add_child(background)
	var nav := VBoxContainer.new()
	nav.add_theme_constant_override("separation",5)
	background.add_child(nav)
	return nav


func _panel(parent: Control, skin: StyleBoxFlat) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.size_flags_vertical = SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(&"panel",skin)
	parent.add_child(panel)
	return panel


func _draw_gallery(stage: VBoxContainer) -> void:
	var layout := HBoxContainer.new()
	layout.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",16)
	stage.add_child(layout)
	var hero := _panel(layout,Prism.preview_well())
	Prism.photo(hero,PHOTOS[_photo_index],Vector2(185,205),19)

	var rail := VBoxContainer.new()
	rail.custom_minimum_size.x = 158
	rail.alignment = BoxContainer.ALIGNMENT_CENTER
	rail.add_theme_constant_override("separation",9)
	layout.add_child(rail)
	var caption := _label(PHOTO_NAMES[_photo_index],17,true)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rail.add_child(caption)
	rail.add_child(_label("%d из %d" % [_photo_index+1,PHOTOS.size()],13,false,Prism.MUTED))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	rail.add_child(grid)
	for i in PHOTOS.size():
		var tab := _button("",i == _photo_index)
		tab.tooltip_text = PHOTO_NAMES[i]
		tab.custom_minimum_size = Vector2(63,63)
		tab.pressed.connect(_select_photo.bind(i),CONNECT_DEFERRED)
		grid.add_child(tab)
		var art := Prism.photo(tab,PHOTOS[i],Vector2.ZERO,9,true)
		art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		art.offset_left = 4
		art.offset_right = -4
		art.offset_top = 4
		art.offset_bottom = -4


func _draw_trash(body: HBoxContainer) -> void:
	var nav := _sidebar(body,188)
	for i in 2:
		var file := _menu_row(nav,["Скала у водопада","Запретные команды"][i],["JPG","TXT"][i],_trash_index == i)
		file.pressed.connect(_select_trash.bind(i),CONNECT_DEFERRED)
	if _trash_index == 0:
		var stack := VBoxContainer.new()
		stack.size_flags_horizontal = SIZE_EXPAND_FILL
		stack.add_theme_constant_override("separation",8)
		body.add_child(stack)
		var photo := _panel(stack,Prism.preview_well())
		Prism.photo(photo,ROCK_PHOTO,Vector2(100,200),17)
		stack.add_child(_label("Скала у водопада",17,true))
		return
	var detail := _panel(body,Prism.plate(Color("#fffaf3"),Color("#f1dfca"),20,19))
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation",9)
	_scroll(detail).add_child(page)
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	page.add_child(_label("Запретные команды",20,true))
	var snippets: Array = [
		["SPAWN CAT","Одного. Даже если он смотрит жалобно."],
		["TIME_OF_DAY NIGHT","Проверять после того, как Они проснётся."],
	]
	for pair: Array in snippets:
		var code := PanelContainer.new()
		code.size_flags_horizontal = SIZE_SHRINK_BEGIN
		code.add_theme_stylebox_override("panel",Prism.plate(Color("#eadcf6"),Color("#e5d6ef"),10,7))
		page.add_child(code)
		code.add_child(_label(pair[0],13,true))
		var comment := _label(pair[1],14)
		comment.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		page.add_child(comment)
	var signature := _label("Юки",14,true,Color("#a55487"))
	signature.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	page.add_child(signature)


func _draw_notes(body: HBoxContainer) -> void:
	var nav := _sidebar(body,182)
	for i: int in NOTES.size():
		var note_caption := str(NOTES[i]["title"])
		var first_line := str(NOTES[i]["body"]).get_slice("\n",0)
		var tab := _menu_row(nav,note_caption,first_line,i == _note_index)
		tab.pressed.connect(show_notes.bind(i),CONNECT_DEFERRED)
	var paper := _panel(body,Prism.plate(Color("#fffaf1"),Color("#f4e5cf"),22,22))
	var entry := VBoxContainer.new()
	entry.size_flags_horizontal = SIZE_EXPAND_FILL
	entry.add_theme_constant_override("separation",12)
	_scroll(paper).add_child(entry)
	var data: Dictionary = NOTES[_note_index]
	var warm := ColorRect.new()
	warm.color = Color("#e8bf7c")
	warm.custom_minimum_size = Vector2(32,3)
	warm.size_flags_horizontal = SIZE_SHRINK_BEGIN
	warm.mouse_filter = MOUSE_FILTER_IGNORE
	entry.add_child(warm)
	var heading := _label(data["title"],23,true,Color("#56354b"))
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.add_child(heading)
	var prose := _label(data["body"],16)
	prose.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prose.add_theme_constant_override("line_spacing",7)
	entry.add_child(prose)


func _menu_row(parent: Control, caption: String, excerpt: String, selected: bool) -> Button:
	var tab := _button("",selected)
	tab.custom_minimum_size.y = 61
	tab.tooltip_text = caption
	tab.add_theme_stylebox_override("normal",Prism.plate(Color("#e8d8f4") if selected else Color.TRANSPARENT,Color.TRANSPARENT,12,0))
	parent.add_child(tab)
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation",3)
	tab.add_child(box)
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.offset_left = 10
	box.offset_right = -9
	var name_label := _label(caption,14,true)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sub := _label(excerpt,12,false,Prism.MUTED)
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for label in [name_label,sub]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		box.add_child(label)
	return tab


func _draw_messages(body: HBoxContainer) -> void:
	var nav := _sidebar(body,115)
	for peer: String in THREADS:
		var tab := _button(peer,peer == _thread)
		tab.icon = PORTRAITS[peer]
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.add_theme_constant_override("icon_max_width",27)
		tab.custom_minimum_size.y = 43
		tab.add_theme_stylebox_override("normal",Prism.plate(Color("#e8d8f4") if peer == _thread else Color.TRANSPARENT,Color.TRANSPARENT,13,8))
		tab.pressed.connect(show_messages.bind(peer),CONNECT_DEFERRED)
		nav.add_child(tab)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",9)
	body.add_child(column)
	var contact := HBoxContainer.new()
	contact.add_theme_constant_override("separation",8)
	column.add_child(contact)
	var portrait := Prism.photo(contact,PORTRAITS[_thread],Vector2(31,31),10)
	portrait.size_flags_vertical = SIZE_SHRINK_CENTER
	contact.add_child(_label(_thread,17,true))
	column.add_child(Prism.divider())
	var scroll := _scroll(column)
	var transcript := VBoxContainer.new()
	transcript.size_flags_horizontal = SIZE_EXPAND_FILL
	transcript.add_theme_constant_override("separation",7)
	scroll.add_child(transcript)
	for entry: Dictionary in THREADS[_thread]:
		_message(transcript,entry)


func _message(parent: VBoxContainer, data: Dictionary) -> void:
	var speaker: String = data["speaker"]
	var own := speaker == "Юки"
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END if own else BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation",7)
	parent.add_child(row)
	if not own:
		var profile := Prism.photo(row,PORTRAITS[speaker],Vector2(24,24),8)
		profile.size_flags_vertical = SIZE_SHRINK_END
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",3)
	row.add_child(stack)
	var bubble := PanelContainer.new()
	var shape := Prism.plate(Color("#e9d8fa") if own else Color("#f0eaf4"),Color.TRANSPARENT,16,11)
	shape.corner_radius_bottom_right = 5 if own else 16
	shape.corner_radius_bottom_left = 16 if own else 5
	shape.content_margin_top = 7
	shape.content_margin_bottom = 7
	bubble.add_theme_stylebox_override("panel",shape)
	stack.add_child(bubble)
	var line := _label(data["line"],15)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_constant_override("line_spacing",2)
	var measure := ceilf(line.get_theme_font("font").get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)
	bubble.add_child(line)
	# Content widths belong to the bubble, not the row. The same rule works for both senders.
	var resize_text := func():
		line.custom_minimum_size.x = minf(measure,clampf(parent.size.x*.62,112.0,314.0))
	parent.resized.connect(resize_text)
	resize_text.call()
	if data.get("reaction","") == "😂":
		var badge := PanelContainer.new()
		badge.name = "YukiLaughReaction"
		badge.tooltip_text = "Юки 😂"
		badge.size_flags_horizontal = SIZE_SHRINK_BEGIN
		badge.add_theme_stylebox_override("panel",Prism.plate(Color("#fffafe"),EDGE,12,4))
		if _emoji == null:
			var emoji_image := Image.new()
			if emoji_image.load_svg_from_string(REACTION) == OK:
				_emoji = ImageTexture.create_from_image(emoji_image)
		Prism.photo(badge,_emoji,Vector2(16,16),7)
		stack.add_child(badge)


func _scroll(parent: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	var rail := scroll.get_v_scroll_bar()
	rail.add_theme_stylebox_override("scroll",Prism.plate(Color.TRANSPARENT,Color.TRANSPARENT,4,0))
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		var thumb := Prism.plate(Color("#d1bcdd"),Color.TRANSPARENT,4,0)
		thumb.content_margin_left = 3
		thumb.content_margin_right = 3
		rail.add_theme_stylebox_override(state,thumb)
	parent.add_child(scroll)
	return scroll


func _label(words: String, pts: int, bold := false, color := INK) -> Label:
	var label := Label.new()
	label.text = words
	if bold:
		Prism.heading(label,pts)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",color)
	return label


func _button(words: String, active: bool) -> Button:
	var button := Button.new()
	button.text = words
	button.add_theme_font_size_override("font_size",14)
	Prism.button(button,ROSE if active else WHITE,Prism.VIOLET if active else EDGE,12,6)
	return button
