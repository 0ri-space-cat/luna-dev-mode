extends Control
## Interface only. The caller supplies the pet, meters and permitted actions.
signal care_requested(action: String)
signal toggle_requested
signal create_requested
signal dismissed
signal color_chosen(part: String, palette: String)

const ToolColors = preload("res://alpha2d/scripts/meadows/meadow_tool_colors.gd")
const PalettePanel = preload("res://alpha2d/ui/meadows_slice/meadow_tama_palette.gd")
const Properties = preload("res://alpha2d/ui/meadows_slice/meadow_scanner_properties.gd")
const Warm = preload("res://alpha2d/ui/meadows_slice/meadow_tamagotchi_theme.gd")
const CapsuleArt = preload("res://alpha2d/scripts/meadows/leia_capsule_art.gd")
const Icons = preload("res://alpha2d/ui/meadows_slice/meadow_tama_icons.gd")
const PALETTE_ICON = preload("res://alpha2d/assets/meadows_slice/ui/tools/palette.svg")
# Warm key light, sky gradient, platform glow and ink per room. The
# portrait material and the four action cards are kept independent.
const ROOMS := {
	"solar": ["#ffeac7","#ffefcf","#ebc49d","#fff9e2b8","#fff6d400","#eaa0547a","#f1b67100","#ba824e35","#ffebbd","#fff9e2","#e8bc806c","#b7835940","#fff2c8"],
	"rose": ["#fbe0e9","#fff0f3","#e6afc3","#fff8fbb8","#fff5f900","#cf76a47a","#eda1c100","#af5f8035","#f9dbe8","#fff8fc","#d89bb86c","#a9688840","#fff0f6"],
	"lilac": ["#ece0fb","#f3efff","#c9b4e8","#faf6ffb8","#f5efff00","#a487d27a","#c7a8ef00","#7e66b435","#eadcfb","#faf5ff","#bb9de36c","#836ca840","#f3eaff"],
	"sky": ["#d9effc","#edf9ff","#a9cfe7","#f5fcffb8","#f3fbff00","#6cafd47a","#abd9ee00","#558caf35","#dbf1ff","#f6fcff","#87bad86c","#5d89a840","#eaf8ff"],
	"mint": ["#d9f3e8","#ecfaf3","#acd9c6","#f5fffbb8","#f2fff800","#75bfa47a","#abe0c800","#559c8535","#dff7e9","#f6fffa","#92c8b66c","#5c978240","#eafaf2"],
	"coral": ["#fce2da","#fff1eb","#e8b3a5","#fff8f3b8","#fff4ed00","#d9826d7a","#efa49300","#ae6e5d35","#ffe0d5","#fffbf6","#dfa38f6c","#b26d5b40","#fff0e8"],
	"pearl": ["#ede5ed","#f9f4f6","#cbc0d0","#fffafcb8","#fff6fc00","#ad9bb27a","#d2c2d400","#8d7b9535","#f0e7f0","#fff8fd","#c6b6cc6c","#8a738c40","#f8f0f7"],
}
# Paper and track for the three lower indicators. Fills keep their semantic colours.
const METER_SURFACES := {
	"solar": [Warm.PAPER,Color("#ead2a4")],
	"rose": [Color("#fff1f5"),Color("#e9cad7")],
	"lilac": [Color("#f4edff"),Color("#ddd0ed")],
	"sky": [Color("#ebf7ff"),Color("#cbdfeb")],
	"mint": [Color("#eaf9f2"),Color("#c8e1d5")],
	"coral": [Color("#fff1eb"),Color("#edd2c8")],
	"pearl": [Color("#f6f1f7"),Color("#ded3e1")],
}
const FULL := Vector2(702,461)
const EMPTY_CAPSULE := Vector2(702,335)
const OCCUPIED_CAPSULE := Vector2(702,422)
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
var _pet_modules: HBoxContainer
var _empty: Label
var _toggle: Button
var _create: Button
var _close: Button
var _palette_button: Button
var _palette: PalettePanel
var _window_palette := "solar"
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
var _middle_meter_icon: TextureRect
var _middle_meter_title: Label
var _room_wash: GradientTexture2D
var _window_glow: GradientTexture2D
var _pad_glow: GradientTexture2D
const RiftUI=preload("res://alpha2d/scripts/meadows/meadow_rift_ui.gd")
var _rift:=RiftUI.new()
var rift_visual:=false
var rift_page_id:=""
var _rift_ghost:TextureRect
var _rift_display_values:=[0.0,0.0,0.0]
var _rift_real_alpha:=1.0
var _rift_real_heading:=""
var _rift_display_heading:=""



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
	_rift_ghost=TextureRect.new()
	_place(_rift_ghost,Rect2(115,100,219,177))
	_rift_ghost.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_rift_ghost.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rift_ghost.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_rift_ghost.material=_rift.material
	_rift_ghost.hide()
	_pet_modules = HBoxContainer.new()
	_pet_modules.mouse_filter = Control.MOUSE_FILTER_PASS
	_pet_modules.alignment = BoxContainer.ALIGNMENT_CENTER
	_pet_modules.add_theme_constant_override("separation",6)
	_place(_pet_modules,Rect2(55,276,345,27))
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
		var meter_icon := _add_icon(_meters,METERS[i],Rect2(215*i+10,5,26,26))
		var heading := _label(METER_NAMES[i],Rect2(215*i+40,5,155,25),11)
		heading.reparent(_meters,false)
		if i == 1:
			_middle_meter_icon = meter_icon
			_middle_meter_title = heading

	_toggle = _button("Вызвать",Rect2(274,406,154,34),true)
	_toggle.pressed.connect(func(): toggle_requested.emit())
	_feedback = _label("",Rect2(27,407,227,35),10)
	_create = _button("Создать питомца",Rect2(236,406,230,34),true)
	_create.pressed.connect(func():
		if not _occupied: create_requested.emit())
	_palette_button = _button("",Rect2(588,17,39,34))
	_palette_button.icon = PALETTE_ICON
	_palette_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_palette_button.tooltip_text = "Тема"
	_palette_button.toggle_mode = true
	_palette_button.pressed.connect(func():
		if not close_palette():
			_palette.show()
			_palette_button.set_pressed_no_signal(true))
	_palette_button.hide()
	_palette = PalettePanel.new()
	_place(_palette,ROOM)
	_palette.chosen.connect(func(part: String, palette: String): color_chosen.emit(part,palette))
	_palette.hide()
	get_viewport().size_changed.connect(_fit)
	hide()


func present(pet_name: String, portrait: Texture2D = null, satiety := 0.0, mood := 0.0,
		active := false, available: Array[String] = ["treat","wash","play","sleep"], can_toggle := true,
		health := 1.0, can_create := false) -> void:
	if not is_node_ready():
		return
	set_rift_visual(false,0.,[])
	_capsule_mode = false
	_apply_room_theme("solar")
	close_palette()
	_palette_button.hide()
	custom_minimum_size = FULL
	size = FULL
	_heading.text = "Тамагочи"
	_middle_meter_title.text = "Сытость"
	_middle_meter_icon.texture = Icons.get_icon("fullness")
	_portrait.material = null
	set_pet_properties({},1.0)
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


func present_linked_pet(pet_name: String, portrait: Texture2D = null, health := 0.0,
		energy := 0.0, mood := 0.0, linked := true, skin: Material = null,
		tint := Color.WHITE) -> void:
	present_capsule(pet_name,portrait,health,energy,mood,skin,tint)
	_care["treat"].tooltip_text = "Кормление восстанавливает часть здоровья"
	if pet_name.is_empty():
		_heading.text = "Тамагочи"
		if not linked:
			_empty.text = "Подбери Покебол"


func set_pet_properties(abilities: Dictionary, world_size: float, flip_x := false, flip_y := false) -> void:
	# Preview uses a fixed-size TextureRect, not a rescaled copy of the body.
	_portrait.flip_h = flip_x
	_portrait.flip_v = flip_y
	_portrait.tooltip_text = "" if is_equal_approx(world_size,1.0) else "Размер в мире: ×%s" % str(snappedf(world_size,.01))
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE if _portrait.tooltip_text.is_empty() else Control.MOUSE_FILTER_PASS
	for slot in _pet_modules.get_children():
		_pet_modules.remove_child(slot)
		slot.queue_free()
	var ids: Array = abilities.get("ids",[]).duplicate()
	var instances: Dictionary = abilities.get("instances",{})
	for module: Dictionary in instances.values():
		var id: String = module.get("ability_id","")
		if not id.is_empty() and not ids.has(id): ids.append(id)
	for id: String in ids:
		var texture := Properties.icon(id)
		if texture == null: continue
		var card := TextureRect.new()
		card.texture = texture
		card.custom_minimum_size = Vector2(26,26)
		card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		var info: Array = Properties.ROWS[id]
		card.tooltip_text = "%s\n%s" % [info[0],info[1]]
		_pet_modules.add_child(card)
	_pet_modules.visible = _pet_modules.get_child_count() > 0


func set_tool_colors(colors: ToolColors) -> void:
	_apply_room_theme(colors.selected("window"))
	if not _occupied:
		_portrait.texture = _trim(colors.ball_texture(false))
	_palette.refresh(colors,_occupied)
	_palette_button.show()
	queue_redraw()


func palette_open() -> bool:
	return _palette.visible


func close_palette() -> bool:
	if not palette_open():
		return false
	_palette.hide()
	_palette_button.set_pressed_no_signal(false)
	return true


func _room_color(index: int) -> Color:
	return Color(ROOMS[_window_palette][index])


func _apply_room_theme(palette: String) -> void:
	_window_palette = palette if ROOMS.has(palette) else "solar"
	_room_wash.gradient.colors = PackedColorArray([_room_color(0),_room_color(1),_room_color(2)])
	_window_glow.gradient.colors = PackedColorArray([_room_color(3),_room_color(4)])
	_pad_glow.gradient.colors = PackedColorArray([_room_color(5),_room_color(6)])
	queue_redraw()


func _meter_surfaces() -> Array:
	return METER_SURFACES[_window_palette]


func _shell_color(original: Color) -> Color:
	return ToolColors.frame_color(original,_window_palette)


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


## The cartridge lies to the viewer; never touch its actual pet/meters.
func set_rift_visual(enabled:bool,dt:float,records:Array)->void:
	enabled=enabled and visible
	if not enabled:
		if rift_visual:
			rift_visual=false
			rift_page_id=""
			_rift.reset()
			_rift_ghost.hide()
			_portrait.self_modulate.a=_rift_real_alpha
			_heading.text=_rift_real_heading
			queue_redraw()
		return
	if not rift_visual:
		rift_visual=true
		_rift.reset()
		_rift_real_alpha=_portrait.self_modulate.a
		_rift_real_heading=_heading.text
		_portrait.self_modulate.a=0.
		_rift_ghost.show()
	var choices:Array[Dictionary]=[]
	if _portrait.texture!=null:choices.append({"id":"CURRENT","portrait":_portrait.texture,"label":_rift_real_heading})
	for row in records:
		if row is Dictionary and row.get("encountered",false) and not row.get("emot",false):
			var image:Texture2D=row.get("portrait",row.get("icon")) as Texture2D
			if image!=null:choices.append({"id":str(row.get("id","")),"portrait":image,"label":str(row.get("label",""))})
	if choices.is_empty():return
	var prior:=_rift.cel
	if _rift.tick(dt,choices.size()):
		var selected:Dictionary=choices[_rift.index]
		rift_page_id=str(selected.id)
		_rift_display_heading=str(selected.label)
		_rift_ghost.texture=_trim(selected.portrait)
		for i in 3:_rift_display_values[i]=_rift.rng.randf_range(.04,1.)
		prior=-1
	_rift_ghost.position=_portrait.position+_rift.jitter()
	_rift_ghost.size=_portrait.size
	_rift_ghost.flip_h=_portrait.flip_h if rift_page_id=="CURRENT" else false
	_rift_ghost.flip_v=_portrait.flip_v if rift_page_id=="CURRENT" else false
	if prior!=_rift.cel:
		_heading.text=_rift.scrub(_rift_display_heading) if _rift.cel%3==1 else _rift_display_heading
		queue_redraw()


func _fit() -> void:
	var viewport := get_viewport_rect().size
	var box := (OCCUPIED_CAPSULE if _occupied else EMPTY_CAPSULE) if _capsule_mode else FULL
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
	var box := (OCCUPIED_CAPSULE if _occupied else EMPTY_CAPSULE) if _capsule_mode else FULL
	# Amber plastic cartridge around the little sunlit room.
	draw_style_box(Warm.plate(_shell_color(Color("#6135194a")),Color.TRANSPARENT,17,0),Rect2(Vector2(0,9),box))
	draw_style_box(Warm.plate(_shell_color(Color("#b86938")),_shell_color(Color("#763b26")),17,2),Rect2(Vector2(0,5),box-Vector2(0,5)))
	draw_style_box(Warm.plate(_shell_color(Color("#f4ac63")),_shell_color(Color("#843e27")),16,2),Rect2(Vector2.ZERO,box-Vector2(0,10)))
	draw_style_box(Warm.plate(Color.TRANSPARENT,_shell_color(Color("#ffce88")),13),Rect2(Vector2(5,5),box-Vector2(10,20)))
	draw_style_box(Warm.plate(_shell_color(Color("#9b5836")),_shell_color(Color("#773e29")),10,2),ROOM)
	var inside := ROOM.grow(-6)
	draw_style_box(Warm.plate(Color("#ffe8b5"),_shell_color(Color("#cd8b50")),4),inside)
	if _capsule_mode and not _occupied:
		draw_style_box(Warm.plate(_room_color(12),_shell_color(Color("#efcd87")),7),Rect2(94,92,514,187))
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
	draw_rect(Rect2(406,74,259,229),_shell_color(Color("#e5bc8d")))
	draw_line(Vector2(406,75),Vector2(406,303),_shell_color(Color("#cb9a66")),1.5,true)
	if not _occupied: return
	draw_set_transform(Vector2(225,271),0.0,Vector2(1,.16))
	draw_circle(Vector2.ZERO,102,_room_color(7),true,-1,true)
	draw_circle(Vector2(0,-6),99,_room_color(8),true,-1,true)
	draw_arc(Vector2(0,-6),98,0.0,TAU,64,_room_color(9),1.25,true)
	draw_arc(Vector2(0,-6),82,0.0,TAU,64,_room_color(10),1.1,true)
	draw_circle(Vector2(0,-23),69,_room_color(11),true,-1,true)
	draw_set_transform(Vector2.ZERO)

	var values := _rift_display_values if rift_visual else [_health,_satiety,_mood]
	var surfaces := _meter_surfaces()
	for i in values.size():
		var x := 27 + 215*i
		draw_style_box(Warm.plate(surfaces[0],_shell_color(Color("#c9814e")),7),Rect2(x,325,211,65))
		var trough := Rect2(x+12,367,186,10)
		draw_style_box(Warm.plate(surfaces[1],Color.TRANSPARENT,4,0),trough)
		var fill := trough.grow(-1.0)
		fill.size.x *= values[i]
		if fill.size.x > 0.0:
			draw_style_box(Warm.plate(METER_TONES[i],Color.TRANSPARENT,mini(4,floori(fill.size.x*.5)),0),fill)
		if rift_visual:
			var digits:="%03d%%"%roundi(float(values[i])*100.)
			draw_string(Warm.PIXEL,Vector2(x+144,354),digits,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#963b98"))
