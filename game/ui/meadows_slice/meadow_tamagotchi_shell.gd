extends Control
## Interface only. The caller supplies the pet, meters and permitted actions.
signal care_requested(action: String)
signal toggle_requested
signal create_requested
signal dismissed

const Warm = preload("res://ui/meadows_slice/meadow_tamagotchi_theme.gd")
const CapsuleArt = preload("res://scripts/meadows/leia_capsule_art.gd")
const Icons = preload("res://ui/meadows_slice/meadow_tama_icons.gd")
const FULL := Vector2(702,461)
const EMPTY_CAPSULE := Vector2(702,335)
const OCCUPIED_CAPSULE := Vector2(702,422)
const HANDHELD := Vector2(702,407)
const ROOM := Rect2(27,65,648,247)
const ACTIONS := ["treat","wash","play","sleep"]
const NAMES := ["Кормить","Мыть","Играть","Спать"]
const FILLS := [Color("#ffe09c"),Color("#c8eef9"),Color("#dfefb7"),Color("#eadcf6")]
const RIMS := [Color("#b9793b"),Color("#6396aa"),Color("#7f9d55"),Color("#9a7db4")]
const METERS := ["health","fullness","mood"]
const METER_NAMES := ["Здоровье","Сытость","Настроение"]
const METER_TONES := [Color("#de7c87"),Color("#edaa55"),Color("#d4ae4f")]
const INK := Warm.INK
var _portrait: TextureRect
var _title: Label
var _empty: Label
var _toggle: Button
var _create: Button
var _close: Button
var _care: Dictionary = {}
var _mood := 0.0
var _satiety := 0.0
var _health := 0.0
var _occupied := false
var _bounds_cache := {}
var _meters: Control
var _feedback: Label
var _heading: Label
var _capsule_mode := false
var _handheld_mode := false
var _treat_caption: Label
var _health_value: Label
var _pulse := 0.0
var _care_symbol: TextureRect
var _middle_meter_icon: TextureRect
var _middle_meter_title: Label
var _room_wash: GradientTexture2D
var _window_glow: GradientTexture2D
var _pad_glow: GradientTexture2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = FULL
	size = FULL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_heading = _label("Тамагочи",Rect2(27,11,460,43),23)
	_close = _button("",Rect2(635,17,39,34))
	_add_icon(_close,"close",Rect2(4,1,31,32))
	_build_room_light()
	_close.tooltip_text = "Закрыть"
	_close.pressed.connect(func(): dismissed.emit())

	_portrait = TextureRect.new()
	_place(_portrait,Rect2(115,100,219,177))
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = _label("",Rect2(92,278,266,23),12,true)
	_empty = _label("Нет питомца",Rect2(70,152,565,33),14,true)
	_care_symbol = TextureRect.new()
	_place(_care_symbol,Rect2(303,104,43,43))
	_care_symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_care_symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_care_symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_care_symbol.hide()

	var care_corner := Vector2(425,82)
	for i in ACTIONS.size():
		var action: String = ACTIONS[i]
		var at := care_corner + Vector2(111*(i%2),111*(i>>1))
		var tile := _button("",Rect2(at,Vector2(103,103)))
		for state: String in ["normal","hover","pressed","disabled","focus"]:
			var fill: Color = FILLS[i]
			if state == "hover": fill = fill.lightened(.18)
			if state == "pressed": fill = fill.darkened(.1)
			if state == "disabled": fill = fill.lerp(Warm.PAPER,.66)
			if state == "focus": fill = Color.TRANSPARENT
			var skin := Warm.plate(fill,RIMS[i],8,2 if state in ["pressed","focus"] else 1)
			if state in ["normal","hover"]:
				skin.shadow_color = Color("#713d293c")
				skin.shadow_offset = Vector2(0,3)
				skin.shadow_size = 1
			tile.add_theme_stylebox_override(state,skin)
		tile.pressed.connect(func(): care_requested.emit(action))
		tile.tooltip_text = "Кормление восстанавливает сытость и часть здоровья" if action == "treat" else NAMES[i]
		_care[action] = tile
		_add_icon(tile,action,Rect2(23,7,57,57))
		var caption := _label(NAMES[i],Rect2(3,68,97,26),10,true)
		caption.reparent(tile,false)
		if action == "treat": _treat_caption = caption

	_meters = Control.new()
	_meters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_meters,Rect2(27,325,648,68))
	for i in METERS.size():
		var meter_icon := _add_icon(_meters,METERS[i],Rect2(215*i+10,5,26,26))
		var heading := _label(METER_NAMES[i],Rect2(215*i+40,5,155,25),11)
		heading.reparent(_meters,false)
		if i == 1:
			_middle_meter_icon = meter_icon
			_middle_meter_title = heading

	_health_value = _label("",Rect2(525,330,134,25),11,true)
	_health_value.hide()
	_toggle = _button("Вызвать",Rect2(274,406,154,34),true)
	_toggle.pressed.connect(func(): toggle_requested.emit())
	_feedback = _label("",Rect2(27,407,227,35),10)
	_create = _button("Создать питомца",Rect2(236,406,230,34),true)
	_create.pressed.connect(func():
		if not _occupied: create_requested.emit())
	get_viewport().size_changed.connect(_fit)
	hide()


func present(pet_name: String, portrait: Texture2D = null, satiety := 0.0, mood := 0.0,
		active := false, available: Array[String] = ["treat","wash","play","sleep"], can_toggle := true,
		health := 1.0, can_create := false) -> void:
	if not is_node_ready():
		return
	_capsule_mode = false
	_handheld_mode = false
	_health_value.hide()
	var treat: Button = _care["treat"]
	treat.position = Vector2(425,82)
	treat.size = Vector2(103,103)
	treat.tooltip_text = "Кормление восстанавливает сытость и часть здоровья"
	treat.get_child(0).position = Vector2(23,7)
	treat.get_child(0).texture = Icons.get_icon("treat")
	_treat_caption.position = Vector2(3,68)
	_treat_caption.size = Vector2(97,26)
	_treat_caption.text = NAMES[0]
	custom_minimum_size = FULL
	size = FULL
	_heading.text = "Тамагочи"
	_middle_meter_title.text = "Сытость"
	_middle_meter_icon.texture = Icons.get_icon("fullness")
	_portrait.material = null
	_portrait.self_modulate = Color.WHITE
	_care_symbol.hide()
	_pulse = 0.0
	_occupied = not pet_name.is_empty()
	_title.text = pet_name
	_title.visible = _occupied
	_empty.visible = not _occupied
	_empty.text = "Нет питомца"
	_empty.position.y = 152
	_portrait.position = Vector2(115,100)
	_portrait.size = Vector2(219,177)
	_portrait.texture = _trim(portrait) if _occupied else null
	update_meters(health,satiety,mood)
	_meters.visible = _occupied
	_toggle.visible = _occupied
	_toggle.text = "Отозвать" if active else "Вызвать"
	_toggle.disabled = not can_toggle
	_create.visible = not _occupied and can_create
	for action: String in ACTIONS:
		var control: Button = _care[action]
		control.visible = _occupied
		control.disabled = not available.has(action)
		control.get_child(0).self_modulate.a = .5 if control.disabled else 1.0
	_fit()
	show()
	_close.grab_focus()
	queue_redraw()


func present_capsule(pet_name: String, portrait: Texture2D = null, health := 0.0, energy := 0.0,
		mood := 0.0, skin: Material = null, tint := Color.WHITE) -> void:
	var actions: Array[String] = []
	if health > 0.0: actions.assign(["treat","wash","play","sleep"])
	present(pet_name,portrait,energy,mood,false,actions,false,health)
	_capsule_mode = true
	_middle_meter_title.text = "Энергия"
	_middle_meter_icon.texture = Icons.get_icon("energy")
	custom_minimum_size = EMPTY_CAPSULE if pet_name.is_empty() else OCCUPIED_CAPSULE
	size = custom_minimum_size
	_fit()
	_heading.text = pet_name if _occupied else "Покебол"
	_title.hide()
	_toggle.hide()
	_create.hide()
	_empty.text = "Покебол пуст"
	_empty.position.y = 229 if not _occupied else 152
	_feedback.text = ""
	_feedback.hide()
	if not _occupied:
		_portrait.texture = _trim(CapsuleArt.texture(false))
		_portrait.position = Vector2(269,108)
		_portrait.size = Vector2(164,108)
	else:
		_portrait.position = Vector2(115,100)
		_portrait.size = Vector2(219,177)
		if skin != null:
			_portrait.texture = portrait
			_portrait.material = skin
		_portrait.self_modulate = tint
	queue_redraw()


func present_handheld(pet_name: String, portrait: Texture2D, hp: int, maximum: int,
		linked: bool, skin: Material = null, tint := Color.WHITE) -> void:
	present(pet_name,portrait)
	_handheld_mode = true
	custom_minimum_size = HANDHELD if _occupied else EMPTY_CAPSULE
	size = custom_minimum_size
	_toggle.hide()
	_create.hide()
	_feedback.hide()
	_meters.hide()
	for action: String in ACTIONS:
		_care[action].hide()
	_empty.text = "Покебол пуст" if linked else "Подбери Покебол"
	_empty.position.y = 229
	if _occupied:
		if skin != null:
			_portrait.texture = portrait
			_portrait.material = skin
		_portrait.self_modulate = tint
		var treat: Button = _care["treat"]
		treat.position = Vector2(445,131)
		treat.size = Vector2(180,111)
		treat.get_child(0).position = Vector2(61,11)
		treat.get_child(0).texture = Icons.get_icon("health")
		_treat_caption.position = Vector2(3,75)
		_treat_caption.size = Vector2(174,24)
		treat.show()
		_health_value.show()
		update_handheld_health(hp,maximum)
	else:
		_portrait.texture = _trim(CapsuleArt.texture(false))
		_portrait.position = Vector2(269,106)
		_portrait.size = Vector2(164,105)
	_fit()
	queue_redraw()


func update_handheld_health(hp: int, maximum: int) -> void:
	_health = clampf(float(hp)/maxi(1,maximum),0.0,1.0)
	_health_value.text = "%s / %s" % [hp,maximum]
	_treat_caption.text = "Полное здоровье" if hp >= maximum else "Подлечить"
	var treat: Button = _care["treat"]
	treat.disabled = hp <= 0 or hp >= maximum
	treat.tooltip_text = ""
	treat.get_child(0).self_modulate.a = .65 if treat.disabled else 1.0
	queue_redraw()


func react_to_care(action: String) -> void:
	_care_symbol.texture = Icons.get_icon(action)
	_care_symbol.show()
	_pulse = 1.15



func _process(delta: float) -> void:
	if _pulse <= 0.0 or not visible: return
	_pulse = maxf(0.0,_pulse-delta)
	_care_symbol.position.y = 104.0-24.0*(1.15-_pulse)
	_care_symbol.modulate.a = smoothstep(0.0,.45,_pulse)
	if _pulse == 0.0: _care_symbol.hide()


func set_feedback(words: String) -> void:
	_feedback.text = words


func update_meters(health: float, satiety: float, mood: float) -> void:
	_health = clampf(health,0,1)
	_satiety = clampf(satiety,0,1)
	_mood = clampf(mood,0,1)
	queue_redraw()


func _fit() -> void:
	var viewport := get_viewport_rect().size
	var box := _panel_size()
	scale = Vector2.ONE * minf(1.0,minf((viewport.x-20.0)/box.x,(viewport.y-20.0)/box.y))
	position = (viewport-box*scale)*.5


func _panel_size() -> Vector2:
	if _handheld_mode:
		return HANDHELD if _occupied else EMPTY_CAPSULE
	return (OCCUPIED_CAPSULE if _occupied else EMPTY_CAPSULE) if _capsule_mode else FULL


func _trim(texture: Texture2D) -> Texture2D:
	if texture == null or texture is AtlasTexture:
		return texture
	if not _bounds_cache.has(texture):
		var pixels := texture.get_image()
		if pixels == null or not pixels.get_used_rect().has_area():
			return texture
		var cropped := AtlasTexture.new()
		cropped.atlas = texture
		cropped.region = Rect2(pixels.get_used_rect())
		cropped.filter_clip = true
		_bounds_cache[texture] = cropped
	return _bounds_cache[texture]


func _place(control: Control, area: Rect2) -> void:
	add_child(control)
	control.position = area.position
	control.size = area.size


func _add_icon(parent: Control, id: String, area: Rect2) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = Icons.get_icon(id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	icon.position = area.position
	icon.size = area.size

	return icon

func _label(words: String, area: Rect2, pts: int, centered := false) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font",Warm.PIXEL)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(label,area)
	return label


func _button(words: String, area: Rect2, primary := false) -> Button:
	var button := Button.new()
	button.text = words
	Warm.button(button,primary)
	_place(button,area)
	return button


func _build_room_light() -> void:
	_room_wash = GradientTexture2D.new()
	var sky := Gradient.new()
	sky.offsets = PackedFloat32Array([0.0,.54,1.0])
	sky.colors = PackedColorArray([Color("#ffeac7"),Color("#ffefcf"),Color("#ebc49d")])
	_room_wash.gradient = sky
	_room_wash.fill_to = Vector2(.73,1.0)
	_window_glow = _glow(Color("#fff9e2b8"),Color("#fff6d400"))
	_pad_glow = _glow(Color("#eaa0547a"),Color("#f1b67100"))


func _glow(center: Color, outside: Color) -> GradientTexture2D:
	var wash := GradientTexture2D.new()
	var colors := Gradient.new()
	colors.colors = PackedColorArray([center,outside])
	wash.gradient = colors
	wash.fill = GradientTexture2D.FILL_RADIAL
	wash.fill_from = Vector2(.5,.5)
	wash.fill_to = Vector2(1.0,.5)
	return wash


func _draw() -> void:
	var box := _panel_size()
	# Amber plastic cartridge around the little sunlit room.
	draw_style_box(Warm.plate(Color("#6135194a"),Color.TRANSPARENT,17,0),Rect2(Vector2(0,9),box))
	draw_style_box(Warm.plate(Color("#b86938"),Color("#763b26"),17,2),Rect2(Vector2(0,5),box-Vector2(0,5)))
	draw_style_box(Warm.plate(Color("#f4ac63"),Color("#843e27"),16,2),Rect2(Vector2.ZERO,box-Vector2(0,10)))
	draw_style_box(Warm.plate(Color.TRANSPARENT,Color("#ffce88"),13),Rect2(Vector2(5,5),box-Vector2(10,20)))
	draw_style_box(Warm.plate(Color("#9b5836"),Color("#773e29"),10,2),ROOM)
	var inside := ROOM.grow(-6)
	draw_style_box(Warm.plate(Color("#ffe8b5"),Color("#cd8b50"),4),inside)
	if (_capsule_mode or _handheld_mode) and not _occupied:
		draw_style_box(Warm.plate(Color("#fff2c8"),Color("#efcd87"),7),Rect2(94,92,514,187))
		return
	# A warm diffuse sky and a quiet launch pad; no spotlight polygon
	# overlaps the creature's face or draws a hard wedge into its silhouette.
	var room_left := Rect2(36,74,371,229)
	draw_texture_rect(_room_wash,room_left,false)
	draw_texture_rect(_window_glow,Rect2(53,77,282,212),false)
	draw_texture_rect(_pad_glow,Rect2(96,211,261,91),false)
	draw_circle(Vector2(91,116),11,Color("#fff6d442"),true,-1,true)
	draw_circle(Vector2(354,124),6,Color("#fff4cf64"),true,-1,true)
	draw_circle(Vector2(76,184),4,Color("#fff7e6a8"),true,-1,true)
	draw_circle(Vector2(345,175),3,Color("#fff7e6ac"),true,-1,true)
	draw_circle(Vector2(319,97),2,Color("#fff7e6a0"),true,-1,true)
	draw_rect(Rect2(406,74,259,229),Color("#e5bc8d"))
	draw_line(Vector2(406,75),Vector2(406,303),Color("#cb9a66"),1.5,true)
	if not _occupied: return
	draw_set_transform(Vector2(225,271),0.0,Vector2(1,.16))
	draw_circle(Vector2.ZERO,102,Color("#ba824e35"),true,-1,true)
	draw_circle(Vector2(0,-6),99,Color("#ffebbd"),true,-1,true)
	draw_arc(Vector2(0,-6),98,0.0,TAU,64,Color("#fff9e2"),1.25,true)
	draw_arc(Vector2(0,-6),82,0.0,TAU,64,Color("#e8bc806c"),1.1,true)
	draw_circle(Vector2(0,-23),69,Color("#b7835940"),true,-1,true)
	draw_set_transform(Vector2.ZERO)

	if _handheld_mode:
		draw_style_box(Warm.plate(Warm.PAPER,Color("#c9814e"),8),Rect2(27,325,648,63))
		draw_texture_rect(Icons.get_icon("health"),Rect2(39,331,25,25),false)
		draw_string(Warm.PIXEL,Vector2(74,350),"Здоровье",HORIZONTAL_ALIGNMENT_LEFT,-1,12,INK)
		var bar := Rect2(40,366,622,10)
		draw_style_box(Warm.plate(Color("#ead2a4"),Color.TRANSPARENT,4,0),bar)
		var juice := bar.grow(-1.0)
		juice.size.x *= _health
		if juice.size.x > 0.0:
			draw_style_box(Warm.plate(METER_TONES[0],Color.TRANSPARENT,4,0),juice)
		return

	var values := [_health,_satiety,_mood]
	for i in values.size():
		var x := 27 + 215*i
		draw_style_box(Warm.plate(Warm.PAPER,Color("#c9814e"),7),Rect2(x,325,211,65))
		var trough := Rect2(x+12,367,186,10)
		draw_style_box(Warm.plate(Color("#ead2a4"),Color.TRANSPARENT,4,0),trough)
		var fill := trough.grow(-1.0)
		fill.size.x *= values[i]
		if fill.size.x > 0.0:
			draw_style_box(Warm.plate(METER_TONES[i],Color.TRANSPARENT,mini(4,floori(fill.size.x*.5)),0),fill)
