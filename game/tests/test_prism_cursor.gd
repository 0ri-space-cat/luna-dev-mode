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
	print("PRISM CURSOR OK: shared default texture, transparency, exact hotspot")
	quit()
