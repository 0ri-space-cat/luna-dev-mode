extends RefCounted
## Local appearance preferences. The illustration for either tool is a
## pre-drawn sprite selected by (colour, occupancy); no palette shader.
## The charged ball adds a small emissive accent to the existing button rim.
const Art = preload("res://alpha2d/scripts/meadows/leia_capsule_art.gd")
const Tools = preload("res://alpha2d/scripts/meadows/meadow_tool_showcase.gd")
const SAVE_PATH := "user://meadows_tool_palette.cfg"
const ROOT := "res://alpha2d/assets/meadows_slice/ui/tools/palettes/"
const PARTS := ["ball","handheld","window"]
const IDS := ["solar","rose","lilac","sky","mint","coral","pearl"]
const NAMES := ["Янтарь","Роза","Сирень","Небо","Мята","Коралл","Жемчуг"]
# Light at the centre mirrors the colour of the charged equatorial seam.
const BUTTON_LIGHTS := [Color("#ffb444"), Color("#ff779e"), Color("#bb83ff"),
	Color("#5ccaff"), Color("#78e7ae"), Color("#ff8b79"), Color("#a5c9ef")]
const BUTTON_CENTER := Vector2(260.0, 211.0)
const BUTTON_RADII := Vector2(42.0, 47.0)
const BALL_ART_SIZE := Vector2(355.0, 375.0)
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
		var authored := ResourceLoader.exists(path)
		var art := load(path) as Texture2D if authored else fallback
		_textures[path] = _light_ball_button(art, palette_light()) if authored and part == "ball" and full else art
	return _textures[path] as Texture2D


func palette_light() -> Color:
	return BUTTON_LIGHTS[IDS.find(selected("ball"))]


static func _light_ball_button(art: Texture2D, light: Color) -> Texture2D:
	var img := art.get_image()
	img.convert(Image.FORMAT_RGBA8)
	var resolution := Vector2(img.get_size()) / BALL_ART_SIZE
	var center := BUTTON_CENTER * resolution
	var extent := (BUTTON_RADII + Vector2(10.0, 10.0)) * resolution
	for y in range(floori(center.y - extent.y), ceili(center.y + extent.y)):
		for x in range(floori(center.x - extent.x), ceili(center.x + extent.x)):
			var point := (Vector2(x, y) + Vector2(0.5, 0.5)) / resolution - BUTTON_CENTER
			var distance := absf((point / BUTTON_RADII).length() - 1.0) * BUTTON_RADII.x
			var glow := 1.0 - smoothstep(0.0, 8.0, distance)
			if glow <= 0.0:
				continue
			var original := img.get_pixel(x, y)
			var core := 1.0 - smoothstep(0.4, 2.8, distance)
			var color := original.lerp(light, glow * 0.78)
			color = color.lerp(light.lerp(Color.WHITE, 0.86), core * 0.92)
			color.a = original.a
			img.set_pixel(x, y, color)
	return ImageTexture.create_from_image(img)


static func _path(part: String, palette: String, full: bool) -> String:
	return "%s%s/%s-%s.webp" % [ROOT,part,palette,"full" if full else "empty"]


static func frame_color(original: Color, palette: String) -> Color:
	var originals: Array = SHELL["solar"]
	var choice: Array = SHELL.get(palette,originals)
	for i in originals.size():
		if original.is_equal_approx(Color(originals[i])):
			return Color(choice[i])
	return original
