extends Control
## Artwork is independent of state. All coordinates here are logical HUD pixels.
signal picked(target: String)
const ROOT := "res://assets/meadows_slice/ui/"
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const INK := Color("#3d255e")
const MAP_ORIGIN := Vector2(1178, 92)
const TOOL_ORIGIN := Vector2(1201, 647)
const DESIGN := Vector2(1280, 720)
const MAP_SIZE_WORLD := Vector2(1280,720)
const ART_TOOLS := ["wand","prism"]
const ITEM_ART := {"": "", "HEALTH_POTION":"potion","MAP":"map","DONUT":"donut"}
const SPELL_ART := ["fire","ice","bolt","wind"]
const SPELL_AT := [Vector2(1157,555),Vector2(1124,591),Vector2(1106,632),Vector2(1111,674)]
const PHASE_ARC := ["morning","day","evening","night"]
const RESOURCE_COLORS := [Color("#ee77dc"),Color("#55d8f8"),Color("#ffd565")]
const RESOURCE_ICONS := ["health","mana","stamina"]
const PORTRAIT_CENTER := Vector2(63, 61)
const PORTRAIT_RADIUS := 47.0
const VITAL_ORIGIN := Vector2(111, 12)
const VITAL_ROW := 31.0
const VITAL_WIDTH := 255.0
const RESOURCE_WORDS := ["ЗДОРОВЬЕ","МАНА","ВЫНОСЛИВОСТЬ"]
const MAP_LAND := [
	[Vector2(0,0),Vector2(.44,0),Vector2(.53,.19),Vector2(.38,.28),Vector2(.19,.28),Vector2(.06,.53),Vector2(0,.62)],
	[Vector2(.73,.03),Vector2(1,0),Vector2(1,.46),Vector2(.92,.44),Vector2(.85,.25),Vector2(.76,.19)],
	[Vector2(.55,.93),Vector2(.77,.71),Vector2(.91,.67),Vector2(1,.51),Vector2(1,1),Vector2(.54,1)],
]
const STREAMS := [
	[Vector2(.41,.015),Vector2(.445,.11),Vector2(.425,.20),Vector2(.50,.225),Vector2(.61,.15),Vector2(.73,.18),Vector2(.86,.25),Vector2(1,.37)],
	[Vector2(.13,.21),Vector2(.151,.29),Vector2(.144,.43),Vector2(.053,.51),Vector2(.02,.59)],
]
# Hand-placed details from the landscape composition, not collision geometry.
const MAP_TERRACES := [
	[Vector2(.01,.17),Vector2(.13,.21),Vector2(.21,.17),Vector2(.30,.16),Vector2(.34,.10),Vector2(.39,.08)],
	[Vector2(.77,.10),Vector2(.83,.14),Vector2(.9,.16),Vector2(.98,.20)],
	[Vector2(.57,.94),Vector2(.69,.85),Vector2(.82,.81),Vector2(.93,.68)],
]
const MAP_FLOWERS := [Vector2(.29,.38),Vector2(.35,.29),Vector2(.42,.43),Vector2(.55,.28),Vector2(.66,.38),Vector2(.74,.58),Vector2(.37,.70),Vector2(.22,.62)]
const MAP_GROVES := [Vector2(.02,.23),Vector2(.075,.19),Vector2(.11,.12),Vector2(.057,.07),
	Vector2(.98,.37),Vector2(.92,.44),Vector2(.83,.71),Vector2(.77,.83),Vector2(.67,.89)]

var owner_view: Node
var zoom_steps := 0
var map_visible := true
var map_large := false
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
	get_viewport().size_changed.connect(queue_redraw)
	_portrait = art("vitals/portrait-luna-clean-v1")

func art(key: String) -> Texture2D:
	if not _art.has(key):
		_art[key] = load(ROOT + key + ".webp")
	return _art[key]

func logical(point: Vector2) -> Vector2:
	return point / (get_viewport_rect().size / DESIGN)

func screen(point: Vector2) -> Vector2:
	return point * (get_viewport_rect().size / DESIGN)

func map_origin() -> Vector2:
	return Vector2(640,354) if map_large else MAP_ORIGIN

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
	if Rect2(893,15,184,68).has_point(p):return "CLOCK"
	if map_visible and p.distance_to(map_origin()) < (237.0 if map_large else 88.0):return "MINIMAP"
	if bag_rect().has_point(p):return "BACKPACK"
	if bag_open:
		for i in items.size():
			if slot_rect(i).has_point(p):return ("BACKPACK_SLOT_%d" % i) if items[i].is_empty() else ("ITEM_"+items[i])
	if not wheel_open and p.distance_to(TOOL_ORIGIN) < 53.0:return "WAND_SLOT"
	if active_tool() == "wand":
		for i in SPELL_AT.size():
			if p.distance_to(SPELL_AT[i]) < 22:return "SPELL_%d" % i
	return ""

func anchor_for(id: String) -> Vector2:
	match id:
		"PORTRAIT":return vitals_anchor(PORTRAIT_CENTER)
		"HEALTH":return vitals_anchor(vital_row_rect(0).get_center())
		"MANA":return vitals_anchor(vital_row_rect(1).get_center())
		"STAMINA":return vitals_anchor(vital_row_rect(2).get_center())
		"CLOCK":return Vector2(975,52)
		"MINIMAP":return map_origin()
		"BACKPACK":return bag_rect().get_center()
		"WAND_SLOT":return TOOL_ORIGIN
		"MEADOW_MAPLE":return logical(owner_view.maple_screen()-Vector2(0,142))
	if id.begins_with("SPELL_"):return SPELL_AT[int(id.trim_prefix("SPELL_"))]
	if id.begins_with("BACKPACK_SLOT_"):return slot_rect(int(id.trim_prefix("BACKPACK_SLOT_"))).get_center()
	if id.begins_with("ITEM_"):
		var i := items.find(id.trim_prefix("ITEM_"))
		if i >= 0:return slot_rect(i).get_center()
	if owner_view != null:return logical(owner_view.luna_screen() - Vector2(0,115))
	return Vector2(640,360)

func mouse_down(point: Vector2) -> bool:
	var p := logical(point)
	var id := hit(point)
	if surveying:
		picked.emit(id)
		return true
	if map_visible:
		var z := p - map_origin()
		var r := 219.0 if map_large else 74.0
		if z.distance_to(Vector2(r*.85,r*.56)) <= 14:
			zoom_steps = mini(zoom_steps + 1,3)
			return true
		if z.distance_to(Vector2(r*.66,r*.82)) <= 14:
			zoom_steps = maxi(zoom_steps - 1,0)
			return true
	match id:
		"BACKPACK":bag_open = not bag_open;slot_selected = -1;return true
		"WAND_SLOT":tool_down=true;wheel_open=true;return true
		"MINIMAP":map_large = not map_large;return true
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
	draw_set_transform(Vector2.ZERO,0,get_viewport_rect().size / DESIGN)
	draw_clock()
	if map_visible:draw_map(map_origin(),219 if map_large else 77)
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
	draw_tools()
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
		"MINIMAP":return Vector2.ONE*(219.0 if map_large else 86.0)
		"BACKPACK":return bag_rect().size*.54
		"PORTRAIT":return vitals_anchor(Vector2.ONE*(PORTRAIT_RADIUS+4.0))
		"HEALTH","MANA","STAMINA":return vitals_anchor(Vector2(VITAL_WIDTH*.5,VITAL_ROW*.47))
		"CLOCK":return Vector2(94,32)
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
	round_panel(Rect2(89,8,283,108),Color(0.08,0.045,0.14,0.39),Color("#744f9b72"),13)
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
	var display := Vector2(884,11)
	var im := art("clock/"+PHASE_ARC[phase])
	draw_texture_rect(im,Rect2(display,Vector2(194,69)),false)
	draw_rect(Rect2(display+Vector2(124,29),Vector2(58,26)),[Color("#715080"),Color("#3a5988"),Color("#694880"),Color("#3e3b71")][phase])
	word(display+Vector2(126,46),"%02d:%02d" % [floori(float(minute)/60),minute%60],10,Color("#f9eaff"))

func draw_tools() -> void:
	if active_tool()=="wand":
		for i in 4:
			var p:Vector2=SPELL_AT[i]
			draw_circle(p+Vector2(1,2),19,INK,true,-1,true)
			draw_circle(p,18,Color("#e9d8fa"),true,-1,true)
			draw_arc(p,18,0,TAU,28,Color("#ffd9fc") if i==owner_view.magic.selected else INK,2.0,true)
			draw_texture_rect(art("tools/art/"+SPELL_ART[i]),Rect2(p-Vector2(14,14),Vector2(28,28)),false)
	var icon := art("tools/radial/"+active_tool())
	draw_texture_rect(icon,Rect2(TOOL_ORIGIN-Vector2(66,66),Vector2(132,132)),false)

func map_vec(uv: Vector2, center: Vector2, r: float) -> Vector2:
	var zoom := 1.0 + zoom_steps*.16
	var q := (uv-Vector2(.5,.5))*1.78*zoom
	return center+q.limit_length(.98)*r

func draw_map(c: Vector2,r: float) -> void:
	draw_circle(c+Vector2(2,3),r+7,INK,true,-1,true)
	draw_circle(c,r+5,Color("#b28ad6"),true,-1,true)
	draw_circle(c,r+2,Color("#563871"),true,-1,true)
	draw_circle(c,r,Color("#a9c45a"),true,-1,true)
	for j in MAP_LAND.size():
		var p := PackedVector2Array()
		for uv in MAP_LAND[j]:p.append(map_vec(uv,c,r))
		draw_colored_polygon(p,[Color("#608357"),Color("#7fa557"),Color("#647f62")][j])
	for line in MAP_TERRACES:
		var p := PackedVector2Array()
		for uv in line:p.append(map_vec(uv,c,r-4))
		draw_polyline(p,Color("#805c83"),r*.052,true)
		draw_polyline(p,Color("#ba9db8"),r*.024,true)
	for uv in MAP_GROVES:
		var q:=map_vec(uv,c,r-9)
		draw_circle(q+Vector2(1,2),r*.052,Color("#56774d"),true,-1,true)
		draw_circle(q,r*.045,Color("#77a954"),true,-1,true)
	for uv in MAP_FLOWERS:
		var q:=map_vec(uv,c,r-4)
		draw_circle(q,r*.021,Color("#efc3b4"),true,-1,true)
		draw_circle(q+Vector2(r*.03,r*.013),r*.014,Color("#f5dd9d"),true,-1,true)

	for line in STREAMS:
		var p := PackedVector2Array()
		for uv in line:p.append(map_vec(uv,c,r-4))
		draw_polyline(p,Color("#446f8a"),r*.085,true)
		draw_polyline(p,Color("#6ccce2"),r*.050,true)
	var marks: Dictionary = owner_view.map_points()
	for kind in marks:
		var pos := map_vec(marks[kind] / MAP_SIZE_WORLD,c,r-12)
		var pin := art("minimap/markers/"+kind)
		var side := 28.0 if map_large else 18.0
		draw_texture_rect(pin,Rect2(pos-Vector2.ONE*side*.5,Vector2.ONE*side),false)
	var marker := map_vec(owner_view.actor.position / MAP_SIZE_WORLD,c,r-8)
	var tri := PackedVector2Array([marker+Vector2(0,-7),marker+Vector2(5,5),marker+Vector2(0,3),marker+Vector2(-5,5)])
	draw_colored_polygon(tri,Color("#713ac7"))
	var outline := tri.duplicate()
	outline.append(tri[0])
	draw_polyline(outline,Color("#f5dffd"),1.1,true)
	zoom_button(c+Vector2(r*.85,r*.56),true)
	zoom_button(c+Vector2(r*.66,r*.82),false)

func zoom_button(p:Vector2,plus:bool)->void:
	draw_circle(p,10,INK,true,-1,true)
	draw_circle(p-Vector2(0,1),8,Color("#e5c5f8"),true,-1,true)
	draw_line(p-Vector2(4,1),p+Vector2(4,-1),INK,2,true)
	if plus:draw_line(p-Vector2(0,5),p+Vector2(0,3),INK,2,true)

func word(p:Vector2,text:String,font_size:int,c:Color)->void:
	draw_string_outline(PIXEL,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,2,Color("#29193c"))
	draw_string(PIXEL,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,c)

func round_panel(r:Rect2,bg:Color,edge:Color,radius:int)->void:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=edge
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	draw_style_box(s,r)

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
