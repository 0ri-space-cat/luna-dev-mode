extends PanelContainer
## Native read-only programs for Yuki's notes and private conversations.
signal dismissed

var embedded := false

const Prism = preload("res://alpha2d/ui/meadows_slice/meadow_yuki_prism.gd")
const BOOK = preload("res://alpha2d/assets/meadows_slice/ui/notebook/notes_app.svg")
const BIN = preload("res://alpha2d/assets/meadows_slice/ui/notebook/bin.svg")
const GALLERY_ART = preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/gallery.svg")
const PHOTOS := [
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/photo-1.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/photo-2.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/photo-3.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/photo-4.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/photo-5.webp"),
]
const PHOTO_NAMES := ["Призма у водопада","Аксолотль в воздухе","Озеро Дубликатов","Кот у старой консоли","Пончик не сработал"]
const ROCK_PHOTO = preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/rock-note.webp")
const CHAT = preload("res://alpha2d/assets/meadows_slice/ui/notebook/messages_app.svg")
const INK := Prism.INK
const WHITE := Prism.PAPER
const EDGE := Prism.EDGE
const ROSE := Prism.SELECTED
const PORTRAITS := {
	"Мия": preload("res://alpha2d/assets/meadows_slice/ui/minimap/heroes/miya.png"),
	"Они": preload("res://alpha2d/assets/meadows_slice/ui/minimap/heroes/oni.png"),
	"Юки": preload("res://alpha2d/assets/meadows_slice/ui/minimap/heroes/yuki.png"),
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


# Gallery 04: all five original shots are visible. Choosing a tile moves
# that shot into the larger, uncropped hero; the hero also opens a full view.
func _draw_gallery(stage: VBoxContainer) -> void:
	var layout := HBoxContainer.new()
	layout.name = "YukiGalleryMosaic"
	layout.size_flags_vertical = SIZE_EXPAND_FILL
	layout.size_flags_horizontal = SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",10)
	stage.add_child(layout)
	var focus_column := _gallery_column(layout)
	var hero := _gallery_tile(focus_column,_photo_index,true)
	hero.pressed.connect(_gallery_open_detail.bind(stage,layout),CONNECT_DEFERRED)
	var count := _label("%d из %d" % [_photo_index+1,PHOTOS.size()],12,false,Color("#8d7498"))
	focus_column.add_child(count)
	var others: Array[int] = []
	for i in PHOTOS.size():
		if i != _photo_index:
			others.append(i)
	for col in 2:
		var column := _gallery_column(layout)
		for row in 2:
			var index := others[col+row*2]
			var tile := _gallery_tile(column,index,false)
			tile.pressed.connect(_select_photo.bind(index),CONNECT_DEFERRED)


func _gallery_column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",10)
	parent.add_child(column)
	return column


func _gallery_tile(parent: Control,index: int,active: bool) -> Button:
	var tile := Button.new()
	tile.name = ("YukiGalleryHero_" if active else "YukiGalleryTile_") + str(index)
	tile.tooltip_text = PHOTO_NAMES[index]
	tile.custom_minimum_size = Vector2(107,170 if active else 116)
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	tile.size_flags_vertical = SIZE_SHRINK_BEGIN if active else SIZE_EXPAND_FILL
	var fill := Color("#dff5ee") if active else Color("#fffcff")
	var rim := Color("#91c9bc") if active else Color("#e8dce9")
	Prism.button(tile,fill,rim,15,0)
	var face := Prism.plate(fill,rim,15,0)
	face.set_border_width_all(2 if active else 1)
	face.shadow_color = Color("#59426424")
	face.shadow_size = 3
	face.shadow_offset = Vector2(0,2)
	tile.add_theme_stylebox_override("normal",face)
	tile.add_theme_stylebox_override("hover",Prism.plate(fill.lerp(Color("#ccf2e7"),.40),Color("#8fc4b7"),15,0))
	parent.add_child(tile)
	var stack := VBoxContainer.new()
	stack.mouse_filter = MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation",5)
	tile.add_child(stack)
	stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stack.offset_left = 6
	stack.offset_top = 6
	stack.offset_right = -6
	stack.offset_bottom = -7
	# Cover only thumbnails, never the selected original. Prism.photo masks the
	# actual fitted image pixels, including its corners, even in a resized window.
	var art := Prism.photo(stack,PHOTOS[index],Vector2(0,50),11.0,not active)
	art.name = "YukiGalleryImage"
	art.size_flags_horizontal = SIZE_EXPAND_FILL
	art.size_flags_vertical = SIZE_EXPAND_FILL
	var caption := _label(PHOTO_NAMES[index],15 if active else 13,true,Color("#59435f"))
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	caption.custom_minimum_size.y = 31 if active else 32
	stack.add_child(caption)
	if active:
		var fit := func():
			var target := maxf(170.0,tile.size.x+49.0)
			if not is_equal_approx(tile.custom_minimum_size.y,target):
				tile.custom_minimum_size.y=target
		tile.resized.connect(fit)
		fit.call_deferred()
		var check := PanelContainer.new()
		check.name = "YukiGallerySelected"
		check.mouse_filter = MOUSE_FILTER_IGNORE
		check.add_theme_stylebox_override("panel",Prism.plate(Color("#fffefc"),Color("#c1ddd5"),11,0))
		tile.add_child(check)
		check.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
		check.offset_left = -27
		check.offset_right = -7
		check.offset_top = 7
		check.offset_bottom = 27
		var mark := _label("✓",12,true,Color("#478d7c"))
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		check.add_child(mark)
	return tile


func _gallery_open_detail(stage: VBoxContainer,previous: Control) -> void:
	if not is_instance_valid(stage) or not is_instance_valid(previous) or _mode != "gallery":
		return
	stage.remove_child(previous)
	previous.queue_free()
	var detail := VBoxContainer.new()
	detail.name = "YukiGalleryDetail"
	detail.size_flags_horizontal = SIZE_EXPAND_FILL
	detail.size_flags_vertical = SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation",8)
	stage.add_child(detail)
	var top := HBoxContainer.new()
	detail.add_child(top)
	var back := _button("‹ Галерея",false)
	back.name = "YukiGalleryBack"
	back.custom_minimum_size.y = 30
	top.add_child(back)
	back.pressed.connect(_rebuild,CONNECT_DEFERRED)
	var name_label := _label(PHOTO_NAMES[_photo_index],17,true)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(name_label)
	var picture := _panel(detail,Prism.plate(Color("#fffdfd"),Color("#c9e6de"),19,8))
	var art := Prism.photo(picture,PHOTOS[_photo_index],Vector2(150,160),17.0,false)
	art.name = "YukiGalleryFocusImage"
	var toolbar := HBoxContainer.new()
	toolbar.alignment = BoxContainer.ALIGNMENT_CENTER
	toolbar.add_theme_constant_override("separation",12)
	detail.add_child(toolbar)
	var prev := _button("‹",false)
	prev.tooltip_text = "Предыдущая фотография"
	prev.custom_minimum_size = Vector2(34,30)
	toolbar.add_child(prev)
	prev.pressed.connect(_gallery_detail_turn.bind(-1,stage,detail),CONNECT_DEFERRED)
	toolbar.add_child(_label("%d из %d" % [_photo_index+1,PHOTOS.size()],14,false,Prism.MUTED))
	var next := _button("›",false)
	next.tooltip_text = "Следующая фотография"
	next.custom_minimum_size = Vector2(34,30)
	toolbar.add_child(next)
	next.pressed.connect(_gallery_detail_turn.bind(1,stage,detail),CONNECT_DEFERRED)


func _gallery_detail_turn(step: int,stage: VBoxContainer,detail: Control) -> void:
	if not is_instance_valid(detail) or not is_instance_valid(stage) or _mode != "gallery":
		return
	_photo_index = posmod(_photo_index+step,PHOTOS.size())
	_gallery_open_detail(stage,detail)


# Trash 01: the two genuine files sit in a warm file rail, with a large
# readable preview. Neither the old rejected cat art nor new clues are added.
func _draw_trash(body: HBoxContainer) -> void:
	body.add_theme_constant_override("separation",12)
	var files := PanelContainer.new()
	files.name = "YukiTrashFiles"
	files.custom_minimum_size.x = 153
	files.add_theme_stylebox_override("panel",Prism.plate(Color("#faedf5"),Color("#ebd6e4"),18,9))
	body.add_child(files)
	var nav := VBoxContainer.new()
	nav.add_theme_constant_override("separation",9)
	files.add_child(nav)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",5)
	nav.add_child(heading)
	var removed := _label("Удалённые",16,true,Color("#67465f"))
	removed.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(removed)
	_trash_chip(heading,"2")
	for index in 2:
		var file := _trash_file_button(nav,index)
		file.pressed.connect(_select_trash.bind(index),CONNECT_DEFERRED)

	var preview := _panel(body,Prism.plate(Color("#fffdfd"),Color("#eed7e5"),20,9))
	preview.name = "YukiTrashPreview"
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = SIZE_EXPAND_FILL
	stack.size_flags_vertical = SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",10)
	preview.add_child(stack)
	if _trash_index == 0:
		var photo := Prism.photo(stack,ROCK_PHOTO,Vector2(150,170),15.0,false)
		photo.name = "YukiTrashRock"
		photo.size_flags_horizontal = SIZE_EXPAND_FILL
		photo.size_flags_vertical = SIZE_EXPAND_FILL
		var labelbar := HBoxContainer.new()
		labelbar.add_theme_constant_override("separation",6)
		stack.add_child(labelbar)
		var title := _label("Скала у водопада",17,true,Color("#65445f"))
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		labelbar.add_child(title)
		_trash_chip(labelbar,"JPG")
		return
	var paper := _panel(stack,Prism.plate(Color("#fffaf3"),Color("#f0e2d2"),15,13))
	var page := VBoxContainer.new()
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation",9)
	paper.add_child(page)
	var title := _label("Запретные команды",19,true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(title)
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


func _trash_chip(parent: Control,value: String) -> void:
	var badge := PanelContainer.new()
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel",Prism.plate(Color("#fff0f4"),Color("#ebd2df"),8,4))
	parent.add_child(badge)
	var code := _label(value,11,true,Color("#944f73"))
	code.mouse_filter = MOUSE_FILTER_IGNORE
	badge.add_child(code)


func _trash_file_button(parent: Control,index: int) -> Button:
	var file := Button.new()
	var name_text: String = ["Скала у водопада","Запретные команды"][index]
	var extension: String = ["JPG","TXT"][index]
	var active := _trash_index == index
	file.name = "YukiTrashFile_" + str(index)
	file.tooltip_text = name_text
	file.custom_minimum_size.y = 76
	file.size_flags_horizontal = SIZE_EXPAND_FILL
	var fill := Color("#fbe6f2") if active else Color("#fffbfe")
	var rim := Color("#cd8bad") if active else Color("#ead1df")
	Prism.button(file,fill,rim,14,0)
	var face := Prism.plate(fill,rim,14,0)
	face.set_border_width_all(2 if active else 1)
	file.add_theme_stylebox_override("normal",face)
	file.add_theme_stylebox_override("hover",Prism.plate(fill.lerp(Color("#f7d8eb"),.4),Color("#cb89a9"),14,0))
	parent.add_child(file)
	var contents := HBoxContainer.new()
	contents.mouse_filter = MOUSE_FILTER_IGNORE
	contents.add_theme_constant_override("separation",7)
	file.add_child(contents)
	contents.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	contents.offset_left = 6
	contents.offset_right = -6
	contents.offset_top = 5
	contents.offset_bottom = -5
	if index == 0:
		var thumb := Prism.photo(contents,ROCK_PHOTO,Vector2(41,40),9.0,true)
		thumb.size_flags_vertical = SIZE_SHRINK_CENTER
	else:
		var icon := PanelContainer.new()
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.custom_minimum_size = Vector2(36,43)
		icon.size_flags_vertical = SIZE_SHRINK_CENTER
		icon.add_theme_stylebox_override("panel",Prism.plate(Color("#f9f2ff"),Color("#c8a9e3"),8,4))
		contents.add_child(icon)
		var text_icon := VBoxContainer.new()
		text_icon.mouse_filter = MOUSE_FILTER_IGNORE
		text_icon.alignment = BoxContainer.ALIGNMENT_CENTER
		text_icon.add_theme_constant_override("separation",3)
		icon.add_child(text_icon)
		var txt := _label("TXT",10,true,Color("#8962ad"))
		txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		txt.mouse_filter = MOUSE_FILTER_IGNORE
		text_icon.add_child(txt)
		for i in 2:
			var line := ColorRect.new()
			line.custom_minimum_size = Vector2(17 if i == 0 else 13,2)
			line.color = Color("#c4a4df")
			line.mouse_filter = MOUSE_FILTER_IGNORE
			line.size_flags_horizontal = SIZE_SHRINK_CENTER
			text_icon.add_child(line)
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation",2)
	contents.add_child(words)
	var caption := _label(name_text,13,true,Color("#65415d"))
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_child(caption)
	var kind := _label(extension,11,false,Color("#9a718d"))
	kind.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_child(kind)
	return file


func _draw_notes(body: HBoxContainer) -> void:
	body.add_theme_constant_override("separation",10)
	var nav := _personal_sidebar(body,174,Color("#f8eadd"),Color("#eed7bc"))
	var search := _personal_search(nav,Color("#fffdf8"),Color("#ebd8c5"))
	nav.add_child(_label("Мои записи · %d" % NOTES.size(),12,true,Color("#a77d83")))
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",6)
	_scroll(nav).add_child(list)
	var folders: Array[Control] = []
	for i: int in NOTES.size():
		var note_caption := str(NOTES[i]["title"])
		var first_line := str(NOTES[i]["body"]).get_slice("\n",0)
		var folder := _personal_folder_card(list,note_caption,first_line,i == _note_index)
		folders.append(folder)
		var tab := folder.get_node("FolderButton") as Button
		tab.pressed.connect(show_notes.bind(i),CONNECT_DEFERRED)
	search.text_changed.connect(func(query: String):
		var needle := query.strip_edges().to_lower()
		for i: int in folders.size():
			var note: Dictionary = NOTES[i]
			folders[i].visible = needle.is_empty() or needle in str(note.title).to_lower() or needle in str(note.body).to_lower()
	)
	var paper := _panel(body,Prism.plate(Color("#fff8e7"),Color("#ead1b3"),15,6))
	var page_skin := Prism.plate(Color("#fffcf4"),Color("#f7e6cb"),10,16)
	var page := _panel(paper,page_skin)
	var entry := VBoxContainer.new()
	entry.size_flags_horizontal = SIZE_EXPAND_FILL
	entry.add_theme_constant_override("separation",9)
	_scroll(page).add_child(entry)
	var data: Dictionary = NOTES[_note_index]
	entry.add_child(_label("%02d · ЗАПИСЬ" % (_note_index + 1),11,true,Color("#b28a6d")))
	entry.add_child(_label("ЛИЧНЫЕ НАБЛЮДЕНИЯ",11,true,Color("#ad9074")))
	var heading := _label(data["title"],22,true,Color("#795343"))
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.add_child(heading)
	var prose := _label(data["body"],16,false,Color("#6a5148"))
	prose.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prose.add_theme_constant_override("line_spacing",7)
	entry.add_child(prose)


func _personal_sidebar(parent: Control,width: float,fill: Color,rim: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	panel.size_flags_vertical = SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",Prism.plate(fill,rim,13,9))
	parent.add_child(panel)
	var nav := VBoxContainer.new()
	nav.size_flags_vertical = SIZE_EXPAND_FILL
	nav.add_theme_constant_override("separation",8)
	panel.add_child(nav)
	return nav


func _personal_search(parent: Control,fill: Color,rim: Color) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = "Поиск"
	field.custom_minimum_size.y = 31
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size",13)
	field.add_theme_color_override("font_color",INK)
	field.add_theme_color_override("font_placeholder_color",Color("#987e94"))
	field.add_theme_stylebox_override("normal",Prism.plate(fill,rim,9,7))
	field.add_theme_stylebox_override("focus",Prism.plate(fill,Color("#cba7cb"),9,7))
	parent.add_child(field)
	return field


func _personal_folder_card(parent: Control,caption: String,excerpt: String,selected: bool) -> Control:
	# The little tab is part of the folder's silhouette, not a second action.
	var frame := Control.new()
	frame.custom_minimum_size.y = 91 if caption.length() > 22 else 67
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	var fill := Color("#fff2bc") if selected else Color("#fffbf6")
	var rim := Color("#e9bf6e") if selected else Color("#e8d8c6")
	var button := Button.new()
	button.name = "FolderButton"
	button.tooltip_text = caption
	Prism.button(button,fill,rim,8,7)
	frame.add_child(button)
	button.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	button.offset_top = 7
	var tab := Panel.new()
	tab.mouse_filter = MOUSE_FILTER_IGNORE
	var tab_skin := Prism.plate(fill,rim,5,0)
	tab_skin.border_width_bottom = 0
	tab_skin.corner_radius_bottom_left = 0
	tab_skin.corner_radius_bottom_right = 0
	tab.add_theme_stylebox_override("panel",tab_skin)
	button.add_child(tab)
	tab.position = Vector2(9,-6)
	tab.size = Vector2(42,8)

	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",6)
	button.add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_left = 7
	row.offset_right = -7
	row.offset_top = 7
	row.offset_bottom = -5
	var file_icon := TextureRect.new()
	file_icon.texture = BOOK
	file_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	file_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	file_icon.custom_minimum_size = Vector2(15,18)
	file_icon.size_flags_vertical = SIZE_SHRINK_BEGIN
	file_icon.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(file_icon)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation",3)
	text.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(text)
	var title := _label(caption,13,true,Color("#624354"))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = MOUSE_FILTER_IGNORE
	text.add_child(title)
	var preview := _label(excerpt,11,false,Color("#9a7c8f"))
	preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	text.add_child(preview)
	return frame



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
	body.add_theme_constant_override("separation",10)
	var nav := _personal_sidebar(body,139,Color("#f5eef9"),Color("#eddef3"))
	var search := _personal_search(nav,Color("#fffaff"),Color("#e3d4ea"))
	nav.add_child(_label("Диалоги",12,true,Color("#9d7d9d")))
	var tabs: Dictionary = {}
	for peer: String in THREADS:
		var tab := _personal_contact_card(nav,peer,peer == _thread)
		tab.pressed.connect(show_messages.bind(peer),CONNECT_DEFERRED)
		tabs[peer] = tab
	search.text_changed.connect(func(query: String):
		var needle := query.strip_edges().to_lower()
		for peer: String in tabs:
			var last: Dictionary = THREADS[peer].back()
			tabs[peer].visible = needle.is_empty() or needle in peer.to_lower() or needle in str(last.line).to_lower()
	)
	var chat := _panel(body,Prism.plate(Color("#fffafd"),Color("#ecdaef"),13,8))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",8)
	chat.add_child(column)
	var contact := HBoxContainer.new()
	contact.add_theme_constant_override("separation",8)
	column.add_child(contact)
	_personal_avatar(contact,PORTRAITS[_thread],32)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = SIZE_EXPAND_FILL
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.add_theme_constant_override("separation",2)
	contact.add_child(identity)
	identity.add_child(_label(_thread,17,true))
	identity.add_child(_label("Личные сообщения",11,false,Color("#9e849a")))
	column.add_child(Prism.divider())
	var scroll := _scroll(column)
	var transcript := VBoxContainer.new()
	transcript.size_flags_horizontal = SIZE_EXPAND_FILL
	transcript.add_theme_constant_override("separation",8)
	scroll.add_child(transcript)
	for entry: Dictionary in THREADS[_thread]:
		_message(transcript,entry)


func _personal_avatar(parent: Control,art: Texture2D,edge: int) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2.ONE * edge
	tile.size_flags_vertical = SIZE_SHRINK_CENTER
	tile.mouse_filter = MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel",Prism.plate(Color("#e5e0ff"),Color("#d6c5e8"),roundi(edge*.29),3))
	parent.add_child(tile)
	Prism.photo(tile,art,Vector2.ZERO,roundi(edge*.21))
	return tile


func _personal_contact_card(parent: Control,peer: String,selected: bool) -> Button:
	var button := Button.new()
	# Keep the real Button caption accessible and identifiable in the UI;
	# our two-line visual caption is laid out over it.
	button.text = peer
	button.tooltip_text = peer
	button.custom_minimum_size.y = 51
	var fill := Color("#f2d8ec") if selected else Color("#f8f2fb")
	var rim := Color("#e5b7df") if selected else Color("#f3e8f9")
	Prism.button(button,fill,rim,11,7)
	for key: String in ["font_color","font_pressed_color","font_hover_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
		button.add_theme_color_override(key,Color.TRANSPARENT)
	parent.add_child(button)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",6)
	button.add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -7
	row.offset_top = 5
	row.offset_bottom = -5
	_personal_avatar(row,PORTRAITS[peer],31)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation",2)
	text.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(text)
	var name_label := _label(peer,14,true)
	name_label.mouse_filter = MOUSE_FILTER_IGNORE
	text.add_child(name_label)
	var last: Dictionary = THREADS[peer].back()
	var sub := _label(last.line,11,false,Color("#9a7898"))
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub.mouse_filter = MOUSE_FILTER_IGNORE
	text.add_child(sub)
	return button


func _personal_bubble_gradient(bubble: PanelContainer,own: bool) -> void:
	# StyleBoxFlat supplies the rounded silhouette, border and anti-aliased
	# coverage. Tint only its own draw (children keep their text colours).
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform vec2 extent = vec2(1.0);
uniform vec3 tint_start = vec3(1.0);
uniform vec3 tint_end = vec3(0.96, 0.94, 1.0);
varying vec2 local_point;
void vertex() { local_point = VERTEX; }
void fragment() {
	vec2 ratio = clamp(local_point / max(extent, vec2(1.0)), vec2(0.0), vec2(1.0));
	float blend = smoothstep(0.0, 1.0, ratio.x * 0.68 + ratio.y * 0.32);
	COLOR.rgb *= mix(tint_start, tint_end, blend);
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("tint_start",Vector3(1.0,1.0,0.98) if own else Vector3(1.0,1.0,0.975))
	material.set_shader_parameter("tint_end",Vector3(0.91,0.90,1.0) if own else Vector3(0.965,0.935,1.0))
	bubble.material = material
	bubble.resized.connect(func(): material.set_shader_parameter("extent",bubble.size))
	material.set_shader_parameter("extent",bubble.size)


func _message(parent: VBoxContainer, data: Dictionary) -> void:
	var speaker: String = data["speaker"]
	var own := speaker == "Юки"
	# The row's minimum width must be independent of the current bubble.
	# Otherwise the old wide label can hold the ScrollContainer open and
	# prevent a resize down. Everything is registered to this one live row.
	var row := Control.new()
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	row.custom_minimum_size.y = 31
	row.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var profile: PanelContainer
	if not own:
		profile = _personal_avatar(row,PORTRAITS[speaker],24)
		profile.size = Vector2.ONE * 24
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",3)
	row.add_child(stack)
	var bubble := PanelContainer.new()
	var shape := Prism.plate(Color("#f7eaff") if own else Color("#fff9fc"),Color("#e2caee") if own else Color("#e7d6e0"),14,10)
	shape.corner_radius_bottom_right = 4 if own else 14
	shape.corner_radius_bottom_left = 14 if own else 4
	shape.content_margin_top = 6
	shape.content_margin_bottom = 6
	bubble.add_theme_stylebox_override("panel",shape)
	stack.add_child(bubble)
	_personal_bubble_gradient(bubble,own)
	var line := _label(data["line"],14)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_constant_override("line_spacing",0)
	var measure := ceilf(line.get_theme_font("font").get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
	bubble.add_child(line)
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
	# Keep short messages short, and allow the same row to reflow in a
	# resized viewport. The child stack doesn't contribute to row width.
	var resize_text := func():
		var w := maxf(row.size.x,90.0)
		var room := maxf(64.0,minf(w * .73,w - (36.0 if own else 62.0)))
		var line_width := minf(measure,minf(room,248.0))
		if not is_equal_approx(line.custom_minimum_size.x,line_width):
			line.custom_minimum_size.x = line_width
		var desired := stack.get_combined_minimum_size()
		var height := maxf(desired.y,24.0 if not own else 0.0)
		if not stack.size.is_equal_approx(desired):
			stack.size = desired
		stack.position = Vector2(maxf(0.0,w - desired.x) if own else 31.0,0.0)
		if is_instance_valid(profile):
			profile.position = Vector2(0.0,maxf(0.0,height - 24.0))
		if not is_equal_approx(row.custom_minimum_size.y,height):
			row.custom_minimum_size.y = height
	row.resized.connect(resize_text,CONNECT_DEFERRED)
	stack.minimum_size_changed.connect(resize_text,CONNECT_DEFERRED)
	resize_text.call_deferred()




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
