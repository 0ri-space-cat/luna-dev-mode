extends Control

const SmallArt = preload("res://scripts/meadows/meadow_small_art.gd")
var _parameter_icons: Dictionary = {}
## Render the approved v36/v42 chrome at its native 318×410 size.
## Instance data and action permissions belong to the scene and its target schema.
signal submitted(target: String, values: Dictionary)
signal dismissed
signal copy_requested(target: String)
signal delete_requested(target: String)
const Hud = preload("res://ui/meadows_slice/meadow_hud.gd")
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const CHROME = preload("res://assets/meadows_slice/ui/hack/chrome-soft-violet.png")
const Comments = preload("res://ui/meadows_slice/meadow_hack_comments.gd")
const DialoguePortraits=preload("res://ui/meadows_slice/meadow_dialogue_portraits.gd")
const COMMENT_DELAY := .44
const COMMENT_SIZE := Vector2(236,89)
const COMMENT_PORTRAIT_EDGE := 48.0
const COMMENT_BODY_LEFT := 66.0
const COMMENT_BODY_TOP_COMPACT := 55.0
const ROW_LABEL_PT := 10
const ROW_LABEL_TRACKING := -1
const ROW_LABEL_BOUNDS := Rect2(30,0,140,26)
# Player-facing captions only; save values, chart keys and permissions are unchanged.
const APPROVED_LABELS := {"ai_enabled":"AI_ENABLED","pickable":"PICK_ALLOWED","rideable":"RIDE_ALLOWED","alive":"IS_ALIVE","is_alive":"IS_ALIVE","asleep":"IS_ASLEEP"}

# Use short names that fit the existing pixel row; keep the English ids for scripts and saves.
const RUSSIAN_LABELS := {
	"alive":"ЖИЗНЬ", "asleep":"СОН", "health":"ЗДОРОВЬЕ", "max_health":"МАКС. ЗДОРОВЬЕ", "size":"РАЗМЕР", "color":"ЦВЕТ",
	"mass":"МАССА", "gravity_scale":"ГРАВИТАЦИЯ", "bounciness":"ПРЫГУЧЕСТЬ", "speed":"СКОРОСТЬ",
	"rideable":"МОЖНО ОСЕДЛАТЬ", "pickable":"МОЖНО ПОДНЯТЬ", "edible":"СЪЕДОБНОСТЬ", "portions":"КОЛИЧЕСТВО",
	"ai_enabled":"АКТИВНОСТЬ ИИ", "autonomy":"НЕЗАВИСИМОСТЬ", "control_source":"ИСТОЧНИК УПРАВЛЕНИЯ",
	"behavior_mode":"ПОВЕДЕНИЕ", "target_group":"ЦЕЛЬ", "sense_range":"ДАЛЬНОСТЬ ЗРЕНИЯ",
	"follow_distance":"ДИСТАНЦИЯ", "luna_relation":"ОТНОШЕНИЕ К ЛУНЕ",
	"mana":"МАНА", "stamina":"ВЫНОСЛИВОСТЬ", "zoom":"МАСШТАБ КАРТЫ", "slot_capacity":"ВМЕСТИМОСТЬ",
	"collision":"СТОЛКНОВЕНИЕ",
}

const DETAIL = preload("res://assets/meadows_slice/fx/hack_chrome_detail.gdshader")
const HALO_PAD := 12
var _footer_material := ShaderMaterial.new()
var _tab_material := ShaderMaterial.new()
var _echo_detail_material := ShaderMaterial.new()
var echo_hue := -1.0
# Muted, visibly distinct pastel swatches. The hue identifier stays
# unchanged so a window keeps its palette for its entire lifetime.
const ECHO_MATTE := {
	.98:Color("#b86c7e"), .065:Color("#d39164"), .145:Color("#cfba5f"),
	.37:Color("#72aa87"), .49:Color("#6ca5aa"), .61:Color("#7190c0"),
	.74:Color("#9783c1"), .87:Color("#b680ac"),
}
var _echo_matte := Color("#9783c1")
const TAB_ART = preload("res://assets/meadows_slice/ui/hack/tabs.png")
const SWITCHES = preload("res://assets/meadows_slice/ui/hack/switches.png")
const NUM_FRAME = preload("res://assets/meadows_slice/ui/hack/number.png")
const TRACK = preload("res://assets/meadows_slice/ui/hack/slider-track.png")
const KNOB = preload("res://assets/meadows_slice/ui/hack/slider-knob.png")
const PRECISION_GRIP = preload("res://ui/meadows_slice/meadow_slider_grip.gd")
const ArcadeDial = preload("res://scripts/meadows/meadow_arcade_dial.gd")
const PARAMETER_ART = preload("res://assets/meadows_slice/ui/hack/parameter-icons-outline.svg")
const COMMENT_LUNA = preload("res://assets/meadows_slice/ui/minimap/heroes/luna-chibi-comment.png")
const PARAMETER_ICON_KEYS := [
	"health","alive","asleep","size","color","mass","gravity_scale","rideable",
	"pickable","edible","portions","bounciness","ai_enabled","control_source","sense_range","speed",
	"behavior_mode","target_group","follow_distance","luna_relation","mana","stamina","zoom","time",
	"slot_capacity","collision","active_tool","power","location",
]
const PARAMETER_ICON_ALIASES := {"scale":"size","base_color":"color","move_speed":"speed",
	"max_health":"health","is_alive":"alive","autonomy":"ai_enabled","restitution":"bounciness",
	"run_up_distance":"speed","pounce_power":"bounciness"}
const BAG_PORTRAIT = preload("res://assets/meadows_slice/ui/inventory/backpack_closed.webp")
const VALUE_PORTRAIT = preload("res://assets/meadows_slice/ui/vitals/portrait-luna-clean-v1.webp")
const SIZE := Vector2(318, 410)
const INK := Color("#f8eeff")
const MUTED := Color("#cfb3e8")
const TAB_NAMES := ["Общее","Облик","Физика","Разум","Поведение","Отношения"]
var id := ""
var entries: Dictionary = {}
var controls: Dictionary = {}
var pending: Dictionary = {}
var validation_error := ""
var tabs: TextureRect
var list: VBoxContainer
var section: Label
var _art_origin: TextureRect
var _active_tab := ""
var _slot_tabs: Array[String] = []
var _tab_tiles: Dictionary = {}
var _scroll: ScrollContainer
var _comment_panel: Panel
var _comment_default_style:StyleBoxFlat
var _detached_reaction:Panel
var _detached_fade:Tween
var _comment_face: TextureRect
var _comment_name: Label
var _comment_line: Label
var _comment_key := ""
var _comment_timer := 0.0
var _reaction_remaining:=0.
var _comment_speaker := "luna"
var _comment_portrait: Texture2D = COMMENT_LUNA
var comment_avoid: Array[Rect2] = []
var _comment_rows: Array[Control] = []
var _comment_fade: Tween
var _hover_row: Control
var _caption_tween: Tween
var _row_focus_style: StyleBoxFlat
var _row_font: FontVariation
var _dial_long_font: FontVariation
var _relationship_cards := {}
var _relation_targets := {}
var _relation_icons := {}
var _drive_source := {}
const RELATION_LABELS := {"NEUTRAL":"Нейтрально","FRIEND":"Дружелюбие","HOSTILE":"Враждебность",
	"AFRAID":"Страх","LOYAL":"Преданность"}

func _ready() -> void:
	size = SIZE
	_row_font = FontVariation.new()
	_row_font.base_font = PIXEL
	_row_font.spacing_glyph = ROW_LABEL_TRACKING
	_dial_long_font = FontVariation.new()
	_dial_long_font.base_font = PIXEL
	_dial_long_font.spacing_glyph = -2
	_dial_long_font.spacing_space = -2
	mouse_filter = Control.MOUSE_FILTER_STOP
	_footer_material.shader = DETAIL
	_tab_material.shader = DETAIL
	_echo_detail_material.shader = DETAIL
	_echo_detail_material.set_shader_parameter("echo_detail",true)
	_tab_material.set_shader_parameter("tab_art",true)
	_art_origin = _texture(self, CHROME, Rect2(Vector2.ZERO, SIZE))
	_row_focus_style = StyleBoxFlat.new()
	_row_focus_style.bg_color = Color("#e4acff16")
	_row_focus_style.border_color = Color("#d29af390")
	_row_focus_style.set_border_width_all(1)
	_row_focus_style.set_corner_radius_all(3)
	_create_comment_panel()
	visibility_changed.connect(_clear_row_hover)
	hide()

# Continue the nonzero edge of the baked halo outside the interactive rect.
# The compact editor removes a blank strip between the same header and footer.
func _draw() -> void:
	if echo_hue>=0.0:return # Matte echoes keep the original frame, not the extra glow.
	var lift := SIZE.y-size.y
	for i in HALO_PAD:
		var tint := Color(1,1,1,pow(1.0-float(i+1)/HALO_PAD,2.0))
		draw_texture_rect_region(CHROME,Rect2(0,-1-i,size.x,1),Rect2(0,0,SIZE.x,1),tint)
		draw_texture_rect_region(CHROME,Rect2(0,size.y+i,size.x,1),Rect2(0,SIZE.y-1,SIZE.x,1),tint)
		for left in [true,false]:
			var x := -1.0-i if left else size.x+i
			var src := 0.0 if left else SIZE.x-1
			draw_texture_rect_region(CHROME,Rect2(x,0,1,130),Rect2(src,0,1,130),tint)
			draw_texture_rect_region(CHROME,Rect2(x,130,1,size.y-130),Rect2(src,130+lift,1,size.y-130),tint)


func _layout(c: Control, bounds: Rect2) -> void:
	c.position = bounds.position
	c.size = bounds.size

func _texture(parent: Control, art: Texture2D, bounds: Rect2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = art
	var source: Texture2D = art.atlas if art is AtlasTexture else art
	if source == CHROME:
		rect.material = _footer_material
	elif source == TAB_ART:
		rect.material = _tab_material
	elif echo_hue >= 0.0 and source in [NUM_FRAME,TRACK,KNOB]:
		rect.material = _echo_detail_material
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
	# Each echo keeps the entire family of colors consistent, including
	# white text on the colored header and the darker same-hue row.
	if echo_hue >= 0.0:
		color = Color.WHITE
		label.add_theme_color_override("font_outline_color", _echo_matte.darkened(.55))
		label.add_theme_constant_override("outline_size",2 if parent==self else 1)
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

static func editable_tabs(source: Dictionary) -> Dictionary:
	var filtered := {}
	for tab: String in source:
		var editable: Array[Dictionary] = []
		for field: Dictionary in source[tab]:
			if not field.get("readonly",false):
				editable.append(field)
		if not editable.is_empty():
			filtered[tab] = editable
	return filtered


func open_target(target: String, spec: Dictionary, near: Vector2, screen_size: Vector2) -> void:
	_clear_detached_reaction()
	echo_hue = float(spec.get("rift_echo_hue",-1.0)) if bool(spec.get("rift_preview",false)) else -1.0
	_echo_matte = ECHO_MATTE.get(echo_hue,Color.from_hsv(echo_hue,.43,.72)) if echo_hue>=0.0 else Color("#9783c1")
	for chrome_material:ShaderMaterial in [_footer_material,_tab_material,_echo_detail_material]:
		chrome_material.set_shader_parameter("echo_hue",echo_hue)
		chrome_material.set_shader_parameter("echo_matte_rgb",Vector3(_echo_matte.r,_echo_matte.g,_echo_matte.b))
	# Only this node's baked edge/halo is drawn by _draw. Child portraits
	# and text retain their own materials, so they cannot inherit the hue.
	material = _footer_material if echo_hue >= 0.0 else null
	validation_error = ""
	id = target
	_comment_speaker = str(spec.get("comment_speaker", "luna"))
	_comment_portrait = spec.get("comment_portrait", COMMENT_LUNA) as Texture2D
	_clear_row_hover()
	_comment_rows.clear()
	pending.clear()
	controls.clear()
	for child in get_children():
		if child == _art_origin or child == _comment_panel:
			continue
		remove_child(child)
		child.queue_free()
	entries = editable_tabs(spec.get("tabs", {}))
	_drive_source = spec.get("drive_source",{})
	_relationship_cards = spec.get("relationships", {}).duplicate()
	_relation_targets = spec.get("relation_targets", {}).duplicate()
	_relation_icons = spec.get("relation_icons", {}).duplicate()
	if not _relation_targets.is_empty():
		entries["Отношения"] = []
	if entries.is_empty():
		hide()
		return
	# Portrait opens Luna herself. Only actual HUD properties use the compact layout.
	var compact := bool(spec.get("compact",false)) or bool(spec.get("rift_preview",false)) or id in ["BACKPACK","HEALTH","MANA","STAMINA","MINIMAP","CLOCK","HOURGLASS","TIME_BUTTON","GRAVITY_GUN","GRAVITY_COMPASS","CAMERA","WAND_SLOT","PLAYER_CURSOR","GAME_FRAME"] or id.begins_with("BACKPACK_SLOT_") or id.begins_with("ITEM_") or id.begins_with("SPELL_")
	var lift := 0
	if compact:
		var fields: Array[Dictionary] = []
		for group in entries.values():
			fields.append_array(group)
		entries = {"Параметры":fields}
		lift = maxi(0, 184 - 29 * (fields.size() - 1))
	size = SIZE - Vector2(0, lift)
	queue_redraw()
	# Keep the original header and footer pixels. Remove only blank middle rows.
	_art_origin.texture = _cut(CHROME,Rect2(0,0,318,130)) if compact else CHROME
	_art_origin.size = Vector2(318,130) if compact else SIZE
	if compact:
		_texture(self,_cut(CHROME,Rect2(0,130+lift,318,280-lift)),Rect2(0,130,318,280-lift))
	var title := str(spec.get("title", target))
	var portrait := spec.get("portrait") as Texture2D
	if portrait == null and id in ["LUNA","PORTRAIT"]:
		portrait = VALUE_PORTRAIT
	if id == "BACKPACK":
		portrait = BAG_PORTRAIT
	elif id == "CLOCK":
		portrait=_parameter_icon("TIME")
	elif id == "HOURGLASS" and portrait==null:
		portrait=preload("res://assets/meadows_slice/ui/tools/showcase/hourglass.webp")
	elif id == "PLAYER_CURSOR":
		portrait=preload("res://assets/ui/cursor/prism.svg")
	elif id == "GAME_FRAME":
		portrait=preload("res://assets/meadows_slice/ui/desktop/game-frame-icon.svg")
	if portrait != null:
		var thumb := _texture(self,portrait,Rect2(32,34,41,38))
		thumb.name = "TargetPortrait"
		thumb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var title_text:=title.to_upper()
	var title_size:=12
	while title_size>8 and PIXEL.get_string_size(title_text,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x>168.:
		title_size-=1
	var title_label:=_label(self,Rect2(85,33,168,18),title_text,title_size)
	title_label.name="TargetTitle"
	_label(self,Rect2(85,51,162,10),str(spec.get("subtitle","")),8)
	var id_text:="ID: "+target.to_lower()
	var id_size:=8
	while id_size>6 and PIXEL.get_string_size(id_text,HORIZONTAL_ALIGNMENT_LEFT,-1,id_size).x>176.:id_size-=1
	_label(self,Rect2(85,63,176,11),id_text,id_size,MUTED)
	_hit(self,Rect2(261,33,29,30),"Закрыть",func(): dismissed.emit())
	_hit(self,Rect2(166,354-lift,124,29),"Сохранить",func(): submitted.emit(id,pending.duplicate()))
	if compact or id == "LUNA" or spec.get("hide_identity_actions",false):
		# The two icons are baked into the frame. Extend its blank footer strip.
		_texture(self, _cut(CHROME, Rect2(122,348,30,40)), Rect2(26,348-lift,91,40))
	else:
		var can_copy: bool = spec.get("can_copy", false)
		var can_delete: bool = spec.get("can_delete", false)
		_hit(self,Rect2(28,354-lift,40,29),"Копировать" if can_copy else "Копирование недоступно для этой цели",func(): copy_requested.emit(id)).disabled = not can_copy
		_hit(self,Rect2(73,354-lift,39,29),"Удалить" if can_delete else "Удаление недоступно для этой цели",func(): delete_requested.emit(id)).disabled = not can_delete
	tabs = null
	section = null
	_tab_tiles.clear()
	_slot_tabs.clear()
	if not compact and spec.get("omit_empty_tabs",false):
		_add_present_tabs()
	elif not compact:
		tabs = _texture(self,TAB_ART,Rect2(0,72,318,64))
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
	if not compact:
		section = _label(self,Rect2(29,130,260,16),"",8)
	var divider := ColorRect.new()
	divider.color = _echo_matte.lightened(.27) if echo_hue >= 0.0 else Color("#d1b3e4")
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(divider)
	_layout(divider,Rect2(29,87 if compact else 149,260,1))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_layout(_scroll,Rect2(30,94 if compact else 155,258,236-lift if compact else 175))
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation",3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(list)
	if not entries.is_empty():
		show_tab(str(entries.keys()[0]))
	show()
	place_near(near, screen_size)

func reject_value(key: String, reason: String) -> void:
	validation_error = reason
	var widget := controls.get(key) as Control
	if not is_instance_valid(widget):
		return
	var row := widget.get_parent() as Control
	row.modulate = Color("#ff738c")
	row.create_tween().tween_property(row, "modulate", Color.WHITE, .65)


func place_near(near: Vector2, screen_size: Vector2) -> void:
	place_around(Rect2(near,Vector2.ZERO),screen_size,[])

func place_around(target: Rect2, screen_size: Vector2, avoid: Array[Rect2]) -> void:
	# Port the cost order from placement36_reference.py, using viewport rects.
	var margin := Vector2(15,14)
	# canvas_items stretches *after* the window's logical layout. Compensate
	# here so bitmap tabs, thin panel borders and glyphs share the destination
	# pixel grid, instead of all being resampled at e.g. 0.8×. On a truly tiny
	# window still prioritize fitting the panel and its controls on screen.
	var raster := get_viewport().get_final_transform() if is_inside_tree() else Transform2D.IDENTITY
	var device := maxf(.01,raster.x.length())
	var integer_raster_scale := clampf(roundf(device),1.0,2.0)
	var nearest_native := integer_raster_scale/device
	var fit := minf((screen_size.x-2.0*margin.x)/size.x,(screen_size.y-2.0*margin.y)/size.y)
	scale = Vector2.ONE*maxf(.1,minf(nearest_native,fit))
	var dim := size*scale
	var edge := (screen_size-dim-margin).max(margin)
	var cy := target.get_center().y
	var ys: Array[float] = [cy-dim.y*.47,target.position.y-14.0,margin.y,edge.y]
	for obstacle in avoid:
		ys.append(obstacle.position.y-dim.y-6.0)
		ys.append(obstacle.end.y+6.0)
	var best := INF
	var candidates := [target.end.x+18.0, target.position.x-18.0-dim.x]
	if id == "BACKPACK":
		# Give a tall inventory another placement option beyond its right edge.
		for obstacle in avoid:
			if obstacle.position.x >= target.end.x and obstacle.end.x < screen_size.x * .5:
				var right := obstacle.end.x + 12.0
				if right <= edge.x and right not in candidates:
					candidates.append(right)
	for nominal: float in candidates:
		var x := clampf(nominal,margin.x,edge.x)
		for raw: float in ys:
			var y := clampf(raw,margin.y,edge.y)
			var r := Rect2(x,y,dim.x,dim.y)
			var cost := r.intersection(target).get_area()*100.0 + absf(nominal-x)*15.0 + absf(y+dim.y*.47-cy)
			for obstacle in avoid:
				cost += r.intersection(obstacle).get_area()*5.0
			if cost < best:
				best=cost
				position = raster.affine_inverse()*(raster*Vector2(x,y)).round()
	# Control snaps the logical position again before applying the viewport.
	# At 0.8x, every fifth logical pixel belongs to both grids.
	if get_viewport().gui_snap_controls_to_pixels and is_equal_approx(device,.8):
		var step := Vector2(5,5)
		position = position.snapped(step).clamp((margin/step).ceil()*step,(edge/step).floor()*step)

# Slice the existing tab art; nothing is redrawn or removed from the atlas.
# A late tool can still expose all six slots, including Appearance.
func _tab_tile(slot: int, selected: bool) -> AtlasTexture:
	var row := slot if selected else (slot + 3) % TAB_NAMES.size()
	return _cut(TAB_ART,Rect2(roundf(26.0 + 43.5 * slot),64.0 * row + 4,43,56))


func _add_present_tabs() -> void:
	for canonical: String in TAB_NAMES:
		var tab: String="Заклинания" if canonical=="Поведение" and entries.has("Заклинания") else canonical
		if canonical=="Облик" and entries.has("Профиль") and not entries.has("Облик"):tab="Профиль"
		if not entries.has(tab):
			continue
		var place := _slot_tabs.size()
		_slot_tabs.append(tab)
		var x := roundf(26.0 + 43.5 * place)
		var tile := _texture(self,_tab_tile(TAB_NAMES.find(canonical),false),Rect2(x,76,43,56))
		tile.name = "TabTile_" + str(place)
		_tab_tiles[tab] = tile
		var button := _hit(self,Rect2(x+2,88,37,35),tab,func(): show_tab(tab))
		button.name = "WandTab_" + str(place)


func show_tab(tab: String) -> void:
	if not entries.has(tab): return
	_clear_row_hover()
	_comment_rows.clear()
	_active_tab = tab
	var tab_index := maxi(0,_slot_tabs.find(tab))
	if tabs != null: tabs.texture = _cut(TAB_ART,Rect2(0,64*tab_index,318,64))
	for name: String in _tab_tiles:
		_tab_tiles[name].texture = _tab_tile(TAB_NAMES.find("Поведение" if name=="Заклинания" else ("Облик" if name=="Профиль" else name)),name == tab)
	if section != null: section.text = tab.to_upper()
	controls.clear()
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	if tab == "Отношения" and not _relation_targets.is_empty():
		_draw_relationship_cards()
		return
	var i := 0
	var fields: Array = entries[tab].duplicate()
	if tab == "Разум" and not _drive_source.is_empty():
		var ai_index := -1
		for field_index: int in fields.size():
			if fields[field_index]["id"] == "ai_enabled":
				ai_index = field_index
				break
		if ai_index >= 0:
			var ai_field: Dictionary = fields[ai_index]
			fields = fields.filter(func(field): return field["id"] != "control_source")
			if not pending.get("ai_enabled",ai_field["value"]):
				fields.insert(ai_index+1,_drive_source)
	for field: Dictionary in fields:
		var key: String = field["id"]
		var value: Variant = pending.get(key,field.get("value",false))
		var row := ColorRect.new()
		row.color = _echo_matte.darkened(.19 if i%2 else .24) if echo_hue >= 0.0 else Color("#482b6b" if i%2 else "#3a225b")
		row.custom_minimum_size = Vector2(244,26)
		row.clip_contents = true
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		list.add_child(row)
		row.set_meta("comment_field", "" if field.get("glitch",false) or field.get("kind","") in ["group","warning","hidden_code"] else field.get("comment_key",key))
		_comment_rows.append(row)
		var accent := Panel.new()
		accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		accent.add_theme_stylebox_override("panel", _row_focus_style)
		row.add_child(accent)
		accent.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		accent.hide()
		row.set_meta("hover_accent", accent)

		var caption := str(field["label"] if field.has("caption_ru") else APPROVED_LABELS.get(key.to_lower(),field.get("label",key))).to_upper()
		var field_label := _label(row,ROW_LABEL_BOUNDS,caption,ROW_LABEL_PT)
		field_label.add_theme_font_override("font",preload("res://assets/meadows_slice/ui/font/CodeMono.ttf") if field.get("glitch",false) else _row_font)
		field_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.set_meta("caption", field_label)
		row.set_meta("latin_caption", caption)
		row.set_meta("russian_caption", str(field.get("caption_ru",RUSSIAN_LABELS.get(key.to_lower(),field.get("display_name",caption)))).to_upper())
		_set_row_caption(row,false)
		var icon := _parameter_icon(key)
		if icon != null:
			var glyph := _texture(row,SmallArt.sampling_texture(icon),Rect2(2,1,24,24))
			glyph.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			if echo_hue >= 0.0:glyph.material = _echo_detail_material
		var kind: String = field.get("kind","")
		if kind == "group":
			row.custom_minimum_size.y=24
			_layout(field_label,Rect2(8,0,228,24))
			field_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			field_label.add_theme_color_override("font_color",Color("#e2ccff"))
		elif kind == "warning":
			row.custom_minimum_size.y=50
			field_label.hide()
			var badge:=Polygon2D.new()
			badge.polygon=PackedVector2Array([Vector2(12,5),Vector2(4,20),Vector2(20,20)])
			badge.color=Color("#ef7884")
			row.add_child(badge)
			var note:=_label(row,Rect2(25,2,214,46),str(field.label)+"\n"+str(value),10,Color("#fff0f2"))
			note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			note.set_meta("warning_notice",true)
		elif kind == "hidden_code":
			field_label.hide()
			var input := LineEdit.new()
			input.name="HiddenAssignment"
			input.text=str(value)
			input.add_theme_font_override("font",preload("res://assets/meadows_slice/ui/font/CodeMono.ttf"))
			input.add_theme_font_size_override("font_size",10)
			input.add_theme_color_override("font_color",Color("#d5e9ff"))
			input.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			row.add_child(input)
			_layout(input,Rect2(8,1,228,24))
			input.text_changed.connect(func(new_text: String):
				pending.erase(str(field.get("code_for","")))
				pending[key]=new_text)
			controls[key]=input
		elif kind == "address":
			row.custom_minimum_size.y=50
			var input:=LineEdit.new()
			input.name="LocationAddress"
			input.text=str(value)
			input.max_length=96
			input.select_all_on_focus=true
			input.expand_to_text_length=false
			input.clip_contents=true
			input.add_theme_constant_override("minimum_character_width",1)
			input.add_theme_font_override("font",preload("res://assets/meadows_slice/ui/font/CodeMono.ttf"))
			input.add_theme_font_size_override("font_size",11)
			input.add_theme_color_override("font_color",Color("#f9eafb"))
			input.add_theme_stylebox_override("normal",_relation_skin(Color("#35204f"),Color("#a389ca")))
			input.tooltip_text=str(value)
			row.add_child(input)
			_layout(input,Rect2(8,25,236,23))
			input.text_changed.connect(func(new_text:String):
				input.tooltip_text=new_text
				pending[key]=new_text)
			controls[key]=input
		elif kind == "time":
			var input := LineEdit.new()
			input.name = "ClockTime"
			input.text = str(value)
			input.max_length = 5
			input.alignment = HORIZONTAL_ALIGNMENT_CENTER
			input.add_theme_font_override("font",_row_font)
			input.add_theme_font_size_override("font_size",12)
			input.add_theme_color_override("font_color",Color("#f9eafb"))
			input.add_theme_stylebox_override("normal",_relation_skin(Color("#35204f"),Color("#a389ca")))
			row.add_child(input)
			_layout(input,Rect2(134,1,110,24))
			input.text_changed.connect(func(new_text: String):pending[key]=new_text)
			controls[key]=input
		elif kind == "bool":
			_add_switch(row,key,bool(value))
		elif kind in ["enum","color"]:
			var drop := OptionButton.new()
			for i_opt in field.get("choices",[]).size():
				var opt: Dictionary = field["choices"][i_opt]
				drop.add_item(opt.get("name",str(opt["value"])))
				drop.set_item_metadata(i_opt,opt["value"])
				drop.set_item_disabled(i_opt,opt.get("disabled",false))
				if opt["value"] == value: drop.select(i_opt)
			if field.has("focus_target"):
				drop.item_selected.connect(func(idx: int):
					pending[key] = drop.get_item_metadata(idx)
					if pending[key] not in ["FOLLOW","CHASE","ATTACK","FLEE"]:
						pending.erase("target_group")
					show_tab.call_deferred(tab))
			else:
				drop.item_selected.connect(func(idx: int):
					pending.erase(key+"_CODE")
					pending[key] = drop.get_item_metadata(idx))
			_choice_dropdown(drop)
			# Give the selected value the same readable weight as a relation card.
			field_label.size.x = 101
			_set_row_caption(row,false)
			row.add_child(drop)
			_layout(drop,Rect2(134,1,110,24))
			controls[key] = drop
			if field.has("focus_target") and value in ["FOLLOW","CHASE","ATTACK","FLEE"]:
				_focus_target_control(field["focus_target"],str(value))
		else:
			var extra := 28 if key == "SLOT_CAPACITY" else 0
			var decimal_room := 8 if kind == "float" else 0
			var shift := extra + decimal_room
			field_label.size.x -= shift + 12
			if key == "REVERSE_PULL_THRESHOLD": _set_row_caption(row,false)
			if extra > 0:
				field_label.add_theme_font_size_override("font_size", 8)
			var arcade: Dictionary = field.get("arcade",{})
			var slider := HSlider.new()
			slider.min_value = field.get("min",0) if arcade.is_empty() else arcade["lo"]
			slider.max_value = field.get("max",100) if arcade.is_empty() else arcade.get("rail_end",arcade["end"])
			slider.step = maxf(.01,field.get("step",1.0)) if arcade.is_empty() else ArcadeDial.STEP
			slider.exp_edit = key == "mass" or arcade.has("giant") # Ordinary values stay easy to reach.
			var dial_input: Variant = pending.get(key, field.get("dial", value))
			var shown: float = float(value) if arcade.is_empty() else ArcadeDial.numeric(dial_input)
			slider.value = shown if is_finite(shown) else slider.min_value
			_texture(row,TRACK,Rect2(159-shift,10,41,7))
			var progress := ColorRect.new()
			progress.color = Color("#f8f8fb")
			progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(progress)
			var update_progress := func(_v: float):
				_layout(progress,Rect2(161-shift,12,37.0 * slider.ratio,2))
			update_progress.call(slider.value)
			for style in ["slider","grabber_area","grabber_area_highlight"]:
				slider.add_theme_stylebox_override(style,StyleBoxEmpty.new())
			for state in ["grabber","grabber_highlight","grabber_disabled"]:
				slider.add_theme_icon_override(state,_cut(KNOB, Rect2(5,6,15,15)))
			if echo_hue>=0.0:slider.material=_echo_detail_material
			row.add_child(slider)
			_layout(slider,Rect2(158-shift,2,43,22))
			if kind == "float":
				slider.add_child(PRECISION_GRIP.new())
			var box := LineEdit.new()
			box.name = "ValueInput"
			box.add_theme_constant_override("minimum_character_width", 1)
			box.text = field.get("decimal",_format_value(slider.value,kind)) if arcade.is_empty() \
				else ArcadeDial.display(dial_input if is_finite(shown) else field["dial"])
			box.select_all_on_focus = not arcade.is_empty()
			box.alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_theme_font_override("font",_row_font if kind == "float" else PIXEL)
			box.add_theme_font_size_override("font_size",9)
			if echo_hue>=0.0:
				box.add_theme_color_override("font_color",Color.WHITE)
				box.add_theme_color_override("font_uneditable_color",Color.WHITE)
			# Leave the full frame visible. Focus, caret and long input stay inside it.
			var frame := _texture(row, NUM_FRAME, Rect2(202-shift,2,41+shift,22))
			frame.name = "ValueFrame"
			box.expand_to_text_length = false
			box.clip_contents = true
			for state in ["normal", "focus", "read_only"]:
				box.add_theme_stylebox_override(state, StyleBoxEmpty.new())
			row.add_child(box)
			_layout(box,Rect2(206-shift,5,33+shift,16))
			var fit_decimal := func():
				if kind == "float":
					var font := _dial_long_font if not arcade.is_empty() and box.text.length() >= 6 else _row_font
					var pt := 9
					while pt > 6 and font.get_string_size(box.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x > box.size.x - 2:
						pt -= 1
					box.add_theme_font_override("font",font)
					box.add_theme_font_size_override("font_size",pt)
					box.tooltip_text = box.text if font.get_string_size(box.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x > box.size.x - 2 else ""
			fit_decimal.call()
			slider.value_changed.connect(func(v: float):
				pending[key] = roundi(v) if kind == "int" else v
				box.text = _format_value(v,kind) if arcade.is_empty() else ArcadeDial.format(v)
				fit_decimal.call()
				update_progress.call(v))
			box.text_changed.connect(func(new_text: String):
				fit_decimal.call()
				if not arcade.is_empty():
					var number := ArcadeDial.numeric(new_text)
					pending[key] = ArcadeDial.canonical(new_text)
					if is_finite(number):
						slider.set_value_no_signal(number)
						update_progress.call(number)
				elif key == "SLOT_CAPACITY":
					pending[key] = new_text if new_text.is_valid_int() else null
					if pending[key] != null:
						slider.set_value_no_signal(Hud.visible_slots(new_text))
						update_progress.call(slider.value)
				elif field.get("strict_integer",false):
					# Preserve malformed/fractional text as invalid, instead of
					# silently rounding the physical HUD resource on Save.
					pending[key]=new_text.to_int() if new_text.is_valid_int() else null
					if pending[key]!=null:slider.set_value_no_signal(pending[key]);update_progress.call(slider.value)
				elif new_text.is_valid_float():
					var n := new_text.to_float()
					pending[key] = roundi(n) if kind=="int" else n
					slider.set_value_no_signal(n)
					update_progress.call(n))
			if not arcade.is_empty():
				box.focus_exited.connect(func():
					if pending.has(key) and is_finite(ArcadeDial.numeric(pending[key])):
						box.text = ArcadeDial.display(pending[key])
						fit_decimal.call())
			controls[key] = slider
		i += 1

func _focus_target_control(field: Dictionary, mode: String) -> void:
	var row := Panel.new()
	row.custom_minimum_size = Vector2(244,26)
	row.add_theme_stylebox_override("panel",_relation_skin(Color("#422b59"),Color("#674680")))
	list.add_child(row)
	_label(row,Rect2(34,0,110,26),{"FOLLOW":"За кем","CHASE":"Кого","ATTACK":"Кого","FLEE":"От кого"}[mode],9)
	var drop := OptionButton.new()
	_choice_dropdown(drop)
	for option: Dictionary in field["choices"]:
		var id: String = option["value"]
		var index := drop.item_count
		drop.add_item(str({"LUNA":"Луна","ANY":"Любой","TREE":"Дерево","FRIDGE":"Холодильник"}.get(id,id)))
		drop.set_item_metadata(index,id)
		if pending.get("target_group",field["value"]) == id:
			drop.select(index)
	drop.item_selected.connect(func(index: int):pending["target_group"] = drop.get_item_metadata(index))
	row.add_child(drop)
	_layout(drop,Rect2(134,2,110,22))
	controls["target_group"] = drop
	_register_comment_only(row,"target_group")


func _choice_dropdown(drop: OptionButton) -> void:
	drop.fit_to_longest_item = false
	drop.clip_text = true
	_relation_button(drop,8)
	drop.add_theme_font_override("font",_row_font)
	_relation_popup(drop.get_popup())


func _relation_skin(fill: Color, edge: Color) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = fill
	skin.border_color = edge
	skin.set_corner_radius_all(7)
	skin.set_border_width_all(1)
	skin.content_margin_left = 7
	skin.content_margin_right = 7
	return skin


func _relation_button(button: Button, size_pt: int) -> void:
	button.add_theme_font_override("font", PIXEL)
	button.add_theme_font_size_override("font_size", size_pt)
	button.add_theme_color_override("font_color", INK)
	for state in ["normal","hover","pressed"]:
		button.add_theme_stylebox_override(state,_relation_skin(
			Color("#38224f") if state == "normal" else Color("#5c3a78"), Color("#8f68a6")))


func _relation_popup(popup: PopupMenu) -> void:
	popup.add_theme_font_override("font", PIXEL)
	popup.add_theme_font_size_override("font_size", 9)
	popup.add_theme_color_override("font_color", INK)
	popup.add_theme_stylebox_override("panel", _relation_skin(Color("#36214b"),Color("#9c77bd")))
	popup.add_theme_stylebox_override("hover", _relation_skin(Color("#664083"),Color("#694689")))


func _stage_relations() -> void:
	pending["relationship_cards"] = _relationship_cards.duplicate()


func _draw_relationship_cards() -> void:
	for key: String in _relationship_cards:
		var row := Panel.new()
		row.name = "Relation_" + key
		row.custom_minimum_size = Vector2(244,36)
		row.add_theme_stylebox_override("panel",_relation_skin(Color("#492c64"),Color("#8961a5")))
		list.add_child(row)
		var icon := _relation_icons.get(key) as Texture2D
		if icon != null:
			var thumb := _texture(row,SmallArt.sampling_texture(icon),Rect2(7,5,26,26))
			thumb.name = "RelationIcon"
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			thumb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var left := 34.0 if icon != null else 10.0
		var caption := str(_relation_targets.get(key,key))
		var space := 91.0-left
		var label := _label(row,Rect2(left,0,space,36),caption,8)
		if PIXEL.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,8).x > space:
			label.add_theme_font_override("font",_row_font)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.tooltip_text = caption
		var relation := OptionButton.new()
		relation.name = "RelationValue"
		_choice_dropdown(relation)
		var codes := RELATION_LABELS.keys()
		if _relationship_cards[key] == "LOVE":
			codes.append("LOVE") # Existing old-save disposition stays until edited.
		for index: int in codes.size():
			var code: String = codes[index]
			relation.add_item(RELATION_LABELS.get(code,"Любовь"))
			if code == _relationship_cards[key]:
				relation.select(index)
		relation.item_selected.connect(func(index: int):
			_relationship_cards[key] = codes[index]
			_stage_relations())
		row.add_child(relation)
		_layout(relation,Rect2(93,5,123,26))
		var remove := Button.new()
		remove.name = "RelationRemove"
		remove.text = "×"
		remove.tooltip_text = "Удалить"
		_relation_button(remove,9)
		remove.add_theme_stylebox_override("hover",_relation_skin(Color("#9b4168"),Color("#ee94ba")))
		row.add_child(remove)
		_layout(remove,Rect2(222,7,23,22))
		remove.pressed.connect(func():
			_relationship_cards.erase(key)
			_stage_relations()
			show_tab("Отношения"))
		_register_comment_only(row,"luna_relation")
	var unused: Array[String] = []
	for key: String in _relation_targets:
		if not _relationship_cards.has(key):
			unused.append(key)
	if unused.is_empty():
		return
	var add := MenuButton.new()
	add.name = "RelationAdd"
	add.text = "+"
	add.tooltip_text = "Добавить отношение"
	add.custom_minimum_size = Vector2(30,27)
	add.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_relation_button(add,10)
	var menu := add.get_popup()
	_relation_popup(menu)
	menu.add_theme_constant_override("icon_max_width",20)
	for key: String in unused:
		var icon := _relation_icons.get(key) as Texture2D
		if icon != null:
			menu.add_icon_item(icon,str(_relation_targets[key]))
		else:
			menu.add_item(str(_relation_targets[key]))
	menu.index_pressed.connect(func(index: int):
		_relationship_cards[unused[index]] = "NEUTRAL"
		_stage_relations()
		show_tab.call_deferred("Отношения"))
	list.add_child(add)


func _add_switch(row: Control, key: String, value: bool) -> void:
	var sw := CheckButton.new()
	sw.flat = true
	for n in ["normal","hover","pressed","disabled","focus"]:
		sw.add_theme_stylebox_override(n,StyleBoxEmpty.new())
	for n in ["checked","unchecked","checked_disabled","unchecked_disabled"]:
		sw.add_theme_icon_override(n,ImageTexture.create_from_image(Image.create_empty(1,1,false,Image.FORMAT_RGBA8)))
	sw.button_pressed = value
	row.add_child(sw)
	_layout(sw,Rect2(192,0,52,26))
	var picture := _texture(row,_switch_skin(value),Rect2(192,0,52,26))
	sw.toggled.connect(func(on: bool):
		pending.erase(key+"_CODE")
		pending[key] = on
		picture.texture = _switch_skin(on)
		if key == "ai_enabled" and not _drive_source.is_empty():
			if on:
				pending.erase("control_source")
			show_tab.call_deferred("Разум"))
	controls[key] = sw


func _parameter_icon(key: String) -> Texture2D:
	var canonical := key.to_lower()
	var slot := PARAMETER_ICON_KEYS.find(PARAMETER_ICON_ALIASES.get(canonical,canonical))
	if slot < 0:
		return null
	if not _parameter_icons.has(slot):
		_parameter_icons[slot] = _cut(PARAMETER_ART,Rect2(64*(slot%8),64*floori(float(slot)/8.0),64,64))
	return _parameter_icons[slot]


func _create_comment_panel() -> void:
	_comment_panel = Panel.new()
	_comment_panel.size = COMMENT_SIZE
	_comment_panel.z_index = 12
	_comment_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := StyleBoxFlat.new()
	card.bg_color = Color("#33204e")
	card.border_color = Color("#ca8cfa")
	card.set_border_width_all(1)
	card.set_corner_radius_all(8)
	card.shadow_color = Color("#180c2930")
	card.shadow_size = 8
	card.shadow_offset = Vector2(0,2)
	_comment_default_style=card
	_comment_panel.add_theme_stylebox_override("panel",card)
	add_child(_comment_panel)
	_comment_face = _texture(_comment_panel,COMMENT_LUNA,Rect2(9,15,COMMENT_PORTRAIT_EDGE,COMMENT_PORTRAIT_EDGE))
	_comment_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_comment_face.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_comment_name = _label(_comment_panel,Rect2(COMMENT_BODY_LEFT,9,159,16),"ЛУНА",10,Color("#e7b1ff"))
	_comment_line = _label(_comment_panel,Rect2(COMMENT_BODY_LEFT,29,159,50),"",10)
	_comment_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_comment_line.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_comment_panel.hide()


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	if _reaction_remaining>0.:
		_reaction_remaining=maxf(0.,_reaction_remaining-dt)
		if _reaction_remaining<=0.:_clear_comment()
		return
	_step_comment_hover(get_viewport().get_mouse_position(), dt,
		get_window().has_focus() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))


func _clear_comment() -> void:
	_reaction_remaining=0.
	_comment_key = ""
	_comment_timer = 0.0
	if is_instance_valid(_comment_fade):
		_comment_fade.kill()
	if is_instance_valid(_comment_panel):
		_comment_panel.hide()


func _set_row_caption(row: Control, translated: bool) -> void:
	var label := row.get_meta("caption") as Label
	var words := str(row.get_meta("russian_caption" if translated else "latin_caption"))
	var points := ROW_LABEL_PT
	while points > 7 and _row_font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x > label.size.x:
		points -= 1
	label.add_theme_font_size_override("font_size",points)
	label.text = words
	label.modulate.a = 1.0


func _register_comment_only(row:Control,key:String)->void:
	if echo_hue>=0.0:return
	# These controls already have a localized caption or a species portrait;
	# keep their layout and text, but let the same hover thought visit them.
	row.set_meta("comment_field",key)
	var accent:=Panel.new()
	accent.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var edge:=_row_focus_style.duplicate() as StyleBoxFlat
	edge.bg_color=Color.TRANSPARENT
	accent.add_theme_stylebox_override("panel",edge)
	row.add_child(accent)
	accent.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	accent.hide()
	row.set_meta("hover_accent",accent)
	_comment_rows.append(row)


func _set_row_hover(row: Control) -> void:
	if _hover_row == row:
		return
	if is_instance_valid(_caption_tween):
		_caption_tween.kill()
	if is_instance_valid(_hover_row):
		(_hover_row.get_meta("hover_accent") as Panel).hide()
		if _hover_row.has_meta("caption"):_set_row_caption(_hover_row,false)
	_hover_row = row
	if is_instance_valid(_hover_row):
		(_hover_row.get_meta("hover_accent") as Panel).show()
		if not _hover_row.has_meta("caption"):return
		_set_row_caption(_hover_row,true)
		var label := _hover_row.get_meta("caption") as Label
		label.modulate.a = .62
		_caption_tween = create_tween()
		_caption_tween.tween_property(label,"modulate:a",1.0,.13)


func _clear_row_hover() -> void:
	_set_row_hover(null)
	_clear_comment()


func _step_comment_hover(at: Vector2, dt: float, enabled: bool) -> void:
	if not enabled or modulate.a < .95 or not is_instance_valid(_scroll) \
			or not _scroll.get_global_rect().has_point(at):
		_clear_row_hover()
		return
	var row: Control
	for candidate in _comment_rows:
		if candidate.get_global_rect().has_point(at):
			row = candidate
			break
	if row == null:
		_clear_row_hover()
		return
	var changed := _hover_row != row
	_set_row_hover(row)
	var key := str(row.get_meta("comment_field"))
	var line := Comments.line_for(_comment_speaker,id,key)
	if line.is_empty():
		_clear_comment()
		return
	if key != _comment_key or changed:
		_clear_comment()
		_comment_key = key
	_comment_timer += dt
	if _comment_timer < COMMENT_DELAY:
		return
	_present_comment(row.get_global_rect(),"Луна" if _comment_speaker=="luna" else _comment_speaker,_comment_portrait,line)

func show_named_reaction(speaker:String,portrait:Texture2D,line:String)->void:
	_clear_row_hover()
	_reaction_remaining=3.0
	var rect:=get_global_rect()
	var anchor:=Rect2(rect.end-Vector2(70.,30.)*scale,Vector2(70.,30.)*scale)
	_present_comment(anchor,speaker,portrait,line)

# A simulation-aware character can dismiss the actual editor but finish
# their existing line. The card is just a noninteractive HUD sibling,
# not a second editor, pause, warning modal, or saved world state.
func show_detached_named_reaction(speaker:String,portrait:Texture2D,line:String)->void:
	_clear_detached_reaction()
	show_named_reaction(speaker,portrait,line)
	var origin:=_comment_panel.get_global_rect().position
	var size_scale:=scale
	_detached_reaction=_comment_panel.duplicate(0) as Panel
	get_parent().add_child(_detached_reaction)
	_detached_reaction.global_position=origin
	_detached_reaction.scale=size_scale
	_detached_reaction.modulate.a=0.
	_detached_reaction.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child:Node in _detached_reaction.get_children():
		if child is Control:child.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_detached_reaction.show()
	_detached_fade=create_tween()
	_detached_fade.tween_property(_detached_reaction,"modulate:a",1.,.12)
	_detached_fade.tween_interval(2.65)
	_detached_fade.tween_property(_detached_reaction,"modulate:a",0.,.20)
	_detached_fade.tween_callback(_clear_detached_reaction)

func _clear_detached_reaction()->void:
	if is_instance_valid(_detached_fade):
		_detached_fade.kill()
		_detached_fade=null
	if is_instance_valid(_detached_reaction):
		_detached_reaction.hide()
		_detached_reaction.queue_free()
		_detached_reaction=null

func _present_comment(anchor:Rect2,speaker:String,portrait:Texture2D,line:String)->void:
	var bounds := _comment_bounds(anchor, get_global_rect(), get_viewport_rect().size,
		COMMENT_SIZE * scale, comment_avoid, line)
	_comment_panel.position = ((bounds.position - get_global_rect().position) / scale).round()
	_comment_panel.size = (bounds.size / scale).floor()
	var compact := _comment_panel.size.x < COMMENT_SIZE.x - 1.0
	if compact:
		_layout(_comment_face,Rect2(9,5,COMMENT_PORTRAIT_EDGE,COMMENT_PORTRAIT_EDGE))
		_layout(_comment_name,Rect2(COMMENT_BODY_LEFT,20,_comment_panel.size.x-COMMENT_BODY_LEFT-11.0,17))
		_layout(_comment_line,Rect2(11,COMMENT_BODY_TOP_COMPACT,_comment_panel.size.x-22,_comment_panel.size.y-COMMENT_BODY_TOP_COMPACT-9.0))
	else:
		_layout(_comment_face,Rect2(9,15,COMMENT_PORTRAIT_EDGE,COMMENT_PORTRAIT_EDGE))
		_layout(_comment_name,Rect2(COMMENT_BODY_LEFT,9,_comment_panel.size.x-COMMENT_BODY_LEFT-11.0,16))
		_layout(_comment_line,Rect2(COMMENT_BODY_LEFT,29,_comment_panel.size.x-COMMENT_BODY_LEFT-11.0,_comment_panel.size.y-38))
	if _comment_panel.visible:
		return
	# Reactions keep their compact nonmodal layout. Give the named speaker
	# the same palette as their large dialogue, without recoloring the hack
	# editor itself or changing Luna's approved ordinary comment.
	var card:=_comment_default_style.duplicate() as StyleBoxFlat
	var ink:=Color("#e7b1ff")
	for id:String in DialoguePortraits.NAMES:
		if id!="LUNA" and DialoguePortraits.NAMES[id]==speaker:
			var palette:Array=DialoguePortraits.COLORS[id]
			card.bg_color=Color(palette[0])
			card.border_color=Color(palette[1])
			ink=card.border_color
			break
	_comment_panel.add_theme_stylebox_override("panel",card)
	_comment_name.add_theme_color_override("font_color",ink)
	_comment_face.texture = portrait if portrait != null else COMMENT_LUNA
	var native_sticker := _comment_face.texture.get_size() == Vector2.ONE * COMMENT_PORTRAIT_EDGE
	_comment_face.material = _tab_material if _comment_face.texture == COMMENT_LUNA else null
	_comment_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if native_sticker else CanvasItem.TEXTURE_FILTER_LINEAR
	_comment_face.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED if native_sticker else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_comment_name.text = speaker.to_upper()
	_comment_line.text = line
	_comment_panel.modulate.a = 0.0
	_comment_panel.show()
	_comment_fade = create_tween()
	_comment_fade.tween_property(_comment_panel,"modulate:a",1.0,.12)


static func _comment_bounds(row: Rect2, editor: Rect2, viewport: Vector2, dim: Vector2,
		avoid: Array[Rect2] = [], line: String = "") -> Rect2:
	var margin := Vector2.ONE * 10.0
	var factor := dim.x / COMMENT_SIZE.x
	var best := INF
	var result := Rect2(margin,dim)
	var spots: Array[Rect2] = []
	# A slightly narrower card by the row is better than a full-width one
	# across Luna's sprite or at the bottom of the scene.
	for right: bool in [true,false]:
		var available := viewport.x - editor.end.x - 20.0 if right else editor.position.x - 20.0
		if available < 164.0 * factor:
			continue
		var face := Vector2(minf(dim.x,available),dim.y)
		var compact := face.x < dim.x - 1.0
		var text_width := face.x / factor - (22.0 if compact else COMMENT_BODY_LEFT + 11.0)
		var text_height := PIXEL.get_multiline_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,text_width,10).y
		face.y = maxf(face.y, ceilf((text_height * 1.31 + (COMMENT_BODY_TOP_COMPACT + 16.0 if compact else 44.0)) * factor))
		var x := editor.end.x + 5.0 if right else editor.position.x - face.x - 5.0
		var top := editor.position.y
		var bottom := maxf(top,editor.end.y - face.y)
		var heights := [row.get_center().y - face.y * .5,top,bottom]
		for obstacle in avoid:
			heights.append(obstacle.position.y - face.y - 5.0)
			heights.append(obstacle.end.y + 5.0)
		for y in heights:
			spots.append(Rect2(Vector2(x,clampf(y,top,bottom)),face))
	if spots.is_empty():
		spots.append(Rect2(Vector2(row.end.x - dim.x,row.end.y + 8.0),dim))
		spots.append(Rect2(Vector2(row.end.x - dim.x,row.position.y - dim.y - 8.0),dim))
	for spot in spots:
		var cap := (viewport - spot.size - margin).max(margin)
		var anchor := spot.position.clamp(margin,cap).floor()
		var bubble := Rect2(anchor,spot.size)
		var cost := bubble.intersection(row).get_area() * 40.0
		cost += bubble.get_center().distance_to(row.get_center()) + (dim.x - spot.size.x) * .35
		for rect in avoid:
			cost += bubble.intersection(rect).get_area() * 4.0
		if cost < best:
			best = cost
			result = bubble
	return result


func _format_value(v: float, kind: String) -> String:
	return str(roundi(v)) if kind == "int" else "%.2f" % v

func _switch_skin(on: bool) -> AtlasTexture:
	return _cut(SWITCHES,Rect2(25,85 if on else 14,52,26))
