extends Control
## Render the approved v36/v42 chrome at its native 318×410 size.
## Instance data and action permissions belong to the scene and its target schema.
signal submitted(target: String, values: Dictionary)
signal dismissed
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const CHROME = preload("res://assets/meadows_slice/ui/hack/chrome.png")
const TAB_ART = preload("res://assets/meadows_slice/ui/hack/tabs.png")
const SWITCHES = preload("res://assets/meadows_slice/ui/hack/switches.png")
const NUM_FRAME = preload("res://assets/meadows_slice/ui/hack/number.png")
const TRACK = preload("res://assets/meadows_slice/ui/hack/slider-track.png")
const KNOB = preload("res://assets/meadows_slice/ui/hack/slider-knob.png")
const FIELD_ART = preload("res://assets/meadows_slice/ui/hack/field-icons.png")
const VALUE_PORTRAIT = preload("res://assets/meadows_slice/ui/vitals/portrait-luna-clean-v1.webp")
const PARAM_ICONS := {"health":0,"alive":1,"asleep":2,"size":3,"scale":3,"color":4,"base_color":4,"mass":5,"gravity_scale":6}
const SIZE := Vector2(318, 410)
const INK := Color("#f8eeff")
const MUTED := Color("#cfb3e8")
const TAB_NAMES := ["Общее","Облик","Физика","Разум","Поведение","Отношения"]
var id := ""
var entries: Dictionary = {}
var controls: Dictionary = {}
var pending: Dictionary = {}
var result: Label
var tabs: TextureRect
var list: VBoxContainer
var section: Label
var _art_origin: TextureRect
var _active_tab := ""
var _slot_tabs: Array[String] = []

func _ready() -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_art_origin = _texture(self, CHROME, Rect2(Vector2.ZERO, SIZE))
	hide()

func _layout(c: Control, bounds: Rect2) -> void:
	c.position = bounds.position
	c.size = bounds.size

func _texture(parent: Control, art: Texture2D, bounds: Rect2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = art
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	_layout(rect, bounds)
	return rect

func _cut(art: Texture2D, bounds: Rect2) -> AtlasTexture:
	var out := AtlasTexture.new()
	out.atlas = art
	out.region = bounds
	out.filter_clip = true
	return out

func _label(parent: Control, bounds: Rect2, content: String, pts: int, color: Color = INK, center := false) -> Label:
	var label := Label.new()
	label.text = content
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", PIXEL)
	label.add_theme_font_size_override("font_size", pts)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if center:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	_layout(label, bounds)
	return label

func _hit(parent: Control, bounds: Rect2, tip: String, cb: Callable) -> Button:
	var button := Button.new()
	button.flat = true
	button.tooltip_text = tip
	for n in ["normal","hover","pressed","disabled","focus"]:
		button.add_theme_stylebox_override(n, StyleBoxEmpty.new())
	button.pressed.connect(cb)
	parent.add_child(button)
	_layout(button, bounds)
	return button

func open_target(target: String, spec: Dictionary, near: Vector2, screen_size: Vector2) -> void:
	id = target
	pending.clear()
	controls.clear()
	for child in get_children():
		if child == _art_origin:
			continue
		remove_child(child)
		child.queue_free()
	entries = spec.get("tabs", {})
	var title := str(spec.get("title", target))
	var portrait := spec.get("portrait") as Texture2D
	if portrait == null and id in ["LUNA","PORTRAIT"]:
		portrait = VALUE_PORTRAIT
	if portrait != null:
		var thumb := _texture(self,portrait,Rect2(32,34,41,38))
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_label(self,Rect2(85,33,168,18),title.to_upper(),12)
	_label(self,Rect2(85,51,162,10),str(spec.get("subtitle","")),6)
	_label(self,Rect2(85,63,176,11),"ID: " + target.to_lower(),7,MUTED)
	_hit(self,Rect2(261,33,29,30),"Закрыть",func(): dismissed.emit())
	_hit(self,Rect2(166,354,124,29),"Сохранить",func(): submitted.emit(id,pending.duplicate()))
	_hit(self,Rect2(28,354,40,29),"Копирование недоступно для этой цели",func():pass).disabled = true
	_hit(self,Rect2(73,354,39,29),"Удаление недоступно для этой цели",func():pass).disabled = true
	tabs = _texture(self,TAB_ART,Rect2(0,72,318,64))
	_slot_tabs.clear()
	_slot_tabs.resize(6)
	_slot_tabs.fill("")
	for tab in entries:
		var slot := TAB_NAMES.find(tab)
		if slot >= 0:
			_slot_tabs[slot] = str(tab)
	for tab in entries:
		if tab in _slot_tabs: continue
		var slot := _slot_tabs.find("")
		if slot >= 0: _slot_tabs[slot] = str(tab)
	for i in range(6):
		var tab := _slot_tabs[i]
		var button := _hit(self,Rect2(28.5+43.5*i,88,37,35),tab if not tab.is_empty() else "Нет доступных полей",func():show_tab(tab))
		button.disabled = tab.is_empty()
	section = _label(self,Rect2(29,130,260,16),"",8)
	var divider := ColorRect.new()
	divider.color = Color("#d1b3e4")
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(divider)
	_layout(divider,Rect2(29,149,260,1))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_layout(scroll,Rect2(30,157,258,174))
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation",6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	result = _label(self,Rect2(30,330,257,19),str(spec.get("hint","")),7,MUTED)
	if not entries.is_empty():
		show_tab(str(entries.keys()[0]))
	show()
	place_near(near, screen_size)

func place_near(near: Vector2, screen_size: Vector2) -> void:
	place_around(Rect2(near,Vector2.ZERO),screen_size,[])

func place_around(target: Rect2, screen_size: Vector2, avoid: Array[Rect2]) -> void:
	# Port the cost order from placement36_reference.py, using viewport rects.
	var margin := Vector2(15,14)
	var factor := minf(1.0,minf((screen_size.x-2.0*margin.x)/SIZE.x,(screen_size.y-2.0*margin.y)/SIZE.y))
	scale = Vector2.ONE*maxf(.1,factor)
	var dim := SIZE*scale
	var edge := (screen_size-dim-margin).max(margin)
	var cy := target.get_center().y
	var ys: Array[float] = [cy-dim.y*.47,target.position.y-14.0,margin.y,edge.y]
	for obstacle in avoid:
		ys.append(obstacle.position.y-dim.y-6.0)
		ys.append(obstacle.end.y+6.0)
	var best := INF
	for nominal: float in [target.end.x+18.0,target.position.x-18.0-dim.x]:
		var x := clampf(nominal,margin.x,edge.x)
		for raw: float in ys:
			var y := clampf(raw,margin.y,edge.y)
			var r := Rect2(x,y,dim.x,dim.y)
			var cost := r.intersection(target).get_area()*100.0 + absf(nominal-x)*15.0 + absf(y+dim.y*.47-cy)
			for obstacle in avoid:
				cost += r.intersection(obstacle).get_area()*5.0
			if cost < best:
				best=cost
				position=Vector2(x,y).floor()

func show_tab(tab: String) -> void:
	if not entries.has(tab): return
	_active_tab = tab
	var tab_index := maxi(0,_slot_tabs.find(tab))
	tabs.texture = _cut(TAB_ART,Rect2(0,64*tab_index,318,64))
	section.text = tab.to_upper()
	controls.clear()
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	var i := 0
	for field in entries[tab]:
		var key: String = field["id"]
		var value: Variant = pending.get(key,field.get("value",false))
		var row := ColorRect.new()
		row.color = Color("#482b6b" if i%2 else "#3a225b")
		row.custom_minimum_size = Vector2(250,30)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		list.add_child(row)
		_label(row,Rect2(11,2,133,26),str(field.get("label",key)).to_upper(),7)
		var icon_slot: int = PARAM_ICONS.get(key.to_lower(),-1)
		if icon_slot >= 0:
			_texture(row,_cut(FIELD_ART,Rect2(24*icon_slot,0,24,24)),Rect2(2,3,24,24))
		var field_label := row.get_child(0) as Label
		field_label.position.x = 30 if icon_slot >= 0 else 11
		field_label.size.x = 108 if icon_slot >= 0 else 133
		var kind: String = field.get("kind","")
		if field.get("readonly",false):
			_label(row,Rect2(150,2,96,26),str(value),7,MUTED,true)
		elif kind == "bool":
			var sw := CheckButton.new()
			sw.flat = true
			for n in ["normal","hover","pressed","disabled","focus"]:
				sw.add_theme_stylebox_override(n,StyleBoxEmpty.new())
			for n in ["checked","unchecked","checked_disabled","unchecked_disabled"]:
				sw.add_theme_icon_override(n,ImageTexture.create_from_image(Image.create_empty(1,1,false,Image.FORMAT_RGBA8)))
			sw.button_pressed = bool(value)
			row.add_child(sw)
			_layout(sw,Rect2(199,4,43,23))
			var picture := _texture(row,_switch_skin(bool(value)),Rect2(180,-11,95,71))
			sw.toggled.connect(func(on: bool):pending[key]=on;picture.texture=_switch_skin(on))
			controls[key] = sw
		elif kind in ["enum","color"]:
			var drop := OptionButton.new()
			for i_opt in field.get("choices",[]).size():
				var opt: Dictionary = field["choices"][i_opt]
				drop.add_item(opt.get("name",str(opt["value"])))
				drop.set_item_metadata(i_opt,opt["value"])
				if opt["value"] == value: drop.select(i_opt)
			drop.item_selected.connect(func(idx: int):pending[key]=drop.get_item_metadata(idx))
			drop.add_theme_font_size_override("font_size",10)
			row.add_child(drop)
			_layout(drop,Rect2(144,3,111,25))
			controls[key] = drop
		else:
			var slider := HSlider.new()
			slider.min_value = field.get("min",0)
			slider.max_value = field.get("max",100)
			slider.step = maxf(.01,field.get("step",1.0))
			slider.value = float(value)
			_texture(row,TRACK,Rect2(139,13,66,7))
			var progress := ColorRect.new()
			progress.color = Color("#f8f8fb")
			progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(progress)
			var update_progress := func(v: float):
				var t := inverse_lerp(slider.min_value,slider.max_value,v) if not is_equal_approx(slider.min_value,slider.max_value) else 0.0
				_layout(progress,Rect2(143,15,58.0 * clampf(t,0.0,1.0),2))
			update_progress.call(slider.value)
			for style in ["slider","grabber_area","grabber_area_highlight"]:
				slider.add_theme_stylebox_override(style,StyleBoxEmpty.new())
			for state in ["grabber","grabber_highlight","grabber_disabled"]:
				slider.add_theme_icon_override(state,KNOB)
			row.add_child(slider)
			_layout(slider,Rect2(135,4,66,23))
			var box := LineEdit.new()
			box.text = _format_value(slider.value,kind)
			box.alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_theme_font_override("font",PIXEL)
			box.add_theme_font_size_override("font_size",7)
			var capsule := StyleBoxTexture.new()
			capsule.texture = NUM_FRAME
			box.add_theme_stylebox_override("normal",capsule)
			box.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
			row.add_child(box)
			_layout(box,Rect2(209,4,39,22))
			slider.value_changed.connect(func(v: float):pending[key]=roundi(v) if kind=="int" else v;box.text=_format_value(v,kind);update_progress.call(v))
			box.text_changed.connect(func(new_text: String):
				if new_text.is_valid_float():
					var n := new_text.to_float()
					pending[key] = roundi(n) if kind=="int" else n
					slider.set_value_no_signal(n)
					update_progress.call(n))
			controls[key] = slider
		i += 1

func _format_value(v: float, kind: String) -> String:
	return str(roundi(v)) if kind == "int" else "%.2f" % v

func _switch_skin(on: bool) -> AtlasTexture:
	return _cut(SWITCHES,Rect2(0,71 if on else 0,95,71))
