extends SceneTree
const Join = preload("res://scripts/meadows/meadow_tama_joint.gd")
const Kit = preload("res://scripts/meadows/meadow_tama_kit.gd")


func _initialize() -> void:
	var backdrop := Image.create_empty(44,44,false,Image.FORMAT_RGBA8)
	backdrop.fill_rect(Rect2i(7,5,21,35),Color("#f6d7be"))
	var part := Image.create_empty(32,28,false,Image.FORMAT_RGBA8)
	part.fill(Color("#4d1348"))
	part.fill_rect(Rect2i(3,3,26,22),Color("#ffe8cb"))
	part.set_pixel(19,12,Color("#4d1348"))
	var original := part.duplicate() as Image
	Join.stitch(part,backdrop,Vector2i(5,8),Join.HEAD)
	assert(part.get_pixel(0,0) == original.get_pixel(0,0))
	assert(part.get_pixel(19,12) == original.get_pixel(19,12))
	assert(part.get_pixel(31,27) == original.get_pixel(31,27))
	assert(part.get_pixel(9,27).v > original.get_pixel(9,27).v+.30)
	assert(part.get_pixel(9,27).a == original.get_pixel(9,27).a)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2947
	for sample in 32:
		var test := Kit.DEFAULT.duplicate()
		for slot in Kit.SLOTS:
			test[slot] = rng.randi_range(0,Kit.PARTS[slot].size()-1)
		var pixels := Kit.geometry(test)
		var used := pixels.get_used_rect()
		assert(used.has_area() and used.end.y >= pixels.get_height()-3)
		assert(used.size.x <= 410 and used.size.y <= 360)
	print("TAMAGOTCHI JOINTS OK: guarded overlap, intact face and exterior ink, 32 mixed silhouettes")
	quit()
