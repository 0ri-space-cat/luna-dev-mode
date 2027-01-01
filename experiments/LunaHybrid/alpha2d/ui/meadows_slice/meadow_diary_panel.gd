extends Control
## Artwork is separate from semantic entries and page layout.
signal dismissed
const BOOK = preload("res://alpha2d/assets/meadows_slice/ui/diary/luna/open-book.webp")
const HAND = preload("res://alpha2d/assets/meadows_slice/ui/font/DiaryHand.ttf")
const INK := Color("#69436e")
const DEEP := Color("#472858")
const FOOTPRINT := Vector2(1024,683)
const STICKER_ROOT := "res://alpha2d/assets/meadows_slice/ui/diary/"
var _frame: Control
var _copy: Control
var _previous: Button
var _next: Button
var _entries: Array[Dictionary] = []
var _spread := 0
var _flip: Tween

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(.17,.08,.28,.22)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_frame = Control.new()
	_frame.size = FOOTPRINT
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	var book := TextureRect.new()
	book.texture = BOOK
	book.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	book.stretch_mode = TextureRect.STRETCH_SCALE
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_frame,book,Rect2(Vector2.ZERO,FOOTPRINT))
	_copy = Control.new()
	_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_copy)
	var close := _button("×")
	_place(_frame,close,Rect2(929,49,32,32))
	close.pressed.connect(func(): dismissed.emit())
	_previous = _button("‹")
	_place(_frame,_previous,Rect2(85,524,38,38))
	_previous.pressed.connect(turn.bind(-1))
	_next = _button("›")
	_place(_frame,_next,Rect2(900,524,38,38))
	_next.pressed.connect(turn.bind(1))
	resized.connect(_fit)
	_fit()
	hide()

func present(entries: Array[Dictionary]) -> void:
	_entries = entries.duplicate(true)
	_spread = maxi(0,ceili(_entries.size()/2.0)-1)
	_draw_spread()
	show()
	if is_instance_valid(_flip): _flip.kill()
	_frame.modulate.a = .0
	_flip = create_tween()
	_flip.tween_property(_frame,"modulate:a",1.0,.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func turn(step: int) -> void:
	var target := clampi(_spread+step,0,maxi(0,ceili(_entries.size()/2.0)-1))
	if target == _spread: return
	if is_instance_valid(_flip): _flip.kill()
	_frame.modulate.a = 1.0
	_spread = target
	_draw_spread()
	_copy.modulate.a = .0
	_copy.position.x = step*20.0
	_flip = create_tween().set_parallel(true)
	_flip.tween_property(_copy,"modulate:a",1.0,.22)
	_flip.tween_property(_copy,"position:x",0.0,.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _draw_spread() -> void:
	for child in _copy.get_children():
		_copy.remove_child(child)
		child.queue_free()
	_copy.modulate.a = 1.0
	_copy.position = Vector2.ZERO
	for side in 2:
		var index := _spread*2+side
		var x := 68.0+side*466.0
		if index >= _entries.size():
			# Fresh untouched paper, not a fictional discovery.
			continue
		var page := _entries[index]
		var time := "%02d:%02d" % [int(page.minute/60),int(page.minute%60)]
		_place(_copy,_label(time,27,Color("#a985a3")),Rect2(x+310,74,80,36))
		_place(_copy,_label(page.title,46,DEEP,true),Rect2(x+14,101,390,64))
		var paragraphs: Array = page.get("paragraphs",[page.body])
		var writing: Array[Label] = []
		for paragraph in paragraphs:
			var words := _label(paragraph,30,INK)
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			words.add_theme_constant_override("line_spacing",1)
			_place(_copy,words,Rect2(x+15,171,386,0))
			writing.append(words)
		# Keep handwriting comfortably large; growing discoveries consume the
		# artwork reserve instead of squeezing lines into a postage stamp.
		var gap := 9.0
		var px := 30
		var used := 0.0
		while true:
			used = gap*float(writing.size()-1)
			for words in writing:
				words.add_theme_font_size_override("font_size",px)
				used += words.get_minimum_size().y
			if used<=326.0 or px<=25: break
			px-=1
		var y := 171.0
		for words in writing:
			var height := words.get_minimum_size().y
			words.position.y = y
			words.size = Vector2(386,height)
			y+=height+gap
		var art_top := maxf(330.0,y+3.0)
		var art_height := maxf(0.0,528.0-art_top)
		var topic: String = page.get("topic",page.event)
		# One little header doodle; the rest of the scrapbook adapts naturally
		# to the number of paragraphs, never covering the handwriting.
		var stickers: Array = page.stickers
		if not stickers.is_empty():
			var header: String = "sparkles" if stickers.has("sparkles") else str(stickers.back())
			_sticker(str(page.character),header,Rect2(x+25,62,54,31),-.12)
		var count := 0 if art_height<38.0 else (1 if art_height<76.0 else (3 if art_height<116.0 else 4))
		var slots: Array[Rect2] = []
		if count==1:
			slots = [Rect2(x+145,art_top,112,art_height)]
		elif count>1:
			slots = [Rect2(x+111,art_top,179,art_height),Rect2(x+18,art_top+art_height*.16,81,art_height*.62),Rect2(x+304,art_top+art_height*.22,82,art_height*.61),Rect2(x+300,art_top+art_height*.72,87,art_height*.25)]
			if topic=="LAKE":
				slots[0] = Rect2(x+78,art_top,237,art_height)
				slots[1] = Rect2(x+12,art_top,77,art_height*.56)
			elif topic=="WAND_SECRETS":
				slots[0] = Rect2(x+109,art_top,183,art_height)
		for i in mini(slots.size(),mini(count,stickers.size())):
			_sticker(str(page.character),str(stickers[i]),slots[i],[-.065,.10,.08,-.035][i])
		var page_no := _label(str(index+1),24,Color("#a985a3"))
		page_no.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_place(_copy,page_no,Rect2(x+170,534,38,32))
	_previous.visible = _spread > 0
	_next.visible = (_spread+1)*2 < _entries.size()

func _sticker(author: String, id: String, box: Rect2, tilt: float) -> void:
	var path := STICKER_ROOT + author.to_lower() + "/" + id + ".webp"
	if not ResourceLoader.exists(path): return
	var image := TextureRect.new()
	image.texture = load(path) as Texture2D
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_copy,image,box)
	image.pivot_offset = box.size*.5
	image.rotation = tilt

func _fit() -> void:
	var k := maxf(.1,minf((size.x-28)/FOOTPRINT.x,(size.y-22)/FOOTPRINT.y))
	_frame.scale = Vector2.ONE*k
	_frame.position = ((size-FOOTPRINT*k)*.5).round()

func _place(parent: Control, child: Control, box: Rect2) -> void:
	parent.add_child(child)
	child.position = box.position
	child.size = box.size

func _label(words: String, px: int, color: Color, heavy := false) -> Label:
	var label := Label.new()
	label.text = words
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := FontVariation.new()
	font.base_font = HAND
	if heavy: font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"):700}
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	return label

func _button(words: String) -> Button:
	var b := Button.new()
	b.text = words
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",HAND)
	b.add_theme_font_size_override("font_size",36)
	b.add_theme_color_override("font_color",DEEP)
	for state in ["normal","hover","pressed"]:
		var shape := StyleBoxFlat.new()
		shape.bg_color = Color("#efe0f6") if state != "normal" else Color("#fbead7")
		shape.border_color = Color("#c59acc")
		shape.set_border_width_all(1)
		shape.set_corner_radius_all(10)
		b.add_theme_stylebox_override(state,shape)
	return b
