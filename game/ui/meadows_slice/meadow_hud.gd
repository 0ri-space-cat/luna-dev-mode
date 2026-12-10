extends Control
## Artwork is independent of state. All coordinates here are logical HUD pixels.
signal picked(target: String)
const ROOT := "res://assets/meadows_slice/ui/"
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const INK := Color("#3d255e")
const TOOL_FROM_CORNER := Vector2(79, 73)
const TOOL_ICON_RADIUS := 65.0
const SPELL_RADIUS := 19.0
const SPELL_REACH := 102.0
const SPELL_FIRST_ANGLE := -113.0
const SPELL_ANGLE_STEP := -25.0
const CLOCK_SIZE := Vector2(194, 69)
const DESIGN := Vector2(1280, 720)
# The texture is a decorative illustration, not a projected collision plate.
# Map playable ground to the illustrated clearing, separate from the silhouettes.
const MAP_FIELD := Rect2(162,325,978,238)
const MAP_CLEARING := Rect2(.23,.49,.59,.31)
const ART_TOOLS := ["wand","prism"]
const ITEM_ART := {"": "", "HEALTH_POTION":"potion","MAP":"map","DONUT":"donut"}
const SPELL_ART := ["fire","ice","bolt","wind"]
const SPELL_COUNT := 4
const PHASE_ARC := ["morning","day","evening","night"]
const RESOURCE_COLORS := [Color("#ee77dc"),Color("#55d8f8"),Color("#ffd565")]
const RESOURCE_ICONS := ["health","mana","stamina"]
const PORTRAIT_CENTER := Vector2(63, 61)
const PORTRAIT_RADIUS := 47.0
const VITAL_ORIGIN := Vector2(111, 12)
const VITAL_ROW := 31.0
const VITAL_WIDTH := 255.0
const RESOURCE_WORDS := ["ЗДОРОВЬЕ","МАНА","ВЫНОСЛИВОСТЬ"]
const WORLD_MAP = preload("res://scripts/skeleton/eternia_map_2d.gd")
const MAP_ART = preload("res://assets/meadows_slice/ui/minimap/stickers/meadow-painted.webp")
const MAP_BORDER = preload("res://assets/meadows_slice/ui/minimap/map_outline.gdshader")
const MAP_OUTLINE_PADDING := 0.036
const WOOD_STICKER = preload("res://assets/meadows_slice/world/firewood_test.svg")
const STONE_STICKER = preload("res://assets/meadows_slice/world/firestone_test.svg")
const MAP_PLAYER = preload("res://assets/meadows_slice/ui/minimap/stickers/luna.svg")
const MAP_STICKERS := {
	"tree": preload("res://assets/meadows_slice/ui/minimap/stickers/tree.svg"),
	"fox": preload("res://assets/meadows_slice/ui/minimap/stickers/fox.svg"),
	"cat": preload("res://assets/meadows_slice/ui/minimap/stickers/cat.svg"),
	"fridge": preload("res://assets/meadows_slice/ui/minimap/stickers/fridge.svg"),
	"wood": WOOD_STICKER,
	"stone": STONE_STICKER,
	"slime": preload("res://assets/meadows_slice/ui/minimap/stickers/slime.svg"),
	"DONUT": preload("res://assets/meadows_slice/ui/minimap/stickers/donut.svg"),
	"HEALTH_POTION": preload("res://assets/meadows_slice/ui/minimap/stickers/potion.svg"),
	"MAP": preload("res://assets/meadows_slice/ui/minimap/stickers/map.svg"),
}

var owner_view: Node
var zoom_steps := 0:
	set(value):
		zoom_steps = value
		if is_instance_valid(_map_plate) and _map_plate.is_inside_tree():
			_update_minimap_plate()
var map_visible := true:
	set(value):
		map_visible = value
		if is_instance_valid(_map_plate):
			_map_plate.visible = value
var map_large := false
var _world_map := WORLD_MAP.new()
var _map_plate := ColorRect.new()
var _vital_panel := StyleBoxFlat.new()
var _spell_images: Array[AtlasTexture] = []
var bag_open := false
var items: Array[String] = ["HEALTH_POTION","MAP","DONUT","","",""]
var locked_slots: Array[int] = []
var slot_selected := -1
var available_tools: Array[String] = ["wand"]
var tool_index := 0
var wheel_open := false
var tool_down := false
var surveying := false
var target := ""
var _art := {}
var _portrait: Texture2D

func setup(view: Node) -> void:
	owner_view = view
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_resize_map)
	_portrait = art("vitals/portrait-luna-clean-v1")
	_vital_panel.bg_color = Color("#211831ac")
	_vital_panel.border_color = Color("#302046de")
	_vital_panel.set_border_width_all(2)
	_vital_panel.set_corner_radius_all(13)
	for spell in SPELL_ART:
		var texture := art("tools/art/" + spell)
		var clip := AtlasTexture.new()
		clip.atlas = texture
		clip.region = Rect2(texture.get_image().get_used_rect())
		clip.filter_clip = true
		_spell_images.append(clip)
	_map_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_plate.show_behind_parent = true
	var plate_material := ShaderMaterial.new()
	plate_material.shader = MAP_BORDER
	plate_material.set_shader_parameter("map_art", MAP_ART)
	_map_plate.material = plate_material
	add_child(_map_plate)
	add_child(_world_map)
	_world_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_map.landmarks = WORLD_MAP.LANDMARKS
	_world_map.routes = WORLD_MAP.ROUTES
	# QA fixture only visits Meadows; never fabricate the player's campaign discoveries.
	var known: Array[String] = [WORLD_MAP.Meadows.LOCATION_ID]
	_world_map.show_places(known,known[0])
	_world_map.hide()
	_resize_map()

func _resize_map() -> void:
	var visible_size := get_viewport_rect().size
	_world_map.size = Vector2(680,440)*vitals_scale(visible_size)
	_world_map.position = (visible_size-_world_map.size)*.5
	_update_minimap_plate()
	queue_redraw()


func _update_minimap_plate() -> void:
	var r := map_rect()
	var padded := r.grow(r.size.x * MAP_OUTLINE_PADDING)
	_map_plate.position = padded.position
	_map_plate.size = padded.size
	_map_plate.visible = map_visible

func toggle_world_map() -> void:
	map_large = not map_large
	_world_map.visible = map_large
	queue_redraw()

func art(key: String) -> Texture2D:
	if not _art.has(key):
		_art[key] = load(ROOT + key + ".webp")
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
	var size_px := Vector2.ONE*(166.0+6.0*zoom_steps)*k
	return Rect2(Vector2(visible_size.x-size_px.x-10.0*k,8.0*k),size_px)

func clock_rect() -> Rect2:
	var k := vitals_scale(get_viewport_rect().size)
	var map := map_rect()
	return Rect2(Vector2(map.position.x - (CLOCK_SIZE.x + 12.0) * k, 12.0 * k), CLOCK_SIZE * k)


func tool_center() -> Vector2:
	var size_px := get_viewport_rect().size
	return size_px - TOOL_FROM_CORNER * vitals_scale(size_px)


func spell_center(slot: int) -> Vector2:
	var k := vitals_scale(get_viewport_rect().size)
	return tool_center() + Vector2.from_angle(deg_to_rad(SPELL_FIRST_ANGLE + slot * SPELL_ANGLE_STEP)) * SPELL_REACH * k


func map_origin() -> Vector2:
	return logical(map_rect().get_center())

func map_screen_point(world: Vector2) -> Vector2:
	var r := map_rect()
	var in_field := ((world-MAP_FIELD.position)/MAP_FIELD.size).clamp(Vector2.ZERO,Vector2.ONE)
	return r.position + (MAP_CLEARING.position + in_field * MAP_CLEARING.size) * r.size

func bag_rect() -> Rect2:
	return Rect2(10,552 if bag_open else 571,127,156 if bag_open else 137)

func slot_rect(i: int) -> Rect2:
	return Rect2(144+56*(i % 6),638-56*floori(float(i)/6.0),53,59)

func active_tool() -> String:
	return available_tools[tool_index]

func hit(point: Vector2) -> String:
	var p := logical(point)
	var q := point / vitals_scale(get_viewport_rect().size)
	if q.distance_to(PORTRAIT_CENTER) <= PORTRAIT_RADIUS+3.0:return "PORTRAIT"
	for i in 3:
		if vital_row_rect(i).has_point(q):return ["HEALTH","MANA","STAMINA"][i]
	if clock_rect().has_point(point):return "CLOCK"
	if map_visible and map_rect().has_point(point):return "MINIMAP"
	if bag_rect().has_point(p):return "BACKPACK"
	if bag_open:
		for i in items.size():
			if slot_rect(i).has_point(p):return ("BACKPACK_SLOT_%d" % i) if items[i].is_empty() else ("ITEM_"+items[i])
	var k := vitals_scale(get_viewport_rect().size)
	if not wheel_open and point.distance_to(tool_center()) < 53.0 * k:return "WAND_SLOT"
	if active_tool() == "wand":
		for i in SPELL_COUNT:
			if point.distance_to(spell_center(i)) < (SPELL_RADIUS + 3.0) * k:return "SPELL_%d" % i
	return ""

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

func mouse_down(point: Vector2) -> bool:
	if map_large:return true
	var id := hit(point)
	if surveying:
		picked.emit(id)
		return true
	match id:
		"BACKPACK":bag_open = not bag_open;slot_selected = -1;return true
		"WAND_SLOT":tool_down=true;wheel_open=true;return true
		"MINIMAP":toggle_world_map();return true
	if id.begins_with("SPELL_"):
		owner_view.magic.select(int(id.trim_prefix("SPELL_")))
		return true
	if id.begins_with("ITEM_"):
		slot_selected = items.find(id.trim_prefix("ITEM_"))
		return true
	return not id.is_empty()

func mouse_up(point: Vector2) -> bool:
	if not tool_down:return false
	tool_down=false
	var p := logical(point)
	var center := wheel_center()
	for i in available_tools.size():
		if p.distance_to(wheel_slot(center,i)) < 42:
			tool_index=i
			break
	wheel_open=false
	return true

func wheel_center() -> Vector2:
	var raw := logical(owner_view.luna_screen() - Vector2(0,100))
	return Vector2(clampf(raw.x,150,1130),clampf(raw.y,148,572))

func wheel_slot(hub: Vector2, i: int) -> Vector2:
	return hub + Vector2.UP.rotated(TAU * float(i) / 8.0) * 115.0

func _draw() -> void:
	if owner_view == null or not is_instance_valid(owner_view.actor):return
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*vitals_scale(get_viewport_rect().size))
	draw_vitals()
	draw_set_transform(clock_rect().position,0,Vector2.ONE*vitals_scale(get_viewport_rect().size))
	draw_clock()
	draw_set_transform(Vector2.ZERO)
	if map_visible:
		draw_map()
	draw_set_transform(Vector2.ZERO,0,get_viewport_rect().size / DESIGN)
	draw_texture_rect(art("inventory/backpack_open" if bag_open else "inventory/backpack_closed"),bag_rect(),false)
	if bag_open:
		for i in items.size():
			var r := slot_rect(i)
			draw_texture_rect(art("inventory/slots/5"),r,false,Color(1,0.70,0.70) if i in locked_slots else Color.WHITE)
			if not items[i].is_empty():
				draw_texture_rect(art("inventory/items/"+ITEM_ART[items[i]]),Rect2(r.position+Vector2(10,12),Vector2(33,33)),false)
			if slot_selected==i:frame(r.grow(-1),Color("#8eeaff"),2.0)
	if slot_selected>=0 and bag_open and slot_selected<items.size():
		var labels := {"HEALTH_POTION":"Зелье здоровья","MAP":"Карта","DONUT":"Пончик"}
		word(Vector2(470,697),labels.get(items[slot_selected],""),12,Color("#fff2ff"))
	draw_set_transform(tool_center(),0,Vector2.ONE*vitals_scale(get_viewport_rect().size))
	draw_tools()
	draw_set_transform(Vector2.ZERO,0,get_viewport_rect().size / DESIGN)
	if wheel_open:
		var hub := wheel_center()
		for i in 8:
			var p := wheel_slot(hub,i)
			draw_texture_rect(art("tools/radial/"+(available_tools[i] if i<available_tools.size() else "empty")),Rect2(p-Vector2(44,44),Vector2(88,88)),false)
	if surveying:
		word(Vector2(435,694),"Выбери цель",11,Color("#e4faff"))
		var id := hit(get_viewport().get_mouse_position())
		if id.is_empty():id = owner_view.world_hit(get_viewport().get_mouse_position())
		if not id.is_empty():corners(anchor_for(id),selection_extent(id),Color("#a8f3ff"))
	if not target.is_empty():
		corners(anchor_for(target),selection_extent(target),Color("#a8f3ff"))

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

# Only this block keeps one scale on both axes. Coordinates are shared with
# the pointer and the editor so the clickable areas track the visible pixels.
static func vitals_scale(viewport_size: Vector2) -> float:
	return minf(viewport_size.x / DESIGN.x, viewport_size.y / DESIGN.y)

func vitals_anchor(point: Vector2) -> Vector2:
	return logical(point * vitals_scale(get_viewport_rect().size))

func vital_row_rect(i: int) -> Rect2:
	return Rect2(VITAL_ORIGIN+Vector2(0,i*VITAL_ROW),Vector2(VITAL_WIDTH,VITAL_ROW))

func draw_portrait() -> void:
	var c := PORTRAIT_CENTER
	var r := PORTRAIT_RADIUS
	draw_circle(c,r+9,Color("#a065ef22"),true,-1,true)
	draw_circle(c,r+5,Color("#a065ef55"),true,-1,true)
	draw_circle(c,r+3,INK,true,-1,true)
	draw_circle(c,r+1.6,Color("#e9baff"),true,-1,true)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 96:
		var direction := Vector2.from_angle(TAU*float(i)/96.0)
		points.append(c+direction*r)
		uvs.append(Vector2.ONE*.5+direction*.5)
	draw_polygon(points,PackedColorArray([Color.WHITE]),uvs,_portrait)
	draw_arc(c,r,0,TAU,96,Color("#c982f2"),1.1,true)

func gauge_points(r: Rect2) -> PackedVector2Array:
	var cut := minf(4.0,minf(r.size.x*.25,r.size.y*.5))
	var p := r.position
	var e := r.end
	var m := r.get_center().y
	return PackedVector2Array([Vector2(p.x,m),Vector2(p.x+cut,p.y),Vector2(e.x-cut,p.y),
		Vector2(e.x,m),Vector2(e.x-cut,e.y),Vector2(p.x+cut,e.y)])

func gauge_edge(p: PackedVector2Array,c: Color,width: float) -> void:
	var outline := p.duplicate()
	outline.append(p[0])
	draw_polyline(outline,c,width,true)

func draw_vitals() -> void:
	var vals: Array = owner_view.vitals()
	var maxs: Array = owner_view.max_vitals()
	draw_style_box(_vital_panel, Rect2(89,8,283,108))
	draw_portrait()
	for i in 3:
		var row := vital_row_rect(i)
		var c: Color = RESOURCE_COLORS[i]
		var bar := Rect2(row.position+Vector2(31,18),Vector2(VITAL_WIDTH-37,8))
		var icon := art("vitals/icons/"+RESOURCE_ICONS[i])
		var scale_factor := 24.0/maxf(icon.get_width(),icon.get_height())
		var icon_size := icon.get_size()*scale_factor
		draw_texture_rect(icon,Rect2(row.position+Vector2(3,3)+(Vector2.ONE*24.0-icon_size)*.5,icon_size),false)
		word(row.position+Vector2(31,13),RESOURCE_WORDS[i],10,Color("#fff0ff"))
		var amount := "%d / %d" % [roundi(vals[i]),roundi(maxs[i])]
		var amount_width := PIXEL.get_string_size(amount,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x
		word(Vector2(bar.end.x-amount_width,row.position.y+13),amount,10,Color("#fff0ff"))
		var track := gauge_points(bar)
		gauge_edge(track,Color(c,.18),6.0)
		draw_colored_polygon(track,Color("#302046"))
		gauge_edge(track,c.lightened(.22),1.25)
		var frac := clampf(float(vals[i])/maxf(float(maxs[i]),1.0),0.0,1.0)
		if frac>0.0:
			var fill := bar.grow(-1.1)
			fill.size.x *= frac
			draw_colored_polygon(gauge_points(fill),c)

func draw_clock() -> void:
	var minute: int = owner_view.minute_of_day()
	var phase: int = owner_view.world_clock.phase()
	var display := Vector2.ZERO
	var im := art("clock/"+PHASE_ARC[phase])
	draw_texture_rect(im,Rect2(display,CLOCK_SIZE),false)
	draw_rect(Rect2(display+Vector2(124,29),Vector2(58,26)),[Color("#715080"),Color("#3a5988"),Color("#694880"),Color("#3e3b71")][phase])
	word(display+Vector2(126,46),"%02d:%02d" % [floori(float(minute)/60),minute%60],10,Color("#f9eaff"))

func draw_tools() -> void:
	if active_tool() == "wand":
		for i in SPELL_COUNT:
			var p := Vector2.from_angle(deg_to_rad(SPELL_FIRST_ANGLE + i * SPELL_ANGLE_STEP)) * SPELL_REACH
			var chosen: bool = i == owner_view.magic.selected
			var cooldown: float = owner_view.magic.cooldowns[i]
			draw_circle(p + Vector2(1, 2), SPELL_RADIUS + 2.0, Color("#281b43a8"), true, -1.0, true)
			draw_circle(p, SPELL_RADIUS + 1.0, INK, true, -1.0, true)
			draw_circle(p, SPELL_RADIUS - 1.6, Color("#f5ddff") if chosen else Color("#e3d2f3"), true, -1.0, true)
			var art_size := _spell_images[i].get_size()
			var icon_size := art_size * (28.0 / maxf(art_size.x, art_size.y))
			draw_texture_rect(_spell_images[i], Rect2(p - icon_size * 0.5, icon_size),
				false, Color("#c1aacd") if cooldown > 0.0 else Color.WHITE)
			if chosen:
				draw_arc(p, SPELL_RADIUS - 3.0, 0.0, TAU, 48, Color("#fff1fe"), 1.1, true)
			if cooldown > 0.0:
				var duration: float = owner_view.magic.SPELLS[i]["cooldown"]
				draw_arc(p, SPELL_RADIUS + 1.0, -PI * 0.5, -PI * 0.5 + TAU * cooldown / duration,
					48, Color("#75ddf8"), 2.2, true)
	var icon := art("tools/radial/" + active_tool())
	draw_texture_rect(icon, Rect2(Vector2.ONE * -TOOL_ICON_RADIUS, Vector2.ONE * TOOL_ICON_RADIUS * 2.0), false)


func draw_map() -> void:
	var marks: Dictionary = owner_view.map_points()
	var k := vitals_scale(get_viewport_rect().size)
	for identity in marks:
		# The public maple is drawn into the decorative landmark.
		if identity == "tree":
			continue
		var point: Dictionary = marks[identity]
		var sticker: Texture2D = MAP_STICKERS.get(point["kind"])
		if sticker != null:
			draw_sticker(sticker, map_screen_point(point["position"]), 20.0 * k)
	draw_sticker(MAP_PLAYER, map_screen_point(owner_view.actor.position), 26.0 * k)

func draw_sticker(tex: Texture2D, foot: Vector2, width: float) -> void:
	var dimensions := Vector2(width,width*tex.get_height()/tex.get_width())
	draw_texture_rect(tex,Rect2(foot-dimensions*Vector2(.5,.91),dimensions),false)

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

func clock_string() -> String:
	var minute: int = owner_view.minute_of_day()
	return "%02d:%02d" % [floori(float(minute)/60),minute%60]
