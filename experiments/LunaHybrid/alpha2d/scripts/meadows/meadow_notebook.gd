extends Control
## Cards and code edit a draft. Only committed programs subscribe to game events.
const TargetScope = preload("res://alpha2d/scripts/meadows/yuki_target_scope.gd")
const SelectionOutline=preload("res://alpha2d/scripts/meadows/meadow_target_preview.gd")
const SelectionInk=preload("res://alpha2d/scripts/meadows/pink_rain.gd")
const YUKI_CURSOR=preload("res://alpha2d/assets/ui/cursor/yuki-pointer.svg")
const YUKI_TEXT_CURSOR=preload("res://alpha2d/assets/ui/cursor/yuki-text.svg")
const WORLD_CURSOR=preload("res://alpha2d/assets/ui/cursor/prism.png")
var _selection_outline:SelectionOutline
var _selection_outline_id:=""
var _selection_ink_time:=0.0
var _yuki_cursor_active:=false
var _others := []
var _scopes: Array[Dictionary] = []
var _species := ""
var _scope_kind := "creatures"
var _toolbox_tab := "events"
var _toolbox_view: VBoxContainer
var _adding := false
var _selected := ""
var waves := preload("res://alpha2d/scripts/meadows/yuki_cat_waves.gd").new()
var doors: Array
var floating := {}
# One live continuation per installed rule and registered recipient.
var _waiting:Dictionary={}
var _observed: Dictionary = {}
const ScriptBatch=preload("res://alpha2d/scripts/meadows/meadow_script_batch.gd")
var _dispatching := false
var _timing_field := false
var _guard_field := ""
var _host_event := "DROPPED"
var _event_id := ""
var _event_source_picker := false
var _draft_rows: Array[Dictionary] = []
var _rule_index := 0
var _show_examples := false
const MAX_RULES := 5
const NotebookDocument = preload("res://alpha2d/scripts/meadows/yuki_notebook_document.gd")
var _document := NotebookDocument.new()
var _item_context := ""
var _desktop_app := "scripts"
var _desktop: Control
var _desktop_wallpaper: TextureRect
var _wm: Control
var _desktop_controls := {}
var _desktop_session := false
const WindowManager = preload("res://alpha2d/ui/meadows_slice/yuki_windows.gd")
const EDITOR_MODES := ["edit","action_choice","condition_choice","event_choice","scope_choice","code"]
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Language = preload("res://alpha2d/scripts/meadows/yuki_bank.gd")
const Pause = preload("res://alpha2d/scripts/runtime2d/system_pause_2d.gd")
const PIXEL = preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
const CODE_MONO = preload("res://alpha2d/assets/meadows_slice/ui/font/CodeMono.ttf")
const PRESET := preload("res://alpha2d/scripts/meadows/yuki_reference_scripts.gd").SLEEP
const INK := Color("#48283c")
const ROSE := Color("#f3a5c5")
const WHITE := Color("#fffafd")
const EDGE := Color("#d28ba9")
var icons := preload("res://alpha2d/scripts/meadows/yuki_icons.gd").new()
const BOOK = preload("res://alpha2d/assets/meadows_slice/ui/notebook/book.svg")
const JOIN = preload("res://alpha2d/assets/meadows_slice/ui/notebook/join.svg")
const BIN = preload("res://alpha2d/assets/meadows_slice/ui/notebook/bin.svg")
var _shade := ColorRect.new()
var _palette: PanelContainer
var _unbound := {}
var _origin := ""
var _drag_sources := {}
var _drag_key := ""
var _drag_start := Vector2.ZERO
var _ghost: Button
var _drop_zone: PanelContainer
var _drop_hint: Label
const FRAME = preload("res://alpha2d/assets/meadows_slice/ui/notebook/window_frame.svg")
const CLOSE_ART = preload("res://alpha2d/assets/meadows_slice/ui/notebook/button_close.svg")
const CODE_ART = preload("res://alpha2d/assets/meadows_slice/ui/notebook/button_code.svg")
const CONSOLE = preload("res://alpha2d/scripts/meadows/meadow_console.gd")
var _console: CONSOLE
const PLUS_ART = preload("res://alpha2d/assets/meadows_slice/ui/notebook/button_new.svg")
const Opening = preload("res://alpha2d/ui/meadows_slice/meadow_yuki_opening.gd")
const WALLPAPERS := [
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/wallpapers-2026-12-24/wall-1.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/wallpapers-2026-12-24/wall-2.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/wallpapers-2026-12-24/wall-3.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/wallpapers-2026-12-24/wall-4.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/wallpapers-2026-12-24/wall-5.webp"),
]
const WALL_NAMES := ["Утро в лаборатории","Световая призма","Лаборатория над облаками","Снежная капсула","Ночная звёздная карта"]
const WALL_COLLECTION_VERSION := 2
const DESKTOP_PREFS := "user://yuki_desktop.cfg"
const DEFAULT_WALLPAPER := 0
const WallpaperCollection = preload("res://alpha2d/ui/meadows_slice/meadow_yuki_wallpapers.gd")
var _wallpaper_index := DEFAULT_WALLPAPER
# The campaign attaches its durable meta memory and an atomic persistence callback.
# The independent F6 prototype has neither, so never grants the reward itself.
var _meta_wallpaper_memory: RefCounted
var _meta_wallpaper_select: Callable

func configure_wallpaper_reward(memory: RefCounted, select_reward: Callable) -> void:
	_meta_wallpaper_memory = memory
	_meta_wallpaper_select = select_reward
	if is_instance_valid(_desktop):
		_desktop_wallpaper.texture = _current_wallpaper()
		_refresh_desktop_backdrop()
		var win: Control = _wm.window_for("wallpaper")
		if is_instance_valid(win):
			_clear_app(win.body)
			_wallpaper_app(win.body)

func _bonus_available() -> bool:
	return _meta_wallpaper_memory != null and _meta_wallpaper_select.is_valid() and _meta_wallpaper_memory.wallpaper_available()

func _bonus_selected() -> bool:
	return _bonus_available() and _meta_wallpaper_memory.wallpaper_selected

func _current_wallpaper() -> Texture2D:
	return _meta_wallpaper_memory.unlocked_wallpaper() if _bonus_selected() else WALLPAPERS[_wallpaper_index]

func _current_wallpaper_name() -> String:
	return "Лиловый рассвет" if _bonus_selected() else WALL_NAMES[_wallpaper_index]

var _opening: Control
var _opening_t := -1.0
var _desktop_ui: Control
var _desktop_clock: Label
var _tool_exit: Button
const Prism = preload("res://alpha2d/ui/meadows_slice/meadow_yuki_prism.gd")
const JournalApps = preload("res://alpha2d/ui/meadows_slice/meadow_yuki_journal_apps.gd")
const GALLERY_ART = preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/gallery.svg")
const NOTES_ART = preload("res://alpha2d/assets/meadows_slice/ui/notebook/notes_app.svg")
const MESSAGES_ART = preload("res://alpha2d/assets/meadows_slice/ui/notebook/messages_app.svg")
const START_SIGIL = preload("res://alpha2d/assets/meadows_slice/ui/notebook/start_sigil.svg")
const DOCK_ART := {
	"scripts":preload("res://alpha2d/assets/meadows_slice/ui/notebook/desktop-2026-12-24/scripts.png"),
	"console":preload("res://alpha2d/assets/meadows_slice/ui/notebook/desktop-2026-12-24/console.png"),
	"gallery":preload("res://alpha2d/assets/meadows_slice/ui/notebook/desktop-2026-12-24/gallery.png"),
	"notes":preload("res://alpha2d/assets/meadows_slice/ui/notebook/desktop-2026-12-24/notes.png"),
	"messages":preload("res://alpha2d/assets/meadows_slice/ui/notebook/desktop-2026-12-24/messages.png"),
	"wallpaper":preload("res://alpha2d/assets/meadows_slice/ui/notebook/desktop-2026-12-24/wallpapers.png"),
	"trash":preload("res://alpha2d/assets/meadows_slice/ui/notebook/desktop-2026-12-24/trash.png"),
}
var _dock_buttons: Array[Button] = []
var _dock_texture_cache := {}


const PRIMARY_ART = preload("res://alpha2d/assets/meadows_slice/ui/notebook/button_primary.svg")
const REFERENCES = preload("res://alpha2d/scripts/meadows/yuki_reference_scripts.gd")
const MAX_INSTALLED := 16
const MAX_WAITING:=MAX_INSTALLED*MAX_RULES*24

var view: Node
var mode := ""
var host_id := ""
var target_id := ""
var installed: Dictionary = {}
var source := PRESET
var _when_set := false
var _action_chosen := false
var _else_view:=false
var installs := 0
var runs := 0
var _language := Language.new()
var _hover := ""
var _shell := PanelContainer.new()
var _content := VBoxContainer.new()
var _name_entry: LineEdit
var _script_name := ""
var _code: CodeEdit
var _crystal_code_preview: CodeEdit
var _error: Label
var _paused_for_pick := false
var _controls: Dictionary = {}
var _hover_cards: Dictionary = {}
var _editing_existing := false
var _edit_baseline:Dictionary = {}
var _editing_host := ""



func setup(world: Node, hud_layer: CanvasLayer) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view = world
	_language.setup(view)
	for entry in REFERENCES.INDEX:
		_unbound[entry.id] = {"id":entry.id,"name":entry.title,"program":_validate_source(entry.source),"target":""}
	doors = JSON.parse_string(FileAccess.get_file_as_string(view.Catalog)).doors
	hud_layer.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 32
	_shell.name = "NotebookWindow"
	_shade.color = Color("#2411325c")
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_shell)
	var border := _texture_skin(FRAME,24.0,23.0,19.0)
	_shell.add_theme_stylebox_override(&"panel", border)
	_shell.add_child(_content)
	_content.add_theme_constant_override(&"separation", 9)
	_opening = Opening.new()
	_opening.mouse_filter = MOUSE_FILTER_STOP
	_opening.z_index = 5
	add_child(_opening)
	_opening.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_opening.hide()
	var prefs := ConfigFile.new()
	if prefs.load(DESKTOP_PREFS) == OK:
		if int(prefs.get_value("desktop","wallpaper_collection",0)) == WALL_COLLECTION_VERSION:
			_wallpaper_index = clampi(int(prefs.get_value("desktop","wallpaper",DEFAULT_WALLPAPER)),0,WALLPAPERS.size()-1)
		else:
			# Retired collection indices must not silently select arbitrary new art.
			prefs.set_value("desktop","wallpaper",DEFAULT_WALLPAPER)
			prefs.set_value("desktop","wallpaper_collection",WALL_COLLECTION_VERSION)
			prefs.save(DESKTOP_PREFS)
	resized.connect(_layout_window)
	hide()


func _start_opening() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_opening_t = 0.0
	if is_instance_valid(_tool_exit): _tool_exit.hide()
	_opening.show()
	_present_opening()


func _process(delta: float) -> void:
	if mode in ["host_pick","fox_pick"]:
		_present_selection_outline(delta)
	else:
		_hide_selection_outline()
	if visible and is_instance_valid(_desktop_clock):
		var time := Time.get_time_dict_from_system()
		_desktop_clock.text = "%02d:%02d" % [time.hour,time.minute]
	if _opening_t < 0.0:
		return
	_opening_t += delta
	_present_opening()
	if _opening_t >= Opening.FINISH:
		_finish_opening()


func _present_opening() -> void:
	_opening.target_rect = _desktop_target_rect()
	_opening.present(_opening_t)
	_opening.visible = _opening_t < Opening.END_CROSSFADE
	_desktop.modulate.a = 1.0 if _opening_t >= Opening.START_ZOOM else 0.0
	_shade.color = Color("#2411325c").lerp(_desktop_surround(),smoothstep(.42,.98,_opening.zoom()))
	_shade.modulate.a = _opening.darkness()
	if _opening_t >= Opening.START_ZOOM and _opening_t < Opening.END_CROSSFADE:
		var frame: Rect2 = _opening.screen_rect()
		_desktop.position = frame.position
		_desktop.scale = frame.size / _desktop.size
	else:
		_desktop.scale = Vector2.ONE
		_layout_window()
	if is_instance_valid(_desktop_ui):
		_desktop_ui.modulate.a = smoothstep(Opening.REVEAL_SCRIPTS,Opening.FINISH,_opening_t)


func _finish_opening() -> void:
	_opening_t = -1.0
	_opening.hide()
	if is_instance_valid(_desktop):
		_desktop.modulate.a = 1.0
		_desktop.scale = Vector2.ONE
	_shade.modulate.a = 1.0
	_shade.color = _desktop_surround() if mode == "home" else Color("#2411325c")
	if is_instance_valid(_desktop_ui):
		_desktop_ui.modulate.a = 1.0
	if mode == "home":
		_layout_window()


func has_focus_mode() -> bool:
	return not mode.is_empty()


func _texture_skin(texture: Texture2D, slice: float, horizontal: float, vertical: float, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.set_texture_margin_all(slice)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	style.modulate_color = tint
	return style


func _art_button(id: String, tip: String, parent: Control, art: Texture2D, edge: float, action: Callable) -> Button:
	var button := _button(id,"",parent,action,false,art)
	button.tooltip_text = tip
	button.custom_minimum_size = Vector2(edge,edge)
	button.add_theme_constant_override(&"icon_max_width",int(edge))
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in [&"normal",&"hover",&"pressed",&"focus"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	button.mouse_entered.connect(func(): button.modulate = Color("#f9e3ee"))
	button.mouse_exited.connect(func(): button.modulate = Color.WHITE)
	return button


func _script_primary(parent: Control) -> void:
	var button := _button("install","Сохранить" if _editing_existing else "Создать",parent,_install,true)
	button.custom_minimum_size = Vector2(126,39)
	if _desktop_session and mode in EDITOR_MODES:
		var styles := {&"normal":Color("#a383d5"),&"hover":Color("#b699e2"),&"pressed":Color("#9371c6"),&"disabled":Color("#e5d8f1")}
		for state in styles:
			var crystal := _skin(styles[state],Color("#9774c8") if state != &"disabled" else Color("#dccbeb"),12)
			crystal.border_width_bottom = 3
			button.add_theme_stylebox_override(state,crystal)
		for state in [&"font_color",&"font_pressed_color",&"font_hover_color",&"font_focus_color"]:
			button.add_theme_color_override(state,Color.WHITE)
		button.add_theme_color_override(&"font_disabled_color",Color("#987eaa"))
		button.add_theme_font_size_override(&"font_size",15)
		button.add_theme_stylebox_override(&"focus",_skin(Color.TRANSPARENT,Color("#7954b1"),12))
		_refresh_create()
		return
	button.add_theme_font_override(&"font", PIXEL)
	button.add_theme_font_size_override(&"font_size", 12)
	button.add_theme_stylebox_override(&"normal", _texture_skin(PRIMARY_ART,12,16,7))
	button.add_theme_stylebox_override(&"hover", _texture_skin(PRIMARY_ART,12,16,7,Color("#fff0f8")))
	button.add_theme_stylebox_override(&"pressed", _texture_skin(PRIMARY_ART,12,16,7,Color("#e3b7cc")))
	button.add_theme_stylebox_override(&"disabled", _texture_skin(PRIMARY_ART,12,16,7,Color("#eddfed")))
	for state in [&"font_color",&"font_pressed_color",&"font_hover_color",&"font_focus_color"]:
		button.add_theme_color_override(state,WHITE)
	button.add_theme_color_override(&"font_disabled_color",Color("#795869"))
	_refresh_create()


func _title_bar() -> HBoxContainer:
	var bar := PanelContainer.new()
	var rose := Prism.plate(Color("#f1e7f6"),Color("#f7edf7"),14,9)
	rose.content_margin_top = 3
	rose.content_margin_bottom = 3
	bar.add_theme_stylebox_override(&"panel",rose)
	_content.add_child(bar)
	var title := HBoxContainer.new()
	title.add_theme_constant_override(&"separation",7)
	bar.add_child(title)
	return title


func _skin(fill: Color, edge: Color, radius: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	style.content_margin_left = 10
	style.content_margin_right = 10
	return style


func _label(text: String, pixel: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override(&"font_color", INK)
	label.add_theme_font_size_override(&"font_size", 13 if pixel else 16)
	if pixel:
		label.add_theme_font_override(&"font", PIXEL)
	return label


func _button(id: String, title: String, parent: Control, action: Callable, strong: bool = false, art: Texture2D = null) -> Button:
	var button := Button.new()
	button.text = title
	button.icon = art
	button.add_theme_constant_override(&"icon_max_width", 32)
	button.custom_minimum_size.y = 36
	button.add_theme_font_size_override(&"font_size", 16)
	for state in [&"font_color",&"font_pressed_color",&"font_hover_color",&"font_focus_color",&"font_disabled_color"]:
		button.add_theme_color_override(state, INK)
	button.add_theme_stylebox_override(&"normal", _skin(ROSE if strong else Color("#fff1f8"), EDGE))
	button.add_theme_stylebox_override(&"disabled", _skin(ROSE if strong else Color("#fff1f8"), EDGE))
	button.add_theme_stylebox_override(&"hover", _skin(Color("#f8c5dd"), EDGE))
	button.add_theme_stylebox_override(&"pressed", _skin(Color("#ec9cbe"), EDGE))
	button.add_theme_stylebox_override(&"focus", _skin(Color.TRANSPARENT, Color("#ac537c")))
	if action.is_valid():
		button.pressed.connect(action, CONNECT_DEFERRED)
	parent.add_child(button)
	_controls[id] = button
	return button


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 9)
	_content.add_child(row)
	return row


func _section(parent: Control, text: String) -> Label:
	var label := _label(text)
	label.add_theme_font_size_override(&"font_size",15)
	label.add_theme_color_override(&"font_color",Color("#854767"))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _picture(parent: Control, texture: Texture2D, edge: int) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.custom_minimum_size = Vector2(edge,edge)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(image)
	return image


func _raised(fill: Color, edge: Color) -> StyleBoxFlat:
	var skin := _skin(fill,edge,12)
	skin.set_border_width_all(2)
	skin.border_width_bottom = 4
	return skin


func _card(id: String, caption: String, value: String, parent: VBoxContainer, action: Callable,
		fill: Color, edge: Color, art: Texture2D) -> void:
	if _desktop_session and mode in EDITOR_MODES:
		_crystal_card(id,caption,value,parent,action,fill,edge,art)
		return
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(column)
	_hover_cards[id] = column
	var title := _section(column,caption)
	title.add_theme_color_override(&"font_color",edge.darkened(.44))
	var lane := HBoxContainer.new()
	lane.add_theme_constant_override(&"separation",10)
	column.add_child(lane)
	var button := _button(id,"",lane,action)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 46 if _desktop_session else 56
	var face := _raised(fill if art else Color("#fff9fc"),edge if art else Color("#ead1e1"))
	face.content_margin_left = 14
	face.border_width_top = 1
	face.border_width_left = 1
	face.border_width_right = 1
	face.border_width_bottom = 4 if art else 1
	button.add_theme_stylebox_override(&"normal",face)
	var over := face.duplicate() as StyleBoxFlat
	over.bg_color = face.bg_color.lightened(.12)
	button.add_theme_stylebox_override(&"hover",over)
	button.add_theme_stylebox_override(&"pressed",over)
	button.add_theme_stylebox_override(&"focus",_skin(Color.TRANSPARENT,edge,12))
	if mode == "edit":
		button.set_drag_forwarding(func(_at: Vector2): return null,_accept_tool_drop.bind(id),_drop_tool.bind(id))
	var inner := HBoxContainer.new()
	inner.mouse_filter = MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override(&"separation",8)
	button.add_child(inner)
	inner.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	inner.offset_left = 14
	inner.offset_right = -13
	if art:
		_picture(inner,art,30).name = "ValueIcon"
	var label := _label(value.replace("\n"," "))
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size",16 if _desktop_session else 19)
	label.add_theme_color_override(&"font_color",edge.darkened(.52) if art else Color("#8d7089"))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	inner.add_child(label)
	if id == "then":
		_controls["then_value"] = label
	if art:
		button.tooltip_text = label.text
	if mode != "edit" or (id != "when" and _kind(_validate_source(source)) == "cats"):
		return
	var add: Callable = {"when":_screen.bind("condition_choice"),"target":_pick_more,"then":_field.bind("bank") if _visible_has_actions() else _choose_action}[id]
	var plus := _button("plus_" + id,"+",lane,add)
	plus.tooltip_text = {"when":"Условие","target":"Добавить цель","then":"Добавить действие"}[id]
	plus.custom_minimum_size = Vector2(26,26)
	plus.size_flags_vertical = SIZE_SHRINK_CENTER
	plus.focus_mode = Control.FOCUS_NONE
	plus.add_theme_stylebox_override(&"normal", _plus_style(Color("#fce5f1")))
	plus.add_theme_stylebox_override(&"hover", _plus_style(Color("#f4b5d2")))
	plus.add_theme_stylebox_override(&"pressed", _plus_style(Color("#eda2c5")))
	if id=="then":_branch_switch(lane)


func _crystal_card(id: String, caption: String, value: String, parent: VBoxContainer, action: Callable,
		fill: Color, edge: Color, art: Texture2D) -> void:
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(column)
	_hover_cards[id] = column
	var lane := HBoxContainer.new()
	column.add_child(lane)
	var button := _button(id,"",lane,action)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 56 if get_viewport_rect().size.y < 740 else 62
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var face := _skin(fill if art else Color("#fff9fc"),edge if art else Color("#ead1e1"),13)
	face.content_margin_left = 12
	face.border_width_bottom = 3 if art else 1
	button.add_theme_stylebox_override(&"normal",face)
	var over := face.duplicate() as StyleBoxFlat
	over.bg_color = face.bg_color.lightened(.12)
	button.add_theme_stylebox_override(&"hover",over)
	button.add_theme_stylebox_override(&"pressed",over)
	button.add_theme_stylebox_override(&"focus",_skin(Color.TRANSPARENT,edge,13))
	if mode == "edit":
		button.set_drag_forwarding(func(_at: Vector2): return null,_accept_tool_drop.bind(id),_drop_tool.bind(id))
	var inner := HBoxContainer.new()
	inner.mouse_filter = MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override(&"separation",9)
	button.add_child(inner)
	inner.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	inner.offset_left = 11
	inner.offset_right = -9
	inner.offset_top = 5
	inner.offset_bottom = -7
	if art:
		_picture(inner,art,31).name = "ValueIcon"
	var text := VBoxContainer.new()
	text.mouse_filter = MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.size_flags_vertical = SIZE_SHRINK_CENTER
	text.add_theme_constant_override(&"separation",1)
	inner.add_child(text)
	var title := _label(caption)
	title.mouse_filter = MOUSE_FILTER_IGNORE
	Prism.heading(title,11)
	title.add_theme_color_override(&"font_color",Color("#786582"))
	text.add_child(title)
	var label := _label(value.replace("\n"," "))
	label.mouse_filter = MOUSE_FILTER_IGNORE
	Prism.heading(label,15)
	label.add_theme_color_override(&"font_color",Color("#483451") if art else Color("#8d7089"))
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(label)
	if id == "then":
		_controls["then_value"] = label
	if art:
		button.tooltip_text = label.text
	if mode != "edit" or (id != "when" and _kind(_validate_source(source)) == "cats"):
		return
	var add: Callable = {"when":_screen.bind("condition_choice"),"target":_pick_more,"then":_field.bind("bank") if _visible_has_actions() else _choose_action}[id]
	var plus := _button("plus_" + id,"+",inner,add)
	plus.tooltip_text = {"when":"Условие","target":"Добавить цель","then":"Добавить действие"}[id]
	plus.custom_minimum_size = Vector2(25,25)
	plus.size_flags_vertical = SIZE_SHRINK_CENTER
	plus.focus_mode = Control.FOCUS_NONE
	plus.add_theme_font_size_override(&"font_size",16)
	for state in [&"normal",&"hover",&"pressed"]:
		var cap := _skin(Color("#ffffffbb") if state == &"normal" else Color("#fff7ff"),edge.lightened(.23),9)
		cap.set_content_margin_all(0)
		plus.add_theme_stylebox_override(state,cap)
	if id=="then":_branch_switch(lane)


func _branch_switch(parent:Control)->void:
	var p:=_validate_source(source)
	if _kind(p)!="cats" and not _visible_actions(p).is_empty():
		var count:=_language.repetitions(p,not _else_view)
		var repeat_button:=_button("repeat_count","×%d"%count,parent,_field.bind("repeat"),count>1)
		repeat_button.custom_minimum_size=Vector2(34,28)
		repeat_button.size_flags_vertical=SIZE_SHRINK_CENTER
		repeat_button.add_theme_font_size_override("font_size",12)
		repeat_button.tooltip_text="Повторить последовательность"
	if not _can_choose_branch():return
	var toggle:=_button("toggle_branch","Если да" if _else_view else "Иначе",parent,_toggle_branch,not _language.otherwise(p).is_empty())
	toggle.custom_minimum_size=Vector2(62,28)
	toggle.size_flags_vertical=SIZE_SHRINK_CENTER
	toggle.add_theme_font_size_override("font_size",12)
	toggle.tooltip_text="Действия при истинном условии" if _else_view else "Действия при ложном условии"
	if not _else_view and not _language.otherwise(p).is_empty():
		toggle.tooltip_text+=" · "+str(_language.otherwise(p).size())


func _can_choose_branch()->bool:
	return _action_chosen and _has_guard() and _kind(_validate_source(source))!="cats"


func _toggle_branch()->void:
	if not _can_choose_branch():return
	_else_view=not _else_view
	_screen("edit")


func _visible_actions(p:Dictionary)->Array:
	return _language.otherwise(p) if _else_view else (_language.actions(p) if _action_chosen else [])


func _visible_has_actions()->bool:
	return not _visible_actions(_validate_source(source)).is_empty()


func _plus_style(fill: Color) -> StyleBoxFlat:
	var style := _skin(fill, Color("#d899b9"), 14)
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	style.content_margin_left = 0
	style.content_margin_right = 0
	return style


func _card_arrow(row: HBoxContainer) -> void:
	var holder := VBoxContainer.new()
	row.add_child(holder)
	_picture(holder,JOIN,28).custom_minimum_size.y = 114


func _desktop_target_rect() -> Rect2:
	# Physical instrument controls live on the surrounding surface, never in the OS.
	var ratio := minf(size.x/1280.0,maxf(1.0,size.y-48.0)/720.0)
	var extent := (Vector2(1280,720)*ratio).round()
	return Rect2(Vector2(roundf((size.x-extent.x)*.5),maxf(44.0,roundf((size.y-extent.y)*.5))),extent)


func _layout_window() -> void:
	var desktop_mode := _desktop_session and is_instance_valid(_desktop) and mode in (["home"] + EDITOR_MODES)
	if is_instance_valid(_tool_exit): _tool_exit.visible = desktop_mode and _opening_t < 0.0
	if desktop_mode:
		var target := _desktop_target_rect()
		_desktop.size = target.size
		_desktop.position = target.position
		if is_instance_valid(_tool_exit):
			_tool_exit.size = Vector2(32,32)
			_tool_exit.position = Vector2(target.end.x-40.0,maxf(2.0,floorf((target.position.y-_tool_exit.size.y)*.5))).round()
		if is_instance_valid(_palette):
			_palette.reset_size()
			var desktop_rect := _desktop.get_global_rect()
			var anchor := _controls.get("when") as Control
			if is_instance_valid(anchor):
				var r := anchor.get_global_rect()
				var least := desktop_rect.position + Vector2(9,8)
				var most := (desktop_rect.end - _palette.size - Vector2(9,8)).max(least)
				_palette.position = Vector2(r.position.x,r.end.y+7).clamp(least,most)
		return
	if mode == "transfer" and is_instance_valid(_palette):
		var width := minf(474,(size.x - 56)*.5)
		_shell.custom_minimum_size.x = width
		_palette.custom_minimum_size.x = width
		_shell.reset_size()
		_palette.reset_size()
		var top := maxf(8,(size.y - maxf(_shell.size.y,_palette.size.y))*.5)
		_shell.position = Vector2(size.x*.5 - width - 12,top).round()
		_palette.position = Vector2(size.x*.5 + 12,top).round()
		return
	_shell.custom_minimum_size.y = 0.0
	var editing := mode in ["edit","action_choice","condition_choice","scope_choice","event_choice"]
	var w := 1100.0 if editing else 860.0
	_shell.custom_minimum_size.x = minf(w,size.x - 24)
	_shell.reset_size()
	var y := (size.y - _shell.size.y) * .5 if mode == "home" or editing else size.y - _shell.size.y - 42
	_shell.position = Vector2(roundf((size.x - _shell.size.x)*.5),maxf(10,roundf(y)))
	if is_instance_valid(_palette):
		_palette.reset_size()
		var p := _shell.position - Vector2(0,_palette.size.y + 6)
		if editing and _controls.has("when"):
			var ref: Rect2 = _controls.when.get_global_rect()
			p.x = clampf(ref.position.x,12,size.x - _palette.size.x - 12)
			p.y = clampf(ref.end.y + 8,12,size.y - _palette.size.y - 12)
		if mode in ["host_pick","fox_pick"]:
			p = Vector2(24,150)
			var ids: Array = view._inventory_bodies.keys() if mode == "host_pick" or _kind(_validate_source(source)) == "cats" else [view.FOX_ID,"LUNA"]
			for id in ids:
				var art: Sprite2D = view._visual_for_target(id)
				if is_instance_valid(art) and art.is_visible_in_tree() and Rect2(p,_palette.size).intersects(art.get_global_transform_with_canvas()*art.get_rect()):
					p.x = size.x - _palette.size.x - 24
					break
		_palette.position = Vector2(p.x,maxf(8,p.y))
	queue_redraw()


func _screen(next: String) -> void:
	_stop_drag()
	_drag_sources.clear()
	mode = next
	_set_yuki_cursor(true)
	_hide_selection_outline()
	if next != "condition_choice":
		_guard_field = ""
	if next != "event_choice":
		_timing_field = false
	_hover = ""
	_controls.clear()
	_hover_cards.clear()
	_crystal_code_preview = null
	if is_instance_valid(_palette):
		_palette.hide()
		_palette.queue_free()
		_palette = null
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	show()
	var picking := mode in ["host_pick","fox_pick"]
	if mode == "home":
		_desktop_session = true
		if not is_instance_valid(_desktop):
			_build_desktop()
	var embedded := _desktop_session and mode in EDITOR_MODES
	var on_desktop := mode == "home" or embedded
	if is_instance_valid(_desktop):
		_desktop.visible = on_desktop
	_controls.merge(_desktop_controls)
	if _shell.get_parent() != self:
		_shell.reparent(self,false)
		_shell.set_anchors_preset(PRESET_TOP_LEFT)
		_shell.custom_minimum_size = Vector2.ZERO
	_shell.visible = not picking and mode != "home"
	_shade.visible = not picking
	_shade.color = _desktop_surround() if on_desktop else Color("#2411325c")
	var border := _texture_skin(FRAME,24.0,23.0,19.0)
	if mode == "home":
		if _wm.windows.has("scripts"):
			_fill_scripts()
		_layout_window()
		return
	if embedded:
		if not _wm.windows.has("scripts"):
			_spawn_app("scripts")
		var script_win: Control = _wm.window_for("scripts")
		var slot: VBoxContainer = script_win.body
		_clear_app(slot)
		_clear_app(script_win.footer)
		script_win.footer.hide()
		_shell.reparent(slot,false)
		_shell.custom_minimum_size = Vector2.ZERO
		_shell.size_flags_horizontal = SIZE_EXPAND_FILL
		_shell.size_flags_vertical = SIZE_EXPAND_FILL
		_shell.add_theme_stylebox_override(&"panel",StyleBoxEmpty.new())
		_wm.focus_app("scripts")
	elif mode in EDITOR_MODES:
		var program_skin := Prism.window()
		program_skin.set_content_margin_all(15)
		_shell.add_theme_stylebox_override(&"panel",program_skin)
	else:
		_shell.add_theme_stylebox_override(&"panel",border)
	if picking:
		_pick_menu()
		_layout_window.call_deferred()
		return
	if mode == "transfer":
		_transfer_view()
		_layout_window.call_deferred()
		return
	if not embedded:
		var chrome := _title_bar()
		_picture(chrome,CODE_ART,22)
		var app_name := _label("Скрипты")
		Prism.heading(app_name,19)
		app_name.size_flags_horizontal = SIZE_EXPAND_FILL
		app_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chrome.add_child(app_name)
		if mode != "code":
			_art_button("code","Код",chrome,CODE_ART,32,_open_code)
		_art_button("close","Закрыть",chrome,CLOSE_ART,32,_close)
	var title := _row()
	var back := _button("back","‹  Все скрипты",title,_go_home)
	back.custom_minimum_size.x = 130
	if mode == "code":
		var heading := _label(_display_name())
		Prism.heading(heading,19)
		heading.size_flags_horizontal = SIZE_EXPAND_FILL
		title.add_child(heading)
	else:
		_add_name_field(title)
		_name_entry.remove_theme_font_override(&"font")
		_name_entry.add_theme_font_size_override(&"font_size",19 if embedded else 25)
	if _is_carrier(host_id):
		_picture(title,icons.entity(view,host_id),36)
	if embedded and mode != "code":
		var switcher := PanelContainer.new()
		switcher.add_theme_stylebox_override(&"panel",Prism.plate(Color("#eaddf0"),Color.TRANSPARENT,11,3))
		title.add_child(switcher)
		var tabs := HBoxContainer.new()
		tabs.add_theme_constant_override(&"separation",2)
		switcher.add_child(tabs)
		var blocks := _desktop_button("crystal_blocks","Блоки",tabs,Callable(),null,true)
		blocks.focus_mode = Control.FOCUS_NONE
		blocks.custom_minimum_size.y = 30
		Prism.button(blocks,Color.WHITE,Color("#f5edf8"),8,4)
		var code := _desktop_button("code","Код",tabs,_open_code)
		code.custom_minimum_size.y = 30
		Prism.button(code,Color("#eaddf0"),Color.TRANSPARENT,8,4)
	match mode:
		"edit","action_choice","condition_choice","scope_choice","event_choice":
			var workspace := _row()
			workspace.add_theme_constant_override(&"separation",10)
			workspace.size_flags_vertical = SIZE_EXPAND_FILL
			_add_toolbox(workspace)
			var cards := _workbench_surface(workspace)
			_show_draft_cards(cards)
			if embedded:
				_add_crystal_preview(workspace)
			workspace.custom_minimum_size.y = 251 if embedded else 380
			var footer := _editor_footer(embedded)
			if embedded:
				_rule_tabs(footer)
			var spacer := Control.new()
			spacer.size_flags_horizontal = SIZE_EXPAND_FILL
			footer.add_child(spacer)
			if _all_rules_ready():
				if not _editing_existing and installed.size() >= MAX_INSTALLED:
					footer.add_child(_label("Нет места для скрипта"))
				else:
					_script_primary(footer)
			if not _controls.has("install"):
				var inactive := _button("create_disabled","Создать",footer,Callable())
				inactive.disabled = true
				if embedded:
					inactive.custom_minimum_size = Vector2(126,39)
					inactive.add_theme_font_size_override(&"font_size",15)
					inactive.add_theme_stylebox_override(&"disabled",_skin(Color("#e5d8f1"),Color("#dccbeb"),12))
					inactive.add_theme_color_override(&"font_disabled_color",Color("#987eaa"))
				else:
					inactive.add_theme_font_override(&"font",PIXEL)
					inactive.add_theme_font_size_override(&"font_size",12)
					inactive.add_theme_stylebox_override(&"disabled",_skin(Color("#f0d7e7"),Color("#e7cada"),12))
					inactive.add_theme_color_override(&"font_disabled_color",Color("#9c8098"))
			if mode == "event_choice":
				_event_options()
			elif mode == "action_choice":
				_options()
			elif mode == "condition_choice":
				_condition_options()
			elif mode == "scope_choice":
				_scope_menu()
		"code":
			_code = CodeEdit.new()
			_stash_row()
			_code.text = _document.encode(_script_name,host_id,_draft_rows,_language,_item_name,_document_species_name,view.actor.entity_id)
			_code.add_theme_color_override(&"caret_color",INK)
			_code.add_theme_color_override(&"current_line_color",Color("#f3e7f6"))
			_code.add_theme_color_override(&"line_number_color",Color("#956987"))
			_code.highlight_current_line = true
			_code.add_theme_color_override(&"completion_background_color",Color("#fff6fb"))
			_code.add_theme_color_override(&"completion_selected_color",Color("#f3d9ee"))
			_code.add_theme_color_override(&"completion_font_color",INK)
			_code.add_theme_color_override(&"completion_existing_color",Color("#ffbcd366"))
			var document_window: Control = _wm.window_for("scripts") if embedded else null
			_code.custom_minimum_size.y = clampf(document_window.size.y - 172.0,170.0,440.0) if embedded else 280.0
			_code.size_flags_vertical = SIZE_EXPAND_FILL
			_content.size_flags_vertical = SIZE_EXPAND_FILL
			if is_instance_valid(document_window):
				var editor := _code
				var fit_code := func(): editor.custom_minimum_size.y = clampf(document_window.size.y - 172.0,170.0,440.0)
				document_window.resized.connect(fit_code)
				editor.tree_exiting.connect(func():
					if is_instance_valid(document_window) and document_window.resized.is_connected(fit_code):
						document_window.resized.disconnect(fit_code))
			_code.gutters_draw_line_numbers = true
			_code.indent_automatic = true
			_code.indent_use_spaces = true
			_code.indent_size = 3
			_code.add_theme_color_override(&"font_color", INK)
			_code.add_theme_font_override(&"font",CODE_MONO)
			_code.add_theme_font_size_override(&"font_size",15 if get_viewport_rect().size.y >= 740 else 13)
			_code.add_theme_constant_override(&"line_spacing",2)
			_code.add_theme_stylebox_override(&"normal", _skin(Color("#fdf9fdf3"), Color("#dfcbe8"),14))
			_code.syntax_highlighter = _crystal_highlighter()
			_code.code_completion_enabled = true
			_code.code_completion_prefixes = ["."," ","("]
			_code.code_completion_requested.connect(_complete)
			_content.add_child(_code)
			var footer := _editor_footer(embedded)
			_error = _label("")
			_error.size_flags_horizontal = SIZE_EXPAND_FILL
			_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_error.add_theme_color_override(&"font_color",Color("#a42f59"))
			footer.add_child(_error)
			var cards := _button("done","К блокам",footer,_accept_code)
			Prism.button(cards)
			var save := _button("code_save","Сохранить" if _editing_existing else "Создать",footer,_accept_code.bind(true),true)
			Prism.button(save,Prism.SELECTED,Prism.VIOLET)
	_layout_window.call_deferred()


func _crystal_highlighter() -> CodeHighlighter:
	var colors := CodeHighlighter.new()
	for word in ["NAME","BIND","ON","WHEN","IF","ELSE","WAIT","REPEAT","AND","END","EVERY","MINUTES","SECONDS","TARGET"]:
		colors.add_keyword_color(word,Color("#a23176"))
	for word in ["NOTEBOOK","SCREEN","WORLD","GROUP","CAT","LUNA","FOX","TURTLE","DONUT"]:
		colors.add_keyword_color(word,Color("#226385"))
	colors.number_color = Color("#187657")
	colors.symbol_color = INK
	colors.add_keyword_color("SPAWN",Color("#157568"))
	colors.add_keyword_color("JUMPED",Color("#925a21"))
	colors.add_keyword_color("GRAVITY_SCALE",Color("#6545a0"))
	for event in ["DROP","THROW","LAND","PICKUP","HURT"]:
		colors.add_keyword_color(event,Color("#925a21"))
	for operation in ["HEAL","JUMP","SLEEP","WAKE"]:
		colors.add_keyword_color(operation,Color("#157568"))
	for guard in ["HEALTH","ASLEEP","BASE_COLOR","SIZE","IS_AIRBORNE","IS_ASLEEP"]:
		colors.add_keyword_color(guard,Color("#6545a0"))
	colors.add_keyword_color("SET",Color("#157568"))
	for key in _language.specs:
		colors.add_keyword_color(_language.TOKENS.get(key,key.to_upper()),Color("#6545a0"))
	colors.add_keyword_color("IS_ALIVE",Color("#6545a0"))
	colors.add_keyword_color("ON",Color("#187657"))
	colors.add_keyword_color("OFF",Color("#187657"))
	colors.add_keyword_color("TRUE",Color("#187657"))
	colors.add_keyword_color("FALSE",Color("#187657"))
	colors.add_color_region("#","",Color("#7f6a82"),true)
	colors.add_color_region("\"","\"",Color("#236d70"))
	return colors


func _refresh_crystal_code() -> void:
	if not is_instance_valid(_crystal_code_preview) or _crystal_code_preview.is_queued_for_deletion():
		return
	_stash_row()
	_crystal_code_preview.text = _document.encode(_script_name,host_id,_draft_rows,_language,_item_name,_document_species_name,view.actor.entity_id)


func _add_crystal_preview(workspace: HBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.name = "CrystalCodePanel"
	panel.custom_minimum_size.x = 248
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.size_flags_vertical = SIZE_EXPAND_FILL
	var skin := Prism.plate(Color("#fbf5fdf0"),Color("#ddcbe6"),15,1)
	panel.add_theme_stylebox_override(&"panel",skin)
	workspace.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation",0)
	panel.add_child(stack)
	var ribbon := PanelContainer.new()
	var ribbon_skin := Prism.plate(Color("#f1e7f7"),Color("#e7d6ef"),13,9)
	ribbon_skin.corner_radius_bottom_left = 0
	ribbon_skin.corner_radius_bottom_right = 0
	ribbon.add_theme_stylebox_override(&"panel",ribbon_skin)
	stack.add_child(ribbon)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation",8)
	ribbon.add_child(head)
	_picture(head,CODE_ART,21)
	var heading := _label("Код сценария")
	Prism.heading(heading,14)
	heading.add_theme_color_override(&"font_color",Color("#7b5f96"))
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(heading)
	_crystal_code_preview = CodeEdit.new()
	_crystal_code_preview.name = "CrystalCodePreview"
	_crystal_code_preview.editable = false
	_crystal_code_preview.gutters_draw_line_numbers = true
	_crystal_code_preview.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_crystal_code_preview.size_flags_vertical = SIZE_EXPAND_FILL
	_crystal_code_preview.custom_minimum_size.y = 180
	_crystal_code_preview.add_theme_font_override(&"font",CODE_MONO)
	_crystal_code_preview.add_theme_font_size_override(&"font_size",13 if get_viewport_rect().size.y < 740 else 14)
	_crystal_code_preview.add_theme_color_override(&"font_color",Color("#483451"))
	_crystal_code_preview.add_theme_color_override(&"font_readonly_color",Color("#483451"))
	_crystal_code_preview.add_theme_color_override(&"background_color",Color.TRANSPARENT)
	_crystal_code_preview.add_theme_color_override(&"line_number_color",Color("#956f9e"))
	_crystal_code_preview.add_theme_constant_override(&"line_spacing",3)
	var page := Prism.plate(Color("#fffaffd9"),Color.TRANSPARENT,12,8)
	page.corner_radius_top_left = 0
	page.corner_radius_top_right = 0
	_crystal_code_preview.add_theme_stylebox_override(&"normal",page)
	_crystal_code_preview.add_theme_stylebox_override(&"read_only",page)
	_crystal_code_preview.syntax_highlighter = _crystal_highlighter()
	stack.add_child(_crystal_code_preview)
	_refresh_crystal_code()
	# Narrow user-resized windows retain every block and the full editable Code tab.
	# On ordinary 1280/1024 screens the default width displays all three regions.
	var bounds: Control = _wm.window_for("scripts")
	var adapt := func():
		panel.visible = bounds.size.x >= 750.0
	bounds.resized.connect(adapt)
	panel.tree_exiting.connect(func():
		if is_instance_valid(bounds) and bounds.resized.is_connected(adapt):
			bounds.resized.disconnect(adapt))
	adapt.call()


func _editor_footer(embedded: bool) -> HBoxContainer:
	if not embedded:
		return _row()
	var footer: VBoxContainer = _wm.window_for("scripts").footer
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation",7)
	footer.add_child(row)
	footer.show()
	return row


func _rule_tabs(footer: HBoxContainer) -> void:
	var count := maxi(1,_draft_rows.size())
	if count > 1:
		for i in count:
			var tab := _desktop_button("rule_"+str(i),str(i+1),footer,_switch_rule.bind(i),null,i == _rule_index)
			tab.tooltip_text = "Правило %d" % (i+1)
		var remove := _desktop_button("remove_rule","−",footer,_remove_rule)
		remove.tooltip_text = "Удалить текущее правило"
	if count < MAX_RULES:
		var add := _desktop_button("add_rule","+ Правило" if count == 1 else "+",footer,_add_rule)
		add.tooltip_text = "Добавить независимое правило"


func _draft_row() -> Dictionary:
	return {
		"source":source,"when":_when_set,"action":_action_chosen,"target":target_id,"else_view":_else_view,
		"others":_others.duplicate(),"scopes":_scopes.duplicate(true),"event_id":_event_id,
	}


func _restore_row(row: Dictionary) -> void:
	source = row.source
	_when_set = row.when
	_action_chosen = row.action
	_else_view=bool(row.get("else_view",false))
	target_id = row.target
	_others = row.others.duplicate()
	_scopes.assign(row.scopes.duplicate(true))
	_event_id = str(row.get("event_id",""))


func _stash_row() -> void:
	if _draft_rows.is_empty():
		_draft_rows.append(_draft_row())
	else:
		_draft_rows[_rule_index] = _draft_row()


func _switch_rule(index: int) -> void:
	if index == _rule_index:
		return
	_stash_row()
	_rule_index = index
	_restore_row(_draft_rows[index])
	_screen("edit")


func _add_rule() -> void:
	if _draft_rows.size() >= MAX_RULES:
		return
	_stash_row()
	_rule_index = _draft_rows.size()
	_restore_row({"source":PRESET,"when":false,"action":false,"target":"","others":[],"scopes":[]})
	_draft_rows.append(_draft_row())
	_toolbox_tab = "events"
	_screen("edit")


func _remove_rule() -> void:
	if _draft_rows.size() <= 1:
		return
	_draft_rows.remove_at(_rule_index)
	_rule_index = mini(_rule_index,_draft_rows.size()-1)
	_restore_row(_draft_rows[_rule_index])
	_screen("edit")


func _all_rules_ready() -> bool:
	if not _action_chosen or not _binding_ok():
		return false
	if _draft_rows.size() <= 1:
		return true
	var current := _draft_row()
	var ready := true
	for i in _draft_rows.size():
		if i == _rule_index:
			continue
		_restore_row(_draft_rows[i])
		if not _action_chosen or not _binding_ok():
			ready = false
			break
	_restore_row(current)
	return ready


func _signature(row: Dictionary) -> Array:
	return [row.program,row.target,row.get("others",[]),row.get("scopes",[]),row.get("event_id","")]


func _signature_of_entry(entry: Dictionary) -> Array:
	var result := []
	for row: Dictionary in _rows(entry):
		result.append(_signature(row))
	return result


func _draft_signature() -> Array:
	_stash_row()
	var result := []
	for row in _draft_rows:
		result.append([_validate_source(row.source,row.get("event_id","")),row.target,row.others,row.scopes,row.get("event_id","")])
	return result


func _load_rows(entry: Dictionary) -> void:
	_draft_rows.clear()
	_rule_index = 0
	for row: Dictionary in _rows(entry):
		_draft_rows.append({"source":_language.format_program(row.program),"when":true,"action":true,
			"target":row.target,"others":row.get("others",[]).duplicate(),"scopes":row.get("scopes",[]).duplicate(true),"event_id":row.get("event_id","")})
	_restore_row(_draft_rows[0])


func _icon(key: String) -> Texture2D:
	return icons.parameter({"hop":"jump","heal":"health","wait":"time"}.get(key,key))


func _portrait(kind: String) -> Texture2D:
	return icons.entity(view,view.FOX_ID) if kind == "preset" else _icon(kind)


func _ids() -> Array:
	return [] if not target_id else [target_id] + _others


func _describe(op: Dictionary) -> String:
	if op.kind=="WAIT":return "Подождать %d с"%int(op.value)
	var key := _language.key_of(op)
	if key == "cats":
		return "Создаёт кошку" if op.get("count",1) == 1 else "Создаёт кошек: %d" % int(op.count)
	if key == "hop":
		return "Подпрыгивает"
	if key == "heal":
		return "Лечится на %d" % int(op.value)
	var value: Variant = op.value
	if key == "asleep":
		return "Засыпает" if value else "Просыпается"
	if key == "color":
		if target_id == view.actor.entity_id:
			return ["Лаванда","Мята","Розовый","Голубой","Персик","Фиолетовый"][roundi(value*5)]
		return _language.Hue.NAMES[roundi(value*10)]
	if value is bool:
		return _language.title(key) + (" · Да" if value else " · Нет")
	if key == "collision":
		return "Ячейка " + value.get_slice("_",1) + (" · Стены" if value.begins_with("SOLID") else " · Проход")
	if value is String:
		return _language.CHOICES.get(value,value)
	if op.has("operator"):
		var symbol: String = {"+=":"+","-=":"−","*=":"×","/=":"÷"}.get(op.operator,op.operator)
		return _language.title(key) + " " + symbol + " " + _number(value)
	if key == "size":
		return "Размер = " + _number(value)
	return _language.title(key) + "  " + _number(value)


func _extra(column: Control, id: String, text: String, art: Texture2D, edit: Callable, erase: Callable) -> void:
	var b := _button(id,text,column,edit,false,art)
	b.add_theme_constant_override(&"h_separation",6)
	b.add_theme_font_size_override(&"font_size",14)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 42
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.tooltip_text = text
	for state in [&"normal",&"hover",&"pressed",&"focus"]:
		var padded := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		padded.content_margin_right = 28
		b.add_theme_stylebox_override(state,padded)
	var remove := _button("remove_"+id,"×",b,erase)
	remove.set_anchors_preset(PRESET_CENTER_RIGHT)
	remove.offset_left = -27
	remove.offset_right = -5
	remove.offset_top = -11
	remove.offset_bottom = 11
	remove.custom_minimum_size = Vector2(22,22)
	remove.add_theme_font_size_override(&"font_size",17)
	remove.focus_mode = Control.FOCUS_NONE
	remove.tooltip_text = "Убрать"
	for state in [&"font_color",&"font_pressed_color",&"font_hover_color",&"font_focus_color"]:
		remove.add_theme_color_override(state,WHITE)
	for state in [&"normal",&"hover",&"pressed"]:
		var face := _skin(Color("#d94765") if state == &"normal" else Color("#bc2949"),Color("#f9a7b9"),11)
		face.set_content_margin_all(0)
		remove.add_theme_stylebox_override(state,face)
	remove.hide()
	b.mouse_entered.connect(remove.show)
	var hide_outside := func():
		if not Rect2(Vector2.ZERO,b.size).has_point(b.get_local_mouse_position()):
			remove.hide()
	b.mouse_exited.connect(hide_outside)
	remove.mouse_exited.connect(hide_outside)
	b.gui_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_DELETE:
			b.accept_event()
			erase.call_deferred())


func _details(id: String, column: Control) -> void:
	var program := _validate_source(source)
	if id == "when":
		for check in _language.conditions(program):
			var field: String = check.field
			_extra(column,"guard_"+field,"Если " + _guard_name(check),_icon(_guard_key(field) if not _guard_key(field).is_empty() else "alive"),_open_guard_picker.bind(field) if field not in ["IS_ALIVE","IS_ASLEEP","IS_AIRBORNE"] else _screen.bind("condition_choice"),_set_guard.bind(false,field))
			if _language.conditions(program).size()==1 and not _language.otherwise(program).is_empty():
				_controls["remove_guard_"+field].disabled=true
				_controls["remove_guard_"+field].tooltip_text="Сначала уберите действия «Иначе»"
	if id == "target":
		for index in range(0 if target_id else 1,_scopes.size()):
			var scope := _scopes[index]
			_extra(column,"scope_"+str(index),TargetScope.label(view,scope),_species_icon(scope.species),_pick_more,_remove_scope.bind(index))
		for other in _others:
			if is_instance_valid(_body(other)):
				_extra(column,"who_"+other,_body(other).record.display_name,icons.entity(view,other),_pick_more,_remove_target.bind(other))
	if id == "then" and _visible_actions(program).size()>1:
		var extras:=_visible_actions(program).slice(1)
		var parent := column
		if extras.size() > 1:
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size.y = 52
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			column.add_child(scroll)
			parent = VBoxContainer.new()
			parent.size_flags_horizontal = SIZE_EXPAND_FILL
			scroll.add_child(parent)
			scroll.set_deferred("scroll_vertical",9999)
		for op in extras:
			var key := _language.key_of(op)
			_extra(parent,"op_"+key,_describe(op),_icon(key),_field.bind(key),_erase_action.bind(key))


const YUKI_BLOCKS := {
	"events": [Color("#ffd58b"),Color("#be833d")],
	"commands": [Color("#edafe0"),Color("#a55796")],
	"parameters": [Color("#cfb8f4"),Color("#896bb7")],
	"creatures": [Color("#a9e3cf"),Color("#589b86")],
	"objects": [Color("#bde0fb"),Color("#588cba")],
}
var _block_art := {}


func _puzzle_skin(fill: Color, edge: Color, shape: String) -> StyleBoxTexture:
	var key := "%s/%s/%s" % [fill.to_html(),edge.to_html(),shape]
	if not _block_art.has(key):
		var outline := "M5 7 Q5 3 10 3 H126 Q131 3 131 8 V17 H124 Q122 17 122 20 V24 Q122 27 125 27 H131 V36 Q131 41 126 41 H10 Q5 41 5 36 V26 H3 Q1 26 1 24 V20 Q1 18 3 18 H5 Z"
		if shape == "when":
			outline = "M5 13 Q13 3 26 3 H126 Q131 3 131 8 V17 H124 Q122 17 122 20 V24 Q122 27 125 27 H131 V36 Q131 41 126 41 H10 Q5 41 5 36 Z"
		elif shape == "then":
			outline = "M5 7 Q5 3 10 3 H126 Q131 3 131 8 V36 Q131 41 126 41 H10 Q5 41 5 36 V26 H3 Q1 26 1 24 V20 Q1 18 3 18 H5 Z"
		var img := Image.new()
		img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="134" height="44" viewBox="0 0 134 44"><path d="%s" fill="#%s" fill-opacity="%s" stroke="#%s" stroke-opacity="%s" stroke-width="1.6" stroke-linejoin="round"/></svg>' % [outline, fill.to_html(false),fill.a,edge.to_html(false),edge.a])
		_block_art[key] = ImageTexture.create_from_image(img)
	var box := StyleBoxTexture.new()
	box.texture = _block_art[key]
	box.texture_margin_left = 28
	box.texture_margin_right = 14
	box.texture_margin_top = 15
	box.texture_margin_bottom = 15
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


func _block_button(button: Button, pair: Array, shape: String) -> void:
	var fill: Color = pair[0]
	var edge: Color = pair[1]
	button.add_theme_stylebox_override(&"normal",_puzzle_skin(fill,edge,shape))
	button.add_theme_stylebox_override(&"hover",_puzzle_skin(fill.lightened(.18),edge,shape))
	button.add_theme_stylebox_override(&"pressed",_puzzle_skin(fill.darkened(.07),edge,shape))
	button.add_theme_stylebox_override(&"focus",_puzzle_skin(Color.TRANSPARENT,edge,shape))


const APPROVED_TOOL_ART := {
	"events": preload("res://alpha2d/assets/meadows_slice/ui/notebook/approved/icons/events.png"),
	"creatures": preload("res://alpha2d/assets/meadows_slice/ui/notebook/approved/icons/creatures.png"),
	"objects": preload("res://alpha2d/assets/meadows_slice/ui/notebook/approved/icons/items.png"),
	"commands": preload("res://alpha2d/assets/meadows_slice/ui/notebook/approved/icons/actions.png"),
	"parameters": preload("res://alpha2d/assets/meadows_slice/ui/notebook/approved/icons/parameters.png"),
	"throw": preload("res://alpha2d/assets/meadows_slice/ui/notebook/approved/icons/throw.png"),
	"jump": preload("res://alpha2d/assets/meadows_slice/ui/notebook/approved/icons/jump.png"),
	"time": preload("res://alpha2d/assets/meadows_slice/ui/notebook/approved/icons/timer.png"),
	"interact": preload("res://alpha2d/assets/meadows_slice/ui/notebook/approved/icons/interact.png"),
	"attack": preload("res://alpha2d/assets/meadows_slice/ui/notebook/approved/icons/attack.png"),
}


func _workbench_surface(parent: Control) -> VBoxContainer:
	var body := HBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation",8)
	parent.add_child(body)
	var track := Control.new()
	track.mouse_filter = MOUSE_FILTER_IGNORE
	track.custom_minimum_size.x = 18
	body.add_child(track)
	var cards := VBoxContainer.new()
	cards.mouse_filter = MOUSE_FILTER_IGNORE
	cards.size_flags_horizontal = SIZE_EXPAND_FILL
	if _desktop_session and mode in EDITOR_MODES:
		cards.size_flags_vertical = SIZE_SHRINK_CENTER
	cards.add_theme_constant_override(&"separation",12 if _desktop_session else 22)
	body.add_child(cards)
	track.draw.connect(func():
		if cards.get_child_count() < 3:
			return
		var ys: Array[float] = []
		for child in cards.get_children():
			var lane: Control = child.get_child(0 if _desktop_session and mode in EDITOR_MODES else 1)
			ys.append(cards.position.y+child.position.y+lane.position.y+lane.size.y*.5)
		track.draw_line(Vector2(9,ys[0]),Vector2(9,ys[2]),Color("#d9b8d5"),3,true)
		var tones := [Color("#c18b62"),Color("#bf78a0"),Color("#9580bb")]
		for i in range(3):
			track.draw_circle(Vector2(9,ys[i]),7,tones[i],true,-1,true)
			track.draw_circle(Vector2(9,ys[i]),3,Color("#fff6fb"),true,-1,true))
	cards.sort_children.connect(track.queue_redraw)
	cards.resized.connect(track.queue_redraw)
	body.resized.connect(track.queue_redraw)
	return cards


func _add_toolbox(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 156 if _desktop_session else 272
	var surface := _skin(Color("#f0e2f5") if _desktop_session else Color("#f9e6f1"),Color("#dec9ea") if _desktop_session else Color("#e6b9d1"),14)
	surface.set_content_margin_all(6 if _desktop_session else 9)
	panel.add_theme_stylebox_override(&"panel",surface)
	parent.add_child(panel)
	var tabs := VBoxContainer.new()
	tabs.add_theme_constant_override(&"separation",2 if _desktop_session else 4)
	panel.add_child(tabs)
	for pair in [["events","События"],["guards","Условия"],["creatures","Существа"],["objects","Предметы"],["commands","Действия"],["parameters","Параметры"]]:
		var active: bool = pair[0] == _toolbox_tab
		var tab := _button("tools_"+pair[0],pair[1]+("   −" if active else "   ›"),tabs,_select_toolbox.bind(pair[0]),false,APPROVED_TOOL_ART.get(pair[0],_icon("alive")))
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.custom_minimum_size.y = 25 if _desktop_session else 34
		tab.add_theme_constant_override(&"icon_max_width",21 if _desktop_session else 27)
		if _desktop_session:
			tab.add_theme_font_size_override(&"font_size",14)
		tab.add_theme_constant_override(&"h_separation",8)
		var base := _skin((Color("#fae3bf") if _desktop_session else Color("#fff9fc")) if active else Color.TRANSPARENT,(Color("#e1c18b") if _desktop_session else Color("#e9c3d7")) if active else Color.TRANSPARENT,8)
		base.content_margin_top = 2
		base.content_margin_bottom = 2
		tab.add_theme_stylebox_override(&"normal",base)
		if not active:
			continue
		var scroll := ScrollContainer.new()
		scroll.name = "ToolboxItems"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(scroll)
		_toolbox_view = VBoxContainer.new()
		_toolbox_view.size_flags_horizontal = SIZE_EXPAND_FILL
		_toolbox_view.add_theme_constant_override(&"separation",3)
		scroll.add_child(_toolbox_view)
		_show_tools()
		var list_height := 72 if _desktop_session and get_viewport_rect().size.y < 740 else (104 if _desktop_session else 160)
		scroll.custom_minimum_size.y = minf(list_height,_toolbox_view.get_combined_minimum_size().y)


func _events() -> Array:
	return [
		["dropped","После броска","SELF","DROPPED",APPROVED_TOOL_ART.throw],
		["jump","Прыжок","ACTOR","JUMPED",APPROVED_TOOL_ART.jump],
		["time","Таймер","","",APPROVED_TOOL_ART.time],
		["thrown","Начало броска","SELF","THROWN",APPROVED_TOOL_ART.throw],
		["picked_up","Подбор предмета","SELF","PICKED_UP",APPROVED_TOOL_ART.interact],
		["item_lands","Касание земли предметом","SELF","LANDS",APPROVED_TOOL_ART.throw],
		["actor_lands","Приземление","ACTOR","LANDS",APPROVED_TOOL_ART.jump],
		["hurt","Потеря здоровья","ACTOR","HURT",APPROVED_TOOL_ART.attack],
		["healed","Восстановление здоровья","ACTOR","HEALED",_icon("health")],
		["slept","Засыпание","ACTOR","SLEPT",_icon("asleep")],
		["woke","Пробуждение","ACTOR","WOKE",_icon("time")],
	]


func _event_callback(row: Array) -> Callable:
	if row[0] == "time":
		return _open_timer
	if row[0] == "jump":
		return _switch.bind("jump",false)
	return _choose_event.bind(row[2],row[3])


func _branch_event_conflict(p:Dictionary,event:String)->bool:
	if _language.otherwise(p).is_empty() and _wait_position(_language.actions(p))<0 and _language.repetitions(p)==1:return false
	return _language.all_actions(p).any(func(op):
		return (op.kind=="JUMP" and event in ["JUMPED","LANDS"]) or (op.kind=="HEAL" and event=="HEALED"))


func _choose_event(who: String, event: String) -> void:
	var p := _validate_source(source)
	if who=="ACTOR" and _branch_event_conflict(p,event):return
	_event_id = ""
	if p.action.kind == "SPAWN":
		p.action = _language.make("asleep",true)
		_action_chosen = false
	p.trigger = {"kind":"WHEN","source":who,"event":event}
	if who == "SELF":
		_host_event = event
	_when_set = who != "SELF" or _is_carrier(host_id)
	if who == "ACTOR" and event in ["LANDS","JUMPED","HEALED"] and _action_chosen:
		var ops := _language.actions(p).filter(func(op): return _language.key_of(op) != ("heal" if event == "HEALED" else "hop"))
		if ops.size() != _language.actions(p).size():
			_action_chosen = not ops.is_empty()
			p.action = ops.pop_front() if ops else _language.make("asleep",true)
			p.extras = ops
	_sync_alias(p)
	if _host_trigger(p) and not _when_set:
		_begin_pick("host_pick")
	else:
		_screen("edit")


func _open_timer() -> void:
	_event_source_picker = false
	_toolbox_tab = "events"
	_timing_field = true
	_screen("event_choice")


func _choose_timer(minutes: int, unit := "MINUTES") -> void:
	var p := _validate_source(source)
	_event_id = ""
	p.trigger = {"kind":"EVERY","minutes":clampi(minutes,1,1440)}
	if unit == "SECONDS":
		p.trigger.unit = unit
	_timing_field = false
	_when_set = true
	_sync_alias(p)
	_screen("edit")


func _event_text(p: Dictionary) -> String:
	if p.is_empty():
		return ""
	if p.trigger.kind == "EVERY":
		if p.trigger.get("unit","") == "SECONDS":
			return "Интервал: %d сек" % p.trigger.minutes
		return "Каждую минуту" if p.trigger.minutes == 1 else "Интервал: %d мин" % p.trigger.minutes
	for row in _events():
		if row[2] == p.trigger.source and row[3] == p.trigger.event:
			return row[1]
	return _language.EVENT_NAMES.get(p.trigger.event,p.trigger.event)


func _event_picture(p: Dictionary) -> Texture2D:
	if p.trigger.kind == "EVERY":
		return APPROVED_TOOL_ART.time
	for row in _events():
		if row[2] == p.trigger.source and row[3] == p.trigger.event:
			return row[4]
	return APPROVED_TOOL_ART.events


func _show_tools() -> void:
	match _toolbox_tab:
		"events":
			for event in _events():
				_tool(event[0],event[1],event[4],"when",_event_callback(event))
		"guards":
			_tool("guard_alive","Жив",_icon("alive"),"when",_set_guard.bind(true))
			if _available("asleep"):
				_tool("guard_awake","Бодрствует",_icon("asleep"),"when",_set_guard.bind(true,"IS_ASLEEP",false))
			if _kind(_validate_source(source)) != "cats":
				_tool("guard_air","В воздухе",APPROVED_TOOL_ART.jump,"when",_set_guard.bind(true,"IS_AIRBORNE"))
				if _available("heal"):
					_tool("guard_hp","Здоровье…",_icon("health"),"when",_open_guard_picker.bind("HP"))
				if _available("speed"):
					_tool("guard_speed","Скорость…",_icon("speed"),"when",_open_guard_picker.bind("MOVE_SPEED"))
				if _available("size"):
					_tool("guard_size","Размер…",_icon("size"),"when",_open_guard_picker.bind("SIZE"))
		"commands":
			if _available("wait"):_tool("wait","Подождать",APPROVED_TOOL_ART.time,"then",_field.bind("wait"))
			if _available("heal"):
				_tool("heal","Восстановить здоровье",_icon("health"),"then",_field.bind("heal"))
			if _available("hop"):
				_tool("hop","Подпрыгнуть",APPROVED_TOOL_ART.jump,"then",_put.bind("hop",true))
			if _available("asleep"):
				_tool("sleep","Усыпить",_icon("asleep"),"then",_put.bind("asleep",true))
				_tool("wake","Разбудить",_icon("time"),"then",_put.bind("asleep",false))
			if not _else_view and _language.otherwise(_validate_source(source)).is_empty() and view.species_available("cat") and not host_id and not target_id and _scopes.is_empty() and (not _when_set or _kind(_validate_source(source)) in ["cats","timer"]):
				_tool("spawn","Создать кошку",_icon("cats"),"then",_switch.bind("cats"))
		"parameters":
			if _kind(_validate_source(source)) != "cats":
				for key in _language.specs:
					if key not in _language.ACTIVE_ACTIONS and _available(key):
						_tool(key,_language.title(key),_icon(key),"then",_field.bind(key))
		"creatures":
			for row in TargetScope.catalog(view,"creatures"):
				if _scope_supported(str(row.species)):
					_tool(str(row.species),str(row.name),_species_icon(row.species),"target",_tool_species.bind(row.species))
		"objects":
			for id in view._inventory_bodies:
				if _is_carrier(id) and not _body(id).stowed:
					_tool(id,_item_name(id),icons.entity(view,id),"when",_set_tool_host.bind(id))


func _select_toolbox(tab: String) -> void:
	_toolbox_tab = "" if _toolbox_tab == tab else tab
	_screen("edit")


func _tool_species(species: String, kind := "creatures") -> void:
	_adding = not target_id.is_empty() or not _scopes.is_empty()
	_scope_kind = kind
	_select_species(species)


func _set_tool_host(id: String) -> void:
	var p := _validate_source(source)
	if not _host_trigger(p):
		_choose_event("SELF","DROPPED")
	_choose_host(id)


func _tool(id: String, caption: String, icon: Texture2D, slot: String, action: Callable) -> void:
	var button := _button("tool_"+id,caption,_toolbox_view,action,false,icon)
	button.custom_minimum_size = Vector2(134,29 if _desktop_session else 33)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_constant_override(&"icon_max_width",21 if _desktop_session else 24)
	button.add_theme_constant_override(&"h_separation",3)
	button.add_theme_font_size_override(&"font_size",14 if _desktop_session else 15)
	var colors: Array = YUKI_BLOCKS.get(_toolbox_tab,YUKI_BLOCKS.events)
	button.add_theme_stylebox_override(&"normal",_skin(colors[0].lerp(WHITE,.72),colors[1].lerp(WHITE,.65),8))
	button.set_drag_forwarding(_drag_tool.bind(button,slot,action),func(_at: Vector2,_data: Variant): return false,func(_at: Vector2,_data: Variant): pass)


func _drag_tool(_at: Vector2, button: Button, slot: String, action: Callable) -> Variant:
	var ghost := Button.new()
	ghost.text = button.text
	ghost.icon = button.icon
	ghost.add_theme_constant_override(&"icon_max_width",22)
	ghost.custom_minimum_size = Vector2(146,34)
	ghost.add_theme_stylebox_override(&"normal",button.get_theme_stylebox(&"normal"))
	ghost.add_theme_color_override(&"font_color",INK)
	button.set_drag_preview(ghost)
	return {"yuki_tool":true,"slot":slot,"action":action}


func _accept_tool_drop(_at: Vector2, data: Variant, id: String) -> bool:
	return data is Dictionary and data.get("yuki_tool",false) and data.slot == id


func _drop_tool(at: Vector2, data: Variant, id: String) -> void:
	if _accept_tool_drop(at,data,id):
		data.action.call_deferred()


func _show_draft_cards(parent: VBoxContainer) -> void:
	var program := _validate_source(source)
	var kind := _kind(program)
	var when_text := "Выбрать событие"
	var who := "—"
	var what := "—"
	var first: Texture2D
	var second: Texture2D
	var third: Texture2D
	if _when_set:
		when_text = _event_text(program)
		first = _event_picture(program)
	if kind == "cats":
		who = _item_name(host_id) if host_id else "Ноутбук"
		second = icons.entity(view,host_id) if host_id else BOOK
	elif _host_trigger(program) and _is_carrier(host_id):
		when_text += ": " + _item_name(host_id)
	elif not _event_id.is_empty() and program.trigger.get("source") == "ACTOR":
		when_text += ": " + _item_name(_event_id)
	elif kind == "jump" and target_id == view.actor.entity_id:
		when_text = "Луна прыгает"
	var guards: Array = _language.conditions(program)
	if not guards.is_empty() and first:
		when_text += " · " + (_guard_name(guards[0]) if guards.size() == 1 else "%d условия" % guards.size())
	if target_id and is_instance_valid(_body(target_id)):
		who = _body(target_id).record.display_name
		second = icons.entity(view,target_id)
	elif _scopes:
		who = TargetScope.label(view,_scopes[0])
		second = _species_icon(_scopes[0].species)
	var others := _others.size() + _scopes.size() - (1 if not target_id and not _scopes.is_empty() else 0)
	if second and others > 0:
		who += " · +" + str(others)
	if not _can_choose_branch():_else_view=false
	var branch:=_visible_actions(program)
	if not branch.is_empty():
		var op:Dictionary=branch[0]
		var key:=_language.key_of(op)
		what=_gravity_summary(float(op.value)) if key=="gravity_scale" and not op.has("operator") else _describe(op)
		if branch.size()>1:what+=" · +"+str(branch.size()-1)
		third=_icon(key)
	_card("when","Когда",when_text,parent,_edit_trigger,Color("#fae3bf"),Color("#c18b62"),first)
	_card("target","Цель",who,parent,_pick_first,Color("#f7dce9"),Color("#bf78a0"),second)
	_card("then",("Иначе" if _else_view else "Если да") if _can_choose_branch() else "Результат",what,parent,_choose_action,Color("#e8dff8"),Color("#9580bb"),third)


func _edit_trigger() -> void:
	_event_source_picker = false
	_timing_field = false
	_toolbox_tab = "events"
	_screen("event_choice")


func _event_options() -> void:
	if _event_source_picker:
		var list := _popup("Источник события",335,_screen.bind("edit"))
		var same:=_option(list,"event_same","Цель правила",APPROVED_TOOL_ART.events,_set_event_source.bind(""))
		same.disabled=_branch_event_conflict(_validate_source(source),_validate_source(source).trigger.get("event",""))
		if same.disabled:same.tooltip_text="Действие не должно повторно вызывать собственное событие"
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size.y = 182
		list.add_child(scroll)
		var choices := VBoxContainer.new()
		choices.size_flags_horizontal = SIZE_EXPAND_FILL
		scroll.add_child(choices)
		for id: String in view.entities.list_ids():
			if _event_supported(id,_validate_source(source).trigger.get("event","")):
				_option(choices,"event_source_"+id,_item_name(id),icons.entity(view,id),_set_event_source.bind(id))
		return
	if _timing_field:
		var timer := _popup("Интервал таймера",335,_screen.bind("edit"))
		var row := HBoxContainer.new()
		timer.add_child(row)
		for minutes in [1,5,15,60]:
			_button("timer_"+str(minutes),str(minutes)+" мин",row,_choose_timer.bind(minutes))
		var field := _numeric_field(72)
		var unit := OptionButton.new()
		Prism.button(unit)
		unit.add_item("Минуты")
		unit.add_item("Секунды")
		unit.select(1 if _validate_source(source).trigger.get("unit","") == "SECONDS" else 0)
		timer.add_child(unit)
		_controls["timer_unit"] = unit
		field.text = str(_validate_source(source).trigger.get("minutes",1))
		timer.add_child(field)
		_controls["timer_value"] = field
		var confirm := func():
			if field.text.is_valid_int() and int(field.text) in range(1,1441):
				_choose_timer(int(field.text),"SECONDS" if unit.selected == 1 else "MINUTES")
		var done := _button("timer_apply","Готово",timer,confirm,true)
		field.text_changed.connect(func(raw: String): done.disabled = not raw.is_valid_int() or int(raw) < 1 or int(raw) > 1440)
		field.text_submitted.connect(func(_raw: String): confirm.call())
		return
	var list := _popup("События",335,_screen.bind("edit"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 224
	list.add_child(scroll)
	var choices := VBoxContainer.new()
	choices.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(choices)
	for event in _events():
		var id: String = {"dropped":"drop_event","jump":"jump_event","time":"minute"}.get(event[0],event[0])
		var choice:=_option(choices,id,event[1],event[4],_event_callback(event))
		if event[2]=="ACTOR" and _branch_event_conflict(_validate_source(source),event[3]):
			choice.disabled=true
			choice.tooltip_text="Действие не должно повторно вызывать собственное событие"
	if _when_set and _validate_source(source).trigger.get("source") == "ACTOR":
		_option(list,"event_source","Источник: " + (_item_name(_event_id) if _event_id else "цель правила"),APPROVED_TOOL_ART.events,_open_event_source)
	if _has_guard():
		_details("when",list)


func _open_event_source() -> void:
	_event_source_picker = true
	_screen("event_choice")


func _event_supported(id: String,event: String) -> bool:
	var body := _body(id)
	if not is_instance_valid(body) or body.stowed or not body.visible or TargetScope.species_of(view,id).is_empty():
		return false
	match event:
		"JUMPED": return _can_jump(id)
		"HURT","HEALED": return _language.supports(view,body,"heal")
		"SLEPT","WOKE": return _language.supports(view,body,"asleep")
	return event == "LANDS"


func _set_event_source(id: String) -> void:
	var p := _validate_source(source)
	if (id.is_empty() or (id==target_id and _others.is_empty() and _scopes.is_empty())) and _branch_event_conflict(p,p.trigger.get("event","")):return
	if not id.is_empty() and not _event_supported(id,p.trigger.get("event","")):
		return
	if id == target_id and _others.is_empty() and _scopes.is_empty():
		id = ""
	_event_id = id
	_event_source_picker = false
	if id.is_empty() and p.trigger.event in ["JUMPED","LANDS","HEALED"]:
		var ops := _language.actions(p).filter(func(op): return op.kind != ("HEAL" if p.trigger.event=="HEALED" else "JUMP"))
		_action_chosen = not ops.is_empty() and _action_chosen
		p.action = ops.pop_front() if ops else _language.make("asleep",true)
		p.extras = ops
		if ops.is_empty():
			p.erase("extras")
	_sync_alias(p)
	_screen("edit")


func _popup(title: String, width: float, dismiss: Callable) -> VBoxContainer:
	_palette = PanelContainer.new()
	_palette.name = "YukiPalette"
	_palette.z_index = 4
	add_child(_palette)
	_palette.custom_minimum_size.x = width
	var desktop_panel := _desktop_session and mode in EDITOR_MODES
	if desktop_panel:
		var paper := Prism.window()
		paper.set_content_margin_all(12)
		paper.set_corner_radius_all(18)
		paper.shadow_size = 13
		_palette.add_theme_stylebox_override(&"panel",paper)
	else:
		_palette.add_theme_stylebox_override(&"panel",_texture_skin(FRAME,24,19,17))
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation",7)
	_palette.add_child(list)
	var header := HBoxContainer.new()
	list.add_child(header)
	var label := _label(title,not desktop_panel)
	if desktop_panel:
		Prism.heading(label,17)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(label)
	_art_button("return","Назад",header,CLOSE_ART,27,dismiss)
	return list


func _option(list: Control, id: String, title: String, icon: Texture2D, action: Callable) -> Button:
	var b := _button(id,title,list,action,false,icon)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override(&"icon_max_width",36)
	b.add_theme_constant_override(&"h_separation",12)
	b.custom_minimum_size.y = 50
	b.add_theme_stylebox_override(&"normal",_skin(Color("#fff2f8"),Color("#e9b5ce")))
	return b


func _available(key: String) -> bool:
	var p := _validate_source(source)
	if key=="wait":return _kind(p)!="cats" and _visible_has_actions()
	if _event_id.is_empty() and p.trigger.get("source") == "ACTOR":
		if key == "hop" and p.trigger.get("event") in ["JUMPED","LANDS"] or key == "heal" and p.trigger.get("event") == "HEALED":
			return false
	if _scopes:
		for scope in _scopes:
			var sample: Array[String] = TargetScope.candidates(view,scope.species,"world")
			if sample.is_empty() and not _language.supports_species(view,scope.species,key):
				return false
			for member in sample:
				if not _language.supports(view,_body(member),key):
					return false
	if not target_id and not _scopes:
		for id in [view.actor.entity_id,view.FOX_ID,view.TURTLE_ID] + view._inventory_bodies.keys():
			if _compatible(id) and _language.supports(view,_body(id),key):
				return true
		return false
	for id in _ids():
		if not _language.supports(view,_body(id),key):
			return false
	return true


func _set_cat_count(count: int) -> void:
	var p := _validate_source(source)
	p.action = {"kind":"SPAWN","species":"CAT"}
	if count > 1:
		p.action.count = count
	_action_chosen = true
	_sync_alias(p)
	_screen("edit")


func _field(key: String) -> void:
	_selected = key
	_screen("action_choice")


func _options() -> void:
	var p := _validate_source(source)
	var kind := _kind(p)
	if _selected=="repeat" and kind!="cats" and not _visible_actions(p).is_empty():
		var list:=_popup("Повторить последовательность",340,_screen.bind("edit"))
		var count:=_language.repetitions(p,not _else_view)
		_button("repeat_1","Без повтора",list,_set_repeat.bind(1),count==1)
		var grid:=GridContainer.new()
		grid.columns=3
		list.add_child(grid)
		for n in range(2,_language.MAX_REPEAT+1):
			var item:=_button("repeat_"+str(n),"×%d"%n,grid,_set_repeat.bind(n),count==n)
			item.size_flags_horizontal=SIZE_EXPAND_FILL
		return
	if kind == "cats":
		var list := _popup("Действия",340,_screen.bind("edit"))
		_option(list,"spawn","Создаёт кошку",_portrait("cats"),_set_cat_count.bind(1))
		var counts := HBoxContainer.new()
		list.add_child(counts)
		for count in range(2,7):
			_button("cats_"+str(count),str(count),counts,_set_cat_count.bind(count),p.action.get("count",1)==count)
		return
	if _selected == "bank":
		var list := _popup("Параметры",430 if _desktop_session else 844,_screen.bind("edit"))
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		list.add_child(scroll)
		var grid := GridContainer.new()
		grid.columns = 2 if _desktop_session else 4
		grid.add_theme_constant_override(&"h_separation",6)
		grid.add_theme_constant_override(&"v_separation",5)
		scroll.add_child(grid)
		var used := []
		for op in _visible_actions(p):
			used.append(_language.key_of(op))
		for key in _language.specs:
			if _available(key) and key not in used:
				var b := _button("field_"+key,_language.title(key),grid,_field.bind(key),false,_icon(key))
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.custom_minimum_size = Vector2(189,41)
				b.add_theme_constant_override(&"h_separation",7)
				b.add_theme_font_size_override(&"font_size",14)
		scroll.custom_minimum_size.y = minf(242,ceilf(float(grid.get_child_count())/grid.columns)*49)
		if grid.get_child_count() == 0:
			_section(list,"Больше параметров нет")
		return
	var current := _selected
	var list := _popup(("Иначе" if _else_view else "Результат") if not current else _language.title(current),412,_screen.bind("edit"))
	if not _else_view and _language.otherwise(p).is_empty() and view.species_available("cat") and not current and not target_id and not host_id and (not _when_set or kind == "timer"):
		_option(list,"spawn","Создаёт кошку",_portrait("cats"),_switch.bind("cats"))
	if not current and _available("wait"):
		_option(list,"wait","Подождать",APPROVED_TOOL_ART.time,_field.bind("wait"))
	if not current and _available("heal"):
		_option(list,"heal","Восстановить здоровье",_icon("health"),_field.bind("heal"))
	if not current and _available("hop"):
		_option(list,"hop","Подпрыгнуть",APPROVED_TOOL_ART.jump,_put.bind("hop",true))
	if (not current and _available("asleep")) or current == "asleep":
		var row := HBoxContainer.new()
		list.add_child(row)
		_picture(row,_icon("asleep"),40)
		for value in [true,false]:
			var b := _button("sleep" if value else "wake","Усыпить" if value else "Разбудить",row,_put.bind("asleep",value))
			b.size_flags_horizontal = SIZE_EXPAND_FILL
	if current == "gravity_scale" or (not current and _available("gravity_scale") and not host_id):
		_gravity_row(list)
	elif current and current != "asleep":
		_value_picker(list,current)
	if current=="wait" and not _find_action("wait").is_empty():
		var order:=HBoxContainer.new()
		list.add_child(order)
		var sequence:=_visible_actions(p)
		var at:=_wait_position(sequence)
		var earlier:=_button("wait_earlier","↑ Раньше",order,_move_wait.bind(-1))
		earlier.disabled=at<=0
		var later:=_button("wait_later","↓ Позже",order,_move_wait.bind(1))
		later.disabled=at>=sequence.size()-2
	if current and _visible_has_actions() and _find(current) != null:
		var remove:=_button("erase","Убрать действие",list,_erase_action.bind(current))
		if not _else_view and _visible_actions(p).size()==1 and not _language.otherwise(p).is_empty():
			remove.disabled=true
			remove.tooltip_text="Сначала уберите действия «Иначе»"
		var left:=_visible_actions(p).filter(func(op):return _language.key_of(op)!=current)
		if not left.is_empty() and left.back().kind=="WAIT":
			remove.disabled=true
			remove.tooltip_text="После паузы должно остаться действие"
	if _visible_actions(p).size()>1:
		_details("then",list)
	_button("bank","Все параметры",list,_field.bind("bank"),true)


func _set_repeat(count:int)->void:
	var p:=_validate_source(source)
	if p.is_empty() or _kind(p)=="cats" or _visible_actions(p).is_empty() or count<1 or count>_language.MAX_REPEAT:return
	var field:="otherwise_repeat" if _else_view else "repeat"
	if count==1:p.erase(field)
	else:p[field]=count
	if not _sync_alias(p):
		_rule_limit_notice()
		return
	_screen("edit")


func _find_action(key: String) -> Dictionary:
	for op in _visible_actions(_validate_source(source)):
		if _language.key_of(op)==key:return op
	return {}


func _find(key: String) -> Variant:
	return _find_action(key).get("value")


func _operation_picker(list: Control, key: String) -> OptionButton:
	if not _language.relative_allowed(key):
		return null
	var picker := OptionButton.new()
	Prism.button(picker)
	picker.size_flags_horizontal = SIZE_EXPAND_FILL
	for label in ["Установить (=)","Прибавить (+)","Вычесть (−)","Умножить (×)","Разделить (÷)"]:
		picker.add_item(label)
	picker.select(maxi(0,_language.NUMERIC_OPERATORS.find(_find_action(key).get("operator","="))))
	list.add_child(picker)
	_controls["numeric_operation"] = picker
	return picker


func _operation(mode_picker: OptionButton) -> String:
	return "=" if not is_instance_valid(mode_picker) else _language.NUMERIC_OPERATORS[mode_picker.selected]


func _operand_text(key: String, raw: String, mode_picker: OptionButton) -> Variant:
	return _language.operand(key,raw.strip_edges().replace(",", "."),_operation(mode_picker))


func _default_operand(key: String, operation: String) -> float:
	if operation in ["*=","/="]:
		return 2.0
	if operation in ["+=","-="]:
		return 0.5 if _language.specs[key].kind=="float" else 1.0
	return float(_language.specs[key].default)



func _value_picker(list: Control,key: String) -> void:
	var spec: Dictionary = _language.specs[key]
	var value: Variant = _find(key)
	if value == null:
		value = spec.default
	var operation_picker := _operation_picker(list,key)
	var row := HBoxContainer.new()
	list.add_child(row)
	_picture(row,_icon(key),44)
	if spec.kind == "slot":
		var picker := OptionButton.new()
		picker.add_theme_color_override(&"font_color",INK)
		picker.add_theme_stylebox_override(&"normal",_skin(WHITE,EDGE))
		row.add_child(picker)
		for index in view.hud.items.size():
			if view.hud.items[index].is_empty():
				picker.add_item("№ " + str(index+1),index+1)
				if index+1 == int(value.get_slice("_",1)):
					picker.select(picker.item_count-1)
		if picker.item_count:
			for state in ["SOLID","OPEN"]:
				_button(state,"Стены" if state == "SOLID" else "Проход",row,func(): _put(key,state+"_"+str(picker.get_selected_id())))
		else:
			_section(row,"Нет пустых ячеек")
	elif spec.kind == "bool":
		for choice in [true,false]:
			var b := _button(str(choice),"Да" if choice else "Нет",row,_put.bind(key,choice),choice == value)
			b.size_flags_horizontal = SIZE_EXPAND_FILL
	elif spec.kind == "enum":
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(grid)
		for item in spec.choices:
			var b := _button(item.value,_language.CHOICES.get(item.value,item.value),grid,_put.bind(key,item.value),item.value == value)
			b.size_flags_horizontal = SIZE_EXPAND_FILL
	elif key == "color":
		var luna: bool = target_id == view.actor.entity_id
		var count := 6 if luna else 10
		for i in count:
			var hue := i/5.0 if luna else i/10.0
			var color := Color(_language.Hue.COLORS[i])
			if luna:
				color = view.parameters.get_spec("player","color").choices[i].value
			elif target_id == view.TURTLE_ID:
				color = view.TurtleCoat.swatches_at(hue)[1]
			var swatch := _button("paint_"+str(i),"",row,_put.bind(key,hue))
			swatch.custom_minimum_size = Vector2(28,32)
			swatch.size_flags_vertical = SIZE_SHRINK_CENTER
			swatch.add_theme_stylebox_override(&"normal",_skin(color,INK if is_equal_approx(value,hue) else EDGE,12))
			swatch.add_theme_stylebox_override(&"hover",_skin(color.lightened(.15),INK,12))
	else:
		var box := _numeric_field(84)
		box.text = str(int(value)) if spec.kind=="int" and _operation(operation_picker)=="=" else _number(value)
		row.add_child(box)
		_controls.value = box
		var slider := HSlider.new()
		_style_slider(slider)
		slider.min_value = spec.min
		slider.max_value = spec.max
		slider.step = spec.step if spec.step else .01
		slider.value = value
		slider.size_flags_horizontal = SIZE_EXPAND_FILL
		slider.scrollable = false
		row.add_child(slider)
		_controls.slider = slider
		var confirm := func():
			var checked: Variant = _operand_text(key,box.text,operation_picker)
			if checked != null:
				_put(key,checked,_operation(operation_picker))
		var done := _button("apply","Готово",row,confirm,true)
		var fit := func():
			var absolute := _operation(operation_picker) == "="
			slider.visible = absolute
			box.size_flags_horizontal = SIZE_SHRINK_BEGIN if absolute else SIZE_EXPAND_FILL
			var checked: Variant = _operand_text(key,box.text,operation_picker)
			done.disabled = checked == null
			if checked != null and absolute:
				slider.set_value_no_signal(checked)
		if is_instance_valid(operation_picker):
			operation_picker.item_selected.connect(func(_index: int):
				box.text = str(int(_default_operand(key,_operation(operation_picker)))) if spec.kind=="int" and _operation(operation_picker)=="=" else _number(_default_operand(key,_operation(operation_picker)))
				fit.call())
		fit.call()
		slider.value_changed.connect(func(v: float):
			box.text = str(roundi(v)) if spec.kind=="int" else _number(v)
			done.disabled = false)
		box.text_changed.connect(func(_raw: String): fit.call())
		box.text_submitted.connect(func(_raw: String):
			if not done.disabled:
				confirm.call())


func _put(key: String,value: Variant,operation := "=") -> void:
	var p := _validate_source(source)
	var ops := _visible_actions(p).duplicate()
	var next := _language.make(key,value)
	if operation != "=":
		next.operator = operation
	var index := ops.size()
	for i in ops.size():
		if _language.key_of(ops[i]) == key:
			index = i
	if index == ops.size():
		if key=="wait":
			if ops.is_empty():return
			ops.insert(ops.size()-1,next)
		else:ops.append(next)
	else:
		ops[index] = next
	_write(p,ops)


func _wait_position(ops:Array)->int:
	for i in ops.size():
		if ops[i].kind=="WAIT":return i
	return -1


func _move_wait(delta:int)->void:
	var p:=_validate_source(source)
	var ops:=_visible_actions(p).duplicate()
	var at:=_wait_position(ops)
	if at<0 or at+delta<0 or at+delta>=ops.size()-1:return
	var op:Dictionary=ops.pop_at(at)
	ops.insert(at+delta,op)
	_write(p,ops)


func _erase_action(key: String) -> void:
	var p := _validate_source(source)
	_write(p,_visible_actions(p).filter(func(op): return _language.key_of(op) != key))


func _write(p: Dictionary,ops: Array) -> void:
	if not ops.is_empty() and ops.back().kind=="WAIT":return
	var prior_action:=_action_chosen
	if _else_view:
		if not _can_choose_branch():return
		if ops.is_empty():
			p.erase("otherwise")
			p.erase("otherwise_repeat")
		else:p.otherwise=ops
	else:
		if ops.is_empty() and not _language.otherwise(p).is_empty():return
		_action_chosen = not ops.is_empty()
		if not _action_chosen:p.erase("repeat")
		if _action_chosen:
			p.action = ops.pop_front()
		p.erase("extras")
		if ops:p.extras=ops
	if not _sync_alias(p):
		_action_chosen=prior_action
		_rule_limit_notice()
		return
	_screen("edit")


func _rule_limit_notice()->void:
	if is_instance_valid(_palette) and _palette.get_child_count()>0:
		var parent:Node=_palette.get_child(0)
		if is_instance_valid(parent) and not parent.has_node("RuleLimitNotice"):
			var note:=_section(parent,"Правило слишком длинное")
			note.name="RuleLimitNotice"
			note.add_theme_color_override("font_color",Color("#bc2456"))


func _sync_alias(p: Dictionary) -> bool:
	var alias := "FOX" if p.trigger == {"kind":"WHEN","source":"SELF","event":"DROPPED"} and not _others and not _scopes and target_id in ["",view.FOX_ID] else "ACTOR"
	for op in _language.all_actions(p):
		if op.kind != "SPAWN":
			op.target = alias
	for check in _language.conditions(p):
		check.target = "LUNA" if _kind(p) == "cats" else alias
	var formatted:=_language.format_program(p)
	if formatted.length()>_language.MAX_RULE_SOURCE:return false
	source=formatted
	return true


func _gravity_value() -> float:
	var value: Variant = _find("gravity_scale")
	return float(value) if value != null else 0.0


func _gravity_summary(value: float) -> String:
	return "Невесомость" if is_zero_approx(value) else "Гравитация меняется на " + _number(value).trim_suffix(",0")


func _number(value: float) -> String:
	return String.num(value,4).replace(".",",")


func _numeric_field(width: float) -> LineEdit:
	var box := LineEdit.new()
	box.name = "GravityValue"
	box.custom_minimum_size = Vector2(width,36)
	box.add_theme_constant_override(&"minimum_character_width",1)
	box.add_theme_color_override(&"font_color",INK)
	box.add_theme_color_override(&"caret_color",INK)
	box.add_theme_stylebox_override(&"normal",_skin(WHITE,EDGE))
	box.add_theme_stylebox_override(&"focus",_skin(Color("#fff0f8"),Color("#9a5788")))
	box.size_flags_vertical = SIZE_SHRINK_CENTER
	box.add_theme_stylebox_override(&"read_only",_skin(Color("#f4eaff"),EDGE))
	box.add_theme_color_override(&"font_uneditable_color",INK)
	box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.select_all_on_focus = true
	box.text = _number(_gravity_value())
	return box


func _inline_changed(text: String) -> void:
	var raw := text.strip_edges().replace(",",".")
	var checked: Dictionary = view.parameters.normalize("player","gravity_scale",float(raw))
	var valid: bool = raw.is_valid_float() and checked.ok
	var field: LineEdit = _controls.inline_gravity
	field.add_theme_color_override(&"font_color",INK if valid else Color("#bc2456"))
	if valid:
		var program := _validate_source(source)
		var ops:=_visible_actions(program)
		if not ops.is_empty():
			ops[0].value = checked.value
			source = _language.format_program(program)
	_refresh_create()
	if not valid and _controls.has("install"):
		_controls.install.disabled = true


func _preview_number(value: float) -> void:
	if _visible_has_actions() and _language.key_of(_visible_actions(_validate_source(source))[0]) == "gravity_scale" and _controls.has("then_value"):
		_controls.then_value.text = _gravity_summary(value)


func _style_slider(slider: HSlider) -> void:
	for state in [&"grabber",&"grabber_highlight",&"grabber_disabled"]:
		slider.add_theme_icon_override(state,view.editor._cut(view.editor.KNOB,Rect2(5,6,15,15)))
	for state in [&"slider",&"grabber_area",&"grabber_area_highlight"]:
		var track := _skin(Color("#fbe1ed") if state == &"slider" else ROSE,EDGE,4)
		track.content_margin_top = 4
		track.content_margin_bottom = 4
		slider.add_theme_stylebox_override(state,track)


func _gravity_row(list: Control) -> void:
	var spec: Dictionary = view.parameters.get_spec("player","gravity_scale")
	var operation_picker := _operation_picker(list,"gravity_scale")
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation",7)
	list.add_child(row)
	_picture(row,_icon("gravity_scale"),38)
	var label := _label(spec.display_name)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(label)
	var box := _numeric_field(70)
	row.add_child(box)
	_controls["gravity_value"] = box
	var slider := HSlider.new()
	slider.min_value = spec.min
	slider.max_value = spec.max
	slider.step = spec.step
	slider.value = _gravity_value()
	slider.custom_minimum_size.y = 25
	slider.scrollable = false
	_style_slider(slider)
	var scale_row := HBoxContainer.new()
	list.add_child(scale_row)
	scale_row.add_child(_label(_number(spec.min)))
	scale_row.add_child(slider)
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	scale_row.add_child(_label(_number(spec.max)))
	_controls["gravity_slider"] = slider
	var apply := _button("float","Готово",row,func(): _set_gravity(box,_operation(operation_picker)),true)
	var fit := func():
		var absolute := _operation(operation_picker) == "="
		scale_row.visible = absolute
		var checked: Variant = _operand_text("gravity_scale",box.text,operation_picker)
		apply.disabled = checked == null
		if checked != null and absolute:
			slider.set_value_no_signal(checked)
			_preview_number(slider.value)
	operation_picker.item_selected.connect(func(_index: int):
		box.text = _number(_default_operand("gravity_scale",_operation(operation_picker)))
		fit.call())
	fit.call()
	slider.value_changed.connect(func(value: float):
		box.text = _number(value)
		_preview_number(value)
		apply.disabled = false)
	box.text_changed.connect(func(_text: String): fit.call())
	box.text_submitted.connect(func(_value: String):
		if not apply.disabled:
			_set_gravity(box,_operation(operation_picker)))


func _set_gravity(box: LineEdit,operation := "=") -> void:
	var raw := box.text.strip_edges().replace(",",".")
	var value: Variant = _language.operand("gravity_scale",raw,operation)
	if value == null:
		return
	if not host_id and not _when_set and not _action_chosen:
		var p := _validate_source(source)
		p.trigger = _validate_source(REFERENCES.FLOATING).trigger
		_when_set = true
		_sync_alias(p)
	_put("gravity_scale",value,operation)


func _open_guard_picker(field: String) -> void:
	_guard_field = field
	_screen("condition_choice")


func _condition_options() -> void:
	if _guard_field == "*":
		var list := _popup("Проверить параметр",340,_screen.bind("edit"))
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size.y = 230
		list.add_child(scroll)
		var options := VBoxContainer.new()
		options.size_flags_horizontal = SIZE_EXPAND_FILL
		scroll.add_child(options)
		for field in _language.GUARDS:
			if not field in ["IS_ALIVE","IS_ASLEEP","IS_AIRBORNE","HP","MOVE_SPEED","SIZE"] and _available(_guard_key(field)):
				_option(options,"guard_more_"+field,_language.title(_guard_key(field)),_icon(_guard_key(field)),_open_guard_picker.bind(field))
		return
	if not _guard_field.is_empty():
		var field := _guard_field
		var previous := {}
		for check in _language.conditions(_validate_source(source)):
			if check.field == field:
				previous = check
		var title: String = {"HP":"Здоровье","MOVE_SPEED":"Скорость","SIZE":"Размер"}.get(field,_language.title(_guard_key(field)))
		var list := _popup(title,350,_screen.bind("edit"))
		var row := HBoxContainer.new()
		list.add_child(row)
		var relation := OptionButton.new()
		Prism.button(relation)
		var spec: Dictionary = _language.guard_spec(field)
		var comparators: Array = ["=","!="] if spec.kind in ["bool","enum"] else ["<","<=",">",">=","=","!="]
		for op in comparators:
			relation.add_item(op)
		relation.select(maxi(0,comparators.find(previous.get("op","<"))))
		row.add_child(relation)
		if spec.kind in ["bool","enum"]:
			var picker := OptionButton.new()
			Prism.button(picker)
			var values: Array = [true,false] if spec.kind == "bool" else spec.choices.map(func(item): return item.value)
			for value in values:
				picker.add_item(("Да" if value else "Нет") if value is bool else str(_language.CHOICES.get(value,value)))
			picker.select(maxi(0,values.find(previous.get("value",spec.default))))
			row.add_child(picker)
			_button("guard_apply","Готово",row,func(): _set_guard(true,field,values[picker.selected],comparators[relation.selected]),true)
			return
		var number := _numeric_field(77)
		var initial: Variant = previous.get("value",spec.default)
		number.text = str(int(initial)) if spec.kind == "int" else _number(initial)
		row.add_child(number)
		_controls["guard_numeric"] = number
		_controls["guard_operator"] = relation
		var confirm := func():
			var value: Variant = _language._typed(spec,number.text.replace(",","."))
			if value != null:
				_set_guard(true,field,value,comparators[relation.selected])
		var done := _button("guard_apply","Готово",row,confirm,true)
		number.text_changed.connect(func(raw: String): done.disabled = _language._typed(spec,raw.replace(",",".")) == null)
		number.text_submitted.connect(func(_raw: String): confirm.call())
		return
	var list := _popup("Какое условие?",340,_screen.bind("edit"))
	_option(list,"guard_alive","Если жив",_icon("alive"),_set_guard.bind(true))
	_option(list,"guard_dead","Если мёртв",_icon("alive"),_set_guard.bind(true,"IS_ALIVE",false))
	if _available("asleep") and _kind(_validate_source(source)) != "cats":
		_option(list,"guard_sleep","Если спит",_icon("asleep"),_set_guard.bind(true,"IS_ASLEEP"))
		_option(list,"guard_awake","Если бодрствует",_icon("time"),_set_guard.bind(true,"IS_ASLEEP",false))
	if _kind(_validate_source(source)) != "cats":
		var more := HBoxContainer.new()
		list.add_child(more)
		if _available("heal"):
			_button("guard_hp","Здоровье…",more,_open_guard_picker.bind("HP"))
		if _available("speed"):
			_button("guard_speed","Скорость…",more,_open_guard_picker.bind("MOVE_SPEED"))
		if _available("size"):
			_button("guard_size","Размер…",more,_open_guard_picker.bind("SIZE"))
		_option(list,"guard_air","Если в воздухе",APPROVED_TOOL_ART.jump,_set_guard.bind(true,"IS_AIRBORNE"))
		_option(list,"guard_ground","Если на земле",APPROVED_TOOL_ART.jump,_set_guard.bind(true,"IS_AIRBORNE",false))
		_option(list,"guard_more","Другой параметр",APPROVED_TOOL_ART.parameters,_open_guard_picker.bind("*"))
	if _has_guard():
		_details("when",list)
		var clear:=_option(list,"guard_clear","Без условия",BIN,_clear_guards)
		clear.disabled=not _language.otherwise(_validate_source(source)).is_empty()
		if clear.disabled:clear.tooltip_text="Сначала уберите действия «Иначе»"


func _item_name(id: String) -> String:
	var body := _body(id)
	return body.record.display_name if is_instance_valid(body) else ""


func _pick_menu() -> void:
	var kind := _kind(_validate_source(source))
	var question := "Кого?"
	if mode == "host_pick":
		question = "Когда сработает?"
	elif kind == "cats":
		question = "Кто создаёт кошку?"
	var list := _popup(question,320,_finish_pick)
	if mode == "host_pick":
		_option(list,"minute","Каждую минуту",_icon("time"),_switch.bind("cats",false))
		_option(list,"jump_event","При прыжке",_portrait("jump"),_switch.bind("jump",false))
		for id in view._inventory_bodies:
			if _is_carrier(id) and not _body(id).stowed:
				_option(list,"host_"+id,_item_name(id),icons.entity(view,id),_choose_host.bind(id))
	elif kind == "cats":
		_option(list,"book","Ноутбук",BOOK,_use_book)
		for id in view._inventory_bodies:
			if _is_carrier(id) and not _body(id).stowed:
				_option(list,"host_"+id,_item_name(id),icons.entity(view,id),_choose_host.bind(id))
	# A single-creature selection happens in the scene, without directions in the window.


func _choose_host(id: String) -> void:
	if not _is_carrier(id):
		return
	host_id = id
	_when_set = true
	var p := _validate_source(source)
	if mode == "host_pick":
		_event_id = ""
		if p.action.kind == "SPAWN":
			p.action = _language.make("asleep",true)
			_action_chosen = false
		p.trigger = {"kind":"WHEN","source":"SELF","event":_host_event}
		_sync_alias(p)
	_finish_pick(true)


func _species_icon(species: String) -> Texture2D:
	var markers: Dictionary = view.hud.MAP_STICKERS
	if species == "player":
		return view.hud.map_player_texture(view.active_character_key())
	if species == "cat":
		return markers.get("cat",_icon("cats"))
	var available: Array[String] = TargetScope.candidates(view,species,"world")
	if not available.is_empty():
		var icon: Texture2D = icons.entity(view,available[0])
		if icon:
			return icon
	return markers.get(species,_icon("target_group"))


func _scope_menu() -> void:
	var rows := TargetScope.catalog(view,_scope_kind)
	var selected: Dictionary = {}
	for row in rows:
		if row.species == _species:
			selected = row
			break
	var list := _popup("Кого?" if selected.is_empty() else str(selected.name),352,_cancel_scope)
	if selected.is_empty():
		if not _scopes.is_empty() or not _others.is_empty():
			_details("target",list)
		var tabs := HBoxContainer.new()
		list.add_child(tabs)
		for kind in ["creatures","objects"]:
			var tab := _button("filter_"+kind,"Существа" if kind == "creatures" else "Предметы",tabs,_select_kind.bind(kind),_scope_kind == kind)
			tab.size_flags_horizontal = SIZE_EXPAND_FILL
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size.y = minf(224,maxf(42,rows.size()*48))
		list.add_child(scroll)
		var columns := VBoxContainer.new()
		columns.size_flags_horizontal = SIZE_EXPAND_FILL
		scroll.add_child(columns)
		for row in rows:
			if _scope_kind == "objects":
				for id in row.one:
					if _compatible(id):
						_option(columns,"object_"+id,str(row.name),icons.entity(view,id),_select_target.bind(id))
			elif _scope_supported(str(row.species)):
				_option(columns,"species_"+str(row.species),str(row.name),_species_icon(row.species),_select_species.bind(row.species))
		return
	var species: String = selected.species
	var art := _species_icon(species)
	if species != "player":
		_option(list,"scope_world",str(selected.all),art,_choose_scope.bind("world"))
		_option(list,"scope_screen","Все на этом экране",art,_choose_scope.bind("screen"))
	if not TargetScope.candidates(view,species,"one",_compatible).is_empty():
		_option(list,"scope_one","На экране",art,_choose_scope.bind("one"))


func _event_species_supported(species: String,event: String) -> bool:
	match event:
		"JUMPED": return species in ["player","fox"]
		"HURT","HEALED": return _species_supports(species,"heal")
		"SLEPT","WOKE": return _species_supports(species,"asleep")
	return event == "LANDS"


func _guard_key(field: String) -> String:
	if field in ["IS_ALIVE","IS_AIRBORNE"]:
		return ""
	return "heal" if field == "HP" else _language.GUARDS.get(field,"")


func _scope_supported(species: String) -> bool:
	var p := _validate_source(source)
	if _event_id.is_empty() and p.trigger.get("source") == "ACTOR" and not _event_species_supported(species,p.trigger.event):
		return false
	for check in _language.conditions(p):
		var support_key: String = _guard_key(check.field)
		if not support_key.is_empty() and not _species_supports(species,support_key):
			return false
	if _action_chosen:
		for op in _language.all_actions(p):
			if not _species_supports(species,_language.key_of(op)):
				return false
	return true


func _species_supports(species: String, key: String) -> bool:
	var ids: Array[String] = TargetScope.candidates(view,species,"world")
	if ids.is_empty():
		return _language.supports_species(view,species,key)
	for id in ids:
		if not _language.supports(view,_body(id),key):
			return false
	return true


func _select_kind(kind: String) -> void:
	_scope_kind = kind
	_species = ""
	_screen("scope_choice")


func _select_species(species: String) -> void:
	if not _scope_supported(species):
		return
	_species = species
	_screen("scope_choice")


func _choose_scope(scope: String) -> void:
	if scope == "one":
		if not TargetScope.candidates(view,_species,"one",_compatible).is_empty():
			_begin_pick("fox_pick")
		return
	var rule := {"species":_species,"scope":scope}
	if not _adding:
		target_id = ""
		_others.clear()
		_scopes.clear()
	if rule not in _scopes:
		_scopes.append(rule)
	_sync_alias(_validate_source(source))
	_finish_pick(true)


func _remove_scope(index: int) -> void:
	_scopes.remove_at(index)
	_sync_alias(_validate_source(source))
	_screen("edit")


func _cancel_scope() -> void:
	if not _species.is_empty():
		_species = ""
		_screen("scope_choice")
	else:
		_finish_pick()


func _switch(kind: String, action: bool = true) -> void:
	var draft := _validate_source(source)
	if not _language.otherwise(draft).is_empty() or _wait_position(_language.actions(draft))>=0 or _language.repetitions(draft)>1:
		if kind=="jump" and not action:
			if _branch_event_conflict(draft,"JUMPED"):return
		elif _kind(draft)!=kind:return
	if kind in ["jump","cats","preset"]:
		_event_id = ""
	if kind == "jump" and draft.action.kind != "SPAWN" and not action:
		draft.trigger = _validate_source(REFERENCES.FLOATING).trigger
		_when_set = true
		_others = _others.filter(_can_jump)
		_scopes.assign(_scopes.filter(func(rule): return rule.species in ["player","fox"]))
		if not _can_jump(target_id):
			target_id = _others.pop_front() if _others else ""
		var keep := _language.actions(draft).filter(func(op): return _language.key_of(op) != "hop")
		if keep.size() != _language.actions(draft).size():
			_action_chosen = not keep.is_empty()
			draft.action = keep.pop_front() if keep else _language.make("gravity_scale",0.0)
			draft.extras = keep
		_sync_alias(draft)
		_finish_pick()
		return
	var changed := _kind(draft) != kind
	var guarded := _has_guard()
	var prior_interval: int = draft.trigger.get("minutes",1)
	for entry in REFERENCES.INDEX:
		if entry.id == kind and _kind(_validate_source(source)) != kind:
			source = entry.source
			if kind == "cats" or (kind == "preset" and not _is_fox(target_id)):
				target_id = ""
	if changed:
		_others.clear()
		_scopes.clear()
		_action_chosen = false
		_when_set = false
		if guarded:
			_set_guard(true)
	if action:
		_action_chosen = true
	if kind == "cats" and prior_interval > 1:
		var with_interval := _validate_source(source)
		with_interval.trigger.minutes = prior_interval
		source = _language.format_program(with_interval)
	_when_set = true
	_finish_pick()


func _add_name_field(parent: Control) -> void:
	_name_entry = LineEdit.new()
	_name_entry.text = _script_name
	_name_entry.placeholder_text = "Новый скрипт"
	_name_entry.max_length = 48
	_name_entry.size_flags_horizontal = SIZE_EXPAND_FILL
	_name_entry.add_theme_font_override(&"font", PIXEL)
	_name_entry.add_theme_font_size_override(&"font_size", 13)
	_name_entry.add_theme_color_override(&"font_color", INK)
	_name_entry.add_theme_color_override(&"font_placeholder_color", INK)
	_name_entry.add_theme_stylebox_override(&"normal", _skin(Color.TRANSPARENT,Color.TRANSPARENT,5))
	_name_entry.add_theme_stylebox_override(&"focus", _skin(Color("#fff0f7"),EDGE,5))
	_name_entry.text_changed.connect(_rename_draft)
	_name_entry.text_submitted.connect(func(_value: String): _name_entry.release_focus())
	parent.add_child(_name_entry)


func _rename_draft(value: String) -> void:
	_script_name = value
	_refresh_crystal_code()
	_refresh_create()


func _display_name() -> String:
	var cleaned := _script_name.strip_edges()
	return cleaned if not cleaned.is_empty() else "Новый скрипт"


func _refresh_create() -> void:
	var create_button := _controls.get("install") as Button
	if not is_instance_valid(create_button):
		return
	var previous: Dictionary = installed.get(_editing_host,{})
	create_button.text = "Сохранить" if _editing_existing else "Создать"
	create_button.disabled = not _all_rules_ready() or (not previous.is_empty() and previous["name"] == _display_name() \
		and previous.host == host_id and _signature_of_entry(previous) == _draft_signature())


func _my_scripts() -> Dictionary:
	var scripts := _unbound.duplicate()
	if not view.species_available("cat"): scripts.erase("cats")
	for key in installed:
		if not installed[key].get("copy",false):
			scripts[key] = installed[key]
	return scripts


func _summary(entry: Dictionary) -> String:
	var p: Dictionary = entry.program
	var names := []
	for id in [entry.target] + entry.get("others",[]):
		if id and is_instance_valid(_body(id)):
			names.append(_body(id).record.display_name)
	for rule in entry.get("scopes",[]):
		names.append(TargetScope.label(view,rule))
	var further: int = entry.get("additional_rules",[]).size()
	return _event_text(p) + " · " + (", ".join(names) + " · " if names else "") + ", ".join(_language.actions(p).map(_describe)) + (" ×%d"%_language.repetitions(p) if _language.repetitions(p)>1 else "") + (" · Иначе: "+", ".join(_language.otherwise(p).map(_describe))+(" ×%d"%_language.repetitions(p,false) if _language.repetitions(p,false)>1 else "") if not _language.otherwise(p).is_empty() else "") + (" · +%d" % further if further else "")


func _list(parent: Control, count: int) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(count * (72 if mode == "home" else 76),288 if mode == "home" else 304)
	parent.add_child(scroll)
	var bar := scroll.get_v_scroll_bar()
	for state in [&"scroll",&"grabber",&"grabber_highlight",&"grabber_pressed"]:
		var paint := Color("#fae6f0") if state == &"scroll" else Color("#d190b2")
		var style := _skin(paint,paint,4)
		style.content_margin_left = 4
		style.content_margin_right = 4
		bar.add_theme_stylebox_override(state,style)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation",6)
	scroll.add_child(list)
	return list


func _script_row(parent: Control, key: String, entry: Dictionary, drag: bool, attached: bool) -> void:
	var p: Dictionary = entry.program
	var kind := _kind(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation",7)
	parent.add_child(row)
	var action := _load_script.bind(key) if installed.has(key) else _open_reference.bind(entry)
	var id := "open_" + key if installed.has(key) else key
	var tile := _button(id,"",row,Callable() if drag or attached else action)
	tile.custom_minimum_size.y = 70
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	tile.mouse_default_cursor_shape = CURSOR_DRAG if drag else (CURSOR_ARROW if attached else CURSOR_POINTING_HAND)
	var on_desktop := mode == "home"
	var fill: Color = {"cats":Color("#f5edff"),"jump":Color("#eaf7ff"),"timer":Color("#e7f4ed"),"preset":Color("#fff0e6")}[kind]
	var edge: Color = {"cats":Color("#cbaee3"),"jump":Color("#9bc9df"),"timer":Color("#98c9ad"),"preset":Color("#edb9a2")}[kind]
	if on_desktop:
		tile.custom_minimum_size.y = 63
		var featured := kind == "cats"
		Prism.button(tile,Prism.SELECTED if featured else Color("#fffbfe"),Prism.VIOLET if featured else Prism.EDGE,16,6)
	else:
		tile.add_theme_stylebox_override(&"normal",_raised(fill,edge))
		tile.add_theme_stylebox_override(&"hover",_raised(fill.lightened(.3),edge.darkened(.12)))
	var inner := HBoxContainer.new()
	tile.add_child(inner)
	inner.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	inner.offset_left = 11
	inner.offset_right = -11
	inner.add_theme_constant_override(&"separation",10)
	inner.mouse_filter = MOUSE_FILTER_IGNORE
	var thumbnail := icons.entity(view,entry.target) if entry.target else _icon(_language.key_of(p.action))
	if on_desktop:
		var candy: Color = {"cats":Color("#dfc5ff"),"jump":Color("#bdeffc"),"timer":Color("#c1ead6"),"preset":Color("#ffe0ae")}[kind]
		Prism.badge(inner,thumbnail,candy,43)
	else:
		_picture(inner,thumbnail,49)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.mouse_filter = MOUSE_FILTER_IGNORE
	inner.add_child(lines)
	for line in [entry.name,_summary(entry)]:
		var label := _label(line)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override(&"font_size",17 if line == entry.name else 14)
		if line != entry.name:
			label.add_theme_color_override(&"font_color",Color("#714e68"))
		if on_desktop:
			if line == entry.name:
				Prism.heading(label,17)
			else:
				label.add_theme_color_override(&"font_color",Prism.MUTED)
		lines.add_child(label)
	if on_desktop:
		var chevron := _label("›")
		chevron.add_theme_font_size_override(&"font_size",27)
		chevron.add_theme_color_override(&"font_color",Color("#894dbd"))
		chevron.mouse_filter = MOUSE_FILTER_IGNORE
		chevron.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		inner.add_child(chevron)
	if drag:
		_drag_sources[key] = tile
		var grip := _label("⠿")
		grip.mouse_filter = MOUSE_FILTER_IGNORE
		grip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grip.add_theme_font_size_override(&"font_size",23)
		inner.add_child(grip)
		return
	if installed.has(key):
		if not attached:
			_picture(row,icons.entity(view,entry.host) if entry.host else BOOK,38)
		var active := bool(entry.enabled)
		var toggle := _button("toggle_" + key,"Вкл." if active else "Выкл.",row,_toggle.bind(key))
		toggle.custom_minimum_size.x = 75
		toggle.size_flags_vertical = SIZE_SHRINK_CENTER
		toggle.add_theme_stylebox_override(&"normal",_skin(Color("#cbf3e5") if active else Color("#f3edf6"),Color("#7bbcaa") if active else Color("#ccbad6"),16))
		toggle.tooltip_text = "Выключить" if active else "Включить"
		var trash := _art_button("delete_" + key,"Убрать" if attached else "Удалить",row,BIN,30,_delete.bind(key))
		trash.size_flags_vertical = SIZE_SHRINK_CENTER


func _toggle_desktop_app(app: String) -> void:
	if _wm.is_open(app) and _wm.active == app:
		_wm.minimize(app)
	elif _wm.windows.has(app):
		_wm.focus_app(app)
	else:
		_spawn_app(app)


func _clear_app(body: Control) -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()


func _focus_desktop_app(app: String) -> void:
	_desktop_app = app
	for id in DOCK_ART:
		var button := _desktop_controls.get("desktop_" + id) as Button
		if is_instance_valid(button):
			var sty := button.get_theme_stylebox(&"normal") as StyleBoxFlat
			sty.bg_color = Color("#eed6f364") if id==app else Color.TRANSPARENT
			sty.border_color = Color("#e0c3e6")
			sty.set_border_width_all(1 if id==app else 0)
			var dot:=button.get_node("AppStack/Indicator") as ColorRect
			dot.modulate.a=1.0 if _wm.is_open(id) else 0.0


func _closed_desktop_app(app: String) -> void:
	if app != "scripts":
		return
	# Keep the persistent editor alive before the old window is freed.
	if _shell.get_parent() != self:
		_shell.reparent(self,false)
		_shell.hide()
	_screen("home")


func _spawn_app(app: String) -> void:
	var specs := {
		"scripts":["Скрипты",DOCK_ART.scripts,Color("#d8ceff"),Vector2(940,510)],
		"console":["Консоль",DOCK_ART.console,Color("#d8e6ff"),Vector2(590,350)],
		"gallery":["Галерея",DOCK_ART.gallery,Color("#ccf6e8"),Vector2(740,470)],
		"notes":["Заметки",DOCK_ART.notes,Color("#ffe6bd"),Vector2(615,396)],
		"messages":["Сообщения",DOCK_ART.messages,Color("#ffcee8"),Vector2(535,445)],
		"wallpaper":["Обои",DOCK_ART.wallpaper,Color("#e0caff"),Vector2(740,430)],
		"trash":["Корзина",DOCK_ART.trash,Color("#ffdaef"),Vector2(690,430)],
	}
	var spec: Array = specs[app]
	var minimum := Vector2(435,280) if app == "messages" else Vector2(448,290)
	var window: Control = _wm.spawn(app,spec[0],_filtered_dock_icon(spec[1]),spec[2],spec[3],minimum)
	var body: Control = window.body
	match app:
		"scripts":
			_fill_scripts()
		"console":
			_console=CONSOLE.new()
			_console.setup(view,self)
			body.add_child(_console)
		"wallpaper":
			_wallpaper_app(body)
		_:
			var program := JournalApps.new()
			program.name = "YukiJournalApp"
			program.embedded = true
			body.add_child(program)
			match app:
				"notes": program.show_notes()
				"trash": program.show_trash()
				"gallery": program.show_gallery()
				_: program.show_messages()
func _desktop_button(id: String, caption: String, parent: Control, action: Callable, art: Texture2D = null, active := false) -> Button:
	var button := _button(id,caption,parent,action,false,art)
	Prism.button(button,Prism.SELECTED if active else Prism.PAPER)
	button.add_theme_constant_override(&"icon_max_width",21)
	button.add_theme_font_size_override(&"font_size",14)
	button.custom_minimum_size.y = 34
	return button


# Generate texture mip levels from the original painted RGBA. No icon redraw
# or permanently reduced source: smooth downsampling at any window size.
func _filtered_dock_icon(art:Texture2D) -> Texture2D:
	var id:=art.get_instance_id()
	if _dock_texture_cache.has(id): return _dock_texture_cache[id]
	var pixels:=art.get_image()
	if pixels.is_compressed() and pixels.decompress()!=OK: return art
	if not pixels.has_mipmaps(): pixels.generate_mipmaps()
	var filtered:=ImageTexture.create_from_image(pixels)
	_dock_texture_cache[id]=filtered
	return filtered


func _desktop_shortcut(id: String, caption: String, art: Texture2D, rail: Control, action: Callable) -> Button:
	var shortcut := _button(id,"",rail,action,false,null)
	shortcut.tooltip_text = caption
	shortcut.focus_mode=Control.FOCUS_ALL
	shortcut.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	Prism.button(shortcut,Color.TRANSPARENT,Color.TRANSPARENT,12,0)
	shortcut.add_theme_stylebox_override("hover",Prism.plate(Color("#f4dff36c"),Color("#e9cdeb"),12,0))
	shortcut.add_theme_stylebox_override("pressed",Prism.plate(Color("#eacceb"),Color("#cba0db"),12,0))
	var stack:=VBoxContainer.new()
	stack.name="AppStack"
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation",2)
	stack.alignment=BoxContainer.ALIGNMENT_CENTER
	shortcut.add_child(stack)
	stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var picture:=TextureRect.new()
	picture.name="AppIcon"
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	picture.texture=_filtered_dock_icon(art)
	picture.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_horizontal=SIZE_SHRINK_CENTER
	stack.add_child(picture)
	var label:=Label.new()
	label.name="AppLabel"
	label.text=caption
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	Prism.heading(label,13)
	label.add_theme_color_override("font_color",Color("#58355e"))
	stack.add_child(label)
	var indicator:=ColorRect.new()
	indicator.name="Indicator"
	indicator.color=Color("#b16ac6")
	indicator.modulate.a=0.0
	indicator.custom_minimum_size=Vector2(12,3)
	indicator.size_flags_horizontal=SIZE_SHRINK_CENTER
	indicator.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(indicator)
	_dock_buttons.append(shortcut)
	return shortcut


func _dock_style(light: bool) -> StyleBoxFlat:
	var glass := Prism.glass(26,9)
	glass.bg_color=Color("#fff6fbdc") if light else Color("#f6e5f7df")
	glass.border_color=Color("#fffaff")
	glass.shadow_color=Color("#4c28492e")
	return glass


func _layout_dock(screen: Control, taskbar: PanelContainer, dock: HBoxContainer) -> void:
	if screen.size.x<1.0 or _dock_buttons.is_empty(): return
	var gap:=clampi(roundi(screen.size.x*.009),3,11)
	var margin:=clampi(roundi(screen.size.x*.012),7,13)
	var tile_width:=clampf((screen.size.x-42.0-2*margin-7*gap-1)/7.0,33.0,94.0)
	var icon_edge:=minf(75.0,minf(tile_width-7.0,screen.size.x*.085))
	var label_size:=clampi(floori(tile_width*.15),9,14)
	var cell_height:=icon_edge+float(label_size)*1.6+10.0
	dock.add_theme_constant_override("separation",gap)
	var plate:=taskbar.get_theme_stylebox("panel") as StyleBoxFlat
	plate.content_margin_left=margin
	plate.content_margin_right=margin
	plate.content_margin_top=7
	plate.content_margin_bottom=7
	for button in _dock_buttons:
		button.custom_minimum_size=Vector2(tile_width,cell_height)
		var picture:=button.get_node("AppStack/AppIcon") as TextureRect
		picture.custom_minimum_size=Vector2.ONE*icon_edge
		var label:=button.get_node("AppStack/AppLabel") as Label
		label.add_theme_font_size_override("font_size",label_size)
	taskbar.reset_size()
	var bottom:=clampf(screen.size.y*.04,12,25)
	var dock_height:=taskbar.get_combined_minimum_size().y
	taskbar.position=Vector2(roundf((screen.size.x-taskbar.size.x)*.5),roundf(screen.size.y-dock_height-bottom))
	_wm.reserve_dock(dock_height+bottom+5.0)


func _desktop_list(parent: Control, keys: Array, entries: Dictionary) -> void:
	if keys.is_empty():
		var empty := _label("Здесь пока пусто")
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.custom_minimum_size.y = 150
		parent.add_child(empty)
		return
	var list := _list(parent,keys.size())
	for key in keys:
		_script_row(list,key,entries[key],false,false)


func _fill_scripts() -> void:
	var win: Control = _wm.window_for("scripts")
	if not is_instance_valid(win):
		return
	var body: Control = win.body
	_clear_app(body)
	_clear_app(win.footer)
	win.footer.hide()
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(actions)
	_desktop_button("script_examples","К скриптам" if _show_examples else "Примеры",actions,_toggle_examples)
	_desktop_button("new","+  Новый скрипт",actions,_new_script,null,true)
	if _show_examples:
		var list := _list(body,REFERENCES.EXAMPLES.size())
		for entry: Dictionary in REFERENCES.EXAMPLES:
			if entry.id == "cat_wave" and not view.species_available("cat"): continue
			var event_id: String = view.actor.entity_id if entry.get("event_source","") == "luna" else ""
			var program := _validate_source(entry.source,event_id)
			if not program.is_empty():
				var target: String = view.actor.entity_id if entry.target == "luna" else ("" if entry.target == "none" else view.FOX_ID)
				var summary := _event_text(program) + " · " + ", ".join(_language.actions(program).map(_describe))
				var row := _button("example_" + entry.id,"",list,_open_example.bind(entry))
				row.tooltip_text = summary + (" · Два правила" if entry.has("extra") else "")
				row.custom_minimum_size.y = 63
				Prism.button(row,Color("#fffafd"),Prism.EDGE,14,9)
				var inside := HBoxContainer.new()
				inside.mouse_filter = MOUSE_FILTER_IGNORE
				inside.add_theme_constant_override(&"separation",10)
				row.add_child(inside)
				inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
				inside.offset_left = 9
				inside.offset_right = -11
				Prism.badge(inside,_icon("cats") if target.is_empty() else icons.entity(view,target),Color("#efdff6"),39)
				var stack := VBoxContainer.new()
				stack.mouse_filter = MOUSE_FILTER_IGNORE
				stack.size_flags_horizontal = SIZE_EXPAND_FILL
				stack.alignment = BoxContainer.ALIGNMENT_CENTER
				inside.add_child(stack)
				var title := _label(entry.title)
				Prism.heading(title,15)
				var detail := _label(summary + (" · 2 правила" if entry.has("extra") else ""))
				detail.add_theme_color_override(&"font_color",Prism.MUTED)
				detail.add_theme_font_size_override(&"font_size",12)
				for line in [title,detail]:
					line.mouse_filter = MOUSE_FILTER_IGNORE
					line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
					stack.add_child(line)

		return
	var entries := _my_scripts()
	_desktop_list(body,entries.keys(),entries)


func _toggle_examples() -> void:
	_show_examples = not _show_examples
	_screen("home")


func _open_example(example: Dictionary) -> void:
	var target: String = view.actor.entity_id if example.target == "luna" else ("" if example.target == "none" else view.FOX_ID)
	var event_id: String = view.actor.entity_id if example.get("event_source","") == "luna" else ""
	var program := _validate_source(example.source,event_id)
	if program.is_empty():
		return
	_origin = ""
	_editing_host = ""
	_editing_existing = false
	_adding = false
	_script_name = example.title
	host_id = example.get("host","")
	var entry := {"program":program,"target":target,"event_id":event_id}
	var additional := []
	for extra in example.get("extra",[]):
		var parsed := _validate_source(extra,"")
		if not parsed.is_empty():
			additional.append({"program":parsed,"target":target})
	entry.additional_rules = additional
	_show_examples = false
	_load_rows(entry)
	_screen("edit")


func _wallpaper_app(body: Control) -> void:
	WallpaperCollection.present(self,body)


func _light_wallpaper() -> bool:
	return _bonus_selected() or _wallpaper_index in [0,1,2,3]


func _desktop_surround() -> Color:
	if _bonus_selected(): return Color("#dcd0ec")
	return [Color("#f6e5e8"),Color("#e9d8f8"),Color("#dce7f1"),Color("#dfeaf7"),Color("#241132")][_wallpaper_index]


func _choose_wallpaper(index: int) -> void:
	if index < 0 or index > WALLPAPERS.size(): return
	var bonus := index == WALLPAPERS.size()
	if bonus and not _bonus_available(): return
	if bonus != _bonus_selected() and not _meta_wallpaper_select.call(bonus): return
	if not bonus:
		_wallpaper_index = index
		var config := ConfigFile.new()
		config.load(DESKTOP_PREFS)
		config.set_value("desktop","wallpaper_collection",WALL_COLLECTION_VERSION)
		config.set_value("desktop","wallpaper",index)
		config.save(DESKTOP_PREFS)
	_desktop_wallpaper.texture = _current_wallpaper()
	_shade.color = _desktop_surround()
	var win: Control = _wm.window_for("wallpaper")
	if is_instance_valid(win):
		_clear_app(win.body)
		_wallpaper_app(win.body)
	_refresh_desktop_backdrop()


func _build_desktop() -> void:
	var screen := Control.new()
	_desktop = screen
	screen.mouse_filter = MOUSE_FILTER_IGNORE
	screen.clip_contents = true
	add_child(screen)
	move_child(screen,_shade.get_index()+1)
	var wallpaper := TextureRect.new()
	_desktop_wallpaper = wallpaper
	wallpaper.texture = _current_wallpaper()
	wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wallpaper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wallpaper.mouse_filter = MOUSE_FILTER_IGNORE
	screen.add_child(wallpaper)
	wallpaper.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	_desktop_ui = Control.new()
	_desktop_ui.mouse_filter = MOUSE_FILTER_IGNORE
	screen.add_child(_desktop_ui)
	_desktop_ui.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var light := _light_wallpaper()
	var border := Panel.new()
	border.name = "DesktopRim"
	border.mouse_filter = MOUSE_FILTER_IGNORE
	border.add_theme_stylebox_override(&"panel",Prism.plate(Color.TRANSPARENT,Color("#91648649") if light else Color("#ffe7f756"),24,0))
	_desktop_ui.add_child(border)
	border.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	border.offset_left = 6
	border.offset_right = -6
	border.offset_top = 6
	border.offset_bottom = -6

	var time_chip := PanelContainer.new()
	time_chip.mouse_filter = MOUSE_FILTER_IGNORE
	time_chip.name = "DesktopTime"
	time_chip.add_theme_stylebox_override(&"panel",Prism.plate(Color("#fff9fbe0"),Color("#aa78915e"),10,7) if light else Prism.plate(Color("#3a1c43ac"),Color("#ffe3fb72"),10,7))
	_desktop_ui.add_child(time_chip)
	time_chip.anchor_left = .078
	time_chip.anchor_top = .042
	time_chip.offset_right = 85
	_desktop_clock = _label("")
	_desktop_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desktop_clock.add_theme_color_override(&"font_color",Prism.INK if light else Color("#fff6ff"))
	_desktop_clock.add_theme_font_size_override(&"font_size",21)
	time_chip.add_child(_desktop_clock)

	_tool_exit = _desktop_button("desktop_exit","×",self,_close)
	_tool_exit.name = "NotebookExit"
	_tool_exit.z_index = 4
	_tool_exit.custom_minimum_size = Vector2(32,32)
	Prism.button(_tool_exit,Color("#fff5fbe4"),Color("#fffbff"),11,2)
	_tool_exit.add_theme_font_size_override("font_size",23)
	_tool_exit.tooltip_text = "Закрыть ноутбук"

	_wm = WindowManager.new()
	_desktop_ui.add_child(_wm)
	_wm.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_wm.app_focused.connect(_focus_desktop_app)
	_wm.app_closed.connect(_closed_desktop_app)

	var taskbar := PanelContainer.new()
	taskbar.name = "DesktopDock"
	taskbar.add_theme_stylebox_override("panel",_dock_style(light))
	_desktop_ui.add_child(taskbar)
	taskbar.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	var dock := HBoxContainer.new()
	dock.name="DockIcons"
	dock.alignment=BoxContainer.ALIGNMENT_CENTER
	taskbar.add_child(dock)
	for app: Array in [
		["scripts","Скрипты"],["console","Консоль"],["gallery","Галерея"],
		["notes","Заметки"],["messages","Сообщения"],["wallpaper","Обои"],["trash","Корзина"],
	]:
		if app[0]=="trash":
			var divide:=ColorRect.new()
			divide.name="TrashDivider"
			divide.color=Color("#d2b3d6a0")
			divide.custom_minimum_size.x=1
			divide.mouse_filter=Control.MOUSE_FILTER_IGNORE
			dock.add_child(divide)
		var button := _desktop_shortcut("desktop_" + app[0],app[1],DOCK_ART[app[0]],dock,_toggle_desktop_app.bind(app[0]))
		_controls["task_" + app[0]] = button

	var relayout := func(): _layout_dock(screen,taskbar,dock)
	screen.resized.connect(relayout)
	relayout.call_deferred()
	_desktop_controls = _controls.duplicate()
	_layout_window()


func _refresh_desktop_backdrop() -> void:
	var light := _light_wallpaper()
	_desktop_clock.add_theme_color_override(&"font_color",Prism.INK if light else Color("#fff6ff"))
	_desktop_ui.get_node("DesktopTime").add_theme_stylebox_override("panel",Prism.plate(Color("#fff9fbe0"),Color("#aa78915e"),10,7) if light else Prism.plate(Color("#3a1c43ac"),Color("#ffe3fb72"),10,7))
	_desktop_ui.get_node("DesktopRim").add_theme_stylebox_override("panel",Prism.plate(Color.TRANSPARENT,Color("#91648649") if light else Color("#ffe7f756"),24,0))
	var taskbar:=_desktop_ui.get_node("DesktopDock") as PanelContainer
	taskbar.add_theme_stylebox_override("panel",_dock_style(light))
	_layout_dock(_desktop,taskbar,taskbar.get_node("DockIcons"))


func _transfer_view() -> void:
	var entries := _my_scripts()
	var title := _title_bar()
	_picture(title,BOOK,42)
	var name_label := _label("Мои скрипты",true)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_child(name_label)
	var list := _list(_content,entries.size())
	for key in entries:
		_script_row(list,key,entries[key],true,false)
	var panel := _popup(_item_name(_item_context),474,_close)
	var header := panel.get_child(0)
	var ribbon := PanelContainer.new()
	var rose := _skin(Color("#f8e2ee"),Color("#f8e2ee"))
	rose.content_margin_top = 3
	rose.content_margin_bottom = 3
	ribbon.add_theme_stylebox_override(&"panel",rose)
	panel.add_child(ribbon)
	panel.move_child(ribbon,0)
	header.reparent(ribbon,false)
	var item_icon := _picture(header,icons.entity(view,_item_context),42)
	header.move_child(item_icon,0)
	var keys := installed.keys().filter(func(k):return installed[k].host == _item_context)
	if not keys.is_empty():
		var attached := _list(panel,mini(3,keys.size()))
		for key in keys:
			_script_row(attached,key,installed[key],false,true)
	_drop_zone = PanelContainer.new()
	_drop_zone.custom_minimum_size.y = maxf(78,minf(entries.size()*76,304) - mini(3,keys.size())*76)
	panel.add_child(_drop_zone)
	_drop_hint = _label("")
	_drop_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override(&"separation",10)
	_drop_zone.add_child(center)
	if _drop_zone.custom_minimum_size.y > 144:
		_picture(center,icons.entity(view,_item_context),84).size_flags_horizontal = SIZE_SHRINK_CENTER
	_picture(center,JOIN,28).size_flags_horizontal = SIZE_SHRINK_CENTER
	center.add_child(_drop_hint)
	_highlight(false)


func _highlight(inside: bool) -> void:
	_drop_zone.add_theme_stylebox_override(&"panel",_raised(Color("#d8f6e8") if inside else Color("#fff0f8"),Color("#74b39d") if inside else Color("#dfa6c2")))
	_drop_hint.text = "Добавить" if inside else ""


func _stop_drag() -> void:
	if is_instance_valid(_ghost):
		_ghost.hide()
		_ghost.queue_free()
		_ghost = null
	_drag_key = ""
	if is_instance_valid(_drop_zone):
		_highlight(false)


func _transfer_input(event: InputEventMouse) -> bool:
	var point := event.position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		for key in _drag_sources:
			var button: Button = _drag_sources[key]
			if button.get_global_rect().has_point(point) and button.get_parent().get_parent().get_parent().get_global_rect().has_point(point):
				_drag_key = key
				_drag_start = point
				return true
	if _drag_key.is_empty():
		return false
	# Highlight and accept only the visible drop well, never the heading
	# or an already installed script row.
	var over := is_instance_valid(_drop_zone) and _drop_zone.is_visible_in_tree() \
		and _drop_zone.get_global_rect().has_point(point)
	if event is InputEventMouseMotion:
		if not is_instance_valid(_ghost) and point.distance_to(_drag_start) >= 5:
			var entry: Dictionary = _my_scripts().get(_drag_key,{})
			if entry.is_empty():
				_stop_drag()
				return true
			_ghost = Button.new()
			_ghost.text = entry.name
			_ghost.icon = _portrait(_kind(entry.program))
			_ghost.add_theme_constant_override(&"icon_max_width",38)
			_ghost.add_theme_color_override(&"font_color",INK)
			_ghost.add_theme_stylebox_override(&"normal",_raised(WHITE,EDGE))
			_ghost.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(_ghost)
			_ghost.reset_size()
		if is_instance_valid(_ghost):
			_ghost.position = point - Vector2(_ghost.size.x * .5,_ghost.size.y + 14)
			_highlight(over)
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var key := _drag_key
		var dropped := over and is_instance_valid(_ghost)
		_stop_drag()
		if dropped:
			_drop_script(key)
	return true


func _same_program_on_item(existing: Dictionary, entry: Dictionary) -> bool:
	if not entry.get("additional_rules",[]).is_empty() or not existing.get("additional_rules",[]).is_empty():
		return _signature_of_entry(existing) == _signature_of_entry(entry)
	return existing.program == entry.program and existing.get("scopes",[]) == entry.get("scopes",[]) \
		and (entry.target.is_empty() or existing.target == entry.target and existing.others == entry.get("others",[]))


func _drop_script(key: String) -> void:
	_adding = false
	_others = []
	var entry: Dictionary = _my_scripts().get(key,{})
	if entry.is_empty() or not _is_carrier(_item_context):
		return
	if installed.size() >= MAX_INSTALLED:
		_drop_hint.text = "Нет места для скрипта"
		return
	for existing in installed.values():
		if existing.host == _item_context and _same_program_on_item(existing,entry):
			_drop_hint.text = "Уже добавлен"
			return
	source = _language.format_program(entry.program)
	host_id = _item_context
	target_id = entry.target
	_others = entry.get("others",[]).duplicate()
	_scopes.assign(entry.get("scopes",[]).duplicate(true))
	_script_name = entry.name
	_action_chosen = true
	_when_set = true
	_editing_host = ""
	_editing_existing = false
	_origin = ""
	_load_rows(entry)
	if (_draft_rows.size() > 1 or not target_id.is_empty()) and not _all_rules_ready():
		_drop_hint.text = "Цель недоступна"
		return
	if _all_rules_ready():
		_install(true)
	else:
		_pick_first()


func _open_reference(entry: Dictionary) -> void:
	_event_id = ""
	_draft_rows.clear()
	_rule_index = 0
	_scopes.clear()
	_adding = false
	_others = []
	_origin = entry.id
	_editing_existing = false
	_editing_host = ""
	_script_name = entry.name
	host_id = ""
	target_id = ""
	_action_chosen = true
	source = _language.format_program(entry.program)
	_when_set = true
	_screen("edit")


func _use_book() -> void:
	if _draft_rows.size() <= 1:
		host_id = ""
	_finish_pick()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not _drag_key.is_empty():
			_stop_drag()
		if is_instance_valid(_wm):
			_wm.release_pointer()


func _go_home() -> void:
	_item_context = ""
	_origin = ""
	_screen("home")


func _load_script(host: String) -> void:
	var entry: Dictionary = installed.get(host,{})
	if entry.is_empty():
		return
	_origin = ""
	host_id = entry.host
	target_id = entry["target"]
	_others = entry.others.duplicate()
	_scopes.assign(entry.get("scopes",[]).duplicate(true))
	_when_set = true
	source = _language.format_program(entry["program"])
	_script_name = entry["name"]
	_action_chosen = true
	_editing_existing = _item_context.is_empty()
	_editing_host = host if _editing_existing else ""
	_edit_baseline = entry
	_load_rows(entry)
	_screen("edit")


func _complete() -> void:
	var raw := _code.get_line(_code.get_caret_line()).substr(0,_code.get_caret_column()).strip_edges(true,false)
	var line := raw.to_upper()
	if line.begins_with("BIND ") and "=" in line:
		for id in view.entities.list_ids():
			if _is_carrier(id) or id in TargetScope.candidates(view,TargetScope.species_of(view,id),"one"):
				_code.add_code_completion_option(CodeEdit.KIND_MEMBER,JSON.stringify(id),JSON.stringify(id),Color("#236d70"),null,_item_name(id))
	elif line.begins_with("WHEN ") and "." in line:
		for event in NotebookDocument.EVENT_V2.values():
			_code.add_code_completion_option(CodeEdit.KIND_MEMBER,event,event,Color("#925a21"))
	elif "." in line:
		for key in _language.specs:
			if key not in _language.ACTIVE_ACTIONS and _available(key):
				var token: String = _language.TOKENS.get(key,key.to_upper())
				token = NotebookDocument.FIELD_V2.get(token,token)
				_code.add_code_completion_option(CodeEdit.KIND_MEMBER,token,token,Color("#6545a0"),null,_language.title(key))
		for pair in [["heal","HEAL(10)"],["asleep","SLEEP()"],["asleep","WAKE()"],["hop","JUMP()"]]:
			if _available(pair[0]):
				_code.add_code_completion_option(CodeEdit.KIND_FUNCTION,pair[1],pair[1])
	else:
		var options:=["WHEN","EVERY","IF","ELSE","WAIT","REPEAT","END","BIND","NAME","ON","GROUP","SCREEN","WORLD"]
		if view.species_available("cat"):options.append("SPAWN(CAT, 1)")
		for option in options:
			_code.add_code_completion_option(CodeEdit.KIND_PLAIN_TEXT,option,option)
	_code.update_code_completion_options(true)


func _new_script() -> void:
	_else_view=false
	_event_id = ""
	_draft_rows.clear()
	_rule_index = 0
	_scopes.clear()
	_adding = false
	_others = []
	_origin = ""
	_editing_existing = false
	_when_set = false
	_editing_host = ""
	_script_name = ""
	host_id = _item_context
	target_id = ""
	_action_chosen = false
	source = PRESET
	_screen("edit")


func _open_item(host: String) -> void:
	_item_context = host
	_screen("transfer")


func _sleep_value() -> bool:
	var result := _language.parse(source)
	return bool(result["program"]["action"]["value"]) if result.ok else true


func _choose_action() -> void:
	if _paused_for_pick:
		_finish_pick()
	var ops:=_visible_actions(_validate_source(source))
	_field(_language.key_of(ops[0]) if not ops.is_empty() and ops[0].kind in ["SET","WAIT"] else "")


func _has_guard() -> bool:
	var program := _validate_source(source)
	return not program.is_empty() and not program["condition"].is_empty()


func _guard_name(check: Dictionary) -> String:
	var affirmative: bool = (check.value if check.value is bool else false) != (check.get("op","=") == "!=")
	match check.field:
		"IS_ASLEEP": return "спит" if affirmative else "бодрствует"
		"IS_ALIVE": return "жив" if affirmative else "мёртв"
		"IS_AIRBORNE": return "в воздухе" if affirmative else "на земле"
		_: return "%s %s %s" % [{"HP":"здоровье","MOVE_SPEED":"скорость","SIZE":"размер"}.get(check.field,_language.title(_guard_key(check.field))),check.get("op","="),(_number(check.value) if check.value is float or check.value is int else ("да" if check.value else "нет") if check.value is bool else str(_language.CHOICES.get(check.value,check.value)))]


func _write_guards(p: Dictionary, checks: Array) -> void:
	if checks.is_empty() and not _language.otherwise(p).is_empty():return
	if checks.is_empty():_else_view=false
	p.condition = checks.pop_front() if checks else {}
	p.erase("extra_conditions")
	if checks:
		p.extra_conditions = checks
	if not _sync_alias(p):
		_rule_limit_notice()
		return
	_screen("edit")


func _set_guard(active: bool, field := "IS_ALIVE", value: Variant = true, op := "=") -> void:
	var p := _validate_source(source)
	var alias: String = "LUNA" if _kind(p) == "cats" else p.action.target
	var checks := _language.conditions(p).filter(func(check): return check.field != field)
	if active:
		checks.append({"target":alias,"field":field,"value":value,"op":op})
	_write_guards(p,checks)


func _clear_guards() -> void:
	_write_guards(_validate_source(source),[])


func _pick_first() -> void:
	_adding = false
	if _kind(_validate_source(source)) == "cats":
		_begin_pick("fox_pick")
	else:
		_select_kind("creatures")


func _pick_more() -> void:
	_adding = true
	_select_kind("creatures")


func _remove_target(id: String) -> void:
	_others.erase(id)
	_sync_alias(_validate_source(source))
	_screen("edit")


func _compatible(id: String) -> bool:
	var body := _body(id)
	if not is_instance_valid(body) or body.stowed or not body.visible:
		return false
	if TargetScope.species_of(view,id).is_empty():
		return false
	var p := _validate_source(source)
	if _event_id.is_empty() and p.trigger.get("source") == "ACTOR" and not _event_supported(id,p.trigger.event):
		return false
	for check in _language.conditions(p):
		if not _language.guard_supported(view,body,check.field):
			return false
	if _action_chosen:
		for op in _language.all_actions(p):
			if op.kind == "JUMP" and id == _event_id and p.trigger.get("event") in ["JUMPED","LANDS"]:
				return false
			if not _language.supports(view,body,_language.key_of(op)):
				return false
	return true


func _select_target(id: String) -> void:
	if not _compatible(id):
		return
	if _adding and target_id:
		if id not in _ids():
			_others.append(id)
	else:
		if not _adding:
			_others.clear()
			_scopes.clear()
		_others.erase(id)
		target_id = id
	_sync_alias(_validate_source(source))
	_finish_pick(true)


func _open_code() -> void:
	if _paused_for_pick:
		_finish_pick()
	_screen("code")


func _document_species_name(species: String) -> String:
	for entry in TargetScope.catalog(view,"creatures"):
		if entry.species == species:
			return entry.name
	return species


func _document_error(line: int, reason: String) -> void:
	_error.text = "Строка %d: %s" % [line,reason]
	_code.grab_focus()
	_code.set_caret_line(clampi(line-1,0,_code.get_line_count()-1))


func _fragment_prefix(raw: String) -> String:
	# A player may paste a short arcade rule without retyping the notebook metadata.
	# Preserve selected bindings first; resolve new names only when the visible kind is unique.
	_stash_row()
	var prefix := _document.encode(_script_name,host_id,_draft_rows,_language,_item_name,_document_species_name,view.actor.entity_id).get_slice("\n\n",0)
	var lines := prefix.split("\n")
	var carrier: String = lines[lines.size()-1]
	lines.remove_at(lines.size()-1)
	var used := {}
	for line: String in lines:
		if line.begins_with("BIND "):
			used[line.get_slice(" ",1)] = true
	var source := raw.to_upper()
	var requested := RegEx.create_from_string("(?<![A-Z_0-9])([A-Z_][A-Z_0-9]*)\\.")
	var ids := {}
	for token in requested.search_all(source):
		var alias := token.get_string(1)
		if used.has(alias) or ids.has(alias):
			continue
		if alias == "LUNA":
			ids[alias] = view.actor.entity_id
			continue
		var members := TargetScope.candidates(view,alias.to_lower(),"one")
		var actual := []
		for id: String in view._inventory_bodies:
			if id.to_upper() == alias and _is_carrier(id):
				actual.append(id)
		if members.size() == 1 and actual.is_empty():
			ids[alias] = members[0]
		elif actual.size() == 1 and members.is_empty():
			ids[alias] = actual[0]
	for alias: String in ids:
		lines.append("BIND " + alias + " = " + JSON.stringify(ids[alias]))
	# A lone item event naturally identifies the physical script carrier.
	if carrier == "ON NOTEBOOK":
		var items := RegEx.create_from_string("(?m)^\\s*WHEN\\s+([A-Z_][A-Z_0-9]*)\\.(DROP|PICKUP|THROW)\\s*$")
		var item_alias := ""
		for token in items.search_all(source):
			var alias := token.get_string(1)
			if not item_alias.is_empty() and alias != item_alias:
				item_alias = ""
				break
			item_alias = alias
		if not item_alias.is_empty() and (used.has(item_alias) or ids.has(item_alias)):
			carrier = "ON " + item_alias
	lines.append(carrier)
	return "\n".join(lines)+"\n\n"


func _accept_code(save := false) -> void:
	var raw := _code.text
	var first := raw.strip_edges().to_upper()
	if (first.begins_with("WHEN ") or first.begins_with("EVERY ")) and "THEN " in first and _draft_rows.size() == 1:
		_accept_legacy_rule(save)
		return
	var offset := 0
	if first.begins_with("WHEN ") or first.begins_with("EVERY "):
		var prefix := _fragment_prefix(raw)
		offset = prefix.count("\n")
		raw = prefix + raw
	var parsed := _document.decode(raw,_validate_source,MAX_RULES,view.actor.entity_id)
	if not parsed.ok:
		_document_error(maxi(1,parsed.line-offset),parsed.reason)
		return
	if offset > 0:
		for row: Dictionary in parsed.rows:
			row.line = maxi(1,row.line-offset)
	var new_host: String = parsed.host
	if not new_host.is_empty() and not _is_carrier(new_host) and new_host != host_id:
		_document_error(2,"«%s» не является доступным носителем" % new_host)
		return
	var snapshot := _draft_row()
	var old_rows := _draft_rows.duplicate(true)
	var old_index := _rule_index
	var old_name := _script_name
	var old_host := host_id
	var roster: Dictionary = {}
	for species in TargetScope.catalog(view,"creatures"):
		roster[species.species] = true
	var translated: Array[Dictionary] = []
	for row: Dictionary in parsed.rows:
		var issue := _document_binding_issue(row,roster)
		if not issue.is_empty():
			_restore_row(snapshot)
			_document_error(row.line,issue)
			return
		var program: Dictionary = row.program
		if program.action.kind == "SPAWN" and not view.species_available("cat"):
			_restore_row(snapshot)
			_document_error(row.line,"В этом мире нет такого шаблона")
			return
		if program.action.kind == "SPAWN" and row.action and (not row.target.is_empty() or not row.scopes.is_empty()):
			_restore_row(snapshot)
			_document_error(row.line,"Для SPAWN CAT не нужна цель")
			return
		_restore_row({"source":_language.format_program(program),"when":row.when,"action":row.action,
			"target":row.target,"others":row.others,"scopes":row.scopes,"event_id":row.get("event_id","")})
		_sync_alias(program)
		translated.append(_draft_row())
	host_id = new_host
	_script_name = parsed.name
	_draft_rows = translated
	# Keep the block editor on the rule the player just edited.
	_rule_index = mini(_rule_index,_draft_rows.size()-1)
	for i in parsed.rows.size():
		if parsed.rows[i].line <= _code.get_caret_line() + 1:
			_rule_index = i
	_restore_row(_draft_rows[_rule_index])
	if save and not _save_code_document():
		_draft_rows.assign(old_rows)
		_rule_index = old_index
		_script_name = old_name
		host_id = old_host
		_restore_row(snapshot)
	elif not save:
		_screen("edit")


func _save_code_document() -> bool:
	if not _all_rules_ready():
		_error.text = "Заполни событие, цель и действия каждого правила"
		return false
	if not _editing_existing and installed.size() >= MAX_INSTALLED:
		_error.text = "Нет места для скрипта"
		return false
	if _editing_existing and not is_same(installed.get(_editing_host),_edit_baseline):
		_error.text = "Скрипт изменён или удалён. Открой его заново."
		return false
	var previous: Dictionary = installed.get(_editing_host,{})
	if previous.is_empty() or previous.name != _display_name() or previous.host != host_id \
			or _signature_of_entry(previous) != _draft_signature():
		_install()
	_error.text = ""
	var button := _controls.get("code_save") as Button
	if is_instance_valid(button):
		button.text = "Сохранить"
	return true


func _document_binding_issue(row: Dictionary, roster: Dictionary) -> String:
	var p: Dictionary = row.program
	var event_id: String = row.get("event_id","")
	if not event_id.is_empty() and not _event_supported(event_id,p.trigger.get("event","")):
		return "Недоступный источник события: " + event_id
	for id in ([row.target] + row.others if not row.target.is_empty() else []):
		var body := _body(id)
		var seen := _draft_rows.any(func(old): return id == old.target or id in old.others)
		if not is_instance_valid(body) or body.is_queued_for_deletion() or body.stowed:
			if not seen:
				return "Цель «%s» сейчас недоступна" % id
			continue
		if not seen and TargetScope.species_of(view,id).is_empty():
			return "Неизвестная цель «%s»" % id
		if event_id.is_empty() and p.trigger.get("source") == "ACTOR" and not _event_supported(id,p.trigger.event):
			return "Цель «%s» не поддерживает это событие" % id
		for check in _language.conditions(p):
			if not _language.guard_supported(view,body,check.field):
				return "Условие %s недоступно для «%s»" % [check.field,id]
		if row.action:
			for op in _language.all_actions(p):
				if not _language.supports(view,body,_language.key_of(op)):
					return "Действие недоступно для «%s»" % id
	for group: Dictionary in row.scopes:
		var species: String = group.species
		var existed := _draft_rows.any(func(old): return group in old.scopes)
		if species == "player" or (not roster.has(species) and not existed):
			return "Нет доступной группы «%s»" % species
		if event_id.is_empty() and p.trigger.get("source") == "ACTOR" and not _event_species_supported(species,p.trigger.event):
			return "Вид «%s» не поддерживает это событие" % species
		for check in _language.conditions(p):
			var key: String = _guard_key(check.field)
			if not key.is_empty() and not _species_supports(species,key):
				return "Условие %s недоступно для «%s»" % [check.field,species]
		if row.action:
			for op in _language.all_actions(p):
				if not _species_supports(species,_language.key_of(op)):
					return "Действие недоступно для «%s»" % species
	return ""


func _accept_legacy_rule(save: bool) -> void:
	var parsed := _validate_source(_code.text)
	if parsed.is_empty() or (_kind(parsed)=="cats" and not view.species_available("cat")):
		_error.text = "Проверь событие и действие"
		return
	if _kind(parsed) != "cats":
		for scope in _scopes:
			for check in _language.conditions(parsed):
				var support_key: String = _guard_key(check.field)
				if not support_key.is_empty() and not _species_supports(scope.species,support_key):
					_error.text = "Условие недоступно для этой группы"
					return
			for op in _language.all_actions(parsed):
				if not _species_supports(scope.species,_language.key_of(op)):
					_error.text = "Параметр недоступен для этой цели"
					return
		for id in _ids():
			for check in _language.conditions(parsed):
				if not _language.guard_supported(view,_body(id),check.field):
					_error.text = "Условие недоступно для этой цели"
					return
			for op in _language.all_actions(parsed):
				if not _language.supports(view,_body(id),_language.key_of(op)):
					_error.text = "Параметр недоступен для этой цели"
					return
	var old := _draft_row()
	if _kind(parsed) == "cats" or (parsed.action.target == "FOX" and (target_id != view.FOX_ID or _others or _scopes)):
		_scopes.clear()
		_others.clear()
		target_id = ""
	source = _language.format_program(parsed)
	_when_set = true
	_action_chosen = true
	if save:
		if not _save_code_document():
			_restore_row(old)
	else:
		_screen("edit")


func _begin_pick(kind: String) -> void:
	if not _paused_for_pick:
		_paused_for_pick = view.pause_world.begin(Pause.EDITOR, view.layer, view.actor)
		if not _paused_for_pick:
			return
	_screen(kind)


func _finish_pick(selected := false) -> void:
	if _paused_for_pick:
		view.pause_world.finish()
		_paused_for_pick = false
	_species = ""
	if not _item_context.is_empty():
		if selected and _binding_ok():
			_install(true)
		else:
			_screen("transfer")
		return
	_screen("edit")


func _close() -> void:
	_finish_opening()
	_stop_drag()
	if is_instance_valid(_wm):
		_wm.release_pointer()
	_desktop_session = false
	_item_context = ""
	if _paused_for_pick:
		view.pause_world.finish()
		_paused_for_pick = false
	mode = ""
	_hover = ""
	_hide_selection_outline()
	_set_yuki_cursor(false)
	hide()


func _body(id: String) -> Body:
	return view.entities.get_entity(id) as Body


func _is_carrier(id: String) -> bool:
	var body := _body(id)
	return is_instance_valid(body) and not body.is_queued_for_deletion() and view._inventory_bodies.get(id) == body


func _is_fox(id: String) -> bool:
	var body := _body(id)
	return is_instance_valid(body) and body.record.category == "fox" and not body.stowed and body.visible


func _kind(program: Dictionary) -> String:
	if program.is_empty():
		return ""
	if program.trigger.kind == "EVERY":
		return "cats" if program.action.kind == "SPAWN" else "timer"
	return "jump" if program.trigger.event == "JUMPED" else "preset"


func _host_trigger(program: Dictionary) -> bool:
	return not program.is_empty() and program.trigger.get("source","") == "SELF"


func _binding_ok() -> bool:
	if not host_id.is_empty() and not _is_carrier(host_id):
		return false
	var p := _validate_source(source)
	if p.is_empty():
		return false
	if _kind(p) == "cats":
		return _when_set and view.species_available("cat")
	if not _event_id.is_empty() and not _event_supported(_event_id,p.trigger.get("event","")):
		return false
	if (not target_id and _scopes.is_empty()) or (_host_trigger(p) and not _is_carrier(host_id)):
		return false
	for rule in _scopes:
		if not _scope_supported(rule.species):
			return false
	for id in _ids():
		if not _compatible(id):
			return false
	return _when_set


func _can_jump(id: String) -> bool:
	var body := _body(id)
	return is_instance_valid(body) and (body == view.actor or body.record.category == "fox") and body.get_parameter("alive")


func _validate_source(text: String, event_id: Variant = null) -> Dictionary:
	var separate: String = _event_id if event_id == null else str(event_id)
	var parsed := _language.parse(text)
	if not parsed.ok:
		return {}
	var p: Dictionary = parsed.program
	if _language.format_program(p).length()>_language.MAX_RULE_SOURCE:return {}
	var alias := "LUNA" if p.action.kind == "SPAWN" else str(p.action.target)
	if p.trigger.get("source","") == "ACTOR" and alias != "ACTOR":
		return {}
	if p.action.kind != "SPAWN":
		for op in _language.all_actions(p):
			if op.target != alias:
				return {}
			# A program cannot automatically jump on its own jump/landing.
			if separate.is_empty() and p.trigger.get("source") == "ACTOR":
				if op.kind == "JUMP" and p.trigger.event in ["JUMPED","LANDS"] or op.kind == "HEAL" and p.trigger.event == "HEALED":
					return {}
	for check in _language.conditions(p):
		if check.target != alias:
			return {}
	return p


func _install(copy := false) -> void:
	if (not copy and mode not in ["edit","code"]) or not _all_rules_ready():
		return
	var key := _editing_host
	if _editing_existing and not is_same(installed.get(key),_edit_baseline):
		_error.text = "Скрипт изменён или удалён. Открой его заново."
		return
	if not _editing_existing:
		if installed.size() >= MAX_INSTALLED:
			return
		key = host_id if not host_id.is_empty() else "BOOK"
		var base:=key
		var suffix:=installs
		while installed.has(key):
			key=base+"_"+str(suffix)
			suffix+=1
	var signature := _draft_signature()
	var previous: Dictionary = installed.get(key,{})
	var keep_timers: bool = not previous.is_empty() and previous.host == host_id and _signature_of_entry(previous) == signature
	var enabled: bool = previous.get("enabled",true)
	var saved := []
	var item := _body(host_id)
	for entry in signature:
		var target: String = entry[1]
		var recipients: Array = ([target] + entry[2]).map(_body) if not target.is_empty() else []
		saved.append({"host":host_id,"item":item,"target":target,"recipient":_body(target),"others":entry[2].duplicate(),
			"recipients":recipients,"scopes":entry[3].duplicate(true),"event_id":entry[4],"event_body":_body(entry[4]),"program":entry[0],"enabled":enabled,"elapsed":0.0})
	if not previous.is_empty():
		_detach(key,previous)
		if keep_timers:
			var prior := _rows(previous)
			for i in saved.size():
				saved[i].elapsed = prior[i].elapsed
		else:
			_release(key)
	var head: Dictionary = saved.pop_front()
	head["copy"] = copy or previous.get("copy",false)
	head.name = _display_name()
	if saved:
		head.additional_rules = saved
	installed[key] = head
	if is_instance_valid(item):
		if not item.has_meta("yuki_scripts"):
			item.set_meta("yuki_scripts",{})
		item.get_meta("yuki_scripts")[key] = installed[key]
	for entry: Dictionary in _rows(head):
		if _kind(entry.program) == "jump":
			_watch_jumps(entry)
	installs += 1
	if copy:
		_screen("transfer")
		return
	_unbound.erase(_origin)
	_origin = ""
	_item_context = ""
	_editing_existing = true
	_editing_host = key
	_edit_baseline = head
	_refresh_create()


func _toggle(key: String) -> void:
	if mode in ["home","transfer"] and installed.has(key):
		var enable: bool = not installed[key].enabled
		for row: Dictionary in _rows(installed[key]):
			row.enabled = enable
		if not enable:
			_release(key)
		_screen(mode)


func _detach(key: String, entry: Dictionary) -> void:
	if is_instance_valid(entry.item) and entry.item.has_meta("yuki_scripts"):
		entry.item.get_meta("yuki_scripts").erase(key)


func _delete(key: String) -> void:
	if mode in ["home","transfer"] and installed.has(key):
		_detach(key,installed[key])
		_release(key)
		installed.erase(key)
		_screen(mode)


func _live(entry: Dictionary) -> bool:
	return entry.host.is_empty() or (is_instance_valid(entry.item) and not entry.item.is_queued_for_deletion() and _is_carrier(entry.host) and _body(entry.host) == entry.item)


func _passes(entry: Dictionary, subject: Body) -> bool:
	if not entry.enabled or not _live(entry):
		return false
	for check in _language.conditions(entry.program):
		if not _language.guard_matches(view,subject,check):
			return false
	return true


func _recipients(entry: Dictionary) -> Array:
	var bodies: Array = entry.recipients.duplicate()
	for rule in entry.get("scopes",[]):
		for id in TargetScope.resolve(view,rule):
			var body := _body(id)
			if is_instance_valid(body) and body not in bodies:
				bodies.append(body)
	return bodies


func _world_member(entry: Dictionary, id: String) -> bool:
	for rule in entry.get("scopes",[]):
		if rule.scope == "world" and TargetScope.matches(view,rule,id):
			return true
	return false


func _event_bodies(entry: Dictionary) -> Array:
	var id: String = entry.get("event_id","")
	if id.is_empty():
		return _recipients(entry)
	var body: Body = entry.get("event_body")
	return [body] if is_instance_valid(body) and _body(id) == body and not body.stowed else []


func _watch_jumps(entry: Dictionary) -> void:
	# A captured event source is temporarily inactive but retains its ID.
	# Subscribe on load even inside the capsule. Dispatch checks availability.
	var subjects:=_event_bodies(entry)
	if not entry.get("event_id","").is_empty():subjects=[entry.event_body]
	for subject in subjects:
		if not is_instance_valid(subject):
			continue
		var callback := _jumped.bind(subject)
		if not subject.jumped.is_connected(callback):
			subject.jumped.connect(callback)


func on_dropped(body: Body) -> void:
	if not body.stowed:
		_dispatch("SELF","DROPPED",body)


func on_item_thrown(body: Body) -> void:
	if not body.stowed:
		_dispatch("SELF","THROWN",body)


func on_item_landed(body: Body) -> void:
	if not body.stowed:
		on_dropped(body)
		_dispatch("SELF","LANDS",body)


func on_item_picked_up(body: Body) -> void:
	if body.stowed:
		_dispatch("SELF","PICKED_UP",body)


func _jumped(body: Body) -> void:
	_dispatch("ACTOR","JUMPED",body)


func _dispatch(source_kind: String, event: String, body: Body) -> void:
	if _dispatching or not is_instance_valid(body) or view.script_recovery.busy():
		return
	_dispatching = true
	var batch:=ScriptBatch.new()
	for key in installed:
		for entry: Dictionary in _rows(installed[key]):
			var trigger: Dictionary = entry.program.trigger
			if trigger.get("source") != source_kind or trigger.get("event") != event:
				continue
			if not entry.enabled or not _live(entry):
				continue
			if source_kind == "SELF":
				if entry.item == body:
					_queue_targets(batch,key,entry,view.actor.get_world_location_id() if body.stowed else body.get_world_location_id())
			elif body in _event_bodies(entry):
				if not str(entry.get("event_id","")).is_empty():
					_queue_targets(batch,key,entry,body.get_world_location_id(),body)
				else:
					_queue_body(batch,key,entry,body,event == "JUMPED")
	_commit_batch(batch)
	_dispatching = false


func _rows(entry: Dictionary) -> Array:
	return [entry] + entry.get("additional_rules",[])


func _queue_targets(batch:RefCounted,key: String, entry: Dictionary, room: String, event_body: Body = null) -> void:
	for subject in _recipients(entry):
		if not is_instance_valid(subject):
			continue
		if subject.get_world_location_id() == room or _world_member(entry,subject.entity_id):
			_queue_body(batch,key,entry,subject,false,event_body == subject and entry.program.trigger.get("event") in ["JUMPED","LANDS"],event_body == subject and entry.program.trigger.get("event") == "HEALED")


func _row_index(key:String,entry:Dictionary)->int:
	if not installed.has(key):return -1
	var rows:=_rows(installed[key])
	for i in rows.size():
		if is_same(rows[i],entry):return i
	return -1


func _wait_key(key:String,entry:Dictionary,body:Body)->Array:
	return [key,_row_index(key,entry),body.entity_id]


func _queue_body(batch:RefCounted,key:String,entry:Dictionary,body:Body,lease:=false,skip_hop:=false,skip_heal:=false)->void:
	if not is_instance_valid(body) or body.is_queued_for_deletion() or _body(body.entity_id)!=body or body.stowed or body.is_attached() or body.has_passenger():return
	if not _waiting.is_empty() and _waiting.has(_wait_key(key,entry,body)):return
	# Guard evaluation itself is scheduled work; evaluate it only at commit,
	# in the same rule order as before, since previous rules can change it.
	var work:=1+_language.conditions(entry.program).size()+maxi(_language.branch_cost(entry.program),_language.branch_cost(entry.program,false))
	batch.admit(key,entry,body,work,lease,skip_hop,skip_heal)


func _commit_batch(batch:RefCounted)->void:
	if view.script_recovery.batch_over_limit(batch):
		# Keep the complete script definitions and last committed state. Stop
		# only contributors, so the player can edit/re-enable without a loop.
		if view.script_recovery.request(batch):
			for key in batch.owners:
				if not installed.has(key):continue
				for row in _rows(installed[key]):row.enabled=false
				_release(key)
		return
	for job in batch.jobs:
		if not is_instance_valid(job.body):continue
		if not job.resume.is_empty():
			var state:Dictionary=_waiting.get(job.resume,{})
			if state.is_empty():continue
			_waiting.erase(job.resume)
			if not _wait_entry(state).is_empty():
				_execute_branch(job.key,job.entry,job.body,state.passed,state.next,state.counted,job.lease,job.skip_hop,job.skip_heal)
		else:
			_apply_actions(job.key,job.entry,job.body,job.lease,job.skip_hop,job.skip_heal)


func _apply_actions(key: String, entry: Dictionary, body: Body, lease_gravity := false,skip_hop := false,skip_heal := false) -> void:
	if body.is_queued_for_deletion() or _body(body.entity_id) != body or body.stowed or body.is_attached() or body.has_passenger() or not entry.enabled or not _live(entry):
		return
	var passed:=true
	for check in _language.conditions(entry.program):
		if not _language.guard_supported(view,body,check.field):return
		if not _language.guard_matches(view,body,check):passed=false
	# Rejecting a comparison is not an error; unsupported targets are.
	# Evaluate all guards before any action and take exactly one branch.
	_execute_branch(key,entry,body,passed,0,false,lease_gravity,skip_hop,skip_heal)


func _execute_branch(key:String,entry:Dictionary,body:Body,passed:bool,start:int,counted:bool,lease_gravity:bool,skip_hop:bool,skip_heal:bool)->void:
	var branch:=_language.expanded_actions(entry.program,passed)
	var wait_key:Array=[]
	if _wait_position(branch)>=0:
		wait_key=_wait_key(key,entry,body)
		if _waiting.has(wait_key) or wait_key[1]<0 or _waiting.size()>=MAX_WAITING:return
	var applied:=false
	for index in range(start,branch.size()):
		var op:Dictionary=branch[index]
		if not is_instance_valid(body) or body.is_queued_for_deletion() or _body(body.entity_id)!=body or body.stowed or body.is_attached() or body.has_passenger():break
		if op.kind=="WAIT":
			if applied and not counted:runs+=1
			_waiting[wait_key]={"key":key,"row":wait_key[1],"id":body.entity_id,"body":body,
				"passed":passed,"next":index+1,"remaining":float(op.value),"counted":counted or applied}
			return
		var field := _language.key_of(op)
		if skip_hop and field == "hop" or skip_heal and field == "heal":
			continue
		if field != "alive" and not body.get_parameter("alive"):
			continue
		var value: Variant = _language.action_value(body,op)
		if value == null:
			continue
		if not lease_gravity or field != "gravity_scale":
			if _language.apply(view,body,field,value):
				applied = true
			continue
		var id := body.entity_id
		var effect: Dictionary = floating.get(id,{})
		if effect.is_empty() or effect.revision != body.gravity_revision or effect.body != body:
			effect = {"body":body,"before":body.gravity_scale,"owners":{}}
		if not body.set_parameter("gravity_scale",value):
			continue
		effect.revision = body.gravity_revision
		effect.owners.erase(key)
		effect.owners[key] = body.gravity_scale
		floating[id] = effect
		applied = true
	if applied and not counted:
		runs += 1


func _wait_entry(state:Dictionary)->Dictionary:
	if not installed.has(state.key):return {}
	var rows:=_rows(installed[state.key])
	if state.row<0 or state.row>=rows.size():return {}
	var entry:Dictionary=rows[state.row]
	var body:Body=state.body if is_instance_valid(state.body) else null
	if not entry.enabled or not _live(entry) or not is_instance_valid(body) or body.is_queued_for_deletion() or _body(state.id)!=body or body.stowed or body.is_attached() or body.has_passenger():return {}
	if not entry.get("event_id","").is_empty():
		var emitter:Body=entry.get("event_body") if is_instance_valid(entry.get("event_body")) else null
		if not is_instance_valid(emitter) or emitter.is_queued_for_deletion() or _body(entry.event_id)!=emitter or emitter.stowed:return {}
	return entry


func _collect_waits(batch:RefCounted,dt:float)->void:
	for slot in _waiting.keys():
		var state:Dictionary=_waiting[slot]
		var entry:=_wait_entry(state)
		if entry.is_empty():
			_waiting.erase(slot)
			continue
		if dt<=0.0:continue
		state.remaining=maxf(0.0,state.remaining-dt)
		if state.remaining>0.000001:continue
		var branch:=_language.expanded_actions(entry.program,state.passed)
		var event:String=entry.program.trigger.get("event","")
		var same_emitter:bool=entry.get("event_id","")==state.id
		var lease:bool=event=="JUMPED" and entry.get("event_id","").is_empty()
		batch.admit(state.key,entry,state.body,1+branch.size()-state.next,lease,same_emitter and event in ["JUMPED","LANDS"],same_emitter and event=="HEALED",slot)


func _sample_actor_events() -> void:
	var reading := {}
	var events: Array = []
	for original in installed.values():
		for entry: Dictionary in _rows(original):
			if not entry.enabled or not _live(entry) or entry.program.trigger.get("source") != "ACTOR":
				continue
			var event: String = entry.program.trigger.event
			if event not in ["HURT","HEALED","LANDS","SLEPT","WOKE"]:
				continue
			for body in _event_bodies(entry):
				if not is_instance_valid(body) or body.is_queued_for_deletion() or body.stowed or body.is_attached():
					continue
				var id: String = body.entity_id
				var pair := [id,event]
				if reading.has(pair):
					continue
				var value: Variant = int(body.get_parameter("health")) if event in ["HURT","HEALED"] else (body.get_parameter("asleep") if event in ["SLEPT","WOKE"] else body.motion.grounded)
				reading[pair] = {"body":body,"value":value}
				var last: Dictionary = _observed.get(pair,{})
				if last.get("body") != body:
					continue
				if (event == "HURT" and int(value) < int(last.value)) or (event == "HEALED" and int(value) > int(last.value)) or (event in ["LANDS","SLEPT"] and value and not last.value) or (event == "WOKE" and not value and last.value):
					events.append([event,body])
	_observed = reading
	for event in events:
		_dispatch("ACTOR",event[0],event[1])


func _release(key: String) -> void:
	for slot in _waiting.keys():
		if slot[0]==key:_waiting.erase(slot)
	for id in floating.keys():
		var effect: Dictionary = floating[id]
		if not effect.owners.erase(key):
			continue
		if not is_instance_valid(effect.body) or effect.revision != effect.body.gravity_revision:
			floating.erase(id)
			continue
		var body: Body = effect.body
		if effect.owners.is_empty():
			body.set_parameter("gravity_scale",effect.before)
			floating.erase(id)
		else:
			body.set_parameter("gravity_scale",effect.owners.values().back())
			effect.revision = body.gravity_revision


func tick(dt: float) -> void:
	if view.script_recovery.busy():return
	var batch:=ScriptBatch.new()
	var room: String = view._location_id()
	if waves.room != room:
		waves.enter(room,_spawn_cat)
	var seconds:float=view.world_clock.sim_delta(dt)
	_collect_waits(batch,seconds)
	var minutes: float = seconds * view.world_clock.MINUTES_PER_SIM_SECOND
	for key in installed.keys():
		var entry: Dictionary = installed[key]
		if not _live(entry):
			_detach(key,entry)
			_release(key)
			installed.erase(key)
			continue
		for row: Dictionary in _rows(entry):
			if not row.enabled:
				continue
			if _kind(row.program) == "jump" and not row.get("scopes",[]).is_empty():
				_watch_jumps(row)
			elif _kind(row.program) == "cats":
				if view.species_available("cat") and _passes(row,view.actor):
					waves.advance(row,minutes,room,view.route,doors,_spawn_cat)
			elif _kind(row.program) == "timer":
				var interval: float = row.program.trigger.minutes
				row.elapsed += minutes
				if row.elapsed + 0.000001 >= interval:
					row.elapsed = fposmod(maxf(0.0,row.elapsed-interval),interval)
					_queue_targets(batch,key,row,row.item.get_world_location_id() if is_instance_valid(row.item) and not row.item.stowed else room)
	_dispatching=true
	_commit_batch(batch)
	_dispatching=false
	if view.script_recovery.busy():return
	_sample_actor_events()
	if view.script_recovery.busy():return
	for id in floating.keys():
		var effect: Dictionary = floating[id]
		var body: Body = effect.body if is_instance_valid(effect.body) else null
		if not is_instance_valid(body) or effect.revision != body.gravity_revision:
			floating.erase(id)
			continue
		if body.gravity_scale != 0.0:
			# Preserve normal ballistic motion, limiting only exceptionally high launches.
			if body.motion.vertical_speed > 0.0:
				var clearance := maxf(0,174.0 - body.motion.elevation)
				body.motion.vertical_speed = minf(body.motion.vertical_speed,sqrt(2*body.GRAVITY*body.gravity_scale*clearance))
			continue
		body.motion.vertical_speed = move_toward(body.motion.vertical_speed,0,body.GRAVITY * dt)
		if body == view.actor and not body.stowed and not body.has_passenger() and not body.is_attached():
			view.moon.show_weightless(dt,body.motion.elevation)


func _spawn_cat(id: String) -> bool:
	if not view.species_available("cat"): return false
	for i in 24:
		var point: Vector2 = view.actor.position + Vector2.from_angle((i + waves.serial * 3) * TAU / 12) * (78 if i < 12 else 103)
		if absf(point.x - view.actor.position.x) < 67.0 and point.y < view.actor.position.y:
			continue
		if not view._can_drop_at(view.actor,point,0.0) or view._spawn_is_occupied(point,0.0):
			continue
		var cat: Body = view.spawn_entity({"id":id,"category":"cat","label":"Кошка","material":"FABRIC"},point,0.0)
		if cat == null:
			continue
		cat.reparent(view.layer,true)
		view._add_cat_visual(cat)
		runs += 1
		return true
	return false


func _candidate(point: Vector2) -> String:
	if not point.is_finite() or not view.hud.hit(point).is_empty() or (_shell.visible and _shell.get_global_rect().has_point(point)) or (is_instance_valid(_palette) and _palette.get_global_rect().has_point(point)):
		return ""
	var id: String = view.world_hit(point)
	var kind := _kind(_validate_source(source))
	if mode == "host_pick" or kind == "cats":
		if _is_carrier(id) and view._body_reachable(_body(id)):
			return id
	elif mode == "fox_pick":
		if id == "LUNA":
			id = view.actor.entity_id
		if not _species.is_empty() and not TargetScope.matches(view,{"species":_species,"scope":"one","id":id},id):
			return ""
		if _compatible(id) and (not _adding or id not in _ids()):
			return id
	return ""


func _can_open(allow_air := false) -> bool:
	return not has_focus_mode() and view._can_use_scene_controls(allow_air) \
		and not view.hud.catalog_open and view.hud.active_tool() == "laptop" \
		and view.tool_is_carried("laptop") and view._drag_id.is_empty() and not view._selected_pocket()


func preview_host(point: Vector2) -> Body:
	if not _can_open() or not point.is_finite() or not view.hud.hit(point).is_empty():
		return null
	var id: String = view.world_hit(point)
	var host := _body(id)
	if not _is_carrier(id) or not view._hack_body_visible(host) or not view._body_reachable(host):
		return null
	return host


func open_host(point: Vector2) -> bool:
	var host := preview_host(point)
	if not is_instance_valid(host):
		return false
	view.fire.cancel_windup()
	_open_item(host.entity_id)
	return true


func route(event: InputEvent) -> bool:
	var key: Key = KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = view._event_key(event)
	if has_focus_mode():
		if _opening_t >= 0.0 and event is InputEventMouse:
			get_viewport().set_input_as_handled()
			return true
		if _desktop_session and is_instance_valid(_desktop) and _desktop.visible and event is InputEventMouse:
			if not is_instance_valid(_palette) and _wm.pointer(event):
				get_viewport().set_input_as_handled()
				return true
		if key == KEY_ESCAPE:
			if mode in ["action_choice","condition_choice","event_choice"]:
				_screen("edit")
			elif mode == "scope_choice":
				_cancel_scope()
			elif _paused_for_pick and mode == "fox_pick" and not _species.is_empty():
				view.pause_world.finish()
				_paused_for_pick = false
				_screen("scope_choice")
			elif _paused_for_pick:
				_finish_pick()
			elif not _drag_key.is_empty():
				_stop_drag()
			else:
				_close()
			get_viewport().set_input_as_handled()
		elif mode == "transfer" and event is InputEventMouse and _transfer_input(event):
			get_viewport().set_input_as_handled()
		elif mode in ["action_choice","condition_choice","scope_choice","event_choice"] and event is InputEventMouseButton and event.pressed and is_instance_valid(_palette) and not _palette.get_global_rect().has_point(event.position):
			if mode == "scope_choice":
				_cancel_scope()
			else:
				_screen("edit")
			get_viewport().set_input_as_handled()
		elif mode in ["host_pick","fox_pick"] and event is InputEventMouse:
			_hover = _candidate(event.position)
			_present_selection_outline(0.0)
			queue_redraw()
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not _hover.is_empty():
				if mode == "host_pick" or _kind(_validate_source(source)) == "cats":
					_choose_host(_hover)
				else:
					_select_target(_hover)
				get_viewport().set_input_as_handled()
		return true
	if key not in [KEY_ENTER, KEY_KP_ENTER] or not open_home():return false
	get_viewport().set_input_as_handled()
	return true

func open_home()->bool:
	if not _can_open(true):return false
	view.fire.cancel_windup()
	_item_context = ""
	host_id = ""
	target_id = ""
	_scopes.clear()
	_desktop_app = "scripts"
	_show_examples = false
	_screen("home")
	if not _wm.windows.has("scripts"):
		_spawn_app("scripts")
	else:
		_wm.focus_app("scripts")
	_start_opening()
	return true


# Same authored alpha-registered rainbow contour as the ordinary wand.
# Editor pick retains its own existing target authorization and pink cursor.
func _present_selection_outline(dt:float) -> void:
	if not visible or mode not in ["host_pick","fox_pick"] or _hover.is_empty():
		_hide_selection_outline()
		return
	var art:Sprite2D=view._visual_for_target("LUNA" if _hover==view.actor.entity_id else _hover)
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:
		_hide_selection_outline()
		return
	if not is_instance_valid(_selection_outline):
		_selection_outline=SelectionOutline.new()
		add_child(_selection_outline)
	if _selection_outline_id!=_hover:_selection_ink_time=0.0
	_selection_outline_id=_hover
	var inks: Array=SelectionInk.INKS.slice(0,4)
	_selection_ink_time=fposmod(_selection_ink_time+dt,inks.size()*.8)
	var body:Node=view.entities.get_entity(_hover)
	var scale_value:float=view._shown_body_size(body) if is_instance_valid(body) else 1.0
	_selection_outline.present(art,SelectionInk.editor_ink(_selection_ink_time,inks),scale_value)

func _hide_selection_outline() -> void:
	_selection_outline_id=""
	if is_instance_valid(_selection_outline):_selection_outline.hide()


func _set_yuki_cursor(active:bool) -> void:
	if active==_yuki_cursor_active:return
	_yuki_cursor_active=active
	if DisplayServer.get_name()=="headless":return
	if active:
		Input.set_custom_mouse_cursor(YUKI_CURSOR,Input.CURSOR_ARROW,Vector2(3,3))
		Input.set_custom_mouse_cursor(YUKI_CURSOR,Input.CURSOR_POINTING_HAND,Vector2(3,3))
		Input.set_custom_mouse_cursor(YUKI_TEXT_CURSOR,Input.CURSOR_IBEAM,Vector2(12,12))
	else:
		Input.set_custom_mouse_cursor(WORLD_CURSOR,Input.CURSOR_ARROW,Vector2(4,4))
		Input.set_custom_mouse_cursor(null,Input.CURSOR_POINTING_HAND)
		Input.set_custom_mouse_cursor(null,Input.CURSOR_IBEAM)


func _exit_tree() -> void:
	_hide_selection_outline()
	if is_instance_valid(_selection_outline):_selection_outline.queue_free()
	_set_yuki_cursor(false)


# Persist only stable script identifiers and validated source, never Nodes,
# callables, transient UI drafts or subscriptions.
func profile_snapshot() -> Dictionary:
	var scripts := {}
	for key in installed:
		var head: Dictionary=installed[key]
		if not _live(head): continue
		var rows := []
		for row: Dictionary in _rows(head):
			rows.append({"source":_language.format_program(row.program),"target":row.target,
				"others":row.others.duplicate(),"scopes":row.scopes.duplicate(true),
				"event_id":row.event_id,"enabled":row.enabled,"elapsed":row.elapsed})
		scripts[key]={"host":head.host,"name":head.name,"copy":head.get("copy",false),"rows":rows}
	var leases := {}
	for id in floating:
		var effect: Dictionary=floating[id]
		if is_instance_valid(effect.body) and effect.body.gravity_revision==effect.revision:
			leases[id]={"before":effect.before,"owners":effect.owners.duplicate()}
	var waits:Array=[]
	for state in _waiting.values():
		if _wait_entry(state).is_empty():continue
		var saved:Dictionary=state.duplicate()
		saved.erase("body")
		waits.append(saved)
	return {"waiting":waits,"defaults":_language.terminal.defaults.duplicate(true),"installed":scripts,"unbound":_unbound.keys(),"installs":installs,"runs":runs,
		"waves":{"serial":waves.serial,"room":waves.room,"created":waves.created.duplicate(),"pending":waves.pending.duplicate(true)},
		"leases":leases}


func _stage_waits(raw:Variant,staged:Dictionary)->Dictionary:
	var bad:={"ok":false}
	if not raw is Array or raw.size()>MAX_WAITING:return bad
	var waits:Dictionary={}
	for state in raw:
		if not state is Dictionary or state.size()!=7 or not state.get("key") is String or not staged.has(state.key) or not state.get("id") is String or not state.get("passed") is bool or not state.get("counted") is bool:return bad
		var rows:=_rows(staged[state.key])
		for field in ["row","next"]:
			var n:Variant=state.get(field)
			if not (n is int or n is float) or not is_finite(float(n)) or floorf(float(n))!=float(n):return bad
		if int(state.row)<0 or int(state.row)>=rows.size():return bad
		var entry:Dictionary=rows[int(state.row)]
		var body:=_body(state.id)
		if not entry.enabled or not is_instance_valid(body) or body.is_queued_for_deletion() or body.stowed or body.is_attached() or body.has_passenger():return bad
		var matching:bool=state.id==entry.target or state.id in entry.others
		for selector in entry.scopes:
			if selector.species==body.record.category and (selector.scope!="one" or selector.id==state.id):matching=true
		if not matching:return bad
		if not entry.event_id.is_empty() and (not is_instance_valid(entry.event_body) or entry.event_body.stowed):return bad
		var branch:=_language.expanded_actions(entry.program,state.passed)
		var next:=int(state.next)
		if next<1 or next>=branch.size() or branch[next-1].kind!="WAIT" or (next==1 and state.counted):return bad
		var remaining:Variant=state.get("remaining")
		if not (remaining is int or remaining is float) or not is_finite(float(remaining)) or remaining<=0.0 or remaining>float(branch[next-1].value):return bad
		var slot:=[state.key,int(state.row),state.id]
		if waits.has(slot):return bad
		waits[slot]={"key":state.key,"row":int(state.row),"id":state.id,"body":body,"passed":state.passed,"next":next,"remaining":float(remaining),"counted":state.counted}
	return {"ok":true,"waits":waits}


func restore_profile(data: Dictionary) -> bool:
	# Stage all references. A bad last lease must not attach scripts, erase
	# examples or leave live jump callbacks behind.
	var staged:={}
	var leases:={}
	if not _language.terminal.valid_defaults(view,data.get("defaults",{})):return false
	for field in ["installed","waves","leases"]:
		if not data.get(field) is Dictionary: return false
	if not data.get("unbound") is Array or not data.get("installs") is float and not data.get("installs") is int or not data.get("runs") is float and not data.get("runs") is int: return false
	if not is_finite(float(data.installs)) or not is_finite(float(data.runs)) or floor(data.installs)!=data.installs or floor(data.runs)!=data.runs:return false
	if data.installs<0 or data.runs<0 or data.installs>1000000000 or data.runs>1000000000 or data.installed.size()>MAX_INSTALLED: return false
	for key in data.unbound:
		if not _unbound.has(key): return false
	for key in data.installed:
		var head: Variant=data.installed[key]
		if not key is String or key.is_empty() or not head is Dictionary or not head.get("host") is String or not head.get("name") is String or not head.get("copy") is bool or not head.get("rows") is Array or head.rows.is_empty() or head.rows.size()>MAX_RULES: return false
		if not head.host.is_empty() and not _is_carrier(head.host): return false
		var item:=_body(head.host)
		var rows:= []
		for saved in head.rows:
			if not saved is Dictionary or not saved.get("source") is String or not saved.get("target") is String or not saved.get("event_id") is String or not saved.get("others") is Array or not saved.get("scopes") is Array or not saved.get("enabled") is bool: return false
			if not (saved.get("elapsed") is float or saved.get("elapsed") is int) or not is_finite(float(saved.elapsed)) or saved.elapsed<0: return false
			var program:=_validate_source(saved.source,saved.event_id)
			if program.is_empty() or (program.trigger.kind=="EVERY" and saved.elapsed>program.trigger.minutes): return false
			var recipients:= []
			for id in [saved.target]+saved.others:
				if not id is String: return false
				if id.is_empty():continue
				var subject:=_body(id)
				if not is_instance_valid(subject) or subject in recipients:return false
				recipients.append(subject)
			if not saved.event_id.is_empty():
				var emitter:=_body(saved.event_id)
				if not is_instance_valid(emitter) or program.trigger.get("source")!="ACTOR":return false
				if not _event_species_supported(emitter.record.category,program.trigger.event):return false
			if _host_trigger(program) and head.host.is_empty():return false
			if program.action.kind!="SPAWN" and recipients.is_empty() and saved.scopes.is_empty():return false
			for selector in saved.scopes:
				if not selector is Dictionary or not selector.get("species") in TargetScope.NAMES or not selector.get("scope") in ["one","world","screen"]: return false
				if selector.scope=="one":
					if not selector.get("id") is String:return false
					var member:=_body(selector.id)
					if not is_instance_valid(member) or member.record.category!=selector.species:return false
			rows.append({"host":head.host,"item":item,"target":saved.target,"recipient":_body(saved.target),
				"others":saved.others.duplicate(),"recipients":recipients,"scopes":saved.scopes.duplicate(true),
				"event_id":saved.event_id,"event_body":_body(saved.event_id),"program":program,"enabled":saved.enabled,"elapsed":float(saved.elapsed)})
		var entry: Dictionary=rows.pop_front()
		entry.name=head.name
		entry.copy=head.copy
		if not rows.is_empty(): entry.additional_rules=rows
		staged[key]=entry
	var ledger: Dictionary=data.waves
	if not ledger.get("created") is Dictionary or not ledger.get("pending") is Dictionary or not ledger.get("room") is String or not (ledger.get("serial") is int or ledger.get("serial") is float): return false
	if not is_finite(float(ledger.serial)) or floor(ledger.serial)!=ledger.serial:return false
	if ledger.serial<0 or ledger.serial>1000000 or ledger.created.size()>waves.TOTAL: return false
	var seen: Dictionary=ledger.created.duplicate()
	for address in ledger.pending:
		if not address is String or not ledger.pending[address] is Array or ledger.pending[address].size()>waves.PER_ROOM: return false
		for id in ledger.pending[address]:
			if not id is String or not id.begins_with("YUKI_CAT_") or seen.has(id): return false
			seen[id]=address
	if seen.size()>waves.TOTAL: return false
	for id in data.leases:
		var body:=_body(id)
		var lease: Variant=data.leases[id]
		if not is_instance_valid(body) or not lease is Dictionary or not lease.get("owners") is Dictionary or lease.owners.is_empty() or not (lease.get("before") is int or lease.get("before") is float): return false
		if not view.parameters.normalize(body.record.category,"gravity_scale",lease.before).ok: return false
		for key in lease.owners:
			if not staged.has(key) or not view.parameters.normalize(body.record.category,"gravity_scale",lease.owners[key]).ok: return false
		leases[id]={"body":body,"before":float(lease.before),"owners":lease.owners.duplicate(),"revision":body.gravity_revision}
	var waiting_stage:=_stage_waits(data.get("waiting",[]),staged)
	if not waiting_stage.ok:return false
	for key in installed:_detach(key,installed[key])
	installed.clear()
	floating=leases
	_waiting=waiting_stage.waits
	_language.terminal.defaults=data.get("defaults",{}).duplicate(true)
	for key in _unbound.keys():
		if key not in data.unbound:_unbound.erase(key)
	for key in staged:
		var entry:Dictionary=staged[key]
		var item:Variant=entry.item
		installed[key]=entry
		if is_instance_valid(item):
			if not item.has_meta("yuki_scripts"): item.set_meta("yuki_scripts",{})
			item.get_meta("yuki_scripts")[key]=entry
		for row: Dictionary in _rows(entry):
			if _kind(row.program)=="jump": _watch_jumps(row)
	waves.serial=int(ledger.serial)
	waves.room=ledger.room
	waves.created=ledger.created.duplicate()
	waves.pending=ledger.pending.duplicate(true)
	installs=int(data.installs)
	runs=int(data.runs)
	return true
