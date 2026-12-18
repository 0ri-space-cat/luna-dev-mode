extends Control
## One-shot control reminder, anchored to Luna in screen space, never takes input.
const HintPath := "user://meadows_tool_hints.cfg"
const Duration := 5.0
const WIDTH := 206.0
const HEIGHT := 82.0
const CUES := ["ЛКМ","ПКМ","X"]
const ACTIONS := ["Синий портал","Оранжевый портал","Убрать порталы"]
const TINTS := [Color("#51c2ff"),Color("#ffaa4f"),Color("#c4a4e8")]

var remaining := 0.0
var shown := false
var _settings := ConfigFile.new()
var _persistence_path := HintPath
var _box := StyleBoxFlat.new()
var _chip := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	load_seen()
	_box.bg_color = Color("#fcf1fff0")
	_box.border_color = Color("#754d9a")
	_box.set_border_width_all(2)
	_box.set_corner_radius_all(10)
	_box.shadow_color = Color("#28183f65")
	_box.shadow_size = 3
	_box.shadow_offset = Vector2(0,2)
	_chip.set_corner_radius_all(4)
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
	draw_style_box(_box,Rect2(0,0,WIDTH,HEIGHT))
	var font := ThemeDB.fallback_font
	for i in CUES.size():
		var y := 8.0+i*22.0
		_chip.bg_color = TINTS[i].lerp(Color.WHITE,.58)
		draw_style_box(_chip,Rect2(8,y,40,18))
		var key: String = CUES[i]
		var width := font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
		draw_string(font,Vector2(28.0-width*.5,y+13),key,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#351d51"))
		draw_string(font,Vector2(55,y+13),ACTIONS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#351d51"))
