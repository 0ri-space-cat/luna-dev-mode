extends RefCounted
## Author-selected «Личная коллекция»: selectable sidebar, large rounded
## preview, with the notebook's existing persistent selection/reward contract.
const Prism = preload("res://alpha2d/ui/meadows_slice/meadow_yuki_prism.gd")

static func present(book: Control, body: Control) -> void:
	var layout := HBoxContainer.new()
	layout.name = "WallpaperCollection"
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",13)
	body.add_child(layout)

	var shelf := PanelContainer.new()
	shelf.custom_minimum_size.x = 228
	shelf.add_theme_stylebox_override("panel",Prism.plate(Color("#f0e9fa"),Color("#e4d7f0"),17,7))
	layout.add_child(shelf)
	var list := ScrollContainer.new()
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shelf.add_child(list)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation",5)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(rows)

	var count: int = book.WALLPAPERS.size() + int(book._bonus_available())
	for i in count:
		var bonus: bool = i == book.WALLPAPERS.size()
		var selected: bool = book._bonus_selected() if bonus else (not book._bonus_selected() and i==book._wallpaper_index)
		var art: Texture2D = book._meta_wallpaper_memory.unlocked_wallpaper() if bonus else book.WALLPAPERS[i]
		var title: String = "Лиловый рассвет" if bonus else book.WALL_NAMES[i]
		var button: Button = book._desktop_button("wallpaper_" + str(i),"",rows,book._choose_wallpaper.bind(i),null,selected)
		button.custom_minimum_size = Vector2(200,50)
		button.tooltip_text = title
		Prism.button(button,Color("#dfcff6") if selected else Color("#fffbffbf"),Color("#bd98e5") if selected else Color("#fffbff"),12,4)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation",7)
		button.add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 5
		row.offset_right = -5
		row.offset_top = 4
		row.offset_bottom = -4
		var thumb := Prism.photo(row,book._filtered_dock_icon(art),Vector2(70,38),8,true)
		thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		thumb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var name := Label.new()
		name.text = title
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Prism.heading(name,13)
		row.add_child(name)

	var preview := VBoxContainer.new()
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	preview.add_theme_constant_override("separation",9)
	layout.add_child(preview)
	var stage := PanelContainer.new()
	stage.name = "WallpaperPreview"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var skin := Prism.plate(Color("#e8def0"),Color("#ceb6da"),15,8)
	skin.shadow_color = Color("#715b8033")
	skin.shadow_size = 5
	skin.shadow_offset = Vector2(0,3)
	stage.add_theme_stylebox_override("panel",skin)
	preview.add_child(stage)

	# An aspect-fit monitor, not a crop. Recompute height at actual resize,
	# leaving enough room for both the title and selected state.
	var image := Prism.photo(stage,book._filtered_dock_icon(book._current_wallpaper()),Vector2(120,72),8,false)
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var viewport := body.get_parent() as Control
	var fit := func():
		if not is_instance_valid(preview) or not is_instance_valid(image) or not is_instance_valid(viewport):
			return
		var view_height: float = viewport.size.y
		var height_limit := maxf(76.0,view_height-65.0)
		var target := clampf((preview.size.x-16.0)*9.0/16.0,76.0,minf(250.0,height_limit))
		if not is_equal_approx(image.custom_minimum_size.y,target):
			image.custom_minimum_size.y = target
	preview.resized.connect(fit)
	viewport.resized.connect(fit)
	preview.tree_exiting.connect(func():
		if is_instance_valid(viewport) and viewport.resized.is_connected(fit):
			viewport.resized.disconnect(fit))
	fit.call_deferred()

	var captionbar := HBoxContainer.new()
	captionbar.add_theme_constant_override("separation",8)
	preview.add_child(captionbar)
	var caption := Label.new()
	caption.text = book._current_wallpaper_name()
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Prism.heading(caption,16)
	captionbar.add_child(caption)
	var badge := PanelContainer.new()
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel",Prism.plate(Color("#eee2fd"),Color("#e4d1f6"),10,6))
	captionbar.add_child(badge)
	var active := Label.new()
	active.text = "Установлены"
	active.add_theme_color_override("font_color",Color("#795297"))
	active.add_theme_font_size_override("font_size",12)
	badge.add_child(active)
