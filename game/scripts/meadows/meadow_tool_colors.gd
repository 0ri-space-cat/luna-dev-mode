extends RefCounted
## Local appearance preferences. The illustration for either tool is a
## pre-drawn sprite selected by (colour, occupancy); no palette shader.
const Art = preload("res://scripts/meadows/leia_capsule_art.gd")
const Tools = preload("res://scripts/meadows/meadow_tool_showcase.gd")
const SAVE_PATH := "user://meadows_tool_palette.cfg"
const ROOT := "res://assets/meadows_slice/ui/tools/palettes/"
const PARTS := ["ball","handheld","window"]
const IDS := ["solar","rose","lilac","sky","mint","coral","pearl"]
const NAMES := ["Янтарь","Роза","Сирень","Небо","Мята","Коралл","Жемчуг"]
const SWATCHES := [Color("#ffbc4d"),Color("#ed8299"),Color("#b79ceb"),Color("#7cbbea"),
	Color("#79c6ad"),Color("#e7765c"),Color("#e4d5c3")]
# Each window is an authored colourway (shadow, case, ink, highlights,
# inner frame, cards). The four action cards retain their own semantic colors.
const SHELL := {
	"solar": ["#6135194a","#b86938","#763b26","#f4ac63","#843e27","#ffce88","#9b5836","#773e29","#cd8b50","#efcd87","#e5bc8d","#cb9a66","#c9814e"],
	"rose": ["#55283f4a","#b76080","#733b5a","#ed9bb6","#7b3d5f","#ffcedd","#9d546e","#71364e","#ca7c98","#f5bed1","#f2c4d3","#c87c9c","#c67e9e"],
	"lilac": ["#4534604a","#9273b4","#594278","#c6a8e9","#5e447e","#e5cef9","#806298","#524168","#aa8cc3","#dccef1","#e1d1f1","#a08abd","#a186c3"],
	"sky": ["#284e694a","#5791b1","#31586e","#a7d7ee","#345c77","#dbf3ff","#6289a6","#315970","#83bad7","#badcea","#c9e6f2","#82aec8","#7aa9c7"],
	"mint": ["#2a594e4a","#4f9c82","#326854","#a4dac5","#306653","#d4f2e4","#658e78","#3b6555","#89bba6","#c3e5d1","#cde9da","#85b5a0","#7cad99"],
	"coral": ["#62272b4a","#b45a53","#743636","#f2a294","#853c3e","#ffd3bf","#a46156","#733a38","#d08f7e","#f5c1ae","#f3c9b7","#c68c7d","#c98576"],
	"pearl": ["#49415e4a","#988898","#5d536b","#d9cbd8","#62576b","#fff3ed","#8c7989","#5a5064","#b7a6b8","#e5d8e4","#e8dde8","#ad9eb2","#ae9ab1"],
}

var preferences_path := SAVE_PATH
var _selected: Dictionary = {"ball":"solar","handheld":"solar","window":"solar"}
var _textures: Dictionary = {}


func load_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(preferences_path) != OK:
		return
	for part: String in PARTS:
		var value: Variant = config.get_value("appearance",part,"solar")
		if value is String and available(part,value):
			_selected[part] = value


func selected(part: String) -> String:
	return _selected.get(part,"solar")


func available(part: String, palette: String) -> bool:
	if not PARTS.has(part) or not IDS.has(palette):
		return false
	return part == "window" or palette == "solar" or (ResourceLoader.exists(_path(part,palette,false))
		and ResourceLoader.exists(_path(part,palette,true)))


func choose(part: String, palette: String) -> bool:
	if not available(part,palette) or selected(part) == palette:
		return false
	_selected[part] = palette
	var config := ConfigFile.new()
	for key: String in PARTS:
		config.set_value("appearance",key,selected(key))
	if config.save(preferences_path) != OK:
		push_warning("Не удалось сохранить цвета инструментов.")
	return true


func ball_texture(full: bool) -> Texture2D:
	return _select_texture("ball", full, Art.texture(full))


func handheld_texture(full: bool = false) -> Texture2D:
	return _select_texture("handheld", full, Tools.visual("tamagotchi-care"))


func _select_texture(part: String, full: bool, fallback: Texture2D) -> Texture2D:
	var path := _path(part,selected(part),full)
	if not _textures.has(path):
		_textures[path] = load(path) if ResourceLoader.exists(path) else fallback
	return _textures[path] as Texture2D


static func _path(part: String, palette: String, full: bool) -> String:
	return "%s%s/%s-%s.webp" % [ROOT,part,palette,"full" if full else "empty"]


static func frame_color(original: Color, palette: String) -> Color:
	var originals: Array = SHELL["solar"]
	var choice: Array = SHELL.get(palette,originals)
	for i in originals.size():
		if original.is_equal_approx(Color(originals[i])):
			return Color(choice[i])
	return original
