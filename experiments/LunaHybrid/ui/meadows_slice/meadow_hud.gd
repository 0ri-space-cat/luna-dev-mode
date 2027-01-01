extends Control
## Artwork is independent of state. All coordinates here are logical HUD pixels.
signal picked(target: String)
const ROOT := "res://assets/meadows_slice/ui/"
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const INK := Color("#3d255e")
# Two strokes and a quiet, independent shadow, like the approved minimap.
const STICKER_INK := Color("#3f154e")
const STICKER_SHADOW_TINT := Color(1.0, 1.0, 1.0, .72)
const STICKER_MATTE_PAD := 6.0
const STICKER_MATTE_ROOT := "res://assets/meadows_slice/ui/sticker_mattes/"
const BAG_MATTE_CLOSED = preload("res://assets/meadows_slice/ui/sticker_mattes/backpack_closed.png")
const BAG_MATTE_OPEN = preload("res://assets/meadows_slice/ui/sticker_mattes/backpack_open.png")
const BAG_COLUMNS := 6
const BAG_MAX := BAG_COLUMNS * 10
const SLOT_CARD_SIDE := 60.0
const SLOT_CARD := Rect2(-30, -30, SLOT_CARD_SIDE, SLOT_CARD_SIDE)

const TOOL_FROM_CORNER := Vector2(79, 73)
const TOOL_ICON_RADIUS := 65.0
const SPELL_RADIUS := 19.0
# Visual only: enlarge the whole spell sticker, not its click zone or position.
const SPELL_VISUAL_SCALE := 1.075
const SPELL_REACH := 102.0
const SPELL_FIRST_ANGLE := -113.0
const SPELL_ANGLE_STEP := -25.0
# Approved tool treatment 04: translucent lilac glass plus two distinct colored arcs.
const TOOL_HALO_GLASS := Color("#ead9f8d3")
const TOOL_HALO_LILAC := Color("#dda8ff")
const TOOL_HALO_CYAN := Color("#82dce9")
# The holder is the same translucent glass in the HUD and favorite wheel.
# Only its material is tinted, never the approved illustrated icon.
const TOOL_GLASS_BY_ID := {
	"wand":"#ead9f8","prism":"#b9dfff","gravity-gun":"#9ebcf9",
	"portal-gun":"#b4eaf3","compass":"#d6befb","camera":"#d4b0ef",
	"laptop":"#ffc0df","hourglass":"#ffdcac","time-button":"#ffb4c6",
	"mia-lab":"#b9d8f6","catalog":"#a8e8ec","luna-door":"#c4b1f8",
	"tamagotchi":"#ffe195","tamagotchi-care":"#fada88",
	"bestiary":"#e9d8ac","stamp":"#b3e8ec","flute":"#c7c8fa",
	"scanner":"#a5e5f5","remote":"#fac1d4","lantern":"#ffe2a8",
}
static func tool_glass(id: String) -> Color:
	if id.is_empty() or not TOOL_GLASS_BY_ID.has(id):return TOOL_HALO_GLASS
	return Color(Color(TOOL_GLASS_BY_ID[id]).lerp(Color.WHITE,.08),.92)

const WAND_FOREGROUND = preload("res://assets/meadows_slice/ui/tools/art/wand.webp")
const PRISM_FOREGROUND = preload("res://assets/meadows_slice/ui/tools/art/prism.webp")
const DESIGN := Vector2(1280, 720)
# The texture is a decorative illustration, not a projected collision plate.
# Map playable ground to the illustrated clearing, separate from the silhouettes.
const MAP_FIELD := Rect2(16,126,1252,560)
const MAP_CLEARING := Rect2(.23,.49,.59,.31)
const LAKE_GEOMETRY=preload("res://scripts/meadows/meadow_lake_geometry.gd")
# Registered against the illustrated sticker's actual curved shoreline.
# Full room UVs and live world coordinates stay independent of camera zoom.
const LAKE_MAP_AREA:=Rect2(.025,.035,.95,.93)
const SmallArt = preload("res://scripts/meadows/meadow_small_art.gd")
const NATIVE_ICON_SAMPLER=preload("res://assets/meadows_slice/fx/native_icon_sampling.gdshader")
var _native_icon_layer:=Node2D.new()
var _native_badge_layer:=Node2D.new()
var _native_drag_layer:=Node2D.new()
var _native_icon_calls:Array[Dictionary]=[]
var _native_badge_calls:Array[Dictionary]=[]
var _native_drag_calls:Array[Dictionary]=[]
var rift_icon_calls:Array[Dictionary]=[]
var _native_icon_transform:=Transform2D.IDENTITY
const RadialValue = preload("res://ui/meadows_slice/meadow_radial_value.gd")
const ToolShowcase = preload("res://scripts/meadows/meadow_tool_showcase.gd")
const WHEEL_PAGE_SIZE := 8
const FAVORITE_RING_RADIUS := 128.0
# Long diagonal silhouettes need more inset than square-ish artifacts.
const WAND_ICON_TO_RADIUS := 1.70
const PRISM_ICON_TO_RADIUS := 1.48
const CATALOG_BOUNDS := Rect2(364, 100, 552, 520)
const CATALOG_HUB := Vector2(42, 30)
const CATALOG_NAMES := {
	"remote":"Пульт",
	"prism":"Призма", "gravity-gun":"Гравипушка", "portal-gun":"Портал-ган",
	"compass":"Грави-компас", "camera":"Камера", "laptop":"Ноутбук",
	"hourglass":"Песочные\nчасы", "time-button":"Кнопка\nвремени", "mia-lab":"Лаборатория",
	"catalog":"Каталог", "luna-door":"Дверь",
	"tamagotchi":"Покебол", "tamagotchi-care":"Тамагочи", "bestiary":"Бестиарий", "stamp":"Штамп", "flute":"Флейта", "scanner":"Сканер",
}
# Same item/abilities for every profile; approved names and art are presentation only.
const WAND_PRESENTATION := {
	"LUNA": {"label":"Палочка Луны", "art":WAND_FOREGROUND},
}
const SELECT_GLOW := Color("#d582ff")
const SELECT_CORE := Color("#fff1ff")
const ITEM_ART := {"": "", "HEALTH_POTION":"potion","MAP":"map","DONUT":"donut"}
# Same order as the four existing spell IDs; vectors are HUD-only.
const SPELL_ART: Array[Texture2D] = [
	preload("res://assets/meadows_slice/ui/spells/fire.svg"),
	preload("res://assets/meadows_slice/ui/spells/ice.svg"),
	preload("res://assets/meadows_slice/ui/spells/lightning.svg"),
	preload("res://assets/meadows_slice/ui/spells/wind.svg"),
	preload("res://assets/meadows_slice/ui/spells/signal.svg"),
	preload("res://assets/meadows_slice/ui/spells/love.svg"),
	preload("res://assets/meadows_slice/ui/spells/earth.svg"),
	preload("res://assets/meadows_slice/ui/spells/water.svg"),
	preload("res://assets/meadows_slice/ui/spells/flora.svg"),
]
const SPELL_COUNT := 4
const CLOCK_SIZE := Vector2(110.0, 34.0)
const CLOCK_TEXT_BASELINE := 24.0
const DIARY_ART = preload("res://assets/meadows_slice/ui/diary/luna-diary-lilac-ribbon.webp")
const DIARY_SIZE := Vector2(110.2, 106.4)
const HOVER_SCALE := 1.06
const HOVER_RESPONSE := 20.0
const HOVER_IDS: Array[String] = ["BACKPACK", "LUNA_DIARY", "WAND_SLOT", "SPELL_0", "SPELL_1", "SPELL_2", "SPELL_3"]
const CLOCK_TEXT_SIZE := 21
const CLOCK_TEXT_X_SCALE := .86
const MAP_PLAYER_WIDTH := 36.0
const MAP_ENTITY_WIDTH := 23.0
const RESOURCE_COLORS := [Color("#fa67d3"), Color("#50e3ff"), Color("#ffd15f")]
const RESOURCE_ICONS: Array[Texture2D] = [
	preload("res://assets/meadows_slice/ui/vitals/light/heart.png"),
	preload("res://assets/meadows_slice/ui/vitals/light/gem.png"),
	preload("res://assets/meadows_slice/ui/vitals/light/bolt.png"),
]

const PORTRAIT_HALO = preload("res://assets/meadows_slice/ui/vitals/light/ring-halo.png")
const BAR_HALO = preload("res://assets/meadows_slice/ui/vitals/light/bar-halo.png")
const VITAL_MAGNIFICATION := 1.38
const VITAL_SHADOW_TINT := Color(1.0, 1.0, 1.0, .70)
const VITAL_SHADOW_RECT := Rect2(-91.5,-79.77,567.,276.55)
const VITAL_LABEL_SIZE := 10.0
const BAG_EDGE = preload("res://assets/meadows_slice/ui/inventory/backpack_edge.gdshader")
const PORTRAIT_CENTER := Vector2(63, 61)
const PORTRAIT_RADIUS := 47.0
const VITAL_ORIGIN := Vector2(111, 12)
const VITAL_ROW := 31.0
const VITAL_WIDTH := 255.0
const RESOURCE_WORDS := ["ЗДОРОВЬЕ","МАНА","ВЫНОСЛИВОСТЬ"]
const WORLD_MAP = preload("res://ui/meadows_slice/meadow_atlas.gd")
const MAP_ART = preload("res://assets/meadows_slice/ui/minimap/stickers/meadow-painted.webp")
const LAKE_MAP_ART = preload("res://assets/meadows_slice/ui/minimap/stickers/duplication-lake-painted.webp")
# Keep the original marker as the fallback for an unknown/older profile.
const MAP_PLAYER_FALLBACK = preload("res://assets/meadows_slice/ui/minimap/stickers_02/luna.svg")
const MAP_CHIBI_LUNA = preload("res://assets/meadows_slice/ui/minimap/heroes/luna-chibi.png")
const MAP_PLAYER_BY_PROFILE := {
	"LUNA": MAP_CHIBI_LUNA,
	"ONI": preload("res://assets/meadows_slice/ui/minimap/heroes/oni.png"),
	"YUKI": preload("res://assets/meadows_slice/ui/minimap/heroes/yuki.png"),
	"TOFFI": preload("res://assets/meadows_slice/ui/minimap/heroes/toffi.png"),
	"MIA": preload("res://assets/meadows_slice/ui/minimap/heroes/miya.png"),
	"ORI": preload("res://assets/meadows_slice/ui/minimap/heroes/ori.png"),
	"LEIA": preload("res://assets/meadows_slice/ui/minimap/heroes/leya.png"),
}
const MAP_STICKERS := {
	"player":MAP_CHIBI_LUNA,
	"emot":preload("res://assets/meadows_slice/world/antimemetic/emot.webp"),
	"tree": preload("res://assets/meadows_slice/ui/minimap/stickers_02/tree.svg"),
	"fox": preload("res://assets/meadows_slice/ui/minimap/stickers_02/fox.svg"),
	"turtle": preload("res://assets/meadows_slice/ui/minimap/stickers_02/turtle-gold.png"),
	"cat": preload("res://assets/meadows_slice/ui/minimap/clean/cat.svg"),
	"fridge": preload("res://assets/meadows_slice/ui/minimap/stickers_02/fridge.svg"),
	"wood": preload("res://assets/meadows_slice/ui/minimap/clean/wood.svg"),
	"stone": preload("res://assets/meadows_slice/ui/minimap/clean/stone.svg"),
	"slime": preload("res://assets/meadows_slice/ui/minimap/clean/slime.svg"),
	"DONUT": preload("res://assets/meadows_slice/ui/minimap/stickers_02/donut.svg"),
	"HEALTH_POTION": preload("res://assets/meadows_slice/ui/minimap/clean/potion.svg"),
	"MAP": preload("res://assets/meadows_slice/ui/minimap/clean/map.svg"),
}

var owner_view: Node
var zoom_steps := 0:
	set(value):
		zoom_steps = value
		if _diary_art.is_inside_tree():
			_layout_diary()
		queue_redraw()
var map_visible := true:
	set(value):
		map_visible = value
		if _diary_art.is_inside_tree():
			_layout_diary()
		queue_redraw()
var blind_map_hidden := false
var map_large := false
var _world_map := WORLD_MAP.new()
var _map_player_icon := TextureRect.new()
const LocationBanner=preload("res://ui/meadows_slice/meadow_location_banner.gd")
var location_banner:=LocationBanner.new()
var _spell_images: Array[AtlasTexture] = []
var _bag_shadow := TextureRect.new()
var _diary_art := TextureRect.new()
var _bag_matte := TextureRect.new()
var _tool_mattes := {}
var _slot_ink: StyleBoxFlat
var _slot_rim: StyleBoxFlat
var _slot_bevel: StyleBoxFlat
var _portion_plate: StyleBoxFlat
var _slot_lilac: StyleBoxFlat
var _slot_locked: StyleBoxFlat
var _slot_focus: StyleBoxFlat
var _projection_scale:float=-1.0
var _projection_plates:Array[StyleBoxFlat]=[]
var _bag_art := TextureRect.new()
var _hover_target := ""
var _hover_scales := PackedFloat32Array([1.0,1.0,1.0,1.0,1.0,1.0,1.0])
var bag_open := false:
	set(value):
		bag_open = value
		if _bag_art.is_inside_tree():
			_update_bag_art()
		queue_redraw()
var instance_item_art := {}
var items: Array[String] = ["HEALTH_POTION","DONUT","","","",""]
var locked_slots: Array[int] = []
var slot_selected := -1
var dragged_item := ""
var native_drag_model:=false
var native_flat_drag:=false
var shell_flat_overlay:=false
var returning_drag_item:=""
var return_drag_center:=Vector2.ZERO
var return_drag_edge:=0.
var return_drag_tilt:=0.
var drag_flat_edge:=0.
var drag_screen := Vector2.ZERO
var drag_tilt := 0.0
var drag_world_tex: Texture2D
var drag_world_edge := 34.0
var drag_world_lift := 0.0
var drag_world_rotation := 0.0
var drag_world_blend := 0.0
# Living bodies keep the actual illustrated cel, facing and material while
# their pointer preview is detached from the world. This is purely visual.
var _drag_fauna_preview:=Sprite2D.new()
var _drag_fauna_source_scale:=Vector2.ONE
var _drag_fauna_extent:=Vector2.ONE
var available_tools: Array[String] = ["wand"]
var tool_index := 0
var wheel_open := false
var favorites: Array[String] = ["wand", "prism", "gravity-gun", "portal-gun", "compass", "camera", "", ""]
var _favorite_destination := -1
var catalog_open := false:
	set(value):
		catalog_open = value
		if not value:
			_favorite_destination = -1
var _catalog_press := Vector2.INF
var _catalog_press_id := ""
var tool_down := false
var _wheel_press_position := Vector2.ZERO
var _wheel_pick_on_release := false
var surveying := false
var target := ""
var _art := {}
var _portrait: Texture2D
var _luna_portrait:Texture2D
var _soft_shadow := GradientTexture2D.new()
var _vital_shadow := preload("res://assets/meadows_slice/ui/vitals/light/backing.png")
static var _vital_soft_matte:Texture2D

func setup(view: Node) -> void:
	owner_view = view
	# Separate draw item lets the physical-item area sampler work on tool
	# images without changing any of the HUD text, glass, or ring geometry.
	var native_material:=ShaderMaterial.new()
	native_material.shader=NATIVE_ICON_SAMPLER
	for layer in [_native_icon_layer,_native_badge_layer,_native_drag_layer]:
		add_child(layer)
		layer.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		if layer!=_native_badge_layer:layer.material=native_material
	_native_icon_layer.draw.connect(_draw_native_icons)
	_native_badge_layer.draw.connect(_draw_native_badges)
	_native_drag_layer.draw.connect(_draw_native_drag)
	_native_drag_layer.add_child(_drag_fauna_preview)
	_drag_fauna_preview.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_drag_fauna_preview.hide()
	# Preserve the existing matte's silhouette, but make an optically
	# diffused copy with clear padding on every edge. Cache it across
	# sessions/history restores; do not modify the authored texture.
	if _vital_soft_matte==null:
		var source:=_vital_shadow.get_image()
		var padded:=Image.create_empty(1080,476,false,Image.FORMAT_RGBA8)
		padded.blit_rect(source,Rect2i(Vector2i.ZERO,source.get_size()),Vector2i(140,96))
		padded.resize(22,10,Image.INTERPOLATE_LANCZOS)
		padded.resize(1080,476,Image.INTERPOLATE_CUBIC)
		_vital_soft_matte=ImageTexture.create_from_image(padded)

	if view.tool_showcase_enabled:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_resize_map)
	_luna_portrait = art("vitals/portrait-luna-clean-v1")
	_portrait=_luna_portrait
	_slot_ink = slot_plate(Color("#2a0941"), 14)
	_slot_rim = slot_plate(Color("#2a0941"), 14)
	_slot_rim.border_color = _slot_rim.bg_color
	_slot_rim.set_border_width_all(4)
	_slot_rim.draw_center = false
	_slot_bevel = slot_plate(Color("#65238e"), 12)
	_slot_bevel.border_color = _slot_bevel.bg_color
	_slot_bevel.set_border_width_all(2)
	_slot_bevel.draw_center = false
	_slot_lilac = slot_plate(Color("#ae46e1ad"), 11)
	_slot_locked = slot_plate(Color("#a342a2ad"), 11)
	_portion_plate = slot_plate(Color("#ead2f5ed"), 7)
	_portion_plate.border_color = Color("#c68ce7")
	_portion_plate.set_border_width_all(1)
	_slot_focus = slot_plate(Color("#8eeaff"), 10)
	_slot_focus.draw_center = false
	_slot_focus.border_color = Color("#8eeaff")
	_slot_focus.set_border_width_all(2)
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, .48, .70, .86, 1.0])
	falloff.colors = PackedColorArray([
		Color("#20193266"), Color("#20193255"), Color("#20193231"),
		Color("#20193211"), Color("#20193200"),
	])
	_soft_shadow.gradient = falloff
	_soft_shadow.width = 192
	_soft_shadow.height = 192
	_soft_shadow.fill = GradientTexture2D.FILL_RADIAL
	_soft_shadow.fill_from = Vector2(.5,.5)
	_soft_shadow.fill_to = Vector2(1.0,.5)
	for texture in SPELL_ART:
		var clip := AtlasTexture.new()
		clip.atlas = texture
		clip.region = Rect2(texture.get_image().get_used_rect())
		clip.filter_clip = true
		_spell_images.append(clip)
	_bag_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_shadow.show_behind_parent = true
	_bag_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bag_shadow.texture = _soft_shadow
	_bag_shadow.self_modulate = STICKER_SHADOW_TINT
	add_child(_bag_shadow)
	_bag_matte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_matte.show_behind_parent = true
	_bag_matte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bag_matte.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_bag_matte)
	_bag_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_art.show_behind_parent = true
	_bag_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bag_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var bag_material := ShaderMaterial.new()
	bag_material.shader = BAG_EDGE
	_bag_art.material = bag_material
	add_child(_bag_art)
	_diary_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_diary_art.show_behind_parent = true
	_diary_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_diary_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_diary_art.texture = SmallArt.sampling_texture(DIARY_ART)
	add_child(_diary_art)
	# Isolate nearest filtering to this one pixel sprite; keep the map art smooth.
	_map_player_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_player_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_player_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_map_player_icon)
	add_child(location_banner)
	location_banner.setup()
	add_child(_world_map)
	_world_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_map.landmarks = WORLD_MAP.PUBLIC_ATLAS
	_world_map.routes = WORLD_MAP.ROUTES
	_world_map.dismissed.connect(toggle_world_map)
	# QA fixture only visits Meadows; never fabricate the player's campaign discoveries.
	var known: Array[String] = [WORLD_MAP.Meadows.LOCATION_ID]
	_world_map.show_places(known,known[0])
	_world_map.hide()
	_resize_map()

func _resize_map() -> void:
	var visible_size := get_viewport_rect().size
	var w := maxf(120.0,minf(visible_size.x-96.0,(visible_size.y-114.0)*1.5))
	_world_map.size = Vector2(w+32.0,w/1.5+64.0)
	_world_map.position = (visible_size-_world_map.size)*.5
	_layout_diary()
	_update_bag_art()
	refresh_map_player()
	queue_redraw()


func _update_bag_art() -> void:
	_bag_art.texture = art("inventory/backpack_open" if bag_open else "inventory/backpack_closed")
	_bag_matte.texture = BAG_MATTE_OPEN if bag_open else BAG_MATTE_CLOSED
	_layout_bag()


func _scale_face(r: Rect2, pivot: Vector2, factor: float) -> Rect2:
	return Rect2(pivot + (r.position - pivot) * factor, r.size * factor)


func _place_art(node: TextureRect, r: Rect2) -> void:
	node.position = r.position
	node.size = r.size


func _layout_bag() -> void:
	var r := bag_rect()
	var pivot := r.get_center()
	var factor := _hover_scales[0]
	var matte := _scale_face(r.grow(STICKER_MATTE_PAD), pivot, factor)
	var shadow := _scale_face(r.grow_individual(20.0, 11.0, 20.0, 22.0), pivot, factor)
	r = _scale_face(r, pivot, factor)
	_place_art(_bag_art, Rect2(screen(r.position), screen(r.size)))
	_place_art(_bag_matte, Rect2(screen(matte.position), screen(matte.size)))
	_place_art(_bag_shadow, Rect2(screen(shadow.position), screen(shadow.size)))


func _layout_diary() -> void:
	var r := diary_rect()
	_place_art(_diary_art, _scale_face(r, r.get_center(), _hover_scales[1]))


# Show hover feedback on visible controls, including the reserved diary icon.
func hover_target_at(point: Vector2) -> String:
	if not get_viewport_rect().has_point(point):
		return ""
	var id := hit(point)
	if id in ["BACKPACK", "LUNA_DIARY"] or id.begins_with("SPELL_"):
		return id
	if id == "WAND_SLOT" and (active_tool() != "wand" or owner_view.projection.carried):
		return id
	return ""


func update_pointer_feedback(point: Vector2, enabled: bool, dt: float) -> void:
	_hover_target = hover_target_at(point) if enabled else ""
	var weight := 1.0 - exp(-maxf(0.0,dt) * HOVER_RESPONSE)
	for i in HOVER_IDS.size():
		var want := HOVER_SCALE if HOVER_IDS[i] == _hover_target else 1.0
		var prev := _hover_scales[i]
		var next := lerpf(prev, want, weight)
		if absf(next - want) < .00015:
			next = want
		if is_equal_approx(prev, next):
			continue
		_hover_scales[i] = next
		match i:
			0: _layout_bag()
			1: _layout_diary()
	queue_redraw()


func set_blind_map_hidden(hidden:bool)->void:
	if blind_map_hidden==hidden:return
	blind_map_hidden=hidden
	if hidden and map_large:toggle_world_map()
	if is_instance_valid(owner_view):owner_view.map_drag.cancel()
	if hidden:_map_player_icon.hide()
	else:refresh_map_player()
	if _diary_art.is_inside_tree():_layout_diary()
	queue_redraw()

func toggle_world_map() -> void:
	if not map_large and (blind_map_hidden or (is_instance_valid(owner_view) and owner_view.blind_passages.dark())):return
	if is_instance_valid(owner_view):owner_view.map_drag.cancel()
	map_large = not map_large
	_world_map.visible = map_large
	if map_large:
		if is_instance_valid(owner_view):owner_view.clear_tool_use_pose()
		_world_map.open_atlas()
		refresh_map_player()
	else: _world_map.close_atlas()
	queue_redraw()

func art(key: String) -> Texture2D:
	if not _art.has(key):
		var source := load(ROOT + key + ".webp") as Texture2D
		_art[key] = SmallArt.item_texture(source) if key.begins_with("inventory/items/") else source
	return _art[key]

func logical(point: Vector2) -> Vector2:
	return point / (get_viewport_rect().size / DESIGN)

func screen(point: Vector2) -> Vector2:
	return point * (get_viewport_rect().size / DESIGN)

# Rect in viewport pixels, with a uniform scale and top-right anchoring;
# the decorative art stays square while live markers follow the clearing.
func map_rect() -> Rect2:
	var visible_size := get_viewport_rect().size
	var k := vitals_scale(visible_size)
	var size_px := Vector2.ONE*(166.0+12.0*zoom_steps)*k
	return Rect2(Vector2(visible_size.x-size_px.x-10.0*k,8.0*k),size_px)

# Draw beneath the minimap without touching its artwork or click area.
func clock_rect() -> Rect2:
	var k := vitals_scale(get_viewport_rect().size)
	var map := map_rect()
	var size_px := CLOCK_SIZE * k
	var top := map.end.y + 7.0 * k if map_visible and not blind_map_hidden else 12.0 * k
	return Rect2(Vector2(map.get_center().x - size_px.x * .5, top), size_px)

func diary_rect() -> Rect2:
	var k := vitals_scale(get_viewport_rect().size)
	var size_px := DIARY_SIZE * k
	var portrait := PORTRAIT_CENTER * vital_block_scale()
	var bottom := portrait.y + PORTRAIT_RADIUS * vital_block_scale()
	return Rect2(Vector2(portrait.x - size_px.x * .5, bottom + 12.0 * k), size_px)


func tool_center() -> Vector2:
	var size_px := get_viewport_rect().size
	return size_px - TOOL_FROM_CORNER * vitals_scale(size_px)


func spell_center(slot: int) -> Vector2:
	var k := vitals_scale(get_viewport_rect().size)
	return tool_center() + Vector2.from_angle(deg_to_rad(SPELL_FIRST_ANGLE + slot * SPELL_ANGLE_STEP)) * SPELL_REACH * k


func map_origin() -> Vector2:
	return logical(map_rect().get_center())

func map_is_lake() -> bool:
	return is_instance_valid(owner_view) and is_instance_valid(owner_view.actor) and LAKE_GEOMETRY.ART.has_point(owner_view.actor.position)

func _local_polygon_region()->Dictionary:
	if not is_instance_valid(owner_view) or not is_instance_valid(owner_view.actor):return {}
	var region:Dictionary=owner_view.spatial.regions.get(owner_view.actor.location_id,{})
	return region if region.get("kind")=="POLYGON" else {}


func map_art() -> Texture2D:
	var local:=_local_polygon_region()
	if not local.is_empty():return local.minimap
	return LAKE_MAP_ART if map_is_lake() else MAP_ART

func map_screen_point(world: Vector2) -> Vector2:
	var r := map_rect()
	var local:=_local_polygon_region()
	if map_is_lake() or not local.is_empty():
		var bounds:Rect2=local.get("bounds",LAKE_GEOMETRY.ART)
		var room_uv:=((world-bounds.position)/bounds.size).clamp(Vector2.ZERO,Vector2.ONE)
		return r.position+(LAKE_MAP_AREA.position+room_uv*LAKE_MAP_AREA.size)*r.size
	var in_field := ((world-MAP_FIELD.position)/MAP_FIELD.size).clamp(Vector2.ZERO,Vector2.ONE)
	return r.position + (MAP_CLEARING.position + in_field * MAP_CLEARING.size) * r.size

# Inverse mappings do not clamp: the decorative mountain/coast and
# margins cannot become hidden teleport addresses.
func minimap_world_at(point:Vector2)->Vector2:
	var r:=map_rect()
	if not map_visible or blind_map_hidden or not r.has_point(point):return Vector2.INF
	var uv:=(point-r.position)/r.size
	var local:=_local_polygon_region()
	var area:=LAKE_MAP_AREA if map_is_lake() or not local.is_empty() else MAP_CLEARING
	if not area.has_point(uv):return Vector2.INF
	var world_rect:Rect2=local.get("bounds",LAKE_GEOMETRY.ART if map_is_lake() else MAP_FIELD)
	return world_rect.position+(uv-area.position)/area.size*world_rect.size

func atlas_world_at(point:Vector2)->Vector2:
	var uv:Vector2=_world_map.pointer_uv(point)
	return MAP_FIELD.position+uv*MAP_FIELD.size if uv.is_finite() else Vector2.INF

func bag_rect() -> Rect2:
	return Rect2(10,552 if bag_open else 571,127,156 if bag_open else 137)

static func visible_slots(decimal: String) -> int:
	if decimal.begins_with("-"):
		return 0
	var digits := decimal.trim_prefix("+")
	var start := 0
	while start < digits.length() and digits[start] == "0":
		start += 1
	if digits.length() - start > str(BAG_MAX).length():
		return BAG_MAX
	return mini(digits.substr(start).to_int(), BAG_MAX)


func inventory_layout_scale() -> float:
	var rows := maxi(1, ceili(float(items.size()) / BAG_COLUMNS))
	var y_scale := get_viewport_rect().size.y / DESIGN.y
	var vital_bottom := vital_row_rect(2).end.y * vital_block_scale() / maxf(.01, y_scale)
	return clampf((667.5 - vital_bottom - 6.0) / (30.0 + 61.0 * (rows-1)), .45, 1.0)


func slot_rect(i: int) -> Rect2:
	# Default pockets are larger, but capacity hacks can still fit ten rows.
	var fit := inventory_layout_scale()
	var row := floori(float(i) / BAG_COLUMNS)
	var center := Vector2(174.0 + 65 * (i % BAG_COLUMNS), 667.5 - 61 * fit * row)
	var side := Vector2.ONE * SLOT_CARD_SIDE * fit
	return Rect2(center - side * .5, side)

func item_art_key(id: String) -> String:
	return str(instance_item_art.get(id,ITEM_ART.get(id,"")))


func pocket_art(id:String)->Texture2D:
	var fauna:Texture2D=owner_view.pocket_fauna_texture(id)
	if fauna!=null:return fauna
	var key:=item_art_key(id)
	var item:Texture2D=preload("res://items3d/item_icon_bank.gd").texture(key)
	if item!=null:return item
	if key.begins_with("@prop/"):return preload("res://scripts/meadows/meadow_prop_forms.gd").texture(key.trim_prefix("@prop/"))
	return art("inventory/items/"+key)


func prepare_drag_fauna(source:Sprite2D,zoom:float)->void:
	clear_drag_fauna()
	if not is_instance_valid(source) or source.texture==null:return
	var preview:=_drag_fauna_preview
	var bounds:=preload("res://scripts/meadows/meadow_ability_sockets.gd").visible_bounds(source)
	preview.texture=source.texture
	preview.region_enabled=source.region_enabled
	preview.region_rect=source.region_rect
	preview.hframes=source.hframes
	preview.vframes=source.vframes
	preview.frame=source.frame
	preview.flip_h=source.flip_h
	preview.flip_v=source.flip_v
	preview.material=source.material.duplicate() as Material if source.material!=null else null
	preview.modulate=source.modulate*source.self_modulate
	preview.offset=source.get_rect().get_center()-bounds.get_center()
	_drag_fauna_source_scale=source.scale.abs()*zoom
	_drag_fauna_extent=bounds.size*_drag_fauna_source_scale


func clear_drag_fauna()->void:
	_drag_fauna_preview.hide()
	_drag_fauna_preview.texture=null
	_drag_fauna_preview.material=null


func sync_drag_fauna()->void:
	var preview:=_drag_fauna_preview
	if preview.texture==null or dragged_item.is_empty():
		preview.hide()
		return
	var card:=34.0*vitals_scale(get_viewport_rect().size)/maxf(1.,maxf(_drag_fauna_extent.x,_drag_fauna_extent.y))
	preview.scale=_drag_fauna_source_scale*lerpf(card,1.,drag_world_blend)
	preview.position=drag_screen-Vector2(0,drag_world_lift*drag_world_blend)
	preview.rotation=drag_tilt+drag_world_rotation*drag_world_blend
	preview.show()


func active_tool() -> String:
	return available_tools[tool_index]

const COMPASS_CENTER := Vector2(-74,-57)
const COMPASS_MARKS := [0.,-20.,-40.,40.,-56.,56.]

func compass_scale() -> float:
	return vitals_scale(get_viewport_rect().size)

func _draw_compass_field(tools:Node) -> void:
	var c := COMPASS_CENTER
	var top := c-Vector2(0,44)
	var bottom := c+Vector2(0,44)
	var ink := Color("#392550")
	var pearl := Color("#fff4fc")
	var tint := Color("#76e6f4") if tools.gravity_index in [1,2,4] else Color("#ffb58d")
	draw_line(top,bottom,ink,13,true)
	for end in [top,bottom]:draw_circle(end,6.5,ink)
	draw_line(top,c,Color("#76e6f4"),3,true)
	draw_line(c,bottom,Color("#ffb58d"),3,true)
	for mark in [-40,-20,0,20,40]:
		var d := Vector2(9 if mark==0 else 4,0)
		draw_line(c+Vector2(0,mark)-d,c+Vector2(0,mark)+d,pearl,2,true)
	var at := c+Vector2(0,COMPASS_MARKS[tools.gravity_index])
	draw_circle(at,11 if tools.compass_dragging else 9,ink)
	draw_circle(at,6,pearl if tools.gravity_index==0 else tint)
	draw_circle(at-Vector2(2,2),1.8,Color.WHITE)

func hourglass_arc_visible() -> bool:
	if owner_view.get("world_clock")==null:return false # no time runtime in hybrid yet
	return is_instance_valid(owner_view) and active_tool()=="hourglass" and owner_view.tool_is_carried("hourglass") \
		and not owner_view._selected_pocket() and not wheel_open and not catalog_open and not map_large and not surveying


func hourglass_arc_fraction(point: Vector2) -> float:
	var k:=vitals_scale(get_viewport_rect().size)
	var current:=RadialValue.fraction_from_speed(owner_view.world_clock.scale(),owner_view.world_clock.MAX_PACE_SCALE)
	return RadialValue.fraction_at((point-tool_center())/k,current)


func hourglass_arc_hit(point: Vector2) -> bool:
	if not hourglass_arc_visible():return false
	var local:Vector2=(point-tool_center())/vitals_scale(get_viewport_rect().size)
	var secret:=hourglass_secret_side()
	return RadialValue.hits(local) or (secret!=0 and local.distance_to(RadialValue.secret_point(secret))<=15.0)


func hourglass_secret_side() -> int:
	if owner_view.world_clock.superposition_active():return 1
	return -1 if owner_view.world_clock.scale()==0.0 else 0


func hourglass_secret_point(side:int) -> Vector2:
	return tool_center()+RadialValue.secret_point(side)*vitals_scale(get_viewport_rect().size)


func hourglass_overpull(point:Vector2) -> int:
	return RadialValue.overpull((point-tool_center())/vitals_scale(get_viewport_rect().size))


func hourglass_arc_point(rate:float) -> Vector2:
	# Return the exact live control location, also used by actual-input tests.
	return tool_center()+RadialValue.point(RadialValue.fraction_from_speed(rate,owner_view.world_clock.MAX_PACE_SCALE))*vitals_scale(get_viewport_rect().size)


func _over_tool_button(point: Vector2) -> bool:
	return point.distance_to(tool_center()) < 53.0 * vitals_scale(get_viewport_rect().size)


func portal_size_visible()->bool:
	return is_instance_valid(owner_view) and is_instance_valid(owner_view.utility_artifacts) and not blind_map_hidden and not catalog_open and not wheel_open and not bag_open and not map_large and not surveying and owner_view.utility_artifacts.portals._aim_active()

func portal_size_rect()->Rect2:
	var k:=vitals_scale(get_viewport_rect().size)
	return Rect2(tool_center()+Vector2(-186,-18)*k,Vector2(127,36)*k)

func portal_size_hit(point:Vector2)->String:
	if not portal_size_visible():return ""
	var rect:=portal_size_rect()
	if not rect.has_point(point):return ""
	var u:float=(point.x-rect.position.x)/rect.size.x
	if u<.27:return "PORTAL_SIZE_DEC"
	if u>.73:return "PORTAL_SIZE_INC"
	return "PORTAL_SIZE_DISPLAY"

var _portal_size_shell:StyleBoxFlat

func _draw_portal_size(tools:Node)->void:
	if not portal_size_visible():return
	var rect:=Rect2(Vector2(-186,-18),Vector2(127,36))
	if _portal_size_shell==null:
		_portal_size_shell=StyleBoxFlat.new()
		_portal_size_shell.bg_color=Color("#fff6fff2")
		_portal_size_shell.border_color=Color("#805d9f")
		_portal_size_shell.set_border_width_all(2)
		_portal_size_shell.set_corner_radius_all(17)
		_portal_size_shell.shadow_color=Color("#21133255")
		_portal_size_shell.shadow_size=3
		_portal_size_shell.shadow_offset=Vector2(0,2)
	draw_style_box(_portal_size_shell,rect)
	draw_circle(Vector2(-169,0),12.5,Color("#d6c3ef"),true,-1.,true)
	draw_circle(Vector2(-76,0),12.5,Color("#d6c3ef"),true,-1.,true)
	var ink:=Color("#453160")
	for x:float in [-169.,-76.]:draw_line(Vector2(x-5,0),Vector2(x+5,0),ink,2.4,true)
	draw_line(Vector2(-76,-5),Vector2(-76,5),ink,2.4,true)
	var font:=ThemeDB.fallback_font
	var label:="%d%%"%roundi(tools.portals.aim_scale*100.)
	var width:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	draw_string(font,Vector2(-122.5-width*.5,5),label,HORIZONTAL_ALIGNMENT_LEFT,-1.,15,ink)

func hit(point: Vector2) -> String:
	var portal_size:=portal_size_hit(point)
	if not portal_size.is_empty():return portal_size
	if is_instance_valid(owner_view) and (owner_view._consume_offer.get("rect",Rect2()) as Rect2).has_point(point):return "CONSUME_ACTION"
	var p := logical(point)
	var q := point / vital_block_scale()
	if q.distance_to(PORTRAIT_CENTER) <= PORTRAIT_RADIUS+3.0:return "PORTRAIT"
	for i in 3:
		if vital_row_rect(i).has_point(q):return ["HEALTH","MANA","STAMINA"][i]
	if clock_rect().has_point(point):return "CLOCK"
	if diary_rect().has_point(point):return "LUNA_DIARY"
	if map_visible and not blind_map_hidden and map_rect().has_point(point):return "MINIMAP"
	if bag_rect().has_point(p):return "BACKPACK"
	if bag_open:
		for i in items.size():
			if slot_visual_rect(i).has_point(point):return ("BACKPACK_SLOT_%d" % i) if items[i].is_empty() else ("ITEM_"+items[i])
	var k := vitals_scale(get_viewport_rect().size)
	if hourglass_arc_hit(point):return "HOURGLASS_ARC"
	if not wheel_open and _over_tool_button(point):return "WAND_SLOT"
	if active_tool() == "wand" and owner_view.projection.carried and owner_view.active_character_key()=="LUNA" and not owner_view._selected_pocket():
		for i in SPELL_COUNT:
			if owner_view.magic.slots[i]>=0 and point.distance_to(spell_center(i)) < (SPELL_RADIUS + 3.0) * k:return "SPELL_%d" % i
	return ""

func hack_hit(point:Vector2)->String:
	var raw:=hit(point)
	if raw in ["HEALTH","MANA","STAMINA"]:return "VITALS"
	if raw.begins_with("BACKPACK_SLOT_"):return "INVENTORY_PANEL"
	if raw.begins_with("ITEM_"):
		var i:=items.find(raw.trim_prefix("ITEM_"))
		if i>=0:
			var tex:=pocket_art(items[i])
			if tex!=null:
				var k:=vitals_scale(get_viewport_rect().size)*inventory_layout_scale()
				if _pocket_art_rect(tex,slot_visual_rect(i).get_center(),38.*k).has_point(point):return raw
			return "INVENTORY_PANEL"
	return raw
func hack_contact_regions(id:String)->Array[Rect2]:
	var out:Array[Rect2]=[]
	if id=="INVENTORY_PANEL":
		if bag_open:
			for i in items.size():
				if i not in locked_slots:out.append(slot_visual_rect(i))
		return out
	var r:=hack_contact_rect(id)
	if r.has_area():out.append(r)
	return out

# Same visible hit geometry used for the close-range HUD gesture.
# No extra targets for decorative diary, empty tool slots or spell icons.
func hack_contact_rect(id:String)->Rect2:
	if id=="GAME_FRAME":return Rect2(Vector2(4,4),get_viewport_rect().size-Vector2(8,8))
	var scale_px:=vital_block_scale()
	match id:
		"VITALS":
			return hack_contact_rect("HEALTH").merge(hack_contact_rect("MANA")).merge(hack_contact_rect("STAMINA"))
		"INVENTORY_PANEL":
			var combined:=hack_contact_rect("BACKPACK")
			if bag_open:
				for i in items.size():
					if i not in locked_slots:combined=combined.merge(slot_visual_rect(i))
			return combined
		"PORTRAIT":
			var radius:float=(PORTRAIT_RADIUS+3.)*scale_px
			return Rect2(PORTRAIT_CENTER*scale_px-Vector2.ONE*radius,Vector2.ONE*radius*2.)
		"HEALTH","MANA","STAMINA":return Rect2(vital_row_rect(["HEALTH","MANA","STAMINA"].find(id)).position*scale_px,vital_row_rect(["HEALTH","MANA","STAMINA"].find(id)).size*scale_px)
		"MINIMAP":return map_rect() if map_visible and not blind_map_hidden else Rect2()
		"CLOCK":return clock_rect()
		"BACKPACK":return _bag_art.get_global_rect() if is_instance_valid(_bag_art) and _bag_art.visible else Rect2()
		"WAND_SLOT":
			var r:=53.*vitals_scale(get_viewport_rect().size)
			return Rect2(tool_center()-Vector2.ONE*r,Vector2.ONE*r*2.)
	if bag_open:
		var slot: int = -1
		if id.begins_with("BACKPACK_SLOT_") and id.trim_prefix("BACKPACK_SLOT_").is_valid_int():
			slot=int(id.trim_prefix("BACKPACK_SLOT_"))
		elif id.begins_with("ITEM_"):slot=items.find(id.trim_prefix("ITEM_"))
		if slot>=0 and slot<items.size():return slot_visual_rect(slot)
	return Rect2()

var _hack_art_suppressed:=""
var _hack_child_tints:Dictionary={}
func supports_hack_art(id:String)->bool:
	return id in ["PORTRAIT","VITALS","HEALTH","MANA","STAMINA","CLOCK","MINIMAP","BACKPACK","INVENTORY_PANEL","WAND_SLOT"] or (id.begins_with("ITEM_") and bag_open and items.has(id.trim_prefix("ITEM_")))
func hack_art_children(id:String)->Array[TextureRect]:
	if id in ["BACKPACK","INVENTORY_PANEL"]:return [_bag_matte,_bag_art]
	if id=="MINIMAP":return [_map_player_icon] if _map_player_icon.visible else []
	return []
func set_hack_art_suppressed(id:String):
	if _hack_art_suppressed==id:return
	for child:TextureRect in _hack_child_tints:
		if is_instance_valid(child):child.self_modulate=_hack_child_tints[child]
	_hack_child_tints.clear()
	_hack_art_suppressed=id
	for child:TextureRect in hack_art_children(id):
		_hack_child_tints[child]=child.self_modulate
		child.self_modulate.a=0.
	queue_redraw()
func paint_hack_target(canvas:CanvasItem,id:String):
	match id:
		"PORTRAIT":
			canvas.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*vital_block_scale());draw_portrait(canvas)
		"VITALS":
			for i in 3:paint_vital_row(canvas,i)
		"HEALTH","MANA","STAMINA":paint_vital_row(canvas,["HEALTH","MANA","STAMINA"].find(id))
		"WAND_SLOT":paint_tool_slot_capture(canvas)
		"CLOCK":draw_clock(canvas)
		"MINIMAP":draw_map(canvas)
		"BACKPACK":pass
		"INVENTORY_PANEL":
			if bag_open:
				for i in items.size():
					if i not in locked_slots:paint_hack_cell(canvas,i)
		_:
			if id.begins_with("ITEM_"):
				var i:=items.find(id.trim_prefix("ITEM_"))
				if i>=0:paint_hack_cell(canvas,i)
	canvas.draw_set_transform(Vector2.ZERO)
func paint_tool_slot_capture(canvas:CanvasItem):
	var id:=active_tool()
	var factor:float=vitals_scale(get_viewport_rect().size)*_hover_scales[2]
	canvas.draw_set_transform(tool_center(),0.,Vector2.ONE*factor)
	var radius:=51.
	var ratio:=WAND_ICON_TO_RADIUS if id=="wand" else PRISM_ICON_TO_RADIUS if id=="prism" else 1.73
	draw_double_halo(Vector2.ZERO,radius,1. if id=="wand" else .82,false,false,id,canvas)
	var tex:Texture2D=wand_sampling_art() if id=="wand" else showcase_tool_art(id)
	if tex!=null:
		var dims:=tex.get_size();var icon:=dims*(radius*ratio/maxf(dims.x,dims.y))
		canvas.draw_texture_rect(tex,Rect2(-icon*.5,icon),false)
	canvas.draw_set_transform(Vector2.ZERO)
func paint_hack_cell(canvas:CanvasItem,i:int):
	var k:=vitals_scale(get_viewport_rect().size)*inventory_layout_scale()
	canvas.draw_set_transform(slot_visual_rect(i).get_center(),0.,Vector2.ONE*k)
	_paint_slot_plate(canvas,i)
	if not items[i].is_empty():
		var item:=pocket_art(items[i])
		if item!=null:canvas.draw_texture_rect(item,_pocket_art_rect(item,Vector2.ZERO,38.),false)
		var count:int=owner_view.pocket_portions(items[i])
		if count>1:_draw_portion_count(count,canvas)
	if slot_selected==i:canvas.draw_style_box(_slot_focus,SLOT_CARD.grow(-5.7))
func hack_contact_round(id:String)->bool:return id=="PORTRAIT" or id=="WAND_SLOT"

func draw_hud_contact_outline(id:String,rect:Rect2,phase:float)->void:
	# Backpack and whole inventory use the source's actual alpha silhouette
	# from the real authorized HUD capture, never a rectangular hint.
	if id in ["BACKPACK","INVENTORY_PANEL"]:return
	var k:=vitals_scale(get_viewport_rect().size)
	var points:=PackedVector2Array()
	if hack_contact_round(id):
		for i in 48:points.append(rect.get_center()+Vector2.from_angle(TAU*float(i)/48.)*(rect.size.x*.5+1.5*k))
	else:
		var q:=rect.grow(1.5*k)
		var radius:=minf(12.*k,minf(q.size.x,q.size.y)*.45)
		var centers:=[q.position+Vector2.ONE*radius,Vector2(q.end.x-radius,q.position.y+radius),q.end-Vector2.ONE*radius,Vector2(q.position.x+radius,q.end.y-radius)]
		for corner in 4:
			for step in 13:
				var angle:=PI+corner*PI*.5+float(step)/12.*PI*.5
				points.append(centers[corner]+Vector2.from_angle(angle)*radius)
	var ink:=preload("res://rendering/pink_rain_profile_3d.gd").editor_ink(phase*3.2)
	ink.a=.90
	for i in points.size():
		draw_line(points[i],points[(i+1)%points.size()],ink,maxf(2.,3.1*k),true)


func anchor_for(id: String) -> Vector2:
	match id:
		"PORTRAIT":return vitals_anchor(PORTRAIT_CENTER)
		"HEALTH":return vitals_anchor(vital_row_rect(0).get_center())
		"MANA":return vitals_anchor(vital_row_rect(1).get_center())
		"STAMINA":return vitals_anchor(vital_row_rect(2).get_center())
		"CLOCK":return logical(clock_rect().get_center())
		"MINIMAP":return map_origin()
		"BACKPACK":return bag_rect().get_center()
		"WAND_SLOT":return logical(tool_center())
		"MEADOW_MAPLE":return logical(owner_view.maple_screen()-Vector2(0,142))
	if id.begins_with("SPELL_"):return logical(spell_center(int(id.trim_prefix("SPELL_"))))
	if id.begins_with("BACKPACK_SLOT_"):return slot_rect(int(id.trim_prefix("BACKPACK_SLOT_"))).get_center()
	if id.begins_with("ITEM_"):
		var i := items.find(id.trim_prefix("ITEM_"))
		if i >= 0:return slot_rect(i).get_center()
	if owner_view != null:return logical(owner_view.luna_screen() - Vector2(0,115))
	return Vector2(640,360)

func toggle_bag() -> void:
	bag_open = not bag_open
	if bag_open and is_instance_valid(owner_view):owner_view.clear_tool_use_pose()
	slot_selected = -1
	queue_redraw()


func toggle_tool_wheel() -> void:
	if catalog_open or map_large or surveying:return
	wheel_open = not wheel_open
	tool_down = false
	_wheel_pick_on_release = false
	if wheel_open:
		slot_selected = -1
		if is_instance_valid(owner_view):owner_view.clear_tool_use_pose()
	queue_redraw()

func mouse_down(point: Vector2) -> bool:
	if map_large:return true
	if wheel_open:
		tool_down = true
		_wheel_pick_on_release = true
		return true
	var id := hit(point)
	if surveying:
		picked.emit(id)
		return true
	match id:
		"LUNA_DIARY":
			if is_instance_valid(owner_view.diary): owner_view.diary.open()
			return true
		"BACKPACK":toggle_bag();return true
		"WAND_SLOT":
			# One active item. First deliberate tap of the artifact leaves
			# the backpack selection; a following tap opens its tool ring.
			if owner_view._selected_pocket():
				slot_selected=-1
				cancel_wheel_press()
				queue_redraw()
				return true
			if owner_view.tool_showcase_enabled or active_tool() != "wand" or owner_view.projection.carried:
				slot_selected = -1
				tool_down = true
				_wheel_press_position = point
				_wheel_pick_on_release = false
				wheel_open = true
				if is_instance_valid(owner_view):owner_view.clear_tool_use_pose()
			return true
		"MINIMAP":toggle_world_map();return true
	if id.begins_with("SPELL_"):
		owner_view.magic.select(int(id.trim_prefix("SPELL_")))
		slot_selected = -1
		return true
	if id.begins_with("ITEM_"):
		slot_selected = items.find(id.trim_prefix("ITEM_"))
		return true
	return not id.is_empty()

func mouse_up(point: Vector2) -> bool:
	if not tool_down:
		return false
	tool_down = false
	if _wheel_pick_on_release:
		_wheel_pick_on_release = false
		_select_wheel_at(point)
		return true
	# A click leaves the wheel ready for a second click. Releasing a drag
	# outside the wheel dismisses it through the same path as an outside click.
	if point.distance_to(_wheel_press_position) >= 9.0 and not _over_tool_button(point):
		_select_wheel_at(point)
	return true


func _select_wheel_at(point: Vector2) -> void:
	tool_down = false
	var slot := wheel_slot_at(point)
	var empty_slot := slot >= 0 and wheel_tool(slot).is_empty()
	if owner_view.tool_showcase_enabled and (wheel_center_hit(point) or empty_slot):
		_favorite_destination = slot if empty_slot else -1
		catalog_open = true
	elif slot >= 0:
		activate_tool(wheel_tool(slot))
	wheel_open = false
	queue_redraw()


func activate_tool(id: String) -> bool:
	var index := available_tools.find(id)
	if index < 0 or not owner_view.tool_is_carried(id):
		return false
	if tool_index!=index:owner_view.clear_tool_use_pose()
	tool_index = index
	slot_selected = -1
	queue_redraw()
	return true


func cancel_wheel_press()->void:
	tool_down=false
	_wheel_pick_on_release=false

func wheel_tool(slot: int) -> String:
	var entries := favorites if owner_view.tool_showcase_enabled else available_tools
	var id:String=entries[slot] if slot >= 0 and slot < entries.size() else ""
	return "" if owner_view.tool_showcase_enabled and not id.is_empty() and not owner_view.tool_is_carried(id) else id

func catalog_tools()->Array[String]:
	var result:Array[String]=[]
	for id:String in available_tools:
		if owner_view.tool_is_carried(id):result.append(id)
	return result

func _free_favorite_slot()->int:
	var empty:=favorites.find("")
	if empty>=0:return empty
	for i in favorites.size():
		if wheel_tool(i).is_empty():return i
	return -1


func wheel_ui_point(point: Vector2) -> Vector2:
	if not owner_view.tool_showcase_enabled:
		return logical(point)
	# Circular in screen space, even in a 16:10 or ultrawide viewport.
	var size := get_viewport_rect().size
	var k := vitals_scale(size)
	var screen_hub := screen(wheel_center())
	return wheel_center() + (point - screen_hub) / k


func wheel_hub_opacity(point: Vector2) -> float:
	var offset := (wheel_ui_point(point) - wheel_center()) / (CATALOG_HUB * 1.85)
	return 1.0 - smoothstep(.20, 1.0, offset.length())


func wheel_center_hit(point: Vector2) -> bool:
	return Rect2(wheel_center() - CATALOG_HUB, CATALOG_HUB * 2.0).has_point(wheel_ui_point(point))


func wheel_slot_at(point: Vector2) -> int:
	var p := wheel_ui_point(point)
	var hub := wheel_center()
	for i in WHEEL_PAGE_SIZE:
		if p.distance_to(wheel_slot(hub,i)) < 43.0:
			return i
	return -1


func _can_fill_destination() -> bool:
	return _favorite_destination >= 0 and _favorite_destination < favorites.size() and wheel_tool(_favorite_destination).is_empty()


func toggle_favorite(id: String) -> bool:
	if not available_tools.has(id) or not owner_view.tool_is_carried(id):
		return false
	var old := favorites.find(id)
	if old >= 0:
		favorites[old] = ""
	else:
		var free := _favorite_destination if _can_fill_destination() else _free_favorite_slot()
		if free < 0:
			return false
		favorites[free] = id
	queue_redraw()
	return true


func catalog_ui_point(point: Vector2) -> Vector2:
	var size := get_viewport_rect().size
	return DESIGN * .5 + (point - size * .5) / vitals_scale(size)


func catalog_tile(index: int) -> Rect2:
	if available_tools.size() > 16:
		return Rect2(CATALOG_BOUNDS.position + Vector2(17 + (index % 5) * 104,57 + floori(index / 5.0) * 107),Vector2(98,100))
	return Rect2(CATALOG_BOUNDS.position + Vector2(22 + (index % 4) * 129, 57 + floori(index / 4.0) * 107), Vector2(121, 100))


func catalog_star(tile: Rect2) -> Rect2:
	return Rect2(Vector2(tile.end.x-31,tile.position.y+2), Vector2(30, 28))


func cancel_catalog_press() -> void:
	_catalog_press = Vector2.INF
	_catalog_press_id=""


func catalog_button(screen_point: Vector2, pressed: bool) -> void:
	var point := catalog_ui_point(screen_point)
	if pressed:
		_catalog_press = point
		_catalog_press_id=""
		var tools:=catalog_tools()
		for i in tools.size():
			if catalog_tile(i).has_point(point):
				_catalog_press_id=tools[i]
				break
		return
	var start := _catalog_press
	var pressed_id:=_catalog_press_id
	cancel_catalog_press()
	if not start.is_finite():
		return
	var close := Rect2(CATALOG_BOUNDS.end.x - 46, CATALOG_BOUNDS.position.y + 8, 39, 37)
	if not CATALOG_BOUNDS.has_point(point):
		if not CATALOG_BOUNDS.has_point(start):
			catalog_open = false
		return
	if close.has_point(point):
		if close.has_point(start):
			catalog_open = false
		return
	var visible_tools:=catalog_tools()
	for index in visible_tools.size():
		var tile := catalog_tile(index)
		if not tile.has_point(point) or not tile.has_point(start):
			continue
		var star := catalog_star(tile)
		if star.has_point(start) != star.has_point(point):
			return
		var id := visible_tools[index]
		if id!=pressed_id:return # A changed list cannot reassign the same click.
		if star.has_point(point):
			toggle_favorite(id)
		elif activate_tool(id):
			if _can_fill_destination() and not favorites.has(id):
				favorites[_favorite_destination] = id
			catalog_open = false
		return


func showcase_tool_art(id: String) -> Texture2D:
	if owner_view.has_method("tool_preview_texture"):
		var preview:Texture2D=owner_view.tool_preview_texture(id)
		if preview!=null:return preview
	var utility = owner_view.utility_artifacts
	if is_instance_valid(utility):
		if id == "tamagotchi":
			return utility.tool_colors.ball_texture(utility.capsule.occupied())
		if id == "tamagotchi-care":
			return utility.tool_colors.handheld_texture(utility.capsule.occupied())
	if not _art.has("showcase/" + id):
		_art["showcase/" + id] = ToolShowcase.visual(id)
	return _art.get("showcase/" + id) as Texture2D

func wheel_center() -> Vector2:
	var raw := logical(owner_view.luna_screen() - Vector2(0,151 if owner_view.tool_showcase_enabled else 100))
	if owner_view.tool_showcase_enabled:
		var k := vitals_scale(get_viewport_rect().size)
		var margin := logical(Vector2.ONE * 177.0 * k)
		return raw.clamp(margin, DESIGN - margin)
	return Vector2(clampf(raw.x,159,1121),clampf(raw.y,159,561))

func wheel_slot(hub: Vector2, i: int) -> Vector2:
	return hub + Vector2.UP.rotated(TAU * float(i) / 8.0) * (FAVORITE_RING_RADIUS if owner_view.tool_showcase_enabled else 115.0)

static func slot_plate(tone: Color, radius: int) -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = tone
	plate.set_corner_radius_all(radius)
	plate.corner_detail = 12
	return plate


func slot_visual_rect(i: int) -> Rect2:
	var side := Vector2.ONE * SLOT_CARD_SIDE * vitals_scale(get_viewport_rect().size) * inventory_layout_scale()
	return Rect2(screen(slot_rect(i).get_center()) - side * .5, side)


func draw_inventory_cards() -> void:
	var scale_px := vitals_scale(get_viewport_rect().size) * inventory_layout_scale()
	# Paint the entire row's soft shadows before the neighboring stickers.
	for i in items.size():
		if i in locked_slots:continue
		var shade := slot_visual_rect(i).grow_individual(9.0 * scale_px, 7.0 * scale_px,
			9.0 * scale_px, 16.0 * scale_px)
		shade.position.y += 3.5 * scale_px
		draw_texture_rect(_soft_shadow, shade, false, Color(1.0, 1.0, 1.0, .82))
	for i in items.size():
		if i in locked_slots or _hack_art_suppressed=="INVENTORY_PANEL" or (not items[i].is_empty() and _hack_art_suppressed=="ITEM_"+items[i]):continue
		# Use a uniform scale even when the scene viewport is proportionally taller.
		draw_set_transform(slot_visual_rect(i).get_center(), 0, Vector2.ONE * scale_px)
		_paint_slot_plate(self,i)
		if not items[i].is_empty() and returning_drag_item!=items[i] and not ((native_drag_model or native_flat_drag) and dragged_item==items[i]):
			var item := pocket_art(items[i])
			if item != null:
				var count: int = owner_view.pocket_portions(items[i])
				var transform:=Transform2D(0.0,Vector2.ONE*scale_px,0.0,slot_visual_rect(i).get_center())
				_native_icon_calls.append({"texture":item,"rect":_pocket_art_rect(item,Vector2.ZERO,38.0),"transform":transform,"tint":Color.WHITE})
				rift_icon_calls.append({"key":"B:"+items[i],"texture":item,"rect":_pocket_art_rect(item,Vector2.ZERO,38.0),"transform":transform})
				if count>1:_native_badge_calls.append({"count":count,"transform":transform})
		if slot_selected == i:
			draw_style_box(_slot_focus, SLOT_CARD.grow(-5.7))
	draw_set_transform(Vector2.ZERO)


# Both ordinary HUD and the magnified physical HUD use precisely the
# same plate geometry, colors, broken state and original item artwork.
func _paint_slot_plate(canvas:CanvasItem,i:int)->void:
	canvas.draw_style_box(_slot_rim,SLOT_CARD.grow(-1.8))
	canvas.draw_style_box(_slot_bevel,SLOT_CARD.grow(-4.3))
	canvas.draw_style_box(_slot_locked if i in locked_slots else _slot_lilac,SLOT_CARD.grow(-5.45))
	_paint_slot_damage(canvas,i,SLOT_CARD,1.0)

# A small crack follows the original card geometry, not a second sticker.
func _paint_slot_damage(canvas:CanvasItem,i:int,r:Rect2,k:float)->void:
	if not is_instance_valid(owner_view):return
	var slot=owner_view.get("bag_traveler")
	if slot==null:return
	var maximum:int=slot.slot_max_health(i)
	if maximum<=0:return
	var ratio:=float(slot.slot_health(i))/maximum
	if ratio<.999:
		var alpha:=clampf((1.0-ratio)*1.3,.22,.70)
		var path:=PackedVector2Array()
		for uv:Vector2 in [Vector2(.90,.25),Vector2(.78,.34),Vector2(.82,.46),Vector2(.66,.58)]:
			path.append(r.position+r.size*uv)
		canvas.draw_polyline(path,Color(.29,.13,.42,alpha),maxf(.9,k*1.0),true)
		if ratio<.48:
			var fork:=PackedVector2Array([r.position+r.size*Vector2(.78,.34),r.position+r.size*Vector2(.62,.27),r.position+r.size*Vector2(.52,.34)])
			canvas.draw_polyline(fork,Color(.29,.13,.42,alpha),maxf(.9,k*.9),true)
	if slot.active_slot==i and slot._last_damage_age>0.0:
		var pulse:float=slot._last_damage_age/.20
		canvas.draw_rect(r.grow(-6.0*k),Color(1.0,.84,.91,.18*pulse),false,maxf(1.0,k),true)

func _projected_plate(source:StyleBoxFlat,k:float)->StyleBoxFlat:
	var result:=source.duplicate() as StyleBoxFlat
	for corner:int in [CORNER_TOP_LEFT,CORNER_TOP_RIGHT,CORNER_BOTTOM_LEFT,CORNER_BOTTOM_RIGHT]:
		result.set_corner_radius(corner,roundi(source.get_corner_radius(corner)*k))
	for side:int in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		result.set_border_width(side,roundi(source.get_border_width(side)*k))
	# Keep anti-aliasing in native pixels when the HUD is magnified.
	result.anti_aliasing_size=source.anti_aliasing_size
	return result

func draw_inventory_projection(canvas:CanvasItem,offset:Vector2,zoom:float)->void:
	var k:=vitals_scale(get_viewport_rect().size)*inventory_layout_scale()*zoom
	if not is_equal_approx(k,_projection_scale) or _projection_plates.size()!=5:
		_projection_scale=k
		_projection_plates.assign([_projected_plate(_slot_rim,k),_projected_plate(_slot_bevel,k),
			_projected_plate(_slot_lilac,k),_projected_plate(_slot_locked,k),_projected_plate(_slot_focus,k)])
	var rim:=_projection_plates[0]
	var bevel:=_projection_plates[1]
	var normal:=_projection_plates[2]
	var broken:=_projection_plates[3]
	var focus:=_projection_plates[4]
	var clip:=get_viewport_rect().grow(80.0)
	# Scale the real bag and slot coordinates, not the entire CanvasGroup
	# backing texture; even a tenfold zoom has viewport-sized draw bounds.
	var bag:Rect2=Rect2(offset+_bag_art.position*zoom,_bag_art.size*zoom)
	if is_instance_valid(_bag_art.texture) and clip.intersects(bag):canvas.draw_texture_rect(_bag_art.texture,bag,false)
	for i in items.size():
		if i in locked_slots:continue
		var base:=slot_visual_rect(i)
		var r:=Rect2(offset+base.position*zoom,base.size*zoom)
		var shade:=r.grow_individual(9.0*k,7.0*k,9.0*k,16.0*k)
		shade.position.y+=3.5*k
		if clip.intersects(shade):canvas.draw_texture_rect(_soft_shadow,shade,false,Color(1.0,1.0,1.0,.82))
	for i in items.size():
		if i in locked_slots:continue
		var base:=slot_visual_rect(i)
		var r:=Rect2(offset+base.position*zoom,base.size*zoom)
		if not clip.intersects(r):continue
		canvas.draw_style_box(rim,r.grow(-1.8*k))
		canvas.draw_style_box(bevel,r.grow(-4.3*k))
		canvas.draw_style_box(broken if i in locked_slots else normal,r.grow(-5.45*k))
		_paint_slot_damage(canvas,i,r,k)
		if not items[i].is_empty():
			var texture:=pocket_art(items[i])
			if texture!=null:
				canvas.draw_texture_rect(texture,_pocket_art_rect(texture,r.get_center(),38.0*k),false)
				var count:int=owner_view.pocket_portions(items[i])
				if count>1:
					canvas.draw_set_transform(r.get_center(),0.0,Vector2.ONE*k)
					_draw_portion_count(count,canvas)
					canvas.draw_set_transform(Vector2.ZERO)
		if slot_selected==i:canvas.draw_style_box(focus,r.grow(-5.7*k))
	canvas.draw_set_transform(Vector2.ZERO)


func _pocket_art_rect(tex: Texture2D, center: Vector2, edge: float) -> Rect2:
	var pixels := tex.get_size()
	var extent := pixels * (edge / maxf(pixels.x, pixels.y))
	return Rect2(center - extent * .5, extent)


func _draw_portion_count(count: int, layer:CanvasItem) -> void:
	var text := str(count)
	const FONT_SIZE := 13
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x
	var span := maxf(16.0, width + 7.0)
	# Keep a fixed right margin when the number grows to two digits.
	var badge := Rect2(Vector2(25.0 - span, -24.5), Vector2(span, 15.0))
	layer.draw_style_box(_portion_plate, badge)
	var baseline := Vector2(roundf(badge.get_center().x-width*.5), -12.0)
	layer.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color("#572878"))


func _draw_native_art(layer:Node2D,calls:Array[Dictionary]) -> void:
	for call in calls:
		layer.draw_set_transform_matrix(call.transform)
		layer.draw_texture_rect(call.texture,call.rect,false,call.tint)
	layer.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_native_icons() -> void:
	_draw_native_art(_native_icon_layer,_native_icon_calls)

func _draw_native_drag() -> void:
	_draw_native_art(_native_drag_layer,_native_drag_calls)

func _draw_native_badges() -> void:
	for call in _native_badge_calls:
		_native_badge_layer.draw_set_transform_matrix(call.transform)
		_draw_portion_count(call.count,_native_badge_layer)
	_native_badge_layer.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw() -> void:
	_native_icon_calls.clear()
	_native_badge_calls.clear()
	_native_drag_calls.clear()
	rift_icon_calls.clear()
	_native_icon_layer.queue_redraw()
	_native_badge_layer.queue_redraw()
	_native_drag_layer.queue_redraw()
	if owner_view == null or not is_instance_valid(owner_view.actor):return
	if not blind_map_hidden:_draw_creature_health()
	if is_instance_valid(owner_view.utility_artifacts) and owner_view.utility_artifacts.camera_locked:
		var vs := get_viewport_rect().size
		var flash := smoothstep(.08,.36,float(owner_view.utility_artifacts.camera_change))
		draw_rect(Rect2(Vector2.ZERO,vs),Color(.48,.65,1.,.055))
		draw_rect(Rect2(Vector2.ZERO,vs),Color(1.,.96,.98,.20*flash))
		draw_rect(Rect2(Vector2.ONE*6.,vs-Vector2.ONE*12.),Color(1.,.95,.99,.48),false,2.,true)
		corners(vs*.5,vs*.5-Vector2(12,12),Color(.76,.94,1.,.72))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * vital_block_scale())
	draw_vitals()
	if owner_view.script_recovery.warning():
		draw_colored_polygon(PackedVector2Array([Vector2(22,140),Vector2(14,154),Vector2(30,154)]),Color("#f47d82"))
		draw_string(PIXEL,Vector2(36,153),"Нестабильность",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#fff0f2"))
	if is_instance_valid(owner_view.utility_artifacts):owner_view.utility_artifacts.reality_stamp.draw_self_status(self)
	draw_set_transform(Vector2.ZERO)
	if _hack_art_suppressed!="CLOCK":draw_clock()
	draw_set_transform(Vector2.ZERO)
	if map_visible and not blind_map_hidden and _hack_art_suppressed!="MINIMAP":
		draw_map()
	if bag_open:
		draw_inventory_cards()
	draw_set_transform(Vector2.ZERO,0,get_viewport_rect().size / DESIGN)
	if slot_selected>=0 and bag_open and slot_selected<items.size() and not owner_view.editor.visible:
		var labels := {"HEALTH_POTION":"Зелье здоровья","MAP":"Карта","DONUT":"Пончик"}
		word(Vector2(470,697),labels.get(items[slot_selected],""),12,Color("#fff2ff"))
	draw_set_transform(tool_center(),0,Vector2.ONE*vitals_scale(get_viewport_rect().size))
	draw_tools()
	var tools = owner_view.utility_artifacts
	if hourglass_arc_visible() and is_instance_valid(tools):
		draw_set_transform(tool_center(),0,Vector2.ONE*vitals_scale(get_viewport_rect().size))
		RadialValue.paint(self,RadialValue.fraction_from_speed(owner_view.world_clock.scale(),owner_view.world_clock.MAX_PACE_SCALE),tools.hourglass_dragging,hourglass_secret_side())
	if is_instance_valid(tools) and active_tool() == "portal-gun" and owner_view.tool_is_carried("portal-gun"):
		var mask: int = tools.portals.pair_mask()
		for i: int in 2:
			var dot := Vector2(-7 + 14*i,-59)
			var color := Color("#75cfff") if i == 0 else Color("#ffc36f")
			draw_circle(dot,5.0,Color("#302044"),true,-1.0,true)
			if mask & (1 << i):
				draw_circle(dot,3.8,color,true,-1.0,true)
			else:
				draw_arc(dot,3.7,0,TAU,18,color,1.0,true)
		_draw_portal_size(tools)
	if is_instance_valid(tools) and active_tool()=="compass" and owner_view.tool_is_carried("compass") and not owner_view._selected_pocket() and not wheel_open and not catalog_open and not map_large and not surveying:
		_draw_compass_field(tools)
	draw_set_transform(Vector2.ZERO,0,get_viewport_rect().size / DESIGN)
	if wheel_open:
		var hub := wheel_center()
		if owner_view.tool_showcase_enabled:
			var k := vitals_scale(get_viewport_rect().size)
			draw_set_transform(screen(hub) - hub * k, 0, Vector2.ONE * k)
			_native_icon_transform=Transform2D(0.0,Vector2.ONE*k,0.0,screen(hub)-hub*k)
		for i in WHEEL_PAGE_SIZE:
			var p := wheel_slot(hub,i)
			var tool := wheel_tool(i)
			if owner_view.tool_showcase_enabled:
				if tool.is_empty():
					draw_double_halo(p,43.0,.82,false)
					draw_line(p - Vector2(8,0),p + Vector2(8,0),Color("#704b87"),1.9,true)
					draw_line(p - Vector2(0,8),p + Vector2(0,8),Color("#704b87"),1.9,true)
				else:
					paint_showcase_tool(p,43.0,tool,1.0,tool == active_tool())
			elif tool == "prism":
				draw_prism_tool(p,43.0)
			else:
				draw_texture_rect(art("tools/radial/" + ("empty" if tool.is_empty() else tool)), Rect2(p - Vector2(44,44), Vector2(88,88)), false)
		if owner_view.tool_showcase_enabled:
			draw_catalog_hub(hub, get_viewport().get_mouse_position())
	if catalog_open:
		var size := get_viewport_rect().size
		var k := vitals_scale(size)
		draw_set_transform(size * .5 - DESIGN * .5 * k, 0, Vector2.ONE * k)
		_native_icon_transform=Transform2D(0.0,Vector2.ONE*k,0.0,size*.5-DESIGN*.5*k)
		var modal_rect:=_native_icon_transform*CATALOG_BOUNDS
		_native_icon_calls=_native_icon_calls.filter(func(call):return not modal_rect.intersects(call.transform*call.rect))
		_native_badge_calls=_native_badge_calls.filter(func(call):return not modal_rect.has_point(call.transform.origin))
		draw_catalog()
	if not dragged_item.is_empty() and not native_drag_model and not (native_flat_drag and shell_flat_overlay):
		draw_set_transform(Vector2.ZERO)
		var k := vitals_scale(get_viewport_rect().size)
		var ghost: Texture2D
		if dragged_item == "WAND_TOOL":
			ghost = wand_sampling_art()
		elif dragged_item.begins_with("TOOL_PREVIEW/"):
			ghost = showcase_tool_art(dragged_item.trim_prefix("TOOL_PREVIEW/"))
		else:
			ghost=pocket_art(dragged_item)
		if drag_world_blend > .6 and drag_world_tex != null:
			ghost = drag_world_tex
		if ghost != null:
			var rotation:=drag_tilt+drag_world_rotation*drag_world_blend
			var edge:=drag_flat_edge if native_flat_drag else lerpf(34.0*k,drag_world_edge,drag_world_blend)
			var held_center := drag_screen-Vector2(0,drag_world_lift*drag_world_blend)
			if native_flat_drag:held_center=drag_screen+Vector2(0.,edge*.34).rotated(rotation)
			draw_set_transform(held_center,rotation)
			if _drag_fauna_preview.texture==null:
				_native_drag_calls.append({"texture":ghost,"rect":_pocket_art_rect(ghost,Vector2.ZERO,edge),"transform":Transform2D(rotation,held_center),"tint":Color.WHITE})
			var rift_key:String=owner_view.rift.hud_key("wand") if dragged_item=="WAND_TOOL" else ("T:"+dragged_item.trim_prefix("TOOL_PREVIEW/") if dragged_item.begins_with("TOOL_PREVIEW/") else "B:"+dragged_item)
			rift_icon_calls.append({"key":rift_key,"texture":ghost,"rect":_pocket_art_rect(ghost,Vector2.ZERO,edge),"transform":Transform2D(rotation,held_center),"drag":true})
			draw_set_transform(Vector2.ZERO)
	if not returning_drag_item.is_empty() and not shell_flat_overlay:
		var return_tex:Texture2D=showcase_tool_art(returning_drag_item.trim_prefix("TOOL_PREVIEW/")) if returning_drag_item.begins_with("TOOL_PREVIEW/") else pocket_art(returning_drag_item)
		if return_tex!=null:_native_drag_calls.append({"texture":return_tex,"rect":_pocket_art_rect(return_tex,Vector2.ZERO,return_drag_edge),"transform":Transform2D(return_drag_tilt,return_drag_center),"tint":Color.WHITE})
	if surveying:
		draw_set_transform(Vector2.ZERO,0,get_viewport_rect().size / DESIGN)
		word(Vector2(435,694),"Выбери цель",11,Color("#e4faff"))
		var id := hit(get_viewport().get_mouse_position())
		if id.is_empty():id = owner_view.world_hit(get_viewport().get_mouse_position())
		if not blind_map_hidden and not id.is_empty() and id != "LUNA_DIARY":corners(anchor_for(id),selection_extent(id),Color("#a8f3ff"))
	if not blind_map_hidden and not target.is_empty():
		corners(anchor_for(target),selection_extent(target),Color("#a8f3ff"))

	draw_set_transform(Vector2.ZERO)
	if not blind_map_hidden:
		for id:String in owner_view._hud_contact_previews:
			var rect:Rect2=hack_contact_rect(id)
			if rect.has_area():draw_hud_contact_outline(id,rect,owner_view._hud_contact_phase)
	if not owner_view._consume_offer.is_empty():
		var rect:Rect2=owner_view._consume_offer.rect
		var k:=vitals_scale(get_viewport_rect().size)
		var hover:=rect.has_point(owner_view._pointer_for_action())
		var plate:=slot_plate(Color("#9273b4") if hover else Color("#76578f"),roundi(10.*k))
		plate.border_color=Color("#efdcff")
		plate.set_border_width_all(maxi(1,roundi(1.5*k)))
		plate.shadow_color=Color("#39244390")
		plate.shadow_size=maxi(1,roundi(3.*k))
		plate.shadow_offset=Vector2(0,2.*k)
		draw_style_box(plate,rect)
		var title:String=owner_view._consume_offer.label
		var font_size:=maxi(12,roundi(15.*k))
		var baseline:=rect.get_center().y+(PIXEL.get_ascent(font_size)-PIXEL.get_descent(font_size))*.5
		draw_string(PIXEL,Vector2(rect.position.x,baseline),title,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,font_size,Color("#fff6ff"))


func _draw_creature_health() -> void:
	var scale_px := vitals_scale(get_viewport_rect().size)
	for mark: Dictionary in owner_view.creature_health_marks():
		var pin: Vector2 = mark["pin"]
		draw_set_transform(pin.round(),0.0,Vector2.ONE * scale_px)
		draw_rect(Rect2(-24,-12,48,5), Color("#302143"))
		var fraction := clampf(float(mark["hp"]) / maxf(float(mark["max"]),1.0),0.0,1.0)
		draw_rect(Rect2(-23,-11,46*fraction,3), Color("#f895d0"))
		var caption := "%d/%d" % [mark["hp"],mark["max"]]
		var width := PIXEL.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,8).x
		draw_string_outline(PIXEL,Vector2(-width*.5,-15),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,8,2,Color("#302143"))
		draw_string(PIXEL,Vector2(-width*.5,-15),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,8,Color("#fff0ff"))
	draw_set_transform(Vector2.ZERO)


func selection_extent(id:String)->Vector2:
	match id:
		"LUNA":return Vector2(69,118)
		"MEADOW_MAPLE":return Vector2(118,135)
		"MINIMAP":return logical(map_rect().size*.5)
		"BACKPACK":return bag_rect().size*.54
		"PORTRAIT":return vitals_anchor(Vector2.ONE*(PORTRAIT_RADIUS+4.0))
		"HEALTH","MANA","STAMINA":return vitals_anchor(Vector2(VITAL_WIDTH*.5,VITAL_ROW*.47))
		"CLOCK":return logical(clock_rect().size*.5)
	return Vector2(36,28)

# Preserve aspect ratio independently of the stretched world canvas.
static func vitals_scale(viewport_size: Vector2) -> float:
	return minf(viewport_size.x / DESIGN.x, viewport_size.y / DESIGN.y)

# Only the portrait and resource block are magnified. Rendering, hit targets
# and editor selection share that scale; the clock and map keep their size.
func vital_block_scale() -> float:
	return VITAL_MAGNIFICATION * vitals_scale(get_viewport_rect().size)

func vitals_anchor(point: Vector2) -> Vector2:
	return logical(point * vital_block_scale())

func vital_row_rect(i: int) -> Rect2:
	return Rect2(VITAL_ORIGIN+Vector2(0,i*VITAL_ROW),Vector2(VITAL_WIDTH,VITAL_ROW))

func refresh_player_profile(key:String)->void:
	_portrait=_luna_portrait
	if preload("res://scripts/meadows/meadow_hero_pose_bank.gd").ready_profile(key):
		var portrait:Texture2D=preload("res://ui/meadows_slice/meadow_dialogue_portraits.gd").expression(key,"smile")
		if portrait!=null:_portrait=portrait
	refresh_map_player()
	queue_redraw()

func draw_portrait(canvas:CanvasItem=null) -> void:
	if canvas==null:canvas=self
	var c := PORTRAIT_CENTER
	var r := PORTRAIT_RADIUS
	canvas.draw_texture_rect(PORTRAIT_HALO, Rect2(c - Vector2.ONE * 60.0, Vector2.ONE * 120.0),
		false, Color("#bb7bff"))
	canvas.draw_circle(c, r + 2.4, Color("#2f194d"), true, -1.0, true)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 96:
		var direction := Vector2.from_angle(TAU*float(i)/96.0)
		points.append(c+direction*r)
		uvs.append(Vector2.ONE*.5+direction*.5)
	canvas.draw_polygon(points,PackedColorArray([Color.WHITE]),uvs,_portrait)
	canvas.draw_arc(c, r + 0.6, 0.0, TAU, 96, Color("#bd83fa"), 2.7, true)
	canvas.draw_arc(c, r + 0.9, 0.0, TAU, 96, Color("#f9eaff"), 1.5, true)

func gauge_points(r: Rect2) -> PackedVector2Array:
	var cut := minf(4.0,minf(r.size.x*.25,r.size.y*.5))
	var p := r.position
	var e := r.end
	var m := r.get_center().y
	return PackedVector2Array([Vector2(p.x,m),Vector2(p.x+cut,p.y),Vector2(e.x-cut,p.y),
		Vector2(e.x,m),Vector2(e.x-cut,e.y),Vector2(p.x+cut,e.y)])

func gauge_edge(p: PackedVector2Array,c: Color,width: float,canvas:CanvasItem=null) -> void:
	if canvas==null:canvas=self
	var outline := p.duplicate()
	outline.append(p[0])
	canvas.draw_polyline(outline,c,width,true)

# Retain a symmetric falloff on both pointed ends at every fill level.
func draw_bar_halo(bar: Rect2, tone: Color, strength: float,canvas:CanvasItem=null) -> void:
	if canvas==null:canvas=self
	var r := bar.grow_individual(10.0, 11.0, 10.0, 11.0)
	var cap := minf(14.0, r.size.x * 0.45)
	var modulate_halo := Color(tone, strength)
	canvas.draw_texture_rect_region(BAR_HALO, Rect2(r.position, Vector2(cap, r.size.y)),
		Rect2(0, 0, 28, 64), modulate_halo)
	canvas.draw_texture_rect_region(BAR_HALO, Rect2(r.position + Vector2(cap, 0), Vector2(r.size.x - cap * 2.0, r.size.y)),
		Rect2(28, 0, 108, 64), modulate_halo)
	canvas.draw_texture_rect_region(BAR_HALO, Rect2(Vector2(r.end.x - cap, r.position.y), Vector2(cap, r.size.y)),
		Rect2(136, 0, 28, 64), modulate_halo)

func draw_vital_bar(bar: Rect2, c: Color, fraction: float,canvas:CanvasItem=null) -> void:
	if canvas==null:canvas=self
	draw_bar_halo(bar, c, .30,canvas)
	var rail := gauge_points(bar)
	canvas.draw_colored_polygon(rail, Color("#2b173d"))
	gauge_edge(rail, Color("#28183c"), 2.1,canvas)
	gauge_edge(rail, c.darkened(.15), .8,canvas)
	if fraction <= 0.0:
		return
	var fill := Rect2(bar.position, Vector2(bar.size.x * fraction, bar.size.y))
	var face := gauge_points(fill)
	draw_bar_halo(fill, c, .90,canvas)
	var core := c.lerp(Color.WHITE, .40)
	var bevel := c.darkened(.12)
	canvas.draw_polygon(face, PackedColorArray([c, core, core, c, bevel, bevel]))
	gauge_edge(face, c.lerp(Color.WHITE, .75), 1.20,canvas)

# Rasterize the existing pixel typeface at the final physical font size,
# rather than scaling a tiny 10 px glyph bitmap with the gauge transform.
# Both labels fit the unchanged hit rectangle even with three-digit values.
func vital_text_layout(index:int,amount:String)->Dictionary:
	var scale_px:=vital_block_scale()
	var row:=vital_row_rect(index)
	var left:=roundf((row.position.x+30.)*scale_px)
	var right:=roundf((row.end.x-6.)*scale_px)
	var baseline:=roundf((row.position.y+13.)*scale_px)
	var font_size:=maxi(7,roundi(VITAL_LABEL_SIZE*scale_px))
	var measure:=Vector2.ZERO
	while true:
		measure=Vector2(PIXEL.get_string_size(RESOURCE_WORDS[index],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x,PIXEL.get_string_size(amount,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
		if measure.x+measure.y+maxf(3.,4.*scale_px)<=right-left or font_size<=7:break
		font_size-=1
	return {"label":Vector2(left,baseline),"amount":Vector2(roundf(right-measure.y),baseline),"widths":measure,"size":font_size}

func draw_vitals() -> void:
	draw_texture_rect(_vital_soft_matte,VITAL_SHADOW_RECT,false,VITAL_SHADOW_TINT)
	if _hack_art_suppressed!="PORTRAIT":draw_portrait()
	for i in 3:
		if _hack_art_suppressed not in ["VITALS",["HEALTH","MANA","STAMINA"][i]]:paint_vital_row(self,i)

func paint_vital_row(canvas:CanvasItem,i:int):
	var vals:Array=owner_view.vitals()
	var maxs:Array=owner_view.max_vitals()
	var scale_px:=vital_block_scale()
	canvas.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*scale_px)
	var row := vital_row_rect(i)
	var bar := Rect2(row.position + Vector2(30, 18), Vector2(VITAL_WIDTH - 36, 10))
	var fraction := clampf(float(vals[i]) / maxf(float(maxs[i]), 1.0), 0.0, 1.0)
	draw_vital_bar(bar, RESOURCE_COLORS[i], fraction,canvas)
	var icon_area := Rect2(row.position + Vector2(-7, -6.0), Vector2.ONE * 42.0)
	canvas.draw_texture_rect(RESOURCE_ICONS[i], icon_area, false)
	# Recovery is fractional. Show spendable whole points, not a rounded
	# number that can advertise a cast before its cost is available.
	var amount := "%d / %d" % [floori(vals[i]), roundi(maxs[i])]
	var layout:=vital_text_layout(i,amount)
	canvas.draw_set_transform(Vector2.ZERO)
	var ink:=Color("#fff7ff")
	for entry in [[layout.label,RESOURCE_WORDS[i]],[layout.amount,amount]]:
		canvas.draw_string(PIXEL,entry[0]+Vector2(0,1),entry[1],HORIZONTAL_ALIGNMENT_LEFT,-1,layout.size,Color("#291638ba"))
		canvas.draw_string(PIXEL,entry[0],entry[1],HORIZONTAL_ALIGNMENT_LEFT,-1,layout.size,ink)
	canvas.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*scale_px)

func draw_clock(canvas:CanvasItem=null) -> void:
	if canvas==null:canvas=self
	var face := clock_rect()
	var k := vitals_scale(get_viewport_rect().size)

	# Center the actual label beneath the minimap without a plate or phase icon.
	var label := clock_string()
	var label_width := PIXEL.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, CLOCK_TEXT_SIZE).x
	canvas.draw_set_transform(Vector2(face.get_center().x - label_width * CLOCK_TEXT_X_SCALE * k * .5,
		face.position.y + CLOCK_TEXT_BASELINE * k), 0, Vector2(CLOCK_TEXT_X_SCALE, 1.0) * k)
	canvas.draw_string_outline(PIXEL, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
		CLOCK_TEXT_SIZE, 6, Color("#281632"))
	canvas.draw_string(PIXEL, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
		CLOCK_TEXT_SIZE, Color("#fff9ed"))


# Common material for the selected wand and spell buttons.
# All rings scale within the existing pointer bounds.
func draw_double_halo(center: Vector2, radius: float, intensity: float, cyan_band: bool = true, selected: bool = false, tool_id: String = "",canvas:CanvasItem=null) -> void:
	if canvas==null:canvas=self
	var weight := clampf(radius / 24.0, 0.85, 2.4)
	var glass_radius := radius - .9
	var upper_radius := glass_radius - maxf(2.5, weight * 1.8)
	var lower_radius := upper_radius - weight * 2.4
	var shade := Vector2.ONE * (radius * 1.45 + 3.0)
	canvas.draw_texture_rect(_soft_shadow, Rect2(center + Vector2(0, 2.0) - shade, shade * 2.0), false, STICKER_SHADOW_TINT)
	var ink_width := 1.95 if radius < 30.0 else 2.65
	var ink_inner := glass_radius - .55
	var glass:=tool_glass(tool_id)
	var accent:=TOOL_HALO_LILAC if tool_id.is_empty() or tool_id=="wand" else Color(glass).darkened(.13)
	canvas.draw_circle(center, glass_radius, glass, true, -1.0, true)
	if selected:
		draw_selected_ring(center, ink_inner + ink_width * .5, ink_width,canvas)
	else:
		canvas.draw_arc(center, ink_inner + ink_width * .5, 0.0, TAU, 96, STICKER_INK, ink_width, true)
	canvas.draw_arc(center, upper_radius, 0.0, TAU, 64,
		Color(accent, .38 * intensity), weight * .85, true)
	# Long violet upper band and shorter cyan lower band remain legible at 38 px.
	canvas.draw_arc(center, upper_radius, deg_to_rad(187.0), deg_to_rad(315.0), 42,
		Color(accent, .92 * intensity), weight * 1.12, true)
	if cyan_band:
		canvas.draw_arc(center, lower_radius, deg_to_rad(24.0), deg_to_rad(128.0), 36,
			Color(TOOL_HALO_CYAN, .94 * intensity), weight * .96, true)


func draw_selected_ring(center: Vector2, radius: float, width: float,canvas:CanvasItem=null) -> void:
	if canvas==null:canvas=self
	canvas.draw_arc(center, radius, 0.0, TAU, 96, Color(SELECT_GLOW,.15), width + 10.0, true)
	canvas.draw_arc(center, radius, 0.0, TAU, 96, Color(SELECT_GLOW,.30), width + 6.0, true)
	canvas.draw_arc(center, radius, 0.0, TAU, 96, Color(SELECT_GLOW,.78), width + 2.4, true)
	canvas.draw_arc(center, radius, 0.0, TAU, 96, SELECT_CORE, width, true)


func draw_catalog_hub(hub: Vector2, mouse: Vector2) -> void:
	var a := wheel_hub_opacity(mouse)
	if a < .01:
		return
	var ink := Color(.98,.93,1.0,a)
	for i in 9:
		var offset := Vector2((i % 3) * 9 - 12.5, floori(i / 3.0) * 9 - 12.5)
		draw_style_box(slot_plate(ink, 1), Rect2(hub + offset, Vector2(7,7)))


func draw_catalog() -> void:
	var point := catalog_ui_point(get_viewport().get_mouse_position())
	draw_texture_rect(_soft_shadow,CATALOG_BOUNDS.grow(40),false)
	draw_style_box(_slot_ink,CATALOG_BOUNDS.grow(2))
	draw_style_box(slot_plate(Color("#f0defa"), 13),CATALOG_BOUNDS)
	draw_string(PIXEL,CATALOG_BOUNDS.position + Vector2(22,34),"Все артефакты",HORIZONTAL_ALIGNMENT_LEFT,-1,19,INK)
	var cross := CATALOG_BOUNDS.position + Vector2(CATALOG_BOUNDS.size.x - 24,25)
	draw_line(cross-Vector2(5,5),cross+Vector2(5,5),INK,2.0,true)
	draw_line(cross-Vector2(-5,5),cross+Vector2(-5,5),INK,2.0,true)
	var visible_tools:=catalog_tools()
	for index in visible_tools.size():
		var id := visible_tools[index]
		var tile := catalog_tile(index)
		var tone := Color("#dec5f1") if tile.has_point(point) or id == active_tool() else Color("#f9efff")
		draw_style_box(slot_plate(tone, 10),tile)
		if id == active_tool():
			for width in [6, 3, 1]:
				var border := slot_plate(Color.TRANSPARENT, 10)
				border.draw_center = false
				border.border_color = SELECT_CORE if width == 1 else Color(SELECT_GLOW,.23 if width == 6 else .56)
				border.set_border_width_all(width)
				draw_style_box(border,tile)
		paint_tool_foreground(tile.position + Vector2(tile.size.x * .5,43),57.0,id,1.0)
		# Stars sit in their own target; clicking them never changes the active tool.
		var star := catalog_star(tile)
		var pinned := favorites.has(id)
		draw_catalog_star(star.get_center(),pinned,pinned or _free_favorite_slot()>=0,star.has_point(point))
		var lines := catalog_label(id).replace(" ", "\n").split("\n")
		var font_size := catalog_font_size(lines,tile.size.x-6.0)
		for line in lines.size():
			draw_string(PIXEL,tile.position + Vector2(3,81 + line * 11 if lines.size() > 1 else 88),
				lines[line],HORIZONTAL_ALIGNMENT_CENTER,tile.size.x-6.0,font_size,INK)


func catalog_font_size(lines: PackedStringArray, width: float) -> int:
	var pts := 9
	for line in lines:
		while pts > 6 and PIXEL.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x > width:
			pts -= 1
	return pts


func draw_catalog_star(center: Vector2, pinned: bool, enabled: bool, hovered: bool) -> void:
	var path := PackedVector2Array()
	for i in 10:
		path.append(center + Vector2.UP.rotated(TAU * i / 10.0) * (9.0 if i % 2 == 0 else 4.2))
	if pinned:
		draw_colored_polygon(path,Color("#ffdf6d"))
	path.append(path[0])
	draw_polyline(path,Color("#94601f") if pinned else (Color("#62437a") if enabled else Color("#ad95b9")),2.0 if hovered and enabled else 1.45,true)


func wand_presentation() -> Dictionary:
	return WAND_PRESENTATION.get(owner_view.active_character_key(), WAND_PRESENTATION["LUNA"])



func wand_sampling_art() -> Texture2D:
	if owner_view.has_method("tool_preview_texture"):
		var preview:Texture2D=owner_view.tool_preview_texture("wand")
		if preview!=null:return preview
	return SmallArt.item_texture(wand_presentation()["art"])


func catalog_label(id: String) -> String:
	if id == "wand":
		return str(wand_presentation()["label"])
	return CATALOG_NAMES.get(id, "")


func paint_showcase_tool(center: Vector2, radius: float, id: String, opacity: float = 1.0, selected: bool = false) -> void:
	draw_double_halo(center,radius,.82,false,selected,id)
	var ratio := 1.73
	if id == "wand":
		ratio = WAND_ICON_TO_RADIUS
	elif id == "prism":
		ratio = PRISM_ICON_TO_RADIUS
	paint_tool_foreground(center, radius * ratio, id, opacity)
	if id in ["tamagotchi","tamagotchi-care"] and owner_view.has_method("tool_preview_texture") and owner_view.utility_artifacts.capsule.occupied():
		var marker:=center+Vector2(radius*.72,-radius*.72)
		draw_circle(marker,6.8,Color("#443052"),true,-1.,true)
		draw_circle(marker,5.1,Color("#9ae7ba"),true,-1.,true)
		draw_circle(marker-Vector2(1.0,1.3),1.6,Color("#faffed"),true,-1.,true)


func paint_tool_foreground(center: Vector2, edge: float, id: String, opacity: float = 1.0) -> void:
	if returning_drag_item=="TOOL_PREVIEW/"+id:return
	var tex: Texture2D = wand_sampling_art() if id == "wand" else showcase_tool_art(id)
	if tex == null:
		return
	var dims := tex.get_size()
	var icon := dims * (edge / maxf(dims.x,dims.y))
	var rect:=Rect2(center-icon*.5,icon)
	var tint:=Color(1,1,1,opacity)
	rift_icon_calls.append({"key":owner_view.rift.hud_key(id),"texture":tex,"rect":rect,"transform":_native_icon_transform,"tint":tint})
	# Preserve the 2D wand/prism treatment, but native 3D viewports
	# need the same alpha-weighted footprint integration as the other icons.
	if id in ["wand","prism"] and not owner_view.has_method("tool_preview_texture"):
		draw_texture_rect(tex,rect,false,tint)
	else:
		_native_icon_calls.append({"texture":tex,"rect":rect,"transform":_native_icon_transform,"tint":tint})


func draw_prism_tool(center: Vector2, radius: float) -> void:
	draw_double_halo(center, radius, 1.0, false, false, "prism")
	var art_size := PRISM_FOREGROUND.get_size()
	var icon := art_size * (radius * 1.26 / maxf(art_size.x, art_size.y))
	var rect:=Rect2(center - icon * 0.5, icon)
	rift_icon_calls.append({"key":"T:prism","texture":PRISM_FOREGROUND,"rect":rect,"transform":_native_icon_transform})
	draw_texture_rect(PRISM_FOREGROUND, rect, false)


func _set_tool_draw_scale(offset: Vector2, factor: float) -> void:
	var k := vitals_scale(get_viewport_rect().size)
	draw_set_transform(tool_center() + offset * k, 0, Vector2.ONE * (k * factor))
	_native_icon_transform=Transform2D(0.0,Vector2.ONE*(k*factor),0.0,tool_center()+offset*k)


func draw_tools() -> void:
	if _hack_art_suppressed=="WAND_SLOT" and active_tool()!="wand":return
	_set_tool_draw_scale(Vector2.ZERO, _hover_scales[2])
	if ((native_drag_model or native_flat_drag) and dragged_item=="TOOL_PREVIEW/"+active_tool()) or returning_drag_item=="TOOL_PREVIEW/"+active_tool():
		draw_double_halo(Vector2.ZERO,51.,.82,false,false,active_tool())
		return
	if not owner_view.tool_is_carried(active_tool()):
		draw_texture_rect(art("tools/radial/empty"), Rect2(-52, -52, 104, 104), false)
		return
	if owner_view._selected_pocket() and owner_view.tool_showcase_enabled:
		# The carried artifact remains reachable, without the misleading
		# spell/compass selection decoration of the currently inactive tool.
		paint_showcase_tool(Vector2.ZERO,51.,active_tool(),.72,false)
		return
	if active_tool() == "wand":
		for i in (SPELL_COUNT if owner_view.active_character_key()=="LUNA" else 0):
			var offset := Vector2.from_angle(deg_to_rad(SPELL_FIRST_ANGLE + i * SPELL_ANGLE_STEP)) * SPELL_REACH
			_set_tool_draw_scale(offset, _hover_scales[3 + i] * SPELL_VISUAL_SCALE)
			var p := Vector2.ZERO
			var spell: int=owner_view.magic.slots[i]
			var art_index:int={11:4,12:5,13:6,14:7,15:8}.get(spell,spell)
			if spell<0:continue
			var chosen: bool = spell == owner_view.magic.selected
			var cooldown: float = owner_view.magic.cooldowns[spell]
			var shade := Vector2.ONE * (SPELL_RADIUS + 11.0)
			draw_texture_rect(_soft_shadow, Rect2(p + Vector2(0, 2.0) - shade, shade * 2.0),
				false, STICKER_SHADOW_TINT)
			if spell in [0,1,2,3,owner_view.Magic.HACK,owner_view.Magic.LOVE,13,14,15]:
				var art_size := _spell_images[art_index].get_size()
				var icon_size := art_size * (40.0 / maxf(art_size.x, art_size.y))
				draw_texture_rect(SmallArt.sampling_texture(_spell_images[art_index]), Rect2(p - icon_size * 0.5, icon_size),
					false, Color("#c1aacd") if cooldown > 0.0 else Color.WHITE)
			else:
				var label:String="Эхо" if spell==6 else ("Нова" if spell==owner_view.Magic.SUPERNOVA else owner_view.magic.catalogue()[spell].name)
				var pt:=9
				while pt>6 and PIXEL.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>40.:pt-=1
				draw_string(PIXEL,p+Vector2(-20,3),label,HORIZONTAL_ALIGNMENT_CENTER,40,pt,Color("#c1aacd") if cooldown>0.0 else Color.WHITE)
			if chosen:
				draw_selected_ring(p, SPELL_RADIUS - .1, 1.65)
			if cooldown > 0.0:
				var duration: float = owner_view.magic.catalogue()[spell]["cooldown"]
				draw_arc(p, SPELL_RADIUS + 1.0, -PI * 0.5, -PI * 0.5 + TAU * cooldown / duration,
					48, Color("#75ddf8"), 2.2, true)
		if _hack_art_suppressed=="WAND_SLOT":return
		_set_tool_draw_scale(Vector2.ZERO, _hover_scales[2])
		draw_double_halo(Vector2.ZERO, 51.0, 1.0, false, false, "wand")
		# The approved symbol is separate from the holder so it stays untouched.
		paint_tool_foreground(Vector2.ZERO, 51.0 * WAND_ICON_TO_RADIUS, "wand")
	elif owner_view.tool_showcase_enabled:
		if _hack_art_suppressed=="WAND_SLOT":return
		if active_tool()=="time-button" and owner_view._tool_press_age >= 0.0 and owner_view._tool_press_age < owner_view.TOOL_DRAG_HOLD:
			_set_tool_draw_scale(Vector2.ZERO,.92)
		paint_showcase_tool(Vector2.ZERO,51.0,active_tool())
	elif active_tool() == "prism":
		draw_prism_tool(Vector2.ZERO, 51.0)
	else:
		var tool := active_tool()
		var icon := art("tools/radial/" + tool)
		var face := Rect2(Vector2.ONE * -TOOL_ICON_RADIUS, Vector2.ONE * TOOL_ICON_RADIUS * 2.0)
		var shade := face.grow(17.0)
		shade.position.y += 4.0
		draw_texture_rect(_soft_shadow, shade, false, STICKER_SHADOW_TINT)
		if not _tool_mattes.has(tool):
			var path := STICKER_MATTE_ROOT + "tool_" + tool + ".png"
			_tool_mattes[tool] = load(path) if ResourceLoader.exists(path) else null
		var matte: Texture2D = _tool_mattes[tool]
		if matte != null:
			draw_texture_rect(matte, face.grow(STICKER_MATTE_PAD), false)
		draw_texture_rect(icon, face, false)



func draw_map(canvas:CanvasItem=null) -> void:
	if canvas==null:canvas=self
	var marks: Dictionary = owner_view.map_points()
	var k := vitals_scale(get_viewport_rect().size)
	var map := map_rect()
	var shade := map.grow(k * 23.0)
	shade.position.y += k * 5.0
	canvas.draw_texture_rect(_soft_shadow, shade, false)
	canvas.draw_texture_rect(map_art(), map, false)
	for identity in marks:
		var marker := map_marker(String(identity), marks[identity])
		if not marker.is_empty():
			draw_sticker(marker["texture"], map_screen_point(marker["position"]), float(marker.get("width",MAP_ENTITY_WIDTH)) * k,canvas)



static func map_player_texture(profile: String) -> Texture2D:
	return MAP_PLAYER_BY_PROFILE.get(profile.to_upper(), MAP_PLAYER_FALLBACK)


func refresh_map_player() -> void:
	if not is_instance_valid(owner_view) or not is_instance_valid(owner_view.actor):
		_map_player_icon.hide()
		return
	var current := map_player_texture(owner_view.active_character_key())
	# The atlas has no authored cave placement yet. Never show a false
	# meadow pin clamped to its edge when Luna is underground.
	var region: String=owner_view._entity_location(owner_view.actor.position)
	# The prototype field is the existing atlas's canonical meadow region.
	if region==owner_view.LevelID:region=WORLD_MAP.Meadows.LOCATION_ID
	_world_map.show_places(_world_map.discovered.duplicate(),region)
	if region==WORLD_MAP.Meadows.LOCATION_ID:
		_world_map.set_player(((owner_view.actor.position-MAP_FIELD.position)/MAP_FIELD.size).clamp(Vector2.ZERO,Vector2.ONE),current)
	var drag = owner_view.map_drag
	var preview:Vector2=drag.pointer_foot if drag.dragging and drag.big else Vector2.INF
	if _world_map.dragged_foot!=preview:
		_world_map.dragged_foot=preview
		if map_large:_world_map.queue_redraw()
	if not map_visible or blind_map_hidden:
		_map_player_icon.hide()
		return
	if _map_player_icon.texture != current:
		_map_player_icon.texture = current
		_map_player_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if current == MAP_PLAYER_FALLBACK else CanvasItem.TEXTURE_FILTER_NEAREST
	var k := vitals_scale(get_viewport_rect().size)
	var width := maxf(1.0, roundf(MAP_PLAYER_WIDTH * k))
	var dimensions := Vector2(width, maxf(1.0, roundf(width * current.get_height() / current.get_width())))
	var foot := map_screen_point(owner_view.actor.position)
	if drag.dragging and not drag.big and map_rect().has_point(drag.pointer_foot):foot=drag.pointer_foot
	_map_player_icon.position = (foot - dimensions * Vector2(.5,.91)).round()
	_map_player_icon.size = dimensions
	_map_player_icon.show()

# Current discoveries store Vector2 coordinates. Later attached scene systems
# can use a distinct entity identity and a separate marker kind.
func map_marker(identity: String, record: Variant) -> Dictionary:
	var kind := identity
	var position: Variant = record
	if record is Dictionary:
		kind = str(record.get("kind", identity))
		position = record.get("position")
	var texture: Texture2D = MAP_STICKERS.get(kind)
	if texture == null or not position is Vector2:
		return {}
	return {"texture": texture, "position": position,"width":17.0 if kind=="player" else MAP_ENTITY_WIDTH}


func draw_sticker(tex: Texture2D, foot: Vector2, width: float,canvas:CanvasItem=null) -> void:
	if canvas==null:canvas=self
	var dimensions := Vector2(width,width*tex.get_height()/tex.get_width())
	var origin := (foot-dimensions*Vector2(.5,.91)).round()
	canvas.draw_texture_rect(SmallArt.sampling_texture(tex),Rect2(origin,dimensions.round()),false)

func word(p:Vector2,text:String,font_size:int,c:Color)->void:
	draw_string_outline(PIXEL,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,2,Color("#29193c"))
	draw_string(PIXEL,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,c)

func frame(r:Rect2,c:Color,width:float)->void:
	draw_rect(r,c,false,width)

func corners(center:Vector2,extent:Vector2,c:Color)->void:
	for u in [-1,1]:
		for v in [-1,1]:
			var p:=center+Vector2(u*extent.x,v*extent.y)
			draw_polyline(PackedVector2Array([p-Vector2(9*u,0),p,p-Vector2(0,9*v)]),c,3.0,true)

# Share the same game-time label between the HUD and the hidden editor.
func clock_string() -> String:
	var minute: int = owner_view.minute_of_day()
	return "%02d:%02d" % [floori(float(minute)/60),minute%60]
