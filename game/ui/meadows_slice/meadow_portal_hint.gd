extends Control
## One-shot control reminder, anchored to Luna in screen space, never takes input.
const HintPath := "user://meadows_tool_hints.cfg"
const Duration := 5.0
const WIDTH := 213.0
const HEIGHT := 73.0
const CUES := ["ЛКМ","E","E"]
const ACTIONS := ["Синий портал","Оранжевый портал","На иконке: убрать"]
const TINTS := [Color("#51c2ff"),Color("#ffaa4f"),Color("#c4a4e8")]

var remaining := 0.0
var shown := false
var _settings := ConfigFile.new()
var _persistence_path := HintPath
var _clouds: Array[StyleBoxFlat] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	load_seen()
	for tint: Color in TINTS:
		var cloud := StyleBoxFlat.new()
		cloud.bg_color = Color("#fffbfff4")
		cloud.border_color = tint.darkened(.20)
		cloud.set_border_width_all(1)
		cloud.set_corner_radius_all(11)
		cloud.shadow_color = Color("#24183e46")
		cloud.shadow_size = 3
		cloud.shadow_offset = Vector2(0,2)
		_clouds.append(cloud)
	hide()


func load_seen(path := HintPath) -> void:
	_persistence_path = path
	_settings.clear()
	_settings.load(path)
	shown = _settings.get_value("tools","portal_controls",false)


func present(held: bool, ready_to_play: bool, anchor: Vector2, viewport: Vector2, dt: float) -> void:
	if not held:
		remaining = 0.0
		hide()
		return
	if not shown and ready_to_play:
		shown = true
		remaining = Duration
		_settings.set_value("tools","portal_controls",true)
		if _settings.save(_persistence_path) != OK:
			push_warning("Could not save Meadows tool hints")
	else:
		remaining = maxf(0.0,remaining-dt)
	visible = remaining > 0.0 and ready_to_play
	if not visible:
		return
	var x := anchor.x+38.0 if anchor.x+WIDTH+56.0<viewport.x else anchor.x-WIDTH-38.0
	position = Vector2(clampf(x,12.0,viewport.x-WIDTH-12.0),
		clampf(anchor.y-HEIGHT*.5,12.0,viewport.y-HEIGHT-12.0)).round()
	modulate.a = smoothstep(0.0,.22,remaining)*smoothstep(0.0,.16,Duration-remaining)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var widths := [165.0,192.0,201.0]
	for i in CUES.size():
		var y := 25.0*i
		var x := 6.0*i
		var ink: Color = TINTS[i].darkened(.48)
		draw_style_box(_clouds[i],Rect2(x,y,widths[i],23.0))
		draw_circle(Vector2(x+11.0,y+11.5),2.6,ink,true,-1.0,true)
		draw_string(font,Vector2(x+20.0,y+16.5),CUES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,11,ink)
		draw_string(font,Vector2(x+49.0,y+16.5),ACTIONS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#392350"))
