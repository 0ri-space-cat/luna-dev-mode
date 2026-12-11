extends SceneTree
## Regression for the project-wide native pointer and its precise click position.


func _initialize() -> void:
	var file: String = ProjectSettings.get_setting("display/mouse_cursor/custom_image")
	var hotspot: Vector2 = ProjectSettings.get_setting("display/mouse_cursor/custom_image_hotspot")
	assert(file == "res://assets/ui/cursor/prism.png")
	assert(hotspot == Vector2(4, 4))
	var cursor := load(file) as Texture2D
	assert(cursor != null and cursor.get_size() == Vector2(32, 32))
	var image := cursor.get_image()
	assert(image.get_pixel(0, 0).a < 0.02 and image.get_pixelv(Vector2i(hotspot)).a > 0.85)
	var hover := preload("res://assets/ui/cursor/prism_hover.png").get_image()
	assert(hover.get_size() == image.get_size())
	var colors_changed := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var normal := image.get_pixel(x,y)
			var highlighted := hover.get_pixel(x,y)
			assert(is_equal_approx(normal.a, highlighted.a), "Pointer outline and hotspot must not move.")
			if normal.a > .9 and normal != highlighted:
				colors_changed += 1
	assert(colors_changed > 12)
	print("PRISM CURSOR OK: shared default texture, transparency, exact hotspot")
	quit()
