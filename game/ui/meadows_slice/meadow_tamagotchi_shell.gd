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
var _pulse := 0.0
var _care_symbol: TextureRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = FULL
	size = FULL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_heading = _label("Тамагочи",Rect2(27,11,460,43),23)
	_close = _button("×",Rect2(635,17,39,32))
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

	_meters = Control.new()
	_meters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_meters,Rect2(27,325,648,68))
	for i in METERS.size():
		_add_icon(_meters,METERS[i],Rect2(215*i+10,5,26,26))
		var heading := _label(METER_NAMES[i],Rect2(215*i+40,5,155,25),11)
		heading.reparent(_meters,false)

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
	custom_minimum_size = FULL
	size = FULL
	_heading.text = "Тамагочи"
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


func present_capsule(pet_name: String, portrait: Texture2D = null, health := 0.0, satiety := 0.0,
		mood := 0.0, skin: Material = null, tint := Color.WHITE) -> void:
	var actions: Array[String] = []
	if health > 0.0: actions.assign(["treat","wash","play","sleep"])
	present(pet_name,portrait,satiety,mood,false,actions,false,health)
	_capsule_mode = true
	custom_minimum_size = EMPTY_CAPSULE if pet_name.is_empty() else FULL
	size = custom_minimum_size
	_fit()
	_heading.text = pet_name if _occupied else "Покебол"
	_title.hide()
	_toggle.hide()
	_create.hide()
	_empty.text = "Покебол пуст"
	_empty.position.y = 229 if not _occupied else 152
	_feedback.text = ""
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


func react_to_care(action: String) -> void:
	_care_symbol.texture = Icons.get_icon(action)
	_care_symbol.show()
	_pulse = 1.15
	_feedback.text = str({"treat":"Угощение","wash":"Чистые лапки","play":"Поиграли","sleep":"Тихий час"}.get(action,""))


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
	var box := EMPTY_CAPSULE if _capsule_mode and not _occupied else FULL
	scale = Vector2.ONE * minf(1.0,minf((viewport.x-20.0)/box.x,(viewport.y-20.0)/box.y))
	position = (viewport-box*scale)*.5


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


func _add_icon(parent: Control, id: String, area: Rect2) -> void:
	var icon := TextureRect.new()
	icon.texture = Icons.get_icon(id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	icon.position = area.position
	icon.size = area.size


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


func _draw() -> void:
	var box := EMPTY_CAPSULE if _capsule_mode and not _occupied else FULL
	# Amber plastic cartridge around the little sunlit room.
	draw_style_box(Warm.plate(Color("#6135194a"),Color.TRANSPARENT,17,0),Rect2(Vector2(0,9),box))
	draw_style_box(Warm.plate(Color("#b86938"),Color("#763b26"),17,2),Rect2(Vector2(0,5),box-Vector2(0,5)))
	draw_style_box(Warm.plate(Color("#f4ac63"),Color("#843e27"),16,2),Rect2(Vector2.ZERO,box-Vector2(0,10)))
	draw_style_box(Warm.plate(Color.TRANSPARENT,Color("#ffce88"),13),Rect2(Vector2(5,5),box-Vector2(10,20)))
	for i in 6:
		draw_style_box(Warm.plate(Color("#ab653f"),Color.TRANSPARENT,2,0),Rect2(560+9*i,29,3,11))
	draw_style_box(Warm.plate(Color("#9b5836"),Color("#773e29"),10,2),ROOM)
	var inside := ROOM.grow(-6)
	draw_style_box(Warm.plate(Color("#ffe8b5"),Color("#cd8b50"),4),inside)
	if _capsule_mode and not _occupied:
		draw_style_box(Warm.plate(Color("#fff2c8"),Color("#efcd87"),7),Rect2(94,92,514,187))
		return
	draw_rect(Rect2(36,239,371,64),Color("#ecc087"))
	draw_line(Vector2(36,239),Vector2(405,239),Color("#d3a168"),2)
	draw_rect(Rect2(406,74,259,229),Color("#e5b47c"))
	draw_line(Vector2(406,75),Vector2(406,303),Color("#b67a46"),2)
	if not _occupied: return

	var window := Warm.plate(Color("#fff6d0"),Color("#d49c60"),14,3)
	window.corner_radius_bottom_left = 3
	window.corner_radius_bottom_right = 3
	draw_style_box(window,Rect2(58,96,60,78))
	draw_line(Vector2(61,138),Vector2(115,138),Color("#e6bc7e"),2)
	draw_line(Vector2(88,100),Vector2(88,171),Color("#e6bc7e"),2)
	draw_colored_polygon(PackedVector2Array([Vector2(105,126),Vector2(119,134),Vector2(337,282),Vector2(241,282)]),Color("#fff6d35c"))
	draw_set_transform(Vector2(225,273),0.0,Vector2(1,.15))
	draw_circle(Vector2.ZERO,77,Color("#af75434f"),true,-1,true)
	if _capsule_mode:
		draw_arc(Vector2.ZERO,82,0.0,TAU,64,Color("#fff7be"),1.4,true)
		draw_arc(Vector2.ZERO,97,0.0,TAU,64,Color("#df94476b"),1.0,true)
	draw_set_transform(Vector2.ZERO)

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
