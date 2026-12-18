extends CanvasLayer
## Mounted only by the macOS comparison preset, never by the regular scene.
const SmallArt = preload("res://scripts/meadows/meadow_small_art.gd")
const Pixel = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const PANELS := ["A · обычное", "B · по пикселям экрана"]
const ITEMS := ["A · текущий фильтр", "B · обычные mipmaps", "C · без mipmaps"]
const FONTS := ["A · обычный", "B · без сглаживания"]
var panel_mode := 0
var item_mode := 0
var font_mode := 0
var _seen := {}
var _caption := Label.new()
var _timeout := Timer.new()
var _original_aa := Pixel.antialiasing
@onready var world := get_parent()
@onready var window := get_window()


func _enter_tree() -> void:
	SmallArt.compare_items = true


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size",16)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#1a122bea")
	bg.set_corner_radius_all(10)
	bg.set_content_margin_all(10)
	_caption.add_theme_stylebox_override("normal",bg)
	add_child(_caption)
	_timeout.one_shot = true
	_timeout.timeout.connect(_caption.hide)
	add_child(_timeout)
	RenderingServer.frame_pre_draw.connect(_align)
	window.size_changed.connect(_show_modes)
	_show_modes()


func _show_modes() -> void:
	var status := "5  Окно  %s     6  Предметы  %s     7  Шрифт  %s" % [
		PANELS[panel_mode],ITEMS[item_mode],FONTS[font_mode]]
	_caption.text = status + "\n8  Размер  %d×%d     9  Сброс     0  Скрыть / показать подсказку" % [window.size.x,window.size.y]
	_caption.reset_size()
	_caption.position = Vector2(roundf((get_viewport().get_visible_rect().size.x-_caption.size.x)/2),12)
	_caption.show()
	_timeout.start(6)
	window.title = "Большие луга  ·  %s / %s / %s  ·  %d×%d  ·  0 — подсказка" % [
		PANELS[panel_mode].left(1),ITEMS[item_mode].left(1),FONTS[font_mode].left(1),window.size.x,window.size.y]


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or event.alt_pressed or event.ctrl_pressed or event.meta_pressed or event.shift_pressed:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key not in [KEY_0,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9]: return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo: return
	match key:
		KEY_5: panel_mode = 1-panel_mode
		KEY_6: item_mode = (item_mode+1)%ITEMS.size()
		KEY_7: font_mode = 1-font_mode
		KEY_8: window.size = Vector2i(1024,640) if window.size.x >= 1280 else Vector2i(1280,800)
		KEY_9:
			panel_mode = 0
			item_mode = 0
			font_mode = 0
		KEY_0:
			if _caption.visible: _caption.hide()
			else: _show_modes()
			return
	if key == KEY_7 or key == KEY_9:
		var font: FontFile = Pixel
		font.antialiasing = _original_aa if font_mode == 0 else TextServer.FONT_ANTIALIASING_NONE
	if key == KEY_6 or key == KEY_9:
		_seen.clear()
		_sync_art()
	_show_modes()


func _panel_transform(editor: Control) -> Transform2D:
	var local := editor.get_transform()
	if panel_mode == 0 and get_viewport().gui_snap_controls_to_pixels:
		# Control rounds its local translation before the viewport stretch.
		local.origin = (local.origin + Vector2(.5,.5)).floor()
	return local


func _align() -> void:
	var editor: Control = world.editor
	if editor.visible:
		# place_around already rounded in physical pixels. In B retain its
		# fractional logical offset without changing layout or click targets.
		RenderingServer.canvas_item_set_transform(editor.get_canvas_item(),_panel_transform(editor))


func _process(_delta: float) -> void:
	if item_mode != 0:
		_sync_art()


func _variant(source: Texture2D) -> Image:
	var image := source.get_image().duplicate() as Image
	if image.is_compressed() and image.decompress() != OK: return null
	if item_mode == 2: return image
	if image.generate_mipmaps() != OK: return null
	return SmallArt._recover_edges(image) if item_mode == 0 else image


func _sync_art() -> void:
	# Preserve shared texture references, including sprites and already open rows.
	for key in SmallArt._mipped:
		var pair: Array = SmallArt._mipped[key]
		var tex: ImageTexture = pair[1]
		if _seen.get(key) == tex.get_instance_id(): continue
		var image := _variant(pair[0])
		if image != null:
			tex.set_image(image)
			_seen[key] = tex.get_instance_id()
